import 'dart:async';
import 'package:demo_p/features/game/calibration/game_calibration_service.dart';
import 'package:demo_p/features/game/calibration/game_calibration_widgets.dart';
import 'package:demo_p/features/game/calibration/game_safety_monitor.dart';
import 'package:demo_p/features/game/calibration/game_types.dart';
import 'package:flutter/material.dart';

class GameCalibrationScreen extends StatefulWidget {
  final String gameTitle;
  final GameBuilder gameBuilder;
  final bool usesGameCamera;

  const GameCalibrationScreen({
    super.key,
    required this.gameTitle,
    required this.gameBuilder,
    this.usesGameCamera = false,
  });

  @override
  State<GameCalibrationScreen> createState() => _GameCalibrationScreenState();
}

class _GameCalibrationScreenState extends State<GameCalibrationScreen> {
  late final GameCalibrationService _service;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _service = GameCalibrationService(requiredStableSeconds: 5)
      ..addListener(_handleCalibrationUpdate);
    unawaited(_service.initialize());
  }

  @override
  void dispose() {
    _service.removeListener(_handleCalibrationUpdate);
    _service.dispose();
    super.dispose();
  }

  void _handleCalibrationUpdate() {
    if (!_service.isCompleted || _hasNavigated || !mounted) return;
    _hasNavigated = true;
    _service.removeListener(_handleCalibrationUpdate);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _service.shutdown();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => GameSafetyMonitor(
            gameTitle: widget.gameTitle,
            gameBuilder: widget.gameBuilder,
            usesGameCamera: widget.usesGameCamera,
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _service,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: const Color(0xFF080B14),
  //          
            body: SafeArea(
    top: false, 
    child: Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                        SafeArea(child: CalibrationCameraPanel(service: _service)),
                        const SizedBox(height: 12),
                        CalibrationStatusBar(service: _service),
                        const SizedBox(height: 12),
                        CalibrationMetricsRow(service: _service),
                        const SizedBox(height: 20),
                        
                        CalibrationChecklist(rules: _service.rules),
                        const SizedBox(height: 22),
                        const CalibrationHintText(),
                      ],
                    ),
                  ),
                ),
                
              ],
              
            ),
            
          ),
        );
      },
    );
  }
}

