import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import 'bot_guard.dart';

class ApiService {
  static const String tokenKey = 'auth_token';

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(tokenKey);
  }

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(tokenKey, token);
  }

  static Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(tokenKey);
  }

  static Future<Map<String, String>> _headers() async {
    final token = await getToken();
    final botHeaders = await BotGuard.headers();
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'User-Agent': BotGuard.userAgent,
      ...botHeaders,
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static Future<void> _handlePotentialChallenge(http.Response response) async {
    if (BotGuard.isChallengeResponse(response)) {
      final challenge = BotGuard.solveChallenge(response.body);
      if (challenge != null) {
        await BotGuard.applySolvedCookie(challenge.cookie);
      } else {
        await BotGuard.solveFresh();
      }
    }
  }

  // Vérifier la connexion avec le serveur Laravel
  static Future<bool> testConnection() async {
    try {
      final url = await ApiConfig.getApiUrl('/health');
      var headers = await _headers();
      var response = await http
          .get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 10));

      if (BotGuard.isChallengeResponse(response)) {
        await _handlePotentialChallenge(response);
        headers = await _headers();
        response = await http
            .get(Uri.parse(url), headers: headers)
            .timeout(const Duration(seconds: 10));
      }

      return response.statusCode == 200 &&
          !BotGuard.isChallengeResponse(response);
    } catch (_) {
      return false;
    }
  }

  static Future<http.Response> get(String endpoint) async {
    final url = await ApiConfig.getApiUrl(endpoint);
    var headers = await _headers();
    var response = await http
        .get(Uri.parse(url), headers: headers)
        .timeout(const Duration(seconds: 15));

    if (BotGuard.isChallengeResponse(response)) {
      await _handlePotentialChallenge(response);
      headers = await _headers();
      response = await http
          .get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 15));
    }

    return response;
  }

  static Future<http.Response> post(
      String endpoint, Map<String, dynamic> data) async {
    final url = await ApiConfig.getApiUrl(endpoint);
    var headers = await _headers();
    var response = await http
        .post(
          Uri.parse(url),
          headers: headers,
          body: jsonEncode(data),
        )
        .timeout(const Duration(seconds: 15));

    if (BotGuard.isChallengeResponse(response)) {
      await _handlePotentialChallenge(response);
      headers = await _headers();
      response = await http
          .post(
            Uri.parse(url),
            headers: headers,
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 15));
    }

    return response;
  }

  static Future<http.Response> put(
      String endpoint, Map<String, dynamic> data) async {
    final url = await ApiConfig.getApiUrl(endpoint);
    var headers = await _headers();
    var response = await http
        .put(
          Uri.parse(url),
          headers: headers,
          body: jsonEncode(data),
        )
        .timeout(const Duration(seconds: 15));

    if (BotGuard.isChallengeResponse(response)) {
      await _handlePotentialChallenge(response);
      headers = await _headers();
      response = await http
          .put(
            Uri.parse(url),
            headers: headers,
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 15));
    }

    return response;
  }

  static Future<http.Response> delete(String endpoint) async {
    final url = await ApiConfig.getApiUrl(endpoint);
    var headers = await _headers();
    var response = await http
        .delete(
          Uri.parse(url),
          headers: headers,
        )
        .timeout(const Duration(seconds: 15));

    if (BotGuard.isChallengeResponse(response)) {
      await _handlePotentialChallenge(response);
      headers = await _headers();
      response = await http
          .delete(
            Uri.parse(url),
            headers: headers,
          )
          .timeout(const Duration(seconds: 15));
    }

    return response;
  }
}
