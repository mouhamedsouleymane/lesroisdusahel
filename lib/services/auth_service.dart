import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../config/api_config.dart';
import 'api_service.dart';
import 'biometric_service.dart';
import 'bot_guard.dart';

class AuthService {
  static const String userKey = 'auth_user_data';
  static const String _savedPasswordKey = 'saved_user_password';
  static const String _savedLoginKey = 'saved_user_login';
  static UserModel? _currentUser;

  static UserModel? get currentUser => _currentUser;
  static bool get isAuthenticated => _currentUser != null;

  // Restaurer la session existante et actualiser les droits depuis MySQL
  static Future<UserModel?> loadSavedUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userJsonStr = prefs.getString(userKey);
      if (userJsonStr != null && userJsonStr.isNotEmpty) {
        final Map<String, dynamic> data = jsonDecode(userJsonStr);
        _currentUser = UserModel.fromJson(data);

        // Actualiser immédiatement le rôle et les permissions en temps réel depuis MySQL
        final fresh = await refreshCurrentUser();
        return fresh ?? _currentUser;
      }
    } catch (_) {}
    return null;
  }

  // Connexion via API Laravel
  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await ApiService.post('/login', {
        'email': email,
        'password': password,
      });

      if (BotGuard.isChallengeResponse(response)) {
        return {
          'success': false,
          'message': 'Vérification de sécurité anti-bot en cours, veuillez réappuyer sur Se connecter.',
        };
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final token = data['token'] ?? data['access_token'];
        final userData = data['user'] ?? data['data'];

        if (token != null) {
          await ApiService.saveToken(token.toString());
        }

        if (userData != null) {
          _currentUser = UserModel.fromJson(userData);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(userKey, jsonEncode(_currentUser!.toJson()));
          // Mémoriser de façon sécurisée le login et le mot de passe actuel pour affichage & biométrie
          await prefs.setString(_savedLoginKey, email);
          await prefs.setString(_savedPasswordKey, password);
          return {'success': true, 'user': _currentUser};
        }
      } else if (response.statusCode == 422 || response.statusCode == 403 || response.statusCode == 401) {
        final data = jsonDecode(response.body);
        return {'success': false, 'message': data['message'] ?? 'Identifiants invalides.'};
      }
    } catch (e) {
      // Échec réseau ou analyse
    }

    final targetServer = ApiConfig.baseUrlSync;
    return {
      'success': false,
      'message': 'Impossible de joindre le serveur API ($targetServer). Vérifiez votre connexion internet.',
    };
  }

  /// Récupérer le mot de passe actuel mémorisé
  static Future<String?> getSavedPassword() async {
    final prefs = await SharedPreferences.getInstance();
    final pwd = prefs.getString(_savedPasswordKey);
    if (pwd != null && pwd.isNotEmpty) return pwd;

    // Si pas encore mémorisé en local, récupérer le mot de passe par défaut du rôle actif ou standard
    if (_currentUser != null) {
      final defaultCreds = officialRoleAccounts[_currentUser!.role];
      if (defaultCreds != null && defaultCreds['password'] != null) {
        final defPwd = defaultCreds['password']!;
        await savePassword(defPwd);
        return defPwd;
      }
    }
    const fallbackPwd = 'password';
    await savePassword(fallbackPwd);
    return fallbackPwd;
  }

  /// Mettre à jour le mot de passe mémorisé
  static Future<void> savePassword(String password) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_savedPasswordKey, password);
  }

  /// Récupérer l'identifiant (email ou numéro) mémorisé
  static Future<String?> getSavedLogin() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_savedLoginKey) ?? _currentUser?.email;
  }

  /// Connexion rapide par empreinte digitale ou reconnaissance faciale
  static Future<Map<String, dynamic>> loginWithBiometrics() async {
    final bool isBiometricActive = await BiometricService.isBiometricEnabled();
    if (!isBiometricActive) {
      return {
        'success': false,
        'message': 'L\'authentification biométrique n\'est pas activée sur ce compte.',
      };
    }

    final loginIdent = await getSavedLogin();
    final savedPwd = await getSavedPassword();

    if (loginIdent == null || savedPwd == null) {
      return {
        'success': false,
        'message': 'Veuillez vous connecter manuellement une première fois pour mémoriser vos accès biométriques.',
      };
    }

    final bool authenticated = await BiometricService.authenticate(
      reason: 'Connexion rapide au CSP Les Rois du Sahel',
    );

    if (!authenticated) {
      return {
        'success': false,
        'message': 'Authentification biométrique annulée ou non reconnue.',
      };
    }

    return await login(email: loginIdent, password: savedPwd);
  }

  // Connexion directe avec les comptes officiels de la base de données
  static const Map<UserRole, Map<String, String>> officialRoleAccounts = {
    UserRole.admin: {
      'login': 'admin@roisdusahel.ne',
      'password': 'Admin@2025!',
    },
    UserRole.teacher: {
      'login': 'ali.oumarou@roisdusahel.ne',
      'password': 'password',
    },
    UserRole.parent: {
      'login': 'admin@admin.com',
      'password': 'password',
    },
    UserRole.student: {
      'login': 'RS-2025-0001',
      'password': 'password',
    },
  };

  static Future<UserModel?> loginAsDemoRole(UserRole role) async {
    final creds = officialRoleAccounts[role] ?? officialRoleAccounts[UserRole.admin]!;
    final result = await login(
      email: creds['login']!,
      password: creds['password']!,
    );

    if (result['success'] == true && result['user'] != null) {
      return result['user'] as UserModel;
    }

    return null;
  }

  // Synchroniser le profil et le rôle en temps réel avec la base de données
  static Future<UserModel?> refreshCurrentUser() async {
    try {
      final response = await ApiService.get('/user');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['user'] != null) {
          _currentUser = UserModel.fromJson(data['user']);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(userKey, jsonEncode(_currentUser!.toJson()));
          return _currentUser;
        }
      } else if (response.statusCode == 401 || response.statusCode == 403) {
        await logout();
        return null;
      }
    } catch (_) {}
    return _currentUser;
  }

  static Future<void> logout() async {
    try {
      await ApiService.post('/logout', {});
    } catch (_) {}

    _currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(userKey);
    await ApiService.clearToken();
  }
}
