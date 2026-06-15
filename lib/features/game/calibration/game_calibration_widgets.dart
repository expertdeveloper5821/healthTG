import 'dart:math';

import 'package:camera/camera.dart';
import 'package:demo_p/features/game/calibration/game_calibration_service.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:flutter_svg/flutter_svg.dart';
// ── Camera panel with corner brackets ────────────────────────────────────────

class CalibrationCameraPanel extends StatefulWidget {
  final GameCalibrationService service;

  const CalibrationCameraPanel({super.key, required this.service});

  @override
  State<CalibrationCameraPanel> createState() =>
      _CalibrationCameraPanelState();
}

class _CalibrationCameraPanelState extends State<CalibrationCameraPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _poseAnim;

  List<GamePosePoint> _fromPoints = const [];
  List<GamePosePoint> _toPoints = const [];
  Color _fromColor = const Color(0xFFFF5C7A);
  Color _toColor = const Color(0xFFFF5C7A);
  Size? _imageSize;

  @override
  void initState() {
    super.initState();
    _poseAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    widget.service.addListener(_onServiceUpdate);
  }

  @override
  void dispose() {
    widget.service.removeListener(_onServiceUpdate);
    _poseAnim.dispose();
    super.dispose();
  }

  void _onServiceUpdate() {
    if (!mounted) return;
    final newPoints = widget.service.posePoints;
    final newColor = widget.service.skeletonColor;
    final newSize = widget.service.poseImageSize;

    setState(() {
      _fromPoints = _lerpedPoints(_poseAnim.value);
      _fromColor =
          Color.lerp(_fromColor, _toColor, _poseAnim.value) ?? _toColor;
      _toPoints = newPoints;
      _toColor = newColor;
      _imageSize = newSize;
    });
    _poseAnim.forward(from: 0);
  }

  List<GamePosePoint> _lerpedPoints(double t) {
    if (_fromPoints.isEmpty || t >= 1.0) return _toPoints;
    if (_toPoints.isEmpty) return const [];

    final fromMap = <PoseLandmarkType, Offset>{
      for (final p in _fromPoints) p.type: p.position,
    };

    return _toPoints.map((target) {
      final from = fromMap[target.type] ?? target.position;
      return GamePosePoint(
        type: target.type,
        position: Offset.lerp(from, target.position, t)!,
      );
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.service.controller;
    final isReady = widget.service.isInitialized && controller != null;

    return AspectRatio(
      aspectRatio: 410/261,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF080B14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (isReady)
                FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: controller.value.previewSize!.height,
                    height: controller.value.previewSize!.width,
                    child: CameraPreview(controller),
                  ),
                )
              else
                const _CameraPlaceholder(),

              // Pose skeleton overlay
              AnimatedBuilder(
                animation: _poseAnim,
                builder: (context, _) {
                  final t = Curves.easeOutCubic.transform(_poseAnim.value);
                  final color =
                      Color.lerp(_fromColor, _toColor, t) ?? _toColor;
                  return CustomPaint(
                    size: Size.infinite,
                    painter: PoseOverlayPainter(
                      points: _lerpedPoints(t),
                      color: color,
                      imageSize: _imageSize,
                    ),
                  );
                },
              ),

              // Edge gradient for depth
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x44000000),
                      Colors.transparent,
                      Color(0x66000000),
                    ],
                  ),
                ),
              ),

              // Corner scan brackets
              const Positioned(
                top: 14,
                left: 14,
                child: _CornerBracket(type: _CornerType.topLeft),
              ),
              const Positioned(
                top: 14,
                right: 14,
                child: _CornerBracket(type: _CornerType.topRight),
              ),
              const Positioned(
                bottom: 14,
                left: 14,
                child: _CornerBracket(type: _CornerType.bottomLeft),
              ),
              const Positioned(
                bottom: 14,
                right: 14,
                child: _CornerBracket(type: _CornerType.bottomRight),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Corner scan brackets ──────────────────────────────────────────────────────

enum _CornerType { topLeft, topRight, bottomLeft, bottomRight }
class _CornerBracket extends StatelessWidget {
  final _CornerType type;

  const _CornerBracket({
    super.key,
    required this.type,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 21,
      height: 23,
      child: CustomPaint(
        painter: _BracketPainter(type: type),
      ),
    );
  }
}

class _BracketPainter extends CustomPainter {
  final _CornerType type;

  const _BracketPainter({
    required this.type,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF0094DA)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const radius = 10.0;

    final path = Path();

    switch (type) {
      case _CornerType.topLeft:
        path.moveTo(0, size.height);
        path.lineTo(0, radius);
        path.quadraticBezierTo(
          0,
          0,
          radius,
          0,
        );
        path.lineTo(size.width, 0);
        break;

      case _CornerType.topRight:
        path.moveTo(0, 0);
        path.lineTo(size.width - radius, 0);
        path.quadraticBezierTo(
          size.width,
          0,
          size.width,
          radius,
        );
        path.lineTo(size.width, size.height);
        break;

      case _CornerType.bottomLeft:
        path.moveTo(0, 0);
        path.lineTo(0, size.height - radius);
        path.quadraticBezierTo(
          0,
          size.height,
          radius,
          size.height,
        );
        path.lineTo(size.width, size.height);
        break;

      case _CornerType.bottomRight:
        path.moveTo(0, size.height);
        path.lineTo(size.width - radius, size.height);
        path.quadraticBezierTo(
          size.width,
          size.height,
          size.width,
          size.height - radius,
        );
        path.lineTo(size.width, 0);
        break;
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BracketPainter oldDelegate) {
    return oldDelegate.type != type;
  }
}

class CalibrationStatusBar extends StatelessWidget {
  final GameCalibrationService service;

  const CalibrationStatusBar({
    super.key,
    required this.service,
  });

  @override
  Widget build(BuildContext context) {
    final isOk = service.allRulesValid;
    final countdown = service.countdownRemaining.ceil().clamp(0, 5);
    final Color statusColor =
        isOk ? const Color(0xFF64BD45) : const Color(0xFFE36A00);

    return SizedBox(
      width: double.infinity,
      height: 62,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: TopBorderPainter(color: statusColor)),
          ),

          Container(
            width: double.infinity,
            height: 62,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1F24),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                // Status icon
              Image.asset(
  isOk
      ? 'assets/Images/png/perfect_align.png'
      : 'assets/Images/png/not_aligned.png',
  width: 26,
  height: 27,
  fit: BoxFit.contain,
),

                const SizedBox(width: 20),

                // Message text
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isOk ? 'Perfect! Starting in...' : 'Position not aligned.',
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Mulish',
                        ),
                      ),
                      Text(
                        isOk
                            ? 'Hold your position.'
                            : 'Align your body with the outline on screen',
                        style: const TextStyle(
                          color: Color(0xFFB5B8BE),
                          fontSize: 11.1,
                          fontWeight: FontWeight.w500,
                          fontFamily: 'Mulish',
                        ),
                      ),
                    ],
                  ),
                ),

                // Countdown timer box — always in layout to prevent shifts
                AnimatedOpacity(
                  opacity: isOk ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 150),
                  child: Container(
                    width: 30,
                    height: 36,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: const Color(0xFF64BD45),
                        width: 1,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$countdown',
                      style: const TextStyle(
                        color: Color(0xFF64BD45),
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Mulish',
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


class TopBorderPainter extends CustomPainter {
  final Color color;

  TopBorderPainter({
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double radius = 10;

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();

    // Left curved corner
    path.moveTo(0, radius);
    path.quadraticBezierTo(
      0,
      0,
      radius,
      0,
    );

    // Top line
    path.lineTo(size.width - radius, 0);

    // Right curved corner
    path.quadraticBezierTo(
      size.width,
      0,
      size.width,
      radius,
    );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true;
  }
}
// ── Metrics row ───────────────────────────────────────────────────────────────

class CalibrationMetricsRow extends StatelessWidget {
  final GameCalibrationService service;

  const CalibrationMetricsRow({super.key, required this.service});

  double _computeAngle() {
    final pts = service.posePoints;
    GamePosePoint? ls;
    GamePosePoint? rs;
    for (final p in pts) {
      if (p.type == PoseLandmarkType.leftShoulder) ls = p;
      if (p.type == PoseLandmarkType.rightShoulder) rs = p;
    }
    if (ls == null || rs == null) return 0.0;
    final dx = (rs.position.dx - ls.position.dx).abs();
    final dy = (rs.position.dy - ls.position.dy).abs();
    if (dx < 0.001) return 90.0;
    return atan2(dy, dx) * 180 / pi;
  }

  @override
  Widget build(BuildContext context) {
    final angle = _computeAngle();
    final hasBody = service.posePoints.isNotEmpty;
    final angleStr = hasBody ? '${angle.round()}°' : '--';

    final postureStr = switch (service.skeletonQuality) {
      GameSkeletonQuality.perfect => 'Good',
      GameSkeletonQuality.almost => 'Good',
      GameSkeletonQuality.adjust => 'Adjust',
    };

    final distanceStr = switch (service.distanceState) {
      GameDistanceState.perfect => 'Perfect',
      GameDistanceState.tooClose => 'Close',
      GameDistanceState.tooFar => 'Far',
      GameDistanceState.unknown => '--',
    };

    return IntrinsicHeight(
      child:Row(
      children: [
        Expanded(
    child: Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0E1120),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: _MetricItem(
        imagepath: 'assets/Images/png/angle_detect.png',
        value: angleStr,
        label: 'Angle',
      ),
    ),
        ),
    
        const SizedBox(width: 12), // gap
    
        Expanded(
    child: Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0E1120),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: _MetricItem(
        imagepath: 'assets/Images/png/posture_detect.png',
        value: postureStr,
        label: 'Posture',
      ),
    ),
        ),
    
        const SizedBox(width: 12), // gap
    
        Expanded(
    child: Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0E1120),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: _MetricItem(
        imagepath: 'assets/Images/png/distance_detect.png',
        value: distanceStr,
        label: 'Distance',
      ),
    ),
        ),
      ],
    )
    );
  }
}

