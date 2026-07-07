import 'dart:convert';

import 'package:demo_p/core/config/app_config.dart';
import 'package:demo_p/features/api_games/model/api_game_model.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiGamesService {
  ApiGamesService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Map<String, String> _authHeaders(String sessionCookie) => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Cookie': sessionCookie,
        'Origin': AppConfig.baseUrl,
        'Referer': '${AppConfig.baseUrl}/',
      };

  /// Fetches all available games for the given [role] ('patient' or 'therapist').
  Future<List<ApiGameModel>> fetchGames({
    required String cookieHeader,
    required String role,
  }) async {
    final uri = AppConfig.gamesUri(role);
    debugPrint('[ApiGamesService] GET $uri');

    final response = await _client.get(uri, headers: _authHeaders(cookieHeader));

    debugPrint('[ApiGamesService] status: ${response.statusCode}');

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        '[ApiGamesService] HTTP ${response.statusCode}: ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! List) {
      debugPrint('[ApiGamesService] unexpected response type: ${decoded.runtimeType}');
      return [];
    }

    return decoded
        .whereType<Map<String, dynamic>>()
        .map(ApiGameModel.fromJson)
        .toList();
  }
}
