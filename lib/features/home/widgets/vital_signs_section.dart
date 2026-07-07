import 'dart:math';

import 'package:demo_p/features/home/viewmodel/health_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Status severity palette — shared by all metric helpers
// ─────────────────────────────────────────────────────────────────────────────
const Color _statusGreen  = Color(0xFF4CAF50); // Normal / Good / Goal reached
const Color _statusOrange = Color(0xFFFF9800); // Slightly High/Low · Moderate
const Color _statusRed    = Color(0xFFFF5252); // High · Low · Critical
const Color _statusGrey   = Color(0xFF9E9E9E); // No data  "--"

// ─────────────────────────────────────────────────────────────────────────────
// Metric status helpers
// Each returns a named record  (label: String, color: Color)
// ─────────────────────────────────────────────────────────────────────────────

({String label, Color color}) _heartStatus(double bpm) {
  if (bpm <= 0)    return (label: '--',            color: _statusGrey);
  if (bpm < 40)    return (label: 'Critical Low',  color: _statusRed);
  if (bpm < 60)    return (label: 'Low',           color: _statusOrange);
  if (bpm <= 100)  return (label: 'Normal',        color: _statusGreen);
  if (bpm <= 120)  return (label: 'Slightly High', color: _statusOrange);
  if (bpm <= 150)  return (label: 'High',          color: _statusRed);
  return                   (label: 'Critical',     color: _statusRed);
}

({String label, Color color}) _bpStatus(double systolic) {
  if (systolic <= 0)   return (label: '--',            color: _statusGrey);
  if (systolic < 90)   return (label: 'Low',           color: _statusOrange);
  if (systolic < 120)  return (label: 'Normal',        color: _statusGreen);
  if (systolic < 130)  return (label: 'Elevated',      color: _statusOrange);
  if (systolic < 140)  return (label: 'High',          color: _statusRed);
  return                      (label: 'Critical',      color: _statusRed);
}

({String label, Color color}) _spo2Status(double pct) {
  if (pct <= 0)   return (label: '--',           color: _statusGrey);
  if (pct < 90)   return (label: 'Critical Low', color: _statusRed);
  if (pct < 93)   return (label: 'Low',          color: _statusRed);
  if (pct < 95)   return (label: 'Slightly Low', color: _statusOrange);
  return                  (label: 'Normal',       color: _statusGreen);
}

({String label, Color color}) _tempStatus(double c) {
  if (c <= 0)      return (label: '--',            color: _statusGrey);
  if (c < 35.0)    return (label: 'Hypothermia',   color: _statusRed);
  if (c < 36.1)    return (label: 'Low',           color: _statusOrange);
  if (c <= 37.2)   return (label: 'Normal',        color: _statusGreen);
  if (c < 38.3)    return (label: 'Slightly High', color: _statusOrange);
  if (c < 40.0)    return (label: 'Fever',         color: _statusRed);
  return                   (label: 'Critical',     color: _statusRed);
}

({String label, Color color}) _respStatus(double bpm) {
  if (bpm <= 0)   return (label: '--',            color: _statusGrey);
  if (bpm < 8)    return (label: 'Critical Low',  color: _statusRed);
  if (bpm < 12)   return (label: 'Low',           color: _statusOrange);
  if (bpm <= 20)  return (label: 'Normal',        color: _statusGreen);
  if (bpm <= 24)  return (label: 'Slightly High', color: _statusOrange);
  if (bpm <= 30)  return (label: 'High',          color: _statusRed);
  return                  (label: 'Critical',     color: _statusRed);
}

({String label, Color color}) _stepsStatus(int steps) {
  if (steps < 2000)   return (label: 'Very Low',       color: _statusRed);
  if (steps < 5000)   return (label: 'Low',            color: _statusOrange);
  if (steps < 7500)   return (label: 'Medium progress',color: _statusOrange);
  if (steps < 10000)  return (label: 'Almost there',   color: _statusGreen);
  return                     (label: 'Goal reached',   color: _statusGreen);
}

({String label, Color color}) _calStatus(double kcal) {
  if (kcal <= 0)    return (label: '--',      color: _statusGrey);
  if (kcal < 1000)  return (label: 'Low',    color: _statusOrange);
  if (kcal < 2000)  return (label: 'Normal', color: _statusGreen);
  if (kcal < 3000)  return (label: 'Active', color: _statusGreen);
  return                    (label: 'High',  color: _statusRed);
}

({String label, Color color}) _sleepStatus(double hrs) {
  if (hrs <= 0)   return (label: '--',           color: _statusGrey);
  if (hrs < 5)    return (label: 'Very Low',     color: _statusRed);
  if (hrs < 6)    return (label: 'Low',          color: _statusOrange);
  if (hrs < 7)    return (label: 'Slightly Low', color: _statusOrange);
  if (hrs <= 9)   return (label: 'Normal',       color: _statusGreen);
  return                  (label: 'Too Much',    color: _statusOrange);
}

