import 'dart:async';
import 'dart:math';
import 'dart:ui';
import 'package:demo_p/features/widgets/permission_screen.dart';
import 'package:flutter/material.dart';

// ═══════════════════════════════════════════════════════════════════════
//  HealthcareIntroScreen — fully responsive rewrite
//
//  Animation sequence (identical to original):
//  1. 1000 ms delay
//  2. Logo zooms BIG → small  (1600 ms, easeOutCubic)
//  3. Logo moves from screen center → orbit center (900 ms, easeOut)
//  4. BG blobs fade in  (600 ms)
//  5. 3 concentric rings pop in (700 ms, easeOutBack)
//  6. 5 orbit circles rotate (8 s lerp loop)
//  7. Bottom text + CTA slides in (600 ms)
//
//  All pixel values are derived from screen dimensions at runtime.
// ═══════════════════════════════════════════════════════════════════════

class HealthcareIntroScreen extends StatefulWidget {
  const HealthcareIntroScreen({super.key});

  @override
  State<HealthcareIntroScreen> createState() => _HealthcareIntroScreenState();
}

class _HealthcareIntroScreenState extends State<HealthcareIntroScreen>
    with TickerProviderStateMixin {

  // ── Controllers ───────────────────────────────────────────────────────
  late AnimationController _logoController;
  late Animation<double>   _scaleAnimation;

  late AnimationController _moveController;   // logo translate

  late AnimationController _bgController;
  late Animation<double>   _bgOpacity;

  late AnimationController _ringsController;
  late Animation<double>   _circleOpacity;
  late Animation<double>   _circleScale;

  late AnimationController _bottomController;
  late Animation<double>   _bottomOpacity;
  late Animation<Offset>   _bottomSlide;

  late AnimationController _swapController;   // orbit circle position lerp
  late Animation<double>   _swapAnimation;

  // ── Asset paths ────────────────────────────────────────────────────────
  static const List<String> _imagePaths = [
    'assets/Images/exercise.png',
    'assets/Images/yoga.png',
    'assets/Images/online_exercie.png',
    'assets/Images/games.png',
    'assets/Images/online_consult.png',
  ];

  @override
  void initState() {
    super.initState();

    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _scaleAnimation = Tween<double>(begin: 16.0, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeOutCubic),
    );

    // Logo translate — begin/end computed responsively in build(); controller
    // value (0→1) is used directly there with lerpDouble.
    _moveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _bgOpacity =
        Tween<double>(begin: 0.0, end: 1.0).animate(_bgController);

    _ringsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _circleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ringsController, curve: Curves.easeOut),
    );
    _circleScale = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _ringsController, curve: Curves.easeOutBack),
    );

    _bottomController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _bottomOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _bottomController, curve: Curves.easeOut),
    );
    _bottomSlide = Tween<Offset>(
      begin: const Offset(0, 0.18),
      end:   Offset.zero,
    ).animate(
      CurvedAnimation(parent: _bottomController, curve: Curves.easeOut),
    );

    _swapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 8000),
    );
    _swapAnimation = CurvedAnimation(
      parent: _swapController,
      curve:  Curves.easeInOut,
    );

    _runSequence();
  }

  Future<void> _runSequence() async {
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;

    await _logoController.forward();
    if (!mounted) return;

    _bgController.forward();
    await _moveController.forward();
    if (!mounted) return;

    await _ringsController.forward();
    if (!mounted) return;

    _bottomController.forward();
    _swapLoop();
  }

  void _swapLoop() async {
    while (mounted) {
      await _swapController.forward();
      if (!mounted) break;
      await _swapController.reverse();
    }
  }

  @override
  void dispose() {
    _logoController.dispose();
    _moveController.dispose();
    _bgController.dispose();
    _ringsController.dispose();
    _bottomController.dispose();
    _swapController.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final Size   screen = MediaQuery.of(context).size;
    final double sw     = screen.width;
    final double sh     = screen.height;

    // ── Responsive scale factor (reference width = 360 dp) ──────────────
    const double refW = 360.0;
    final double scl  = (sw / refW).clamp(0.70, 1.40);

    // ── Orbit system geometry ────────────────────────────────────────────
    final double outerD  = 262.8 * scl;   // outer ring diameter
    final double middleD = 171.8 * scl;   // middle ring diameter
    final double innerD  = 104.8 * scl;   // inner (white) ring diameter
    final double dotD    = 72.12 * scl;   // orbit circle diameter
    final double r       = 131.4 * scl;   // pentagon orbit radius

    // Center of the entire orbit system.
    // minOcy ensures the top vertex never clips behind the status bar.
    final double ocx    = sw / 2;
    final double minOcy = r + dotD / 2 + 24.0;
    final double ocy    = max(sh * 0.30, minOcy);

    // Ring top-left corners (each ring is centered on ocx, ocy)
    final double outerLeft  = ocx - outerD  / 2;
    final double outerTop   = ocy - outerD  / 2;
    final double midLeft    = ocx - middleD / 2;
    final double midTop     = ocy - middleD / 2;
    final double innerLeft  = ocx - innerD  / 2;
    final double innerTop   = ocy - innerD  / 2;

    // Pentagon vertices — top-left corner of each orbit dot.
    // The 5 circles sit evenly spaced on a circle of radius r, starting
    // from the top (-π/2) and going clockwise.
    final List<Offset> verts = List.generate(5, (i) {
      final double angle = -pi / 2 + i * 2 * pi / 5;
      return Offset(
        ocx + r * cos(angle) - dotD / 2,
        ocy + r * sin(angle) - dotD / 2,
      );
    });

    // ── Logo geometry ────────────────────────────────────────────────────
    const double logoSize   = 80.0;
    final double logoStartY = sh / 2 - logoSize / 2;  // vertically centered
    final double logoEndY   = ocy - logoSize / 2;      // at orbit center

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [

          // ── Background blobs ──────────────────────────────────────────
          AnimatedBuilder(
            animation: _bgController,
            builder: (_, child) =>
                Opacity(opacity: _bgOpacity.value, child: child!),
            child: Stack(
              children: [
                Positioned(
                  top:  -sh * 0.25,
                  left: -sw * 1.25,
                  child: Transform.rotate(
                    angle: 33.57 * pi / 90,
                    child: _blurEllipse(sw),
                  ),
                ),
                Positioned(
                  top:   sh * 0.12,
                  right: -sw * 1.25,
                  child: Transform.rotate(
                    angle: 33.57 * pi / 90,
                    child: _blurEllipse(sw),
                  ),
                ),
                BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
                  child: Container(
                    color: Colors.white.withValues(alpha: 0.03),
                  ),
                ),
              ],
            ),
          ),

          // ── Outer ring ────────────────────────────────────────────────
          AnimatedBuilder(
            animation: Listenable.merge([_ringsController, _swapController]),
            builder: (_, child) => Positioned(
              top:  outerTop,
              left: outerLeft,
              child: Opacity(
                opacity: _circleOpacity.value,
                child: Transform.scale(
                  scale: _circleScale.value,
                  child: child,
                ),
              ),
            ),
            child: Container(
              width:  outerD,
              height: outerD,
              decoration: BoxDecoration(
                color:        const Color(0xFF46C3FE).withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(outerD),
                border: Border.all(
                  color: const Color(0xFF46C3FE).withValues(alpha: 0.18),
                  width: 1,
                ),
              ),
            ),
          ),

          // ── Middle ring ───────────────────────────────────────────────
          AnimatedBuilder(
            animation: _ringsController,
            builder: (_, child) => Positioned(
              top:  midTop,
              left: midLeft,
              child: Opacity(
                opacity: _circleOpacity.value,
                child: Transform.scale(
                  scale: _circleScale.value,
                  child: child,
                ),
              ),
            ),
            child: Container(
              width:  middleD,
              height: middleD,
              decoration: BoxDecoration(
                color:        const Color(0xFF46C3FE).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(middleD),
                border: Border.all(
                  color: const Color(0xFF46C3FE).withValues(alpha: 0.20),
                  width: 1,
                ),
              ),
            ),
          ),

          // ── Inner (white) ring ────────────────────────────────────────
          AnimatedBuilder(
            animation: _ringsController,
            builder: (_, child) => Positioned(
              top:  innerTop,
              left: innerLeft,
              child: Opacity(
                opacity: _circleOpacity.value,
                child: Transform.scale(
                  scale: _circleScale.value,
                  child: child,
                ),
              ),
            ),
            child: Container(
              width:  innerD,
              height: innerD,
              decoration: BoxDecoration(
                color:        Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(innerD),
              ),
            ),
          ),

          // ── Orbit circles ─────────────────────────────────────────────
          AnimatedBuilder(
            animation: Listenable.merge([_ringsController, _swapController]),
            builder: (_, __) {
              return Stack(
                children: List.generate(_imagePaths.length, (i) {
                  final Offset cur  = verts[i];
                  final Offset next = verts[(i + 1) % verts.length];
                  final double dx =
                      lerpDouble(cur.dx, next.dx, _swapAnimation.value)!;
                  final double dy =
                      lerpDouble(cur.dy, next.dy, _swapAnimation.value)!;
                  return Positioned(
                    left: dx,
                    top:  dy,
                    child: Opacity(
                      opacity: _circleOpacity.value,
                      child: Container(
                        width:  dotD,
                        height: dotD,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF111827),
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            _imagePaths[i],
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),

          // ── Logo ──────────────────────────────────────────────────────
          AnimatedBuilder(
            animation: Listenable.merge([_logoController, _moveController]),
            builder: (_, child) {
              final double t = _moveController.value;
              final double top = _moveController.isDismissed
                  ? logoStartY
                  : lerpDouble(
                      logoStartY,
                      logoEndY,
                      Curves.easeOut.transform(t),
                    )!;
              return Positioned(
                top:  top,
                left: sw / 2 - logoSize / 2,
                child: Transform.scale(
                  scale: _scaleAnimation.value,
                  child: child,
                ),
              );
            },
            child: SizedBox(
              width:  logoSize,
              height: logoSize,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: Image.asset(
                  'assets/Images/logo.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),

          // ── Bottom text + CTA ─────────────────────────────────────────
          // Uses SafeArea so it clears home-bar / nav-bar on all devices.
          Positioned(
            bottom: 20,
            left:   0,
            right:  0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, sh * 0.045),
                child: AnimatedBuilder(
                  animation: _bottomController,
                  builder: (_, child) => FadeTransition(
                    opacity: _bottomOpacity,
                    child: SlideTransition(
                      position: _bottomSlide,
                      child: child,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
  'All Your Healthcare\nNeeds, In One App',
  textAlign: TextAlign.center,
  style: TextStyle(
    fontFamily: 'Mulish',
    fontSize: (28 * scl).clamp(22.0, 32.0),
    fontWeight: FontWeight.w700,
    color: Colors.white,
    height: 1.25, // 125% line-height
    letterSpacing: 0,
  ),
),
                      SizedBox(height: 13),
                     Text(
  'Consult doctors, monitor your health, and\nget medicines—without switching apps.',
  textAlign: TextAlign.center,
  style: TextStyle(
    fontFamily: 'Mulish',
    fontSize: (16 * scl).clamp(14.0, 18.0),
    fontWeight: FontWeight.w400,
    color: const Color(0xFF9FA2A5),
    height: 1.5, // 150% line-height
    letterSpacing: 0,
  ),
),
                      SizedBox(height: sh * 0.036),
                      SizedBox(
  width: double.infinity, // ~357 responsive
  height: 60,
  child: ElevatedButton(
    onPressed: () {
      Navigator.push(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 800),
          pageBuilder: (_, __, ___) => const PermissionScreen(),
          transitionsBuilder: (_, animation, __, child) {
            return FadeTransition(
              opacity: animation,
              child: child,
            );
          },
        ),
      );
    },
    style: ElevatedButton.styleFrom(
      backgroundColor: const Color(0xFF38BBE1),
      foregroundColor: Colors.white,
      elevation: 0,
      
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(44),
      ),
    ),
    child: const Text(
      'Get Started',
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: Colors.white,
        letterSpacing: 0,
      ),
    ),
  ),
)
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Decorative blur ellipse — size proportional to screen width so it fills
  // the bleed area correctly on any device.
  Widget _blurEllipse(double sw) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 120, sigmaY: 120),
      child: Container(
        width:  sw * 1.69,
        height: sw * 1.03,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin:  Alignment(-0.5, -1),
            end:    Alignment(-2, -3),
            colors: [Color(0xFF47CEEC), Color(0xFF5F2FE8)],
          ),
        ),
      ),
    );
  }
}
