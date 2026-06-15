import 'package:demo_p/features/game/Wipe%20Game/view/wipe_game_screen.dart';
import 'package:demo_p/features/game/calibration/game_calibration_screen.dart';
import 'package:demo_p/features/game/calibration/pre_calibration_dialog.dart';
import 'package:demo_p/features/game/calibration/game_calibration_service.dart';
import 'package:demo_p/features/game/calibration/game_types.dart';
import 'package:demo_p/features/game/hold_tap_game/view/hold_tap_game_screen.dart';
import 'package:demo_p/features/game/puzzle/screens/puzzle_game_screen.dart';
import 'package:demo_p/features/game/squat_game/ui/screens/game_screen.dart';
import 'package:demo_p/features/game/traffic_jam/view/rusht_screen.dart';
import 'package:demo_p/features/game/memory_game.dart/memory_game_screen.dart';
import 'package:demo_p/features/game/voice_typing_game/screens/vtg_screen.dart';
import 'package:demo_p/features/game/whitepad/screens/whiteboard_screen.dart';
import 'package:flutter/material.dart';


class HomeModulesGrid extends StatelessWidget {
  const HomeModulesGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final games = _games();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: games.length,
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 2,
  crossAxisSpacing: 14,
  mainAxisSpacing: 14,
  childAspectRatio: 197 / 188,
),
        itemBuilder: (context, index) => _ModuleCard(game: games[index]),
      ),
    );
  }

  static List<Map<String, dynamic>> _games() => [
        {
          'title': 'Memory',
          'subtitle': 'Cognitive training',
          'image': 'assets/Images/png/memory_game.png',
          'color': Colors.blue,
          'usesGameCamera': true,
          'requiresCalibration': true,
          'builder': (bool isPaused, GameCalibrationService? s) =>
              MemoryGameScreen(isPaused: isPaused, safetyMonitor: s),
        },
        {
          'title': 'Wipe Game',
          'subtitle': 'Clear with a swipe',
          'image': 'assets/Images/png/wipe_game.png',
          'color': Colors.orange,
          'usesGameCamera': true,
          'requiresCalibration': true,
          'builder': (bool isPaused, GameCalibrationService? s) =>
              WipeGameScreen(isPaused: isPaused, safetyMonitor: s),
        },
        {
          'title': 'Kp',
          'subtitle': 'Pointer control mode',
          'image': 'assets/Images/png/kp_game.png',
          'color': Colors.cyan,
          'usesGameCamera': true,
          'requiresCalibration': true,
          'builder': (bool isPaused, GameCalibrationService? s) =>
              HoldTapGameScreen(isPaused: isPaused, safetyMonitor: s),
        },
        {
          'title': 'Puzzle Game',
          'subtitle': 'Solve the puzzle',
          'image': 'assets/Images/png/elephant_game.png',
          'color': const Color(0xFF33D69F),
          'usesGameCamera': true,
          'requiresCalibration': false,
          'builder': (bool isPaused, GameCalibrationService? s) =>
              PuzzleGameScreen(isPaused: isPaused),
        },
        {
          'title': 'Squat',
          'subtitle': 'Motion tracking',
          'image': 'assets/Images/png/squat_game.png',
          'color': const Color(0xFFFFD166),
          'usesGameCamera': true,
          'requiresCalibration': false,
          'builder': (bool isPaused, GameCalibrationService? s) =>
              SquatGameScreen(isPaused: isPaused),
        },
        {
          'title': 'Rush',
          'subtitle': 'Gesture racing game',
          'image': 'assets/Images/png/rush_game.png',
          'color': Colors.red,
          'usesGameCamera': false,
          'requiresCalibration': false,
          'builder': (bool isPaused, GameCalibrationService? s) =>
              RushScreen(isPaused: isPaused),
        },
        {
          'title': 'Whiteboard',
          'subtitle': 'Draw & write',
          'image': 'assets/Images/png/memory_game.png',
          'color': const Color(0xFF9C27B0),
          'usesGameCamera': false,
          'requiresCalibration': false,
          'builder': (bool isPaused, GameCalibrationService? s) =>
              const WhiteboardScreen(),
        },
        {
          'title': 'Audio Wave',
          'subtitle': 'Sound reactive',
          'image': 'assets/Images/png/voice_game.png',
          'color': Colors.indigo,
          'usesGameCamera': false,
          'requiresCalibration': false,
          'builder': (bool isPaused, GameCalibrationService? s) =>
              const VtgScreen(),
        },
      ];
}
class _ModuleCard extends StatelessWidget {
  final Map<String, dynamic> game;

  const _ModuleCard({required this.game});

  @override
  Widget build(BuildContext context) {
    final color = game['color'] as Color;
    final title = game['title'] as String;
    final subtitle = game['subtitle'] as String;
    final image = game['image'] as String;

    return GestureDetector(
      onTap: () => _navigate(context),
      child: Container(
        width: 197,
        height: 188,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: .28)),
        ),
        child: Stack(
          children: [
            /// IMAGE
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(
                image,
                width: double.infinity,
                height: double.infinity,
                fit: BoxFit.cover,
              ),
            ),

            /// GRADIENT
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                height: 80,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black54,
                      Colors.black87,
                    ],
                  ),
                ),
              ),
            ),

            /// TEXT
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0XFFA1A0A0),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _navigate(BuildContext context) async {
    final requiresCalibration =
        game['requiresCalibration'] as bool? ?? true;
    final gameBuilder = game['builder'] as GameBuilder;
    final usesGameCamera = game['usesGameCamera'] as bool? ?? false;

    if (requiresCalibration) {
      final confirmed = await PreCalibrationDialog.show(context);
      if (!context.mounted) return;
      if (confirmed != true) return;
      if (!context.mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => GameCalibrationScreen(
            gameTitle: game['title'] as String,
            gameBuilder: gameBuilder,
            usesGameCamera: usesGameCamera,
          ),
        ),
      );
      return;
    }

    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => gameBuilder(false, null)),
    );
  }
}