// ─────────────────────────────────────────────────────────────────────────────

class VitalSignsSection extends ConsumerWidget {
  const VitalSignsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(healthProvider);

    // ── Extract values (exact keys from HealthService) ────────────────────────
    final steps      = (data['steps']          as num?)?.toInt()    ?? 0;
    final heart      = (data['heartRate']       as num?)?.toDouble() ?? 0.0;
    final spo2       = (data['bloodOxygen']     as num?)?.toDouble() ?? 0.0;
    final bodyTemp   = (data['temperature']     as num?)?.toDouble() ?? 0.0;
    final calories   = (data['totalCalories']   as num?)?.toDouble() ?? 0.0;
    final systolic   = (data['systolic']        as num?)?.toDouble() ?? 0.0;
    final diastolic  = (data['diastolic']       as num?)?.toDouble() ?? 0.0;
    final sleepHours = (data['sleepHours']      as num?)?.toDouble() ?? 0.0;
    final respRate   = (data['respiratoryRate'] as num?)?.toDouble() ?? 0.0;

    // ── Ring progresses: index matches _EightRingsPainter._ringColors ─────────
    final progresses = [
      (heart             / 200  ).clamp(0.0, 1.0), // Ring 0 red    – Heart Rate
      ((systolic - 60)   / 120  ).clamp(0.0, 1.0), // Ring 1 purple – Blood Pressure
      (spo2              / 100  ).clamp(0.0, 1.0), // Ring 2 teal   – Oxygen Level
      ((bodyTemp - 35.0) / 7.0  ).clamp(0.0, 1.0), // Ring 3 orange – Body Temp
      (respRate          / 30   ).clamp(0.0, 1.0), // Ring 4 blue   – Respiratory Rate
      (steps             / 10000).clamp(0.0, 1.0), // Ring 5 yellow – Steps Taken
      (calories          / 3000 ).clamp(0.0, 1.0), // Ring 6 pink   – Calories Burned
      (sleepHours        / 9    ).clamp(0.0, 1.0), // Ring 7 green  – Sleep
    ];

    // ── Formatted display values ───────────────────────────────────────────────
    final bpDisplay = systolic > 0
        ? '${systolic.toStringAsFixed(0)}/${diastolic.toStringAsFixed(0)}'
        : '--';

    // ── Status for each metric ─────────────────────────────────────────────────
    final heartSt  = _heartStatus(heart);
    final bpSt     = _bpStatus(systolic);
    final spo2St   = _spo2Status(spo2);
    final tempSt   = _tempStatus(bodyTemp);
    final respSt   = _respStatus(respRate);
    final stepsSt  = _stepsStatus(steps);
    final calSt    = _calStatus(calories);
    final sleepSt  = _sleepStatus(sleepHours);

