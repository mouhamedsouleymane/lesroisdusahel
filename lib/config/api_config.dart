import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiConfig {
  /// URL de production déployée sur l'hébergement web
  static const String productionUrl = 'https://lesroisdusahel.site.je';

  /// URLs de développement local
  static const String defaultLocalhostUrl = 'http://127.0.0.1:8000';
  static const String androidEmulatorUrl = 'http://10.0.2.2:8000';

  static const String prefCustomUrlKey = 'custom_api_base_url';

  static String get _defaultTargetUrl {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return androidEmulatorUrl;
    }
    return defaultLocalhostUrl;
  }

  static String _cachedBaseUrl = '';

  /// URL de base synchronisée (pour BotGuard et appels immédiats)
  static String get baseUrlSync =>
      _cachedBaseUrl.isNotEmpty ? _cachedBaseUrl : _defaultTargetUrl;

  /// Propriété compatible avec BotGuard
  static String get baseUrl => baseUrlSync;

  /// Racine de l'hôte pour BotGuard (ex: http://127.0.0.1:8000/)
  static String get hostRoot {
    final base = baseUrlSync;
    return base.endsWith('/') ? base : '$base/';
  }

  static Future<String> getBaseUrl() async {
    if (_cachedBaseUrl.isNotEmpty) {
      return _cachedBaseUrl;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final customUrl = prefs.getString(prefCustomUrlKey);
      if (customUrl != null &&
          customUrl.trim().isNotEmpty &&
          !customUrl.contains('lesroisdusahel.site.je')) {
        _cachedBaseUrl = customUrl.trim();
        return _cachedBaseUrl;
      }
    } catch (_) {}

    // Par défaut en environnement local : pointer sur le serveur Laravel local (127.0.0.1:8000)
    _cachedBaseUrl = _defaultTargetUrl;
    return _cachedBaseUrl;
  }

  static Future<void> setCustomBaseUrl(String newUrl) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefCustomUrlKey, newUrl.trim());
    _cachedBaseUrl = newUrl.trim();
  }

  static Future<String> getApiUrl(String endpoint) async {
    final base = await getBaseUrl();
    final cleanEndpoint = endpoint.startsWith('/') ? endpoint : '/$endpoint';
    return '$base/api/v1$cleanEndpoint';
  }
}
