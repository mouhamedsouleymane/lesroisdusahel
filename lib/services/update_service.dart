import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../config/api_config.dart';
import '../models/app_update_info.dart';
import '../widgets/app_toast.dart';
import '../widgets/update_dialog.dart';
import 'api_service.dart';

class UpdateService {
  UpdateService._();

  static bool _hasPromptedThisSession = false;

  /// Vérifie la présence d'une mise à jour auprès de l''API Laravel.
  /// Si disponible et que [context] est fourni, affiche le dialogue de mise à jour.
  static Future<AppUpdateInfo?> checkForUpdate({
    BuildContext? context,
    bool showToastIfLatest = false,
    bool forcePrompt = false,
  }) async {
    // En local / mode debug, ne pas bloquer le développement avec les alertes de mise à jour
    final currentBaseUrl = ApiConfig.baseUrlSync;
    final isLocalEnv = currentBaseUrl.contains('127.0.0.1') ||
        currentBaseUrl.contains('localhost') ||
        currentBaseUrl.contains('10.0.2.2');
    if (isLocalEnv && !forcePrompt) {
      return null;
    }

    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version;
      final currentBuild = packageInfo.buildNumber;

      final response = await ApiService.get(
        '/app/version?version=$currentVersion&build=$currentBuild',
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          final info = AppUpdateInfo.fromJson(data);

          if (info.hasUpdate) {
            if (context != null && context.mounted && (forcePrompt || !_hasPromptedThisSession)) {
              _hasPromptedThisSession = true;
              await UpdateDialog.show(context, info);
            }
            return info;
          } else if (showToastIfLatest && context != null && context.mounted) {
            AppToast.showSuccess(
              context,
              'Votre application est à jour (v$currentVersion).',
            );
          }
          return info;
        }
      }
    } catch (e) {
      if (showToastIfLatest && context != null && context.mounted) {
        AppToast.showError(
          context,
          'Impossible de vérifier les mises à jour.',
        );
      }
    }
    return null;
  }
}