    return Container(
      height: 261,
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0x0D0094DA),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x660094DA), width: 1),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // ── Left: 8-ring chart ─────────────────────────────────────────────
          SizedBox(
            width: 176,
            height: 176,
            child: CustomPaint(
              painter: _EightRingsPainter(progresses: progresses),
            ),
          ),

          const SizedBox(width: 6),

          // ── Right: 2-col × 4-row stat tiles ───────────────────────────────
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Row 1 — Heart Rate | Blood Pressure
                _statRow(
                  _StatTile(
                    label: 'Heart Rate',
                    value: heart > 0 ? heart.toStringAsFixed(0) : '--',
                    unit: 'BPM',
                    color: const Color(0xFFFF4242),
                    status: heartSt.label,
                    statusColor: heartSt.color,
                  ),
                  _StatTile(
                    label: 'Blood Pressure',
                    value: bpDisplay,
                    unit: 'mmHg',
                    color: const Color(0xFFC32AFF),
                    status: bpSt.label,
                    statusColor: bpSt.color,
                  ),
                ),
                const SizedBox(height: 6),
                // Row 2 — Oxygen Level | Body Temp
                _statRow(
                  _StatTile(
                    label: 'Oxygen Level',
                    value: spo2 > 0 ? '${spo2.toStringAsFixed(0)}%' : '--',
                    unit: '',
                    color: const Color(0xFF2CD9C5),
                    status: spo2St.label,
                    statusColor: spo2St.color,
                  ),
                  _StatTile(
                    label: 'Body Temp',
                    value: bodyTemp > 0 ? bodyTemp.toStringAsFixed(1) : '--',
                    unit: '°C',
                    color: const Color(0xFFFF7E2C),
                    status: tempSt.label,
                    statusColor: tempSt.color,
                  ),
                ),
                const SizedBox(height: 6),
                // Row 3 — Respiratory Rate | Steps Taken
                _statRow(
                  _StatTile(
                    label: 'Resp. Rate',
                    value: respRate > 0 ? respRate.toStringAsFixed(0) : '--',
                    unit: 'Br/min',
                    color: const Color(0xFF1E90FF),
                    status: respSt.label,
                    statusColor: respSt.color,
                  ),
                  _StatTile(
                    label: 'Steps Taken',
                    value: _fmtSteps(steps),
                    unit: 'steps',
                    color: const Color(0xFFFFD93D),
                    status: stepsSt.label,
                    statusColor: stepsSt.color,
                  ),
                ),
                const SizedBox(height: 6),
                // Row 4 — Calories Burned | Sleep
                _statRow(
                  _StatTile(
                    label: 'Calories',
                    value: _fmtCal(calories),
                    unit: 'kcal',
                    color: const Color(0xFFFF3366),
                    status: calSt.label,
                    statusColor: calSt.color,
                  ),
                  _StatTile(
                    label: 'Sleep',
                    value: sleepHours > 0 ? sleepHours.toStringAsFixed(1) : '--',
                    unit: 'hrs',
                    color: const Color(0xFF74FF42),
                    status: sleepSt.label,
                    statusColor: sleepSt.color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statRow(Widget left, Widget right) => Row(
        children: [
          Expanded(child: left),
          const SizedBox(width: 14),
          Expanded(child: right),
        ],
      );

  static String _fmtCal(double cal) =>
      cal >= 1000 ? '${(cal / 1000).toStringAsFixed(1)}k' : cal.toStringAsFixed(0);

  static String _fmtSteps(int s) =>
      s >= 1000 ? '${(s / 1000).toStringAsFixed(1)}k' : s.toString();
}

// ── Individual stat tile ──────────────────────────────────────────────────────

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Color color;
  final String status;
  final Color statusColor;

  const _StatTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
    required this.status,
    required this.statusColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
       Transform.translate(
  offset: const Offset(-1.56, -1.64),
  child: Container(
    width: 4.13,
    height: 52.48,
    decoration: BoxDecoration(
      color: color,
      borderRadius: const BorderRadius.horizontal(
        left: Radius.circular(6),
        right: Radius.circular(1),
      ),
    ),
  ),
),
        const SizedBox(width: 2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Metric label
              Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              // Value + unit on the same baseline
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: Text(
                      value,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10,
                        fontWeight: FontWeight.w400,
                        color: Colors.white,
                        height: 1.0,
                      ),
                    ),
                  ),
                  if (unit.isNotEmpty) ...[
                    const SizedBox(width: 1),
                    Text(
                      unit,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10,
                        fontWeight: FontWeight.w400,
                        color: Colors.white,
                        height: 1.0,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              // Dynamic health status label
              Text(
                status,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 9,
                  fontWeight: FontWeight.w500,
                  color: statusColor,
                  height: 1.0,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── 8 concentric arc rings painter ───────────────────────────────────────────

class _EightRingsPainter extends CustomPainter {
  final List<double> progresses;

  const _EightRingsPainter({required this.progresses});

  static const _ringColors = [
    Color(0xFFFF4242), // Ring 0 – Heart Rate
    Color(0xFFC32AFF), // Ring 1 – Blood Pressure
    Color(0xFF2CD9C5), // Ring 2 – Oxygen Level
    Color(0xFFFF7E2C), // Ring 3 – Body Temp
    Color(0xFF1E90FF), // Ring 4 – Respiratory Rate
    Color(0xFFFFD93D), // Ring 5 – Steps Taken
    Color(0xFFFF3366), // Ring 6 – Calories Burned
    Color(0xFF74FF42), // Ring 7 – Sleep
  ];

  static const _radii  = [81.0, 70.0, 59.0, 48.0, 37.0, 26.0, 15.0, 4.0];
  static const _stroke = 6.0;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width  / 2;
    final cy = size.height / 2;

    for (int i = 0; i < _radii.length; i++) {
      final r        = _radii[i];
      final progress = i < progresses.length ? progresses[i] : 0.0;
      final color    = _ringColors[i];

      canvas.drawCircle(
        Offset(cx, cy),
        r,
        Paint()
          ..style       = PaintingStyle.stroke
          ..color       = const Color(0xFF2A2A2A)
          ..strokeWidth = _stroke,
      );

      if (progress > 0) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset(cx, cy), radius: r),
          -pi / 2,
          2 * pi * progress,
          false,
          Paint()
            ..style       = PaintingStyle.stroke
            ..color       = color
            ..strokeWidth = _stroke
            ..strokeCap   = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EightRingsPainter old) {
    if (old.progresses.length != progresses.length) return true;
    for (int i = 0; i < progresses.length; i++) {
      if (old.progresses[i] != progresses[i]) return true;
    }
    return false;
  }
}
