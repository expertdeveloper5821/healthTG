import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:demo_p/core/config/app_config.dart';
import 'package:http/http.dart' as http;
import 'package:demo_p/features/api_games/model/api_game_model.dart';
import 'package:demo_p/features/auth/provider/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

class ApiGameWebviewScreen extends ConsumerStatefulWidget {
  const ApiGameWebviewScreen({super.key, required this.game});

  final ApiGameModel game;

  @override
  ConsumerState<ApiGameWebviewScreen> createState() =>
      _ApiGameWebviewScreenState();
}

class _ApiGameWebviewScreenState extends ConsumerState<ApiGameWebviewScreen> {
  int _controllerVersion = 0;
  WebViewController? _controller;

  bool _isLoading = true;
  bool _hasError = false;
  String? _errorMessage;

  Timer? _healthTimer;
  String? _jsWarning;

  // ---------------------------------------------------------------------------
  // Log helpers
  // ---------------------------------------------------------------------------

  String get _gn => widget.game.name.toUpperCase();

  void _log(String category, String msg) =>
      debugPrint('[GAME:$_gn:$category] $msg');

  /// Returns the URL to load in the WebView.
  /// Mirrors the web app's getUrlGame() which does `url + 'index.html'`.
  /// Azure Blob Storage doesn't auto-serve index.html for directory paths,
  /// so the raw trailing-slash URL returns 404 without this suffix.
  String get _effectiveGameUrl {
    final url = widget.game.url;
    if (url.endsWith('/')) return '${url}index.html';
    return url;
  }

  bool get _isKpGame => widget.game.name.toLowerCase() == 'kp';

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  @override
  void initState() {
    super.initState();
    _log('INIT', 'initState — launching async initialization');
    unawaited(_initialize());
  }

