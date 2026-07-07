import 'package:demo_p/features/api_games/model/api_game_model.dart';
import 'package:demo_p/features/api_games/provider/api_games_provider.dart';
import 'package:demo_p/features/api_games/view/api_game_webview_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ApiGamesSection extends ConsumerWidget {
  const ApiGamesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gamesAsync = ref.watch(apiGamesProvider);

    return gamesAsync.when(
      loading: () => const _LoadingState(),
      error: (error, _) => _ErrorState(
        message: error.toString(),
        onRetry: () => ref.read(apiGamesProvider.notifier).refresh(),
      ),
      data: (games) {
        if (games.isEmpty) return const SizedBox.shrink();
        return _GamesList(games: games);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Loading skeleton
// ---------------------------------------------------------------------------

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Games',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 140,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: 3,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, __) => _SkeletonCard(),
          ),
        ),
      ],
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 130,
      decoration: BoxDecoration(
        color: const Color(0xFF1E2123),
        borderRadius: BorderRadius.circular(14),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Error state
// ---------------------------------------------------------------------------

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Games',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1E2123),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.redAccent),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Could not load games',
                    style: TextStyle(
                      color: Colors.white70,
                      fontFamily: 'Inter',
                      fontSize: 14,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onRetry,
                  child: const Text(
                    'Retry',
                    style: TextStyle(color: Color(0xFF017CB6)),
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

// ---------------------------------------------------------------------------
// Data state — horizontal scrollable list of game cards
// ---------------------------------------------------------------------------

class _GamesList extends StatelessWidget {
  const _GamesList({required this.games});

  final List<ApiGameModel> games;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Games',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 140,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: games.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) =>
                _GameCard(game: games[index]),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Individual game card
// ---------------------------------------------------------------------------

class _GameCard extends StatelessWidget {
  const _GameCard({required this.game});

  final ApiGameModel game;

  /// A consistent accent colour derived from the game id.
  Color get _accentColor {
    const palette = [
      Color(0xFF017CB6),
      Color(0xFF33D69F),
      Color(0xFFFFD166),
      Color(0xFFEF476F),
      Color(0xFF6A4C93),
      Color(0xFFFF6B35),
      Color(0xFF1CBFAD),
      Color(0xFFE63946),
    ];
    return palette[game.id % palette.length];
  }

  /// Map game names to icon assets or fall back to a Material icon.
  IconData get _icon {
    switch (game.name.toLowerCase()) {
      case 'squat':
        return Icons.directions_walk;
      case 'memory':
        return Icons.grid_view;
      case 'wipe':
        return Icons.swipe;
      case 'kp':
      case 'puzzle':
        return Icons.extension;
      case 'rush':
        return Icons.traffic;
      case 'studio':
        return Icons.videocam;
      case 'voice':
        return Icons.mic;
      case 'xonix':
        return Icons.grid_on;
      case 'whiteboard':
        return Icons.brush;
      case 'elephant':
        return Icons.pets;
      case 'grill':
        return Icons.local_fire_department;
      default:
        return Icons.sports_esports;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentColor;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ApiGameWebviewScreen(game: game),
        ),
      ),
      child: Container(
        width: 130,
        decoration: BoxDecoration(
          color: const Color(0xFF1E2123),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: 0.3)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(_icon, color: accent, size: 26),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                game.displayName,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (game.description != null && game.description!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  game.description!,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0XFFA1A0A0),
                    fontFamily: 'Inter',
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