class _MetricItem extends StatelessWidget {
  final String imagepath;
  final String value;
  final String label;

  const _MetricItem({
    required this.imagepath,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
         children: [
            Image.asset(
              imagepath,
              width: 24,
              height: 24,
            ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white38,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}


class CalibrationChecklist extends StatelessWidget {
  final List<GameCalibrationRule> rules;

  const CalibrationChecklist({super.key, required this.rules});

  static const _labels = [
    'Face detected',
    'Distance OK',
    'Angle aligned',
    'Posture good',
  ];

static const _icons = [
  'assets/Images/png/face_detect.png',
  'assets/Images/png/distance_detect.png',
  'assets/Images/png/angle_detect.png',
  'assets/Images/png/posture_detect.png',
];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color:Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.05),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Calibration Checklist',
            style: TextStyle(
              fontFamily: 'Mulish',
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              letterSpacing: 0.08,
            ),
          ),

          const SizedBox(height: 14),

          for (int i = 0; i < rules.length; i++) ...[
            _ChecklistItem(
  imagePath: _icons[i],
  label: i < _labels.length
      ? _labels[i]
      : rules[i].validText,
  isChecked: rules[i].isValid,
),

            if (i < rules.length - 1)
              const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}
class _ChecklistItem extends StatelessWidget {
 
  final String label;
  final bool isChecked;

 final String imagePath;

const _ChecklistItem({
  required this.imagePath,
  required this.label,
  required this.isChecked,
});

  @override
  Widget build(BuildContext context) {
    const checkColor = Color(0xFF64BD45);


   return  Padding(
  padding: EdgeInsets.zero,
      child: Row(
        children: [
        Container(
  width: 18,
  height: 18,
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(3),
    border: Border.all(
      color: const Color(0xFF0094DA),
      width: 1,
    ),
  ),
  child: Padding(
    padding: const EdgeInsets.all(2),
    child: Image.asset(
      imagePath,
      fit: BoxFit.contain,
    ),
  ),
),
          const SizedBox(width: 8),

         Expanded(
  child: Text(
    label,
    style: const TextStyle(
      fontFamily: 'Mulish',
      fontSize: 14,
      fontWeight: FontWeight.w500,
      color: Color(0x99FFFFFF),
      letterSpacing: 0.07,
      height: 1,
    ),
  ),
),

          // Custom Checkbox
          Container(
            width: 19,
            height: 19,
            decoration: BoxDecoration(
              color: isChecked
                  ? checkColor
                  : const Color(0xFF313131),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: isChecked
                    ? checkColor
                    : const Color(0x33FFFFFF),
                width: 1,
              ),
            ),
            child: isChecked
                ? const Center(
                    child: Icon(
                      Icons.check,
                      size: 11,
                      color: Colors.white,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

// ── Bottom hint ───────────────────────────────────────────────────────────────

class CalibrationHintText extends StatelessWidget {
  const CalibrationHintText({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, color: Colors.white30, size: 14),
        const SizedBox(width: 6),
         Expanded(
          child: Text(
            'Calibration only takes a few seconds and improves gesture accuracy during gameplay.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.60),
              fontSize: 11,
              
            ),
          ),
        ),
      ],
    );
  }
}

// ── GameplayWarningToast (used by GameSafetyMonitor) ─────────────────────────

// class GameplayWarningToast extends StatelessWidget {
//   final String message;
//   final bool visible;

//   const GameplayWarningToast({
//     super.key,
//     required this.message,
//     required this.visible,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Positioned(
//       top: MediaQuery.of(context).padding.top + 14,
//       left: 16,
//       right: 16,
//       child: AnimatedSwitcher(
//         duration: const Duration(milliseconds: 240),
//         transitionBuilder: (child, animation) {
//           final curved = CurvedAnimation(
//             parent: animation,
//             curve: Curves.easeOutCubic,
//             reverseCurve: Curves.easeInCubic,
//           );
//           return FadeTransition(
//             opacity: curved,
//             child: SlideTransition(
//               position: Tween<Offset>(
//                 begin: const Offset(0, -0.18),
//                 end: Offset.zero,
//               ).animate(curved),
//               child: child,
//             ),
//           );
//         },
//         child: visible
//             ? IgnorePointer(
//                 key: ValueKey(message),
//                 child: DecoratedBox(
//                   decoration: BoxDecoration(
//                     color: const Color(0xFF17172C).withValues(alpha: 0.92),
//                     borderRadius: BorderRadius.circular(18),
//                     border: Border.all(
//                       color:
//                           const Color(0xFFFFC857).withValues(alpha: 0.42),
//                     ),
//                     boxShadow: [
//                       BoxShadow(
//                         color: Colors.black.withValues(alpha: 0.32),
//                         blurRadius: 18,
//                         offset: const Offset(0, 8),
//                       ),
//                     ],
//                   ),
//                   child: Padding(
//                     padding: const EdgeInsets.symmetric(
//                       horizontal: 14,
//                       vertical: 12,
//                     ),
//                     child: Row(
//                       children: [
//                         Container(
//                           width: 34,
//                           height: 34,
//                           decoration: BoxDecoration(
//                             color: const Color(0xFFFFC857)
//                                 .withValues(alpha: 0.16),
//                             shape: BoxShape.circle,
//                           ),
//                           child: const Icon(
//                             Icons.warning_amber_rounded,
//                             color: Color(0xFFFFC857),
//                             size: 21,
//                           ),
//                         ),
//                         const SizedBox(width: 12),
//                         Expanded(
//                           child: Text(
//                             message,
//                             style: const TextStyle(
//                               color: Colors.white,
//                               fontSize: 14,
//                               height: 1.25,
//                               fontWeight: FontWeight.w800,
//                             ),
//                           ),
//                         ),
//                       ],
//                     ),
//                   ),
//                 ),
//               )
//             : const SizedBox.shrink(key: ValueKey('hidden')),
//       ),
//     );
//   }
// }



class DistancePill extends StatelessWidget {
  final GameDistanceState state;

  const DistancePill({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final text = switch (state) {
      GameDistanceState.tooClose => 'Too close',
      GameDistanceState.perfect => 'Perfect distance',
      GameDistanceState.tooFar => 'Too far',
      GameDistanceState.unknown => 'Finding body distance',
    };
    final color = state == GameDistanceState.perfect
        ? const Color(0xFF45D483)
        : const Color(0xFFFFC857);

    return Align(
      alignment: Alignment.center,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.58),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.straighten, size: 16, color: color),
            const SizedBox(width: 8),
            Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── SkeletonStatusPill (used externally) ──────────────────────────────────────

class SkeletonStatusPill extends StatelessWidget {
  final String text;
  final Color color;

  const SkeletonStatusPill({
    super.key,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.center,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.58)),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.20),
              blurRadius: 14,
              spreadRadius: 1,
            ),
          ],
        ),
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 220),
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
          child: Text(text),
        ),
      ),
    );
  }
}

