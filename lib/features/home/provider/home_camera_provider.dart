import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Owns the CameraController behind HomeHeader's small profile-picture
/// preview.
///
/// This lives in a provider (rather than local State on the widget) because
/// screens that open their own camera on top of Home — e.g. KP's WebView
/// PoseNet capture, which is pushed on top of Home rather than replacing it —
/// need to release this camera first. Android only allows one process-wide
/// camera session at a time; leaving this controller alive while a WebView
/// game's getUserMedia() tries to open the same physical camera produces
/// native "NULL surface" / "setPreviewTexture failed" /
/// "max allowed open camera count is 1" errors and starves the game's video
/// frames (pose detection then runs on a frozen frame forever).
class HomeCameraNotifier extends Notifier<CameraController?> {
  bool _pausedExternally = false;

  @override
  CameraController? build() {
    ref.onDispose(() {
      state?.dispose();
    });
    unawaited(_initialize());
    return null;
  }

  Future<void> _initialize() async {
    try {
      final cameras = await availableCameras();
      final frontCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        frontCamera,
        ResolutionPreset.low,
        enableAudio: false,
      );
      await controller.initialize();
      state = controller;
    } catch (e) {
      debugPrint('[HomeCamera] init error: $e');
    }
  }

  /// Releases the camera hardware so an external consumer (a WebView game's
  /// own camera capture) can use it exclusively. No-op if already released.
  Future<void> pauseForExternalUse() async {
    if (_pausedExternally) return;
    _pausedExternally = true;
    final controller = state;
    state = null;
    await controller?.dispose();
  }

  /// Reacquires the camera after the external consumer (see
  /// pauseForExternalUse) is done with it.
  Future<void> resumeAfterExternalUse() async {
    if (!_pausedExternally) return;
    _pausedExternally = false;
    await _initialize();
  }
}

final homeCameraProvider =
    NotifierProvider<HomeCameraNotifier, CameraController?>(
  HomeCameraNotifier.new,
);
