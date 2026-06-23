import 'package:demo_p/features/api_games/model/api_game_model.dart';
import 'package:demo_p/features/api_games/services/api_games_service.dart';

class ApiGamesRepository {
  ApiGamesRepository({ApiGamesService? service})
      : _service = service ?? ApiGamesService();

  final ApiGamesService _service;

  Future<List<ApiGameModel>> getGames({
    required String cookieHeader,
    required String role,
  }) {
    return _service.fetchGames(cookieHeader: cookieHeader, role: role);
  }
}