// ── PoseOverlayPainter ────────────────────────────────────────────────────────

class PoseOverlayPainter extends CustomPainter {
  final List<GamePosePoint> points;
  final Color color;
  final Size? imageSize;

  const PoseOverlayPainter({
    required this.points,
    required this.color,
    this.imageSize,
  });

  static const _connections = [
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder],
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip],
    [PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip],
    [PoseLandmarkType.leftHip, PoseLandmarkType.rightHip],
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow],
    [PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist],
    [PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow],
    [PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist],
    [PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee],
    [PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle],
    [PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee],
    [PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle],
    [PoseLandmarkType.nose, PoseLandmarkType.leftShoulder],
    [PoseLandmarkType.nose, PoseLandmarkType.rightShoulder],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final byType = <PoseLandmarkType, Offset>{};
    for (final p in points) {
      byType[p.type] = _scale(p.position, size);
    }

    final glowPaint = Paint()
      ..color = color.withValues(alpha: 0.20)
      ..strokeWidth = 9
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final linePaint = Paint()
      ..color = color.withValues(alpha: 0.94)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    for (final conn in _connections) {
      final from = byType[conn[0]];
      final to = byType[conn[1]];
      if (from == null || to == null) continue;
      canvas.drawLine(from, to, glowPaint);
      canvas.drawLine(from, to, linePaint);
    }

    final dotPaint = Paint()..style = PaintingStyle.fill;
    for (final entry in byType.entries) {
      final offset = entry.value;
      dotPaint.color = color.withValues(alpha: 0.28);
      canvas.drawCircle(offset, 7, dotPaint);
      dotPaint.color = color;
      canvas.drawCircle(offset, 4.2, dotPaint);
      dotPaint.color = Colors.white;
      canvas.drawCircle(offset, 2.1, dotPaint);
    }
  }

  Offset _scale(Offset normalized, Size size) {
    final src = imageSize;
    if (src == null || src.width <= 0 || src.height <= 0) {
      return Offset(normalized.dx * size.width, normalized.dy * size.height);
    }
    final logicalW = src.height;
    final logicalH = src.width;
    final scale = max(size.width / logicalW, size.height / logicalH);
    final fittedW = logicalW * scale;
    final fittedH = logicalH * scale;
    final cropX = (fittedW - size.width) / 2;
    final cropY = (fittedH - size.height) / 2;
    final mirroredX = 1.0 - normalized.dx;
    return Offset(
      mirroredX * fittedW - cropX - 50,
      normalized.dy * fittedH - cropY - 40,
    );
  }

  @override
  bool shouldRepaint(covariant PoseOverlayPainter old) {
    return !identical(old.points, points) ||
        old.color != color ||
        old.imageSize != imageSize;
  }
}

// ── Camera placeholder ────────────────────────────────────────────────────────

class _CameraPlaceholder extends StatelessWidget {
  const _CameraPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF080B14),
      alignment: Alignment.center,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Color(0xFF00D4C8)),
          SizedBox(height: 12),
          Text(
            'Starting camera...',
            style: TextStyle(color: Colors.white54, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
