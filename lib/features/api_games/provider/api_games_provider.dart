import 'package:demo_p/features/api_games/model/api_game_model.dart';
import 'package:demo_p/features/api_games/repository/api_games_repository.dart';
import 'package:demo_p/features/auth/provider/auth_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final _apiGamesRepositoryProvider = Provider<ApiGamesRepository>(
  (_) => ApiGamesRepository(),
);

/// Exposes the list of games for the currently logged-in user.
///
/// Strategy (in order of preference):
///  1. Use `validGames` embedded in the login/getUserData response — these are
///     already filtered to only the games assigned to this patient, and they
///     include the `is_enable` flag. No extra network request needed.
///  2. Fall back to `GET /patient/games` (or `/therapist/games`) if the login
///     response didn't include `validGames` (e.g. therapist accounts or future
///     backend changes).
final apiGamesProvider =
    AsyncNotifierProvider<ApiGamesNotifier, List<ApiGameModel>>(
  ApiGamesNotifier.new,
);

class ApiGamesNotifier extends AsyncNotifier<List<ApiGameModel>> {
  /// Only these three games are supported in the mobile app.
  ///
  /// • elephant — works cleanly in WebView, no known JS errors
  /// • voice    — service-worker 404 is cosmetic (non-fatal); game runs fine
  /// • kp       — loads and runs without errors (confirmed in device logs)
  ///
  /// All other backend games are excluded because they either have fatal
  /// JavaScript errors (wipe: "Unexpected token 'export'"), require
  /// body-tracking peripherals not available on mobile, or are simply not
  /// part of the mobile product scope.
  static const Set<String> _allowedGames = {'elephant', 'voice', 'kp'};

  @override
  Future<List<ApiGameModel>> build() async {
    // Watch auth so this rebuilds on login/logout.
    final auth = ref.watch(authProvider);

    final session = auth.session;
    if (session == null) return [];

    // --- Primary: validGames already in the auth session -----------------
    final sessionGames = session.validGames;
    if (sessionGames.isNotEmpty) {
      final models = sessionGames
          .map(ApiGameModel.fromJson)
          .where((g) => g.active && _allowedGames.contains(g.name.toLowerCase()))
          .toList();
      if (models.isNotEmpty) return models;
    }

    // --- Fallback: fetch from the API ------------------------------------
    final cookie = session.cookieHeader;
    final role = session.role;
    if (cookie == null || cookie.isEmpty || role == null) return [];

    final repo = ref.read(_apiGamesRepositoryProvider);
    final all = await repo.getGames(cookieHeader: cookie, role: role);
    return all
        .where((g) => g.active && _allowedGames.contains(g.name.toLowerCase()))
        .toList();
  }

  /// Force a fresh fetch from the API (e.g., pull-to-refresh).
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final auth = ref.read(authProvider);
      final session = auth.session;
      if (session == null) return <ApiGameModel>[];

      final cookie = session.cookieHeader;
      final role = session.role;
      if (cookie == null || cookie.isEmpty || role == null) {
        return <ApiGameModel>[];
      }

      final repo = ref.read(_apiGamesRepositoryProvider);
      final all = await repo.getGames(cookieHeader: cookie, role: role);
      return all
          .where((g) => g.active && _allowedGames.contains(g.name.toLowerCase()))
          .toList();
    });
  }
}