  @override
  void dispose() {
    _log('INIT', 'dispose — cancelling health timer');
    _healthTimer?.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Initialization
  // ---------------------------------------------------------------------------

  Future<void> _initialize() async {
    _log('INIT', 'step 1 — requesting OS-level permissions');
    await _requestGamePermissions();

    if (!mounted) {
      _log('INIT', 'widget unmounted during permission dialog, aborting');
      return;
    }

    _log('INIT', 'step 2 — building WebViewController');
    await _buildController();

    if (!mounted) {
      _log('INIT', 'widget unmounted after controller build, aborting');
      return;
    }

    _log('INIT', 'step 3 — controller ready, triggering first build');
    setState(() {});
  }

  // ---------------------------------------------------------------------------
  // OS permissions
  // ---------------------------------------------------------------------------

  Future<void> _requestGamePermissions() async {
    if (!Platform.isAndroid) {
      _log('PERMISSION', 'not Android — skipping OS permission request');
      return;
    }

    final name = widget.game.name.toLowerCase();
    _log('PERMISSION', 'game="$name" — evaluating required permissions');

    switch (name) {
      case 'kp':
        _log('PERMISSION', 'KP uses getUserMedia({video:true}) → requesting camera');
        final s = await Permission.camera.request();
        _log('PERMISSION', 'camera → $s');
        if (s.isDenied || s.isPermanentlyDenied) {
          _log('PERMISSION', 'WARNING: camera denied — KP body-tracking will not work');
        }
      case 'voice':
        _log('PERMISSION', 'Voice uses getUserMedia({audio:true}) → requesting microphone');
        final s = await Permission.microphone.request();
        _log('PERMISSION', 'microphone → $s');
        if (s.isDenied || s.isPermanentlyDenied) {
          _log('PERMISSION', 'WARNING: microphone denied — Voice recognition will not work');
        }
      default:
        _log('PERMISSION', '"$name" needs no hardware permissions');
    }
  }

  // ---------------------------------------------------------------------------
  // Controller construction
  // ---------------------------------------------------------------------------

  Future<void> _buildController() async {
    _healthTimer?.cancel();
    _jsWarning = null;

    final auth = ref.read(authProvider);
    final cookie = auth.session?.cookieHeader;

    final gameHost = Uri.parse(_effectiveGameUrl).host;
    final backendHost = Uri.parse(AppConfig.baseUrl).host;

    _log('WEBVIEW', '════════════════════════════════════════');
    _log('WEBVIEW', 'game url   : $_effectiveGameUrl');
    _log('WEBVIEW', 'game host  : $gameHost');
    _log('WEBVIEW', 'backend    : $backendHost');
    _log('WEBVIEW', 'same host  : ${gameHost == backendHost}');
    _log('WEBVIEW', 'cookie ok  : ${cookie != null && cookie.isNotEmpty}');
    _log('WEBVIEW', '════════════════════════════════════════');

    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF161819))
      // FlutterJsError — drives the user-visible amber warning banner.
      ..addJavaScriptChannel(
        'FlutterJsError',
        onMessageReceived: (JavaScriptMessage msg) {
          _log('JS', 'FlutterJsError → "${msg.message}"');
          if (!mounted) return;
          setState(() => _jsWarning = msg.message);
        },
      )
      // FlutterGameDebug — streams every diagnostic event from JS to the
      // Flutter debug console so we can see exactly what the game is doing
      // without opening Chrome DevTools.
      ..addJavaScriptChannel(
        'FlutterGameDebug',
        onMessageReceived: (JavaScriptMessage msg) {
          _log('DEBUG', msg.message);
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            _log('WEBVIEW', 'onPageStarted url=$url');
            if (!mounted) return;
            _healthTimer?.cancel();
            setState(() {
              _isLoading = true;
              _hasError = false;
              _errorMessage = null;
              _jsWarning = null;
            });
          },
          onPageFinished: (String url) {
            _log('WEBVIEW', 'onPageFinished url=$url');
            if (!mounted) return;
            setState(() => _isLoading = false);
            // Game-specific URL/asset patches run first so the diagnostic
            // interceptors (added next) see the corrected URLs in their logs.
            // Game init runs last — it awaits a Dart HTTP call so it will
            // always queue its JS after the two quick injections above.
            unawaited(_injectGamePatch());
            unawaited(_injectDiagnostics());
            unawaited(_initializeGame());
            _scheduleHealthCheck();
          },
          onWebResourceError: (WebResourceError error) {
            _log('ERROR',
                'WebResourceError '
                'code=${error.errorCode} '
                'type=${error.errorType?.name} '
                'isMainFrame=${error.isForMainFrame} '
                'desc="${error.description}" '
                'url="${error.url}"');
            if (!mounted) return;
            if (error.isForMainFrame == false) {
              _log('ERROR', '↳ sub-resource error — not blocking');
              return;
            }
            _log('ERROR', '↳ MAIN FRAME failure — showing error overlay');
            _healthTimer?.cancel();
            setState(() {
              _isLoading = false;
              _hasError = true;
              _errorMessage = error.description;
            });
          },
          onHttpError: (HttpResponseError error) {
            final status = error.response?.statusCode ?? 0;
            final url    = error.request?.uri.toString() ?? '';
            _log('ERROR', 'HTTP $status url="$url"');

            // onWebResourceError does NOT fire for HTTP-level errors (404, 500,
            // etc.) — only for network-level failures. So a 404 on the main
            // game URL would silently show the server's own error page (e.g.
            // the Azure "BlobNotFound" HTML) with no Flutter error overlay.
            // Detect this here and show our overlay instead.
            if (!mounted) return;
            if (status >= 400 && _isMainGameUrl(url)) {
              _log('ERROR',
                  'MAIN FRAME HTTP $status — game not deployed or URL wrong — '
                  'showing error overlay');
              _healthTimer?.cancel();
              setState(() {
                _isLoading = false;
                _hasError  = true;
                _errorMessage =
                    'Game unavailable (HTTP $status).\n'
                    'The game may not be deployed yet. '
                    'Please contact support.';
              });
            }
          },
          onNavigationRequest: (NavigationRequest req) {
            _log('WEBVIEW',
                'navigation → isMainFrame=${req.isMainFrame} url=${req.url}');
            return NavigationDecision.navigate;
          },
        ),
      );

    // -------------------------------------------------------------------------
    // Android platform settings + permission handler
    // -------------------------------------------------------------------------
    if (Platform.isAndroid) {
      final platform = controller.platform;
      _log('WEBVIEW', 'platform type = ${platform.runtimeType}');

      if (platform is AndroidWebViewController) {
        await platform.setMediaPlaybackRequiresUserGesture(false);
        _log('WEBVIEW', 'setMediaPlaybackRequiresUserGesture(false) ✓');

        // MUST be awaited — see previous comment about race condition.
        await platform.setOnPlatformPermissionRequest(
          (PlatformWebViewPermissionRequest request) {
            final typeNames = request.types.map((t) => t.name).join(', ');
            final gameName = widget.game.name.toLowerCase();
            _log('PERMISSION', 'web page requested [$typeNames] (game=$gameName)');

            final wantsCamera =
                request.types.contains(WebViewPermissionResourceType.camera);
            final wantsMic =
                request.types.contains(WebViewPermissionResourceType.microphone);

            final shouldGrant =
                (gameName == 'kp' && wantsCamera) ||
                (gameName == 'voice' && wantsMic);

            if (shouldGrant) {
              _log('PERMISSION', 'GRANT [$typeNames]');
              unawaited(request.grant());
            } else {
              _log('PERMISSION', 'DENY [$typeNames] (not needed for $gameName)');
              unawaited(request.deny());
            }
          },
        );
        _log('WEBVIEW', 'setOnPlatformPermissionRequest registered ✓');
      } else {
        _log('WEBVIEW',
            'WARNING: platform is not AndroidWebViewController — '
            'permission handler NOT installed');
      }
    }

    _controller = controller;
    _log('WEBVIEW', '_controller assigned — starting page load');

    if (cookie != null && cookie.isNotEmpty) {
      await _injectCookieAndLoad(cookie);
    } else {
      _log('WEBVIEW', 'no cookie — loading directly (game may fail auth checks)');
      final gameUri = Uri.parse(_effectiveGameUrl);
      if (_isKpGame) {
        await _loadKpHtmlWithImportMap(gameUri);
      } else {
        await controller.loadRequest(gameUri);
      }
    }

    _log('WEBVIEW', 'loadRequest dispatched');
  }

  // ---------------------------------------------------------------------------
  // Cookie injection
  //
  // ROOT CAUSE FIX for Voice game stuck on loading screen:
  //
  // Previously cookies were set only for the game host (media-demo.therpt.com).
  // The Voice game is a React + OpenTok app. Before its UI can render it makes
  // API calls to demo.reabilityonline.com (the app backend) to obtain OpenTok
  // credentials (apiKey, sessionId, token). Those cross-origin requests need
  // the session cookie set for demo.reabilityonline.com, not the game host.
  //
  // Without the backend-domain cookie, every startup API call returns 401 and
  // the React app waits indefinitely — producing the "stuck on Loading..." symptom.
  //
  // Fix: set every session cookie for BOTH domains:
  //   1. game host  — so the page itself loads with auth context
  //   2. backend host — so in-game API calls to the backend are authenticated
  // ---------------------------------------------------------------------------

  Future<void> _injectCookieAndLoad(String cookieHeader) async {
    final gameUri    = Uri.parse(_effectiveGameUrl);
    final backendUri = Uri.parse(AppConfig.baseUrl);
    final mgr = WebViewCookieManager();

    int countGame    = 0;
    int countBackend = 0;

    for (final part in cookieHeader.split(';')) {
      final trimmed = part.trim();
      if (!trimmed.contains('=')) continue;
      final eq    = trimmed.indexOf('=');
      final name  = trimmed.substring(0, eq).trim();
      final value = trimmed.substring(eq + 1).trim();
      if (name.isEmpty) continue;

      // 1. Game static-file host
      await mgr.setCookie(
        WebViewCookie(name: name, value: value, domain: gameUri.host),
      );
      countGame++;

      // 2. Backend API host — only needed when the two domains differ.
      //    Voice game calls demo.reabilityonline.com/patient/... at startup
      //    to fetch OpenTok credentials; those requests must carry the cookie.
      if (backendUri.host != gameUri.host) {
        await mgr.setCookie(
          WebViewCookie(name: name, value: value, domain: backendUri.host),
        );
        countBackend++;
      }
    }

    _log('WEBVIEW',
        'cookies set — '
        '${gameUri.host}=$countGame  '
        '${backendUri.host}=$countBackend');

    if (_isKpGame) {
      await _loadKpHtmlWithImportMap(gameUri);
    } else {
      await _controller!.loadRequest(gameUri);
    }
  }

  Future<void> _loadKpHtmlWithImportMap(Uri gameUri) async {
    final ctrl = _controller;
    if (ctrl == null) return;

    try {
      _log('WEBVIEW', 'KP loading via HTML shim for bare module imports');
      final response = await http.get(gameUri);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        _log('WEBVIEW',
            'KP HTML fetch HTTP ${response.statusCode}; falling back to loadRequest');
        await ctrl.loadRequest(gameUri);
        return;
      }

      _log('WEBVIEW', _summarizeKpHtml(response.body));
      await ctrl.loadHtmlString(
        _injectKpImportMap(response.body),
        baseUrl: gameUri.toString(),
      );
      _log('WEBVIEW', 'KP HTML shim loaded');
    } catch (e) {
      _log('WEBVIEW', 'KP HTML shim failed: $e; falling back to loadRequest');
      await ctrl.loadRequest(gameUri);
    }
  }

  String _summarizeKpHtml(String html) {
    final lowerHtml = html.toLowerCase();
    final moduleScripts = 'type="module"'.allMatches(lowerHtml).length +
        "type='module'".allMatches(lowerHtml).length;
    final importMaps = 'type="importmap"'.allMatches(lowerHtml).length +
        "type='importmap'".allMatches(lowerHtml).length;
    final cspMeta =
        RegExp(r'<meta\b[^>]*Content-Security-Policy', caseSensitive: false)
            .hasMatch(html);
    final hasCustomSelect = lowerHtml.contains('custom-select');
    return 'KP HTML summary: moduleScripts=$moduleScripts '
        'existingImportMaps=$importMaps cspMeta=$cspMeta '
        'containsCustomSelect=$hasCustomSelect';
  }

  String _injectKpImportMap(String html) {
    final customSelectModule = Uri.dataFromString(
      '''
function customSelect(selector) {
  var nodes = [];
  if (typeof selector === 'string') {
    nodes = Array.prototype.slice.call(document.querySelectorAll(selector));
  } else if (selector && selector.length !== undefined) {
    nodes = Array.prototype.slice.call(selector);
  } else if (selector) {
    nodes = [selector];
  }
  nodes.forEach(function(node) {
    if (node && node.classList) node.classList.add('custom-select-ready');
  });
  return nodes;
}
if (typeof window !== 'undefined' && !window.customSelect) {
  window.customSelect = customSelect;
}
export default customSelect;
export { customSelect };
''',
      mimeType: 'text/javascript',
      encoding: utf8,
    ).toString();

    final kpPrelude = '''
<script>
(function() {
  if (window.__kpPreludeAttached) return;
  window.__kpPreludeAttached = true;
  function dbg(msg) {
    try { FlutterGameDebug.postMessage('KP_PRELUDE|' + String(msg).substring(0, 500)); } catch(e) {}
  }
  window.addEventListener('error', function(e) {
    dbg('ERROR|' + e.message + ' @ ' + e.filename + ':' + e.lineno);
  }, true);
  window.addEventListener('unhandledrejection', function(e) {
    var reason = e.reason && (e.reason.message || e.reason.stack || e.reason);
    dbg('REJECTION|' + (reason || 'Promise rejected'));
  }, true);
  dbg('attached ua=' + navigator.userAgent);
  dbg('importmap injected before module scripts');
  var probe = document.createElement('script');
  probe.type = 'module';
  probe.textContent = "import customSelect from 'custom-select'; window.__kpCustomSelectResolved = typeof customSelect; try { FlutterGameDebug.postMessage('KP_PRELUDE|custom-select resolved type=' + typeof customSelect); } catch(e) {}";
  document.currentScript.after(probe);
  setTimeout(function() {
    dbg('custom-select resolved flag=' + (window.__kpCustomSelectResolved || 'missing'));
  }, 1500);
})();
</script>
''';

    final importMap = '''
<script type="importmap">
{
  "imports": {
    "custom-select": "$customSelectModule"
  }
}
</script>
$kpPrelude
''';

    final headMatch = RegExp(r'<head\b[^>]*>', caseSensitive: false)
        .firstMatch(html);
    if (headMatch != null) {
      return html.replaceRange(headMatch.end, headMatch.end, importMap);
    }

    final htmlMatch = RegExp(r'<html\b[^>]*>', caseSensitive: false)
        .firstMatch(html);
    if (htmlMatch != null) {
      return html.replaceRange(
        htmlMatch.end,
        htmlMatch.end,
        '<head>$importMap</head>',
      );
    }

    return '$importMap$html';
  }

  // ---------------------------------------------------------------------------
  // Game-specific patches
  //
  // Injected BEFORE the diagnostic interceptors so that the diagnostic XHR
  // wrapper captures the already-corrected URLs in its logs.
  //
  // KP game:
  //   The server only has "Green-balloon.png" (capital G) but the game's
  //   Phaser loader also requests "green-balloon.png" (lowercase g), which
  //   returns 404 and can stall the Phaser asset pipeline.  We rewrite the
  //   URL at the XHR.open level so the correct file is fetched.
  //
  // Voice game (v2 patch — fixes dB stuck at ~30):
  //   Root cause: Android audio-focus management suspends the AudioContext
  //   shortly after creation.  The AnalyserNode buffer then freezes at its
  //   last captured frame (~30 dB ambient), so the UI shows a constant value
  //   regardless of mic input.  The old patch only called resume() once at
  //   construction; if Android re-suspended afterwards, nothing recovered it.
  //
  //   Fix: (1) statechange listener → re-resume immediately on every suspension;
  //   (2) 2 s keepalive interval → belt-and-suspenders backup;
  //   (3) silent dummy BufferSource → Android WebView audio-unlock idiom;
  //   (4) AnalyserNode stall detector → logs RMS/dBFS + frozen-buffer warnings;
  //   (5) getUserMedia constraint patch → forces autoGainControl/noiseSuppression/
  //       echoCancellation all off so Android AGC cannot flatten the dB range;
  //       also logs track.getSettings() to verify constraints were honoured;
  //   (6) rAF 50 ms floor → prevents analysis-loop throttle from hiding real data.
  //
  //   Deployment fix required separately (server-side, not patchable here):
  //   • service-worker.js → HTTP 404 (deploy the file or remove SW registration)
  //   • Voice-bg.4022eee2.png → HTTP 404 (redeploy the React build with assets)
  // ---------------------------------------------------------------------------

  Future<void> _injectGamePatch() async {
    final ctrl = _controller;
    if (ctrl == null) return;
    final name = widget.game.name.toLowerCase();

    if (name == 'kp') {
      _log('DEBUG', 'injecting KP asset-URL patch...');
      try {
        await ctrl.runJavaScript(r'''
(function() {
  if (window.__kpPatchApplied) return;
  window.__kpPatchApplied = true;
  // Rewrite lowercase "green-balloon.png" → "Green-balloon.png" at XHR level.
  // The server file is capital-G only; the Phaser loader requests both casings.
  var _origXhrOpen = XMLHttpRequest.prototype.open;
  XMLHttpRequest.prototype.open = function() {
    var args = Array.prototype.slice.call(arguments);
    if (typeof args[1] === 'string' && args[1].indexOf('green-balloon.png') !== -1) {
      args[1] = args[1].replace('green-balloon.png', 'Green-balloon.png');
    }
    return _origXhrOpen.apply(this, args);
  };
  // Also cover any fetch() calls for the same asset.
  if (typeof window.fetch === 'function') {
    var _origFetch = window.fetch;
    window.fetch = function(resource, options) {
      if (typeof resource === 'string' && resource.indexOf('green-balloon.png') !== -1) {
        resource = resource.replace('green-balloon.png', 'Green-balloon.png');
      }
      return _origFetch.call(this, resource, options);
    };
  }
})();
''');
        _log('DEBUG', 'KP asset-URL patch injected √');
      } catch (e) {
        _log('DEBUG', 'ERROR injecting KP patch: $e');
      }
    } else if (name == 'voice') {
      _log('DEBUG', 'injecting Voice audio-keepalive patch v2...');
      try {
        await ctrl.runJavaScript(r'''
(function() {
  if (window.__voicePatchApplied) return;
  window.__voicePatchApplied = true;

  function dbg(msg) {
    try { FlutterGameDebug.postMessage('AUDIO|' + String(msg).substring(0, 400)); } catch(e) {}
  }

  // ── 1. AudioContext keepalive ──────────────────────────────────────────
  //
  // ROOT CAUSE A: Android audio-focus management suspends the AudioContext
  // after the initial brief capture window.  Once suspended, the AnalyserNode
  // buffer freezes at the last captured frame (~30 dB ambient noise).  The
  // requestAnimationFrame loop keeps running and reads that frozen buffer, so
  // the UI displays a constant 30 dB regardless of microphone input.
  //
  // ROOT CAUSE B (browser vs WebView discrepancy):
  // The Techno-Reability Angular host app imports AudioContext from the
  // 'standardized-audio-context' npm package (app.component.ts line 17).
  // The Voice game React bundle likely does the same.  This polyfill caches
  // the native window.AudioContext reference at module-load time — BEFORE
  // onPageFinished fires and BEFORE our patch runs.  Replacing window.AudioContext
  // with PatchedAudioContext therefore has NO effect on the game: it still
  // calls the original cached constructor, producing a bare AudioContext that
  // has no statechange listener and no keepalive.
  //
  // Fix A: replace window.AudioContext so any non-cached calls use our wrapper.
  // Fix B (the critical one): also attach the keepalive inside createAnalyser()
  //   — that always fires when the game wires up its audio graph, giving us a
  //   guaranteed hook to the real context regardless of how it was constructed.
  //
  // Dummy-buffer fix: create the silent BufferSource INSIDE resume().then() so
  // it is only attempted once the context is confirmed running (createBuffer()
  // can throw on Android when the context is still suspended).
  var _OrigAC = window.AudioContext || window.webkitAudioContext;

  // Shared helper — safe to call from any code path that has a ctx reference.
  function _attachKeepalive(ctx) {
    if (ctx.__voiceKeepaliveAdded) return;
    ctx.__voiceKeepaliveAdded = true;

    function _forceResume() {
      if (ctx.state === 'running') return;
      ctx.resume().then(function() {
        dbg('ctx resumed → state=' + ctx.state);
        // Silent dummy source: standard Android WebView audio-unlock idiom.
        // Created inside then() so the context is guaranteed running first.
        try {
          var buf = ctx.createBuffer(1, 1, ctx.sampleRate || 44100);
          var src = ctx.createBufferSource();
          src.buffer = buf;
          src.connect(ctx.destination);
          src.start(0);
        } catch(e) {}
      }).catch(function(e) { dbg('ctx resume() error: ' + e); });
    }

    // Immediate resume if already suspended at attach time
    _forceResume();

    // Re-resume the instant Android suspends the context
    ctx.addEventListener('statechange', function() {
      dbg('ctx statechange → ' + ctx.state);
      _forceResume();
    });

    // Belt-and-suspenders: poll every 2 s
    var _ka = setInterval(function() {
      if (ctx.state !== 'running') {
        dbg('keepalive: ctx=' + ctx.state + ' — resuming');
        _forceResume();
      }
    }, 2000);

    // Clean up when context is explicitly closed
    var _origClose = ctx.close.bind(ctx);
    ctx.close = function() { clearInterval(_ka); return _origClose(); };

    dbg('keepalive attached sampleRate=' + ctx.sampleRate + ' state=' + ctx.state);
  }

  if (_OrigAC) {
    // Path A: constructor patch — handles new AudioContext() calls that go
    // through the global reference (no standardized-audio-context caching).
    function PatchedAudioContext(options) {
      var ctx = new _OrigAC(options);
      _attachKeepalive(ctx);
      return ctx;
    }
    PatchedAudioContext.prototype = _OrigAC.prototype;
    window.AudioContext = PatchedAudioContext;
    if (window.webkitAudioContext) window.webkitAudioContext = PatchedAudioContext;
    dbg('window.AudioContext replaced — constructor path active');
  } else {
    dbg('ERROR: Web Audio API not available in this WebView');
  }

  // ── 2. AnalyserNode stall detector + prototype-level keepalive ────────
  //
  // This is Path B: regardless of how AudioContext was constructed (including
  // via the cached reference inside standardized-audio-context), the game
  // ALWAYS calls ctx.createAnalyser() to set up its audio graph.  We intercept
  // that call on the native prototype, attach the keepalive to whichever real
  // context instance is in use, and also run RMS/dBFS diagnostics.
  //
  // Because we patch _OrigAC.prototype directly (not PatchedAudioContext
  // which only wraps it), this works for ALL AudioContext instances —
  // pre-existing ones and ones created through cached references.
  var _patchAnalyser = function(proto) {
    if (!proto || typeof proto.createAnalyser !== 'function') return;
    var _origCA = proto.createAnalyser;
    proto.createAnalyser = function() {
      var node = _origCA.apply(this, arguments);
      var _ctx = this;

      // Path B: attach keepalive to this context if not already done.
      // This fires even when the constructor patch was bypassed.
      _attachKeepalive(_ctx);

      var _lastSum = null, _stale = 0, _logN = 0;
      dbg('AnalyserNode created fftSize=' + node.fftSize +
          ' smoothing=' + node.smoothingTimeConstant);
      setInterval(function() {
        var buf = new Uint8Array(node.frequencyBinCount || 1024);
        node.getByteTimeDomainData(buf);
        var sum = 0, rmsAcc = 0;
        for (var i = 0; i < buf.length; i++) {
          sum += buf[i];
          var v = (buf[i] - 128) / 128.0;
          rmsAcc += v * v;
        }
        var rms = Math.sqrt(rmsAcc / buf.length);
        var dbfs = rms > 0 ? (20 * Math.log10(rms)).toFixed(1) : '-inf';
        _logN++;
        if (sum === _lastSum) {
          _stale++;
          if (_stale === 3 || _stale % 10 === 0) {
            dbg('STALE x' + _stale + ': buf frozen sum=' + sum +
                ' dBFS=' + dbfs + ' ctx.state=' + _ctx.state);
          }
        } else {
          if (_stale >= 3) {
            dbg('buffer live again after ' + _stale + ' stale intervals (' +
                (_stale * 2) + 's)');
          }
          _stale = 0;
          if (_logN === 1 || _logN % 5 === 0) {
            dbg('analyser active: sum=' + sum + ' dBFS=' + dbfs +
                ' ctx.state=' + _ctx.state);
          }
        }
        _lastSum = sum;
      }, 2000);
      return node;
    };
  };
  // Patch the native prototype — affects ALL contexts, including those created
  // through cached references that bypassed our PatchedAudioContext constructor.
  if (_OrigAC) _patchAnalyser(_OrigAC.prototype);
  dbg('AnalyserNode prototype patched — keepalive + stall detector active');

  // ── 3. getUserMedia: disable Android audio processing + track monitor ─────
  //
  // ROOT CAUSE (browser vs WebView discrepancy):
  // Android WebView routes microphone capture through Android's AudioRecord
  // API which enables Automatic Gain Control (AGC), noise suppression, and
  // echo cancellation by default.  AGC continuously adjusts the input gain so
  // the AnalyserNode always sees a roughly constant amplitude (~30 dB) — no
  // matter how loudly the user speaks, AGC reduces the gain to compensate.
  // In a desktop browser AGC is present but far less aggressive, so the game's
  // 0–100+ dB range still works.  In Android WebView the effect is severe
  // enough to completely flatten the dynamic range.
  //
  // Fix: intercept getUserMedia before the game calls it and force all three
  // Android audio-processing features off so the AnalyserNode receives the
  // raw PCM signal from the microphone hardware.
  //
  // We also log track.getSettings() after the grant so the Flutter log shows
  // which constraints Android actually honoured (some devices ignore them at
  // the hardware level — if echoCancellation still shows true in getSettings()
  // the device has forced hardware processing that cannot be disabled in JS).
  if (navigator.mediaDevices && typeof navigator.mediaDevices.getUserMedia === 'function') {
    var _origGUM = navigator.mediaDevices.getUserMedia.bind(navigator.mediaDevices);
    navigator.mediaDevices.getUserMedia = function(constraints) {
      // Patch audio constraints to disable Android hardware/software processing
      if (constraints && constraints.audio !== false) {
        var audioC = (typeof constraints.audio === 'object' && constraints.audio !== null)
          ? Object.assign({}, constraints.audio)
          : {};
        audioC.echoCancellation = false;
        audioC.noiseSuppression = false;
        audioC.autoGainControl  = false;
        constraints = Object.assign({}, constraints, { audio: audioC });
        dbg('getUserMedia: AGC/NS/EC disabled — raw PCM mode');
      }
      dbg('getUserMedia constraints=' + JSON.stringify(constraints));
      return _origGUM(constraints).then(function(stream) {
        var tracks = stream.getAudioTracks();
        dbg('stream obtained — audio tracks=' + tracks.length);
        tracks.forEach(function(t, i) {
          dbg('track[' + i + '] enabled=' + t.enabled +
              ' muted=' + t.muted + ' readyState=' + t.readyState);
          // Log what Android actually applied — verify AGC/NS/EC were honoured
          try {
            if (typeof t.getSettings === 'function') {
              var s = t.getSettings();
              dbg('track[' + i + '] applied: agc=' + s.autoGainControl +
                  ' ns=' + s.noiseSuppression + ' ec=' + s.echoCancellation +
                  ' sampleRate=' + s.sampleRate + ' channelCount=' + s.channelCount);
            }
          } catch(e) { dbg('getSettings() error: ' + e); }
          t.addEventListener('mute',   function() { dbg('TRACK MUTED — dB will freeze at ambient'); });
          t.addEventListener('unmute', function() { dbg('TRACK UNMUTED — audio should resume'); });
          t.addEventListener('ended',  function() { dbg('TRACK ENDED — stream lost'); });
        });
        // Poll track health for the first 30 s (6 × 5 s) to establish a baseline
        var _tp = 0;
        var _tpTimer = setInterval(function() {
          _tp++;
          var t = tracks[0];
          if (!t || t.readyState === 'ended' || _tp > 6) {
            clearInterval(_tpTimer);
            return;
          }
          dbg('track poll #' + _tp + ': active=' + stream.active +
              ' enabled=' + t.enabled + ' muted=' + t.muted +
              ' state=' + t.readyState);
        }, 5000);
        return stream;
      }).catch(function(err) {
        dbg('getUserMedia FAILED: ' + err);
        throw err;
      });
    };
    dbg('getUserMedia interceptor active — AGC/NS/EC suppressed');
  }

  // ── 4. requestAnimationFrame anti-throttle ─────────────────────────────
  //
  // Android WebView throttles requestAnimationFrame when GPU frames are
  // delayed or when Chrome's background-throttling heuristic activates.
  // The Voice game's audio-analysis loop calls rAF each frame to read from
  // the AnalyserNode; throttling makes the loop run at <5 fps, causing the
  // dB display to update sluggishly and reinforce the "stuck" appearance.
  //
  // Fix: wrap rAF so a 50 ms setInterval fallback fires if the native call
  // has not delivered the callback within that window.  In normal operation
  // (≥20 fps) the native rAF always wins and the timer is cancelled; only
  // when throttled does the fallback take over, maintaining a 20 fps floor.
  var _origRaf = window.requestAnimationFrame;
  var _origCaf = window.cancelAnimationFrame;
  var _rafQ    = {};
  var _rafSeq  = 0;

  window.requestAnimationFrame = function(cb) {
    var id   = ++_rafSeq;
    var done = false;

    var timer = setTimeout(function() {
      if (!done) {
        done = true;
        _origCaf(_rafQ[id] && _rafQ[id].native);
        delete _rafQ[id];
        cb(performance.now());
      }
    }, 50);

    var native = _origRaf(function(ts) {
      if (!done) {
        done = true;
        clearTimeout(timer);
        delete _rafQ[id];
        cb(ts);
      }
    });

    _rafQ[id] = { timer: timer, native: native };
    return id;
  };

  window.cancelAnimationFrame = function(id) {
    var p = _rafQ[id];
    if (p) { clearTimeout(p.timer); _origCaf(p.native); delete _rafQ[id]; }
    else   { _origCaf(id); }
  };
  dbg('requestAnimationFrame anti-throttle active (50 ms floor)');

  dbg('Voice patch v2 fully applied ─────────────────────');
})();
''');
        _log('DEBUG', 'Voice audio-keepalive patch v2 injected √');
      } catch (e) {
        _log('DEBUG', 'ERROR injecting Voice patch: $e');
      }
    } else if (name == 'elephant') {
      // -----------------------------------------------------------------------
      // Elephant game patch — mirrors Voice patch structure exactly.
      //
      // The Elephant game is canvas-based with no audio requirements, so the
      // audio-keepalive and getUserMedia patches from Voice are not applied.
      // However, the same two generic Android WebView problems affect it:
      //
      // 1. rAF throttle: Android WebView can drop requestAnimationFrame to
      //    <5 fps under GPU pressure or background-throttling.  For a canvas
      //    game this stalls the render loop, producing a frozen frame that is
      //    indistinguishable from a load failure — same root cause as Voice,
      //    same fix.
      //
      // 2. No visibility: previously _injectGamePatch() returned silently for
      //    Elephant with zero log output, making it impossible to diagnose
      //    canvas-init or render-loop failures from Flutter logs.  This patch
      //    adds the same dbg() channel used by Voice so every stage of the
      //    Elephant game's startup is visible in the Flutter debug console.
      // -----------------------------------------------------------------------
      _log('DEBUG', 'injecting Elephant patch (rAF anti-throttle + canvas monitor)...');
      try {
        await ctrl.runJavaScript(r'''
(function() {
  if (window.__elephantPatchApplied) return;
  window.__elephantPatchApplied = true;

  function dbg(msg) {
    try { FlutterGameDebug.postMessage('ELEPHANT|' + String(msg).substring(0, 400)); } catch(e) {}
  }

  // ── 1. requestAnimationFrame anti-throttle ─────────────────────────────
  //
  // Identical to the Voice game patch.  Android WebView throttles rAF when
  // GPU frames are delayed or background-throttling activates.  For a
  // canvas/WebGL game like Elephant this freezes the render loop — the game
  // appears stuck even though it loaded successfully.
  //
  // Fix: 50 ms setInterval fallback.  In normal operation (≥20 fps) native
  // rAF always fires first and the timer is cancelled.  Only when Android
  // throttles rAF below 20 fps does the fallback deliver the callback,
  // maintaining a 20 fps render floor.
  var _origRaf = window.requestAnimationFrame;
  var _origCaf = window.cancelAnimationFrame;
  var _rafQ    = {};
  var _rafSeq  = 0;

  window.requestAnimationFrame = function(cb) {
    var id   = ++_rafSeq;
    var done = false;

    var timer = setTimeout(function() {
      if (!done) {
        done = true;
        _origCaf(_rafQ[id] && _rafQ[id].native);
        delete _rafQ[id];
        cb(performance.now());
      }
    }, 50);

    var native = _origRaf(function(ts) {
      if (!done) {
        done = true;
        clearTimeout(timer);
        delete _rafQ[id];
        cb(ts);
      }
    });

    _rafQ[id] = { timer: timer, native: native };
    return id;
  };

  window.cancelAnimationFrame = function(id) {
    var p = _rafQ[id];
    if (p) { clearTimeout(p.timer); _origCaf(p.native); delete _rafQ[id]; }
    else   { _origCaf(id); }
  };
  dbg('requestAnimationFrame anti-throttle active (50 ms floor)');

  // ── 2. Canvas health monitor ───────────────────────────────────────────
  //
  // Polls for the game canvas element every second for up to 15 s.
  // Once found: logs its dimensions and, after 2 s, samples the centre
  // pixel region to confirm the game is actually drawing to the canvas.
  // A blank canvas (pixel sum = 0) after the game has started indicates
  // a render-loop or game-init failure.
  //
  // Also intercepts WebGL context-lost / context-restored events which
  // can silently freeze canvas games on Android without any JS error.
  var _canvasN = 0;
  var _canvasTimer = setInterval(function() {
    _canvasN++;
    var canvases = document.querySelectorAll('canvas');
    if (canvases.length > 0) {
      clearInterval(_canvasTimer);
      var c = canvases[0];
      dbg('canvas found: count=' + canvases.length +
          ' size=' + c.width + 'x' + c.height);

      // WebGL context-loss listener — silent freeze source on Android.
      c.addEventListener('webglcontextlost', function(e) {
        dbg('WARNING: WebGL context lost — game render loop will freeze');
        e.preventDefault();
      });
      c.addEventListener('webglcontextrestored', function() {
        dbg('WebGL context restored — game should resume rendering');
      });

      // Sample centre pixel region 2 s after canvas appears.
      // By then the game should have drawn at least one frame.
      setTimeout(function() {
        try {
          var ctx2d = c.getContext('2d');
          if (ctx2d) {
            var d = ctx2d.getImageData(
              Math.max(0, Math.floor(c.width  / 2) - 4),
              Math.max(0, Math.floor(c.height / 2) - 4),
              8, 8
            );
            var sum = 0;
            for (var i = 0; i < d.data.length; i++) sum += d.data[i];
            dbg('canvas pixel sample (centre 8x8): sum=' + sum +
                (sum === 0
                  ? ' — WARNING: canvas blank, game may not have rendered'
                  : ' — canvas is rendering'));
          } else {
            dbg('canvas uses WebGL (no 2d context) — skipping pixel check');
          }
        } catch(e) { dbg('canvas pixel check error: ' + e); }
      }, 2000);
    } else if (_canvasN >= 15) {
      clearInterval(_canvasTimer);
      dbg('WARNING: no canvas element found after 15 s — ' +
          'game may not have initialised or uses a different render target');
    }
  }, 1000);
  dbg('canvas monitor active (polling every 1 s, timeout 15 s)');

  // ── 3. postMessage listener — log IS_THERAPIST round-trip ─────────────
  //
  // Mirrors the IS_THERAPIST / GAME_READY_TO_START sequence that Dart
  // sends via _initializeGame().  Logging the messages here lets us
  // confirm the game received and processed them.
  window.addEventListener('message', function(e) {
    try {
      var raw = (typeof e.data === 'string') ? e.data : JSON.stringify(e.data);
      dbg('postMessage received: ' + raw.substring(0, 300));
    } catch(x) {}
  });
  dbg('postMessage listener active');

  dbg('Elephant patch fully applied ─────────────────────');
})();
''');
        _log('DEBUG', 'Elephant patch injected √');
      } catch (e) {
        _log('DEBUG', 'ERROR injecting Elephant patch: $e');
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Comprehensive JS diagnostics
  //
  // Injected into every page after onPageFinished.  All messages arrive in
  // Flutter as [GAME:NAME:DEBUG] log lines, giving full visibility into:
  //   • console.log / warn / error / info
  //   • every fetch and XHR request + status code
  //   • 401 / 403 / CORS (status=0) authentication failures
  //   • localStorage and sessionStorage contents at startup
  //   • service-worker registration status
  //   • OpenTok (OT) library detection
  //   • React root DOM mutation count (to detect stuck loading state)
  //   • window.onerror and unhandledrejection (also drives FlutterJsError banner)
  // ---------------------------------------------------------------------------

  Future<void> _injectDiagnostics() async {
    final ctrl = _controller;
    if (ctrl == null) {
      _log('DEBUG', 'WARNING: _injectDiagnostics called but _controller is null');
      return;
    }
    _log('DEBUG', 'injecting comprehensive diagnostic listeners...');
    try {
      await ctrl.runJavaScript(r'''
(function() {
  if (window.__flutterDiagAttached) return;
  window.__flutterDiagAttached = true;

  /* ── helpers ─────────────────────────────────────────────────────── */
  function dbg(msg) {
    try { FlutterGameDebug.postMessage(String(msg).substring(0, 500)); } catch(e) {}
  }
  function safeStr(a) {
    if (a === null)      return 'null';
    if (a === undefined) return 'undefined';
    try { return typeof a === 'object' ? JSON.stringify(a) : String(a); }
    catch(e) { return '[circular]'; }
  }

  /* ── 1. CONSOLE interceptor ─────────────────────────────────────── */
  var _consoleCnt = 0, _CLIMIT = 80;
  ['log','info','warn','error'].forEach(function(lvl) {
    var orig = console[lvl].bind(console);
    console[lvl] = function() {
      orig.apply(console, arguments);
      if (lvl === 'log' && _consoleCnt >= _CLIMIT) return;
      _consoleCnt++;
      try {
        var parts = Array.prototype.slice.call(arguments).map(safeStr);
        dbg('CONSOLE.' + lvl.toUpperCase() + '|' + parts.join(' ').substring(0, 350));
      } catch(e) {}
    };
  });
  dbg('DIAG|console interceptor active (cap=' + _CLIMIT + ' log lines)');

  /* ── 2. WINDOW ERROR + UNHANDLED REJECTION ───────────────────────── */
  window.addEventListener('error', function(e) {
    dbg('JS_ERROR|' + e.message + ' @ ' + e.filename + ':' + e.lineno);
    try { FlutterJsError.postMessage(e.message || 'JavaScript error'); } catch(x) {}
  });
  window.addEventListener('unhandledrejection', function(e) {
    var msg = e.reason ? (e.reason.message || safeStr(e.reason)) : 'Promise rejected';
    dbg('JS_REJECT|' + msg.substring(0, 300));
    try { FlutterJsError.postMessage(msg); } catch(x) {}
  });

  /* ── 3. FETCH interceptor ────────────────────────────────────────── */
  if (typeof window.fetch === 'function') {
    var _origFetch = window.fetch;
    window.fetch = function(resource, options) {
      var url    = resource instanceof Request ? resource.url :
                   typeof resource === 'string' ? resource : String(resource);
      var method = (options && options.method) ? options.method.toUpperCase() : 'GET';
      var creds  = (options && options.credentials) ? options.credentials : 'same-origin';
      dbg('FETCH_REQ|' + method + ' ' + url + ' credentials=' + creds);
      return _origFetch.call(this, resource, options)
        .then(function(res) {
          dbg('FETCH_RES|' + res.status + ' ' + res.statusText + ' ' + url);
          if (res.status === 401) dbg('FETCH_AUTH|401 UNAUTHORIZED — cookie missing for domain? url=' + url);
          if (res.status === 403) dbg('FETCH_AUTH|403 FORBIDDEN — url=' + url);
          if (res.status === 0)   dbg('FETCH_CORS|status=0 — CORS blocked or network error — url=' + url);
          return res;
        })
        .catch(function(err) {
          dbg('FETCH_ERR|' + String(err) + ' url=' + url);
          throw err;
        });
    };
    dbg('DIAG|fetch interceptor active');
  } else {
    dbg('DIAG|fetch not available at injection time — will retry');
    setTimeout(function() {
      dbg('DIAG|fetch available after delay=' + (typeof window.fetch !== 'undefined'));
    }, 1000);
  }

  /* ── 4. XHR interceptor ──────────────────────────────────────────── */
  (function() {
    var oOpen = XMLHttpRequest.prototype.open;
    var oSend = XMLHttpRequest.prototype.send;
    XMLHttpRequest.prototype.open = function(method, url) {
      this.__url = String(url); this.__method = String(method).toUpperCase();
      dbg('XHR_OPEN|' + this.__method + ' ' + this.__url);
      return oOpen.apply(this, arguments);
    };
    XMLHttpRequest.prototype.send = function(body) {
      var s = this;
      this.addEventListener('load',  function() {
        dbg('XHR_RES|' + s.status + ' ' + s.__url);
        if (s.status === 401) dbg('XHR_AUTH|401 UNAUTHORIZED — ' + s.__url);
        if (s.status === 403) dbg('XHR_AUTH|403 FORBIDDEN — '    + s.__url);
        if (s.status === 0)   dbg('XHR_CORS|status=0 — CORS or network error — ' + s.__url);
      });
      this.addEventListener('error', function() {
        dbg('XHR_NET_ERR|' + s.__url);
      });
      return oSend.apply(this, arguments);
    };
  })();
  dbg('DIAG|XHR interceptor active');

  /* ── 5. STORAGE SNAPSHOT ─────────────────────────────────────────── */
  try {
    dbg('STORAGE|localStorage  keys=' + localStorage.length);
    for (var i = 0; i < localStorage.length; i++) {
      var k = localStorage.key(i);
      dbg('LS|' + k + '=' + (localStorage.getItem(k) || '').substring(0, 150));
    }
  } catch(e) { dbg('STORAGE_ERR|localStorage: ' + e); }
  try {
    dbg('STORAGE|sessionStorage keys=' + sessionStorage.length);
    for (var j = 0; j < sessionStorage.length; j++) {
      var sk = sessionStorage.key(j);
      dbg('SS|' + sk + '=' + (sessionStorage.getItem(sk) || '').substring(0, 150));
    }
  } catch(e) { dbg('STORAGE_ERR|sessionStorage: ' + e); }

  /* ── 6. SERVICE WORKER STATUS ────────────────────────────────────── */
  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.getRegistrations()
      .then(function(regs) {
        dbg('SW|registrations=' + regs.length +
            (regs.length > 0 ? ' state=' + (regs[0].active ? regs[0].active.state : 'no-active') : ''));
      }).catch(function(e) { dbg('SW_ERR|getRegistrations: ' + e); });

    // serviceWorker.ready never rejects — add a timeout so we know if it hangs.
    // A hanging .ready means no SW is controlling the page (common after 404).
    var _swTimeout = setTimeout(function() {
      dbg('SW|ready timed out after 8s — no service worker controlling page');
    }, 8000);
    navigator.serviceWorker.ready.then(function(reg) {
      clearTimeout(_swTimeout);
      dbg('SW|ready — state=' + (reg.active ? reg.active.state : 'no-active'));
    });
  } else {
    dbg('SW|serviceWorker API not supported');
  }

  /* ── 7. OPENTOK DETECTION ────────────────────────────────────────── */
  var _otN = 0;
  var _otTimer = setInterval(function() {
    _otN++;
    if (typeof OT !== 'undefined') {
      var ver = OT.properties && OT.properties.version ? OT.properties.version : '?';
      dbg('OT|DETECTED version=' + ver +
          ' hasSession=' + (typeof OT.initSession === 'function'));
      clearInterval(_otTimer);
    } else if (_otN >= 10) {
      dbg('OT|NOT_DETECTED after ' + (_otN * 2) + 's — OpenTok never loaded');
      clearInterval(_otTimer);
    }
  }, 2000);

  /* ── 8. REACT ROOT OBSERVER ──────────────────────────────────────── */
  // Watches the React mount point for DOM mutations.
  // If it never changes after page load the React app is stuck before render.
  try {
    var root = document.getElementById('root') || document.getElementById('app');
    if (root) {
      var _mutN = 0;
      var obs = new MutationObserver(function() {
        _mutN++;
        if (_mutN <= 6) {
          dbg('REACT|DOM mutation #' + _mutN +
              ' children=' + root.childElementCount +
              ' text="' + root.innerText.substring(0, 100).replace(/\n/g, ' ') + '"');
        }
        if (_mutN === 6) { dbg('REACT|further mutations suppressed'); obs.disconnect(); }
      });
      obs.observe(root, { childList: true, subtree: true });
      dbg('REACT|MutationObserver on #' + root.id +
          ' — current text="' + root.innerText.substring(0, 80).replace(/\n/g, ' ') + '"');
    } else {
      dbg('REACT|no #root or #app element at injection time');
    }
  } catch(e) { dbg('REACT_ERR|' + e); }

  /* ── 9. COOKIE VISIBILITY CHECK ──────────────────────────────────── */
  // Logs which cookies the page CAN see (HttpOnly cookies are hidden here,
  // but session cookies are often HttpOnly — absence here does NOT mean absent).
  try {
    dbg('COOKIES|document.cookie="' + (document.cookie || '(empty or all HttpOnly)') + '"');
  } catch(e) { dbg('COOKIES_ERR|' + e); }

  dbg('DIAG|ALL LISTENERS ATTACHED ─────────────────────');
})();
''');
      _log('DEBUG', 'diagnostic listeners injected ✓');
    } catch (e) {
      _log('DEBUG', 'ERROR injecting diagnostics: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Game initialization (mirrors web app's handleIframeLoad)
  //
  // After the game page finishes loading, the web app sends two postMessages:
  //   1. IS_THERAPIST  — identifies the player and provides game settings
  //   2. GAME_READY_TO_START — tells the game it can start
  //
  // We replicate this by:
  //   a) Calling /patient/gameSession/startGameSession from Dart (bypasses CORS)
  //   b) Injecting JS that posts IS_THERAPIST with the fetched settings + player identity
  //   c) Posting GAME_READY_TO_START 500 ms later via setTimeout
  // ---------------------------------------------------------------------------

  Future<void> _initializeGame() async {
    final ctrl = _controller;
    if (ctrl == null) return;

    final auth = ref.read(authProvider);
    final session = auth.session;
    final rawResponse = session?.rawResponse ?? <String, dynamic>{};
    final dynamic currentUser = rawResponse['currentUser'];
    final Map<String, dynamic> user =
        currentUser is Map<String, dynamic> ? currentUser : <String, dynamic>{};

    final peerId    = session?.peerId ?? '';
    final userId    = session?.userId?.toString() ?? '';
    final firstName = ((user['firstName'] ?? user['first_name'] ??
            rawResponse['firstName'] ?? rawResponse['first_name']) ?? '')
        .toString();
    final lastName  = ((user['lastName'] ?? user['last_name'] ??
            rawResponse['lastName'] ?? rawResponse['last_name']) ?? '')
        .toString();
    final gameId    = widget.game.id;

    _log('GAME_INIT',
        'sending IS_THERAPIST — gameId=$gameId '
        'peerId=$peerId userId=$userId '
        'firstName=$firstName lastName=$lastName');

    // Call startGameSession from Dart to avoid the CORS restriction that
    // blocks the same POST when made from the WebView's JS context.
    // The game host (demostaging.z39.web.core.windows.net) and the backend
    // (demo.reabilityonline.com) are different origins; the backend responds
    // with Access-Control-Allow-Origin: * which is incompatible with
    // credentials: 'include', so the browser blocks the preflight.
    // Dart's http client is not subject to CORS, so it succeeds.
    final settings = await _startGameSession(session?.cookieHeader ?? '');

    if (!mounted) return;

    // Encode settings as a JS-safe JSON literal to embed directly.
    final settingsJson = jsonEncode(settings);

    // Escape values for safe embedding inside a JS single-quoted string.
    String jsStr(String s) =>
        s.replaceAll(r'\', r'\\').replaceAll("'", r"\'");

    try {
      await ctrl.runJavaScript('''
(function() {
  var peerId       = '${jsStr(peerId)}';
  var userId       = '${jsStr(userId)}';
  var firstName    = '${jsStr(firstName)}';
  var lastName     = '${jsStr(lastName)}';
  var settings     = $settingsJson;

  function dbg(msg) {
    try { FlutterGameDebug.postMessage('INIT|' + String(msg).substring(0, 400)); } catch(e) {}
  }

  function sendInitMessages(gameSettings) {
    var isTherapistMsg = JSON.stringify({
      type: 'is_therapist',
      msg: {
        isTherapist: false,
        userId: peerId,
        game_settings: gameSettings || {},
        playerId: userId,
        playerFirstName: firstName,
        playerLastName: lastName,
        enableCarouselText: false
      }
    });
    window.postMessage(isTherapistMsg, '*');
    dbg('IS_THERAPIST sent userId=' + peerId + ' playerId=' + userId);

    setTimeout(function() {
      window.postMessage(JSON.stringify({ type: 'game_ready_to_start', msg: {} }), '*');
      dbg('GAME_READY_TO_START sent');
    }, 500);
  }

  dbg('using pre-fetched settings (Dart bypassed CORS)');
  sendInitMessages(settings);
})();
''');
      _log('GAME_INIT', 'init JS injected ✓');
    } catch (e) {
      _log('GAME_INIT', 'ERROR injecting init JS: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // startGameSession — called from Dart to avoid CORS
  //
  // The game WebView JS cannot POST to demo.reabilityonline.com with
  // credentials: 'include' from the game's cross-origin host because the
  // server returns Access-Control-Allow-Origin: * (wildcard), which browsers
  // reject for credentialed requests. Dart's http client has no CORS
  // restrictions, so the same request succeeds here.
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> _startGameSession(String cookieHeader) async {
    final gameId = widget.game.id;
    _log('GAME_INIT', 'startGameSession (Dart) gameId=$gameId');
    try {
      final response = await http
          .post(
            Uri.parse(
                '${AppConfig.baseUrl}/patient/gameSession/startGameSession'),
            headers: {
              'Content-Type': 'application/json',
              'Cookie': cookieHeader,
              'Origin': AppConfig.baseUrl,
              'Referer': '${AppConfig.baseUrl}/',
            },
            body: jsonEncode({'gameId': gameId}),
          )
          .timeout(const Duration(seconds: 10));
      _log('GAME_INIT', 'startGameSession HTTP ${response.statusCode}');
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic>) {
          final s = data['settings'];
          if (s is Map<String, dynamic>) {
            _log('GAME_INIT', 'settings fetched OK (${s.length} keys)');
            return s;
          }
        }
      }
    } catch (e) {
      _log('GAME_INIT', 'startGameSession failed: $e');
    }
    _log('GAME_INIT', 'sending without settings');
    return {};
  }

  // ---------------------------------------------------------------------------
  // Renderer health check
  // ---------------------------------------------------------------------------

  void _scheduleHealthCheck() {
    _healthTimer?.cancel();
    _log('HEALTH', 'scheduling first ping in 4 s');
    _healthTimer = Timer(const Duration(seconds: 4), _ping);
  }

  Future<void> _ping() async {
    final controller = _controller;
    if (!mounted || _hasError || controller == null) {
      _log('HEALTH',
          'ping skipped '
          '(mounted=$mounted hasError=$_hasError ctrl=${controller != null})');
      return;
    }
    _log('HEALTH', 'pinging renderer...');
    try {
      final result = await controller
          .runJavaScriptReturningResult('typeof window')
          .timeout(const Duration(seconds: 5));
      _log('HEALTH', 'ping OK — renderer alive (result=$result)');
      if (mounted && !_hasError) {
        _healthTimer = Timer(const Duration(seconds: 8), _ping);
      }
    } on TimeoutException {
      _log('HEALTH', 'ping TIMEOUT — renderer unresponsive');
      _handleRendererDown('The game became unresponsive.');
    } catch (e) {
      _log('HEALTH', 'ping EXCEPTION: $e');
      _handleRendererDown('The game stopped unexpectedly.');
    }
  }

  void _handleRendererDown(String message) {
    _log('HEALTH', 'RENDERER DOWN — "$message"');
    _healthTimer?.cancel();
    if (!mounted || _hasError) return;
    setState(() {
      _isLoading = false;
      _hasError = true;
      _errorMessage = message;
    });
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  /// Returns true when [errorUrl] refers to the game's own main document.
  /// Used by onHttpError to distinguish a 404 on the game page itself from
  /// a 404 on a sub-resource (favicon, image, font, etc.).
  bool _isMainGameUrl(String errorUrl) {
    try {
      final gameUri = Uri.parse(_effectiveGameUrl);
      final errUri  = Uri.parse(errorUrl);
      if (gameUri.host != errUri.host) return false;
      // Normalise paths — treat trailing slash as equivalent
      final gamePath = gameUri.path.endsWith('/')
          ? gameUri.path
          : '${gameUri.path}/';
      final errPath  = errUri.path.endsWith('/')
          ? errUri.path
          : '${errUri.path}/';
      return errPath == gamePath;
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Retry
  // ---------------------------------------------------------------------------

  void _retry() {
    if (!mounted) return;
    final v = _controllerVersion + 1;
    _log('RETRY', 'user triggered retry — version=$v');
    setState(() {
      _controllerVersion = v;
      _isLoading = true;
      _hasError = false;
      _errorMessage = null;
      _jsWarning = null;
      _controller = null;
    });
    unawaited(_doRetry());
  }

  Future<void> _doRetry() async {
    _log('RETRY', 'rebuilding controller');
    await _buildController();
    if (!mounted) {
      _log('RETRY', 'unmounted before controller was ready');
      return;
    }
    _log('RETRY', 'new controller ready');
    setState(() {});
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF161819),
      // appBar: AppBar(
      //   backgroundColor: const Color(0xFF017CB6),
      //   foregroundColor: Colors.white,
      //   title: Text(
      //     widget.game.displayName,
      //     style: const TextStyle(
      //       fontFamily: 'Inter',
      //       fontWeight: FontWeight.w600,
      //     ),
      //   ),
      //   actions: [
      //     IconButton(
      //       icon: const Icon(Icons.refresh),
      //       tooltip: 'Reload',
      //       onPressed: _retry,
      //     ),
      //   ],
      // ),
      body: Stack(
        children: [
          if (_controller != null)
            WebViewWidget(
              key: ValueKey(_controllerVersion),
              controller: _controller!,
            ),

          if (_isLoading)
            const ColoredBox(
              color: Color(0xFF161819),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Color(0xFF017CB6)),
                    SizedBox(height: 16),
                    Text(
                      'Loading game…',
                      style: TextStyle(
                        color: Colors.white70,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (_hasError && !_isLoading)
            ColoredBox(
              color: const Color(0xFF161819),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.redAccent,
                        size: 56,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Failed to load game',
                        style: TextStyle(
                          color: Colors.white,
                          fontFamily: 'Inter',
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white54,
                            fontFamily: 'Inter',
                            fontSize: 13,
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        onPressed: _retry,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Try Again'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF017CB6),
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          if (_jsWarning != null && !_isLoading && !_hasError)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _JsWarningBanner(
                message: _jsWarning!,
                onDismiss: () => setState(() => _jsWarning = null),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// JS warning banner
// ---------------------------------------------------------------------------

class _JsWarningBanner extends StatelessWidget {
  const _JsWarningBanner({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        color: const Color(0xFFB45309),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Game script error — the game may not work correctly.',
                style: TextStyle(
                  color: Colors.white,
                  fontFamily: 'Inter',
                  fontSize: 12,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            GestureDetector(
              onTap: onDismiss,
              child: const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(Icons.close, color: Colors.white, size: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
