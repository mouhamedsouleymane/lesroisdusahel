import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class PushNotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _isInitialized = false;
  static VoidCallback? _onNotificationTap;

  static Future<void> initialize({VoidCallback? onNotificationTap}) async {
    _onNotificationTap = onNotificationTap;
    if (kIsWeb) return;

    // flutter_local_notifications 18.x prend en charge Android, iOS, macOS et Linux
    if (!Platform.isAndroid && !Platform.isIOS && !Platform.isMacOS && !Platform.isLinux) {
      return;
    }

    if (_isInitialized) return;

    try {
      const androidSettings = AndroidInitializationSettings('@mipmap/launcher_icon');
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const linuxSettings = LinuxInitializationSettings(
        defaultActionName: 'Ouvrir',
      );

      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
        macOS: iosSettings,
        linux: linuxSettings,
      );

      await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (_) {
          _onNotificationTap?.call();
        },
      );

      if (Platform.isAndroid) {
        final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.requestNotificationsPermission();
      }

      _isInitialized = true;
    } catch (_) {
      // Ignorer sur les plateformes non prises en charge nativement
    }
  }

  static Future<void> showSystemPushNotification({
    required int id,
    required String title,
    required String body,
    String? category,
  }) async {
    if (kIsWeb) return;
    if (!Platform.isAndroid && !Platform.isIOS && !Platform.isMacOS && !Platform.isLinux) {
      return;
    }

    if (!_isInitialized) {
      await initialize(onNotificationTap: _onNotificationTap);
    }

    try {
      final androidDetails = AndroidNotificationDetails(
        'rois_du_sahel_alerts_channel',
        'Alertes & Messagerie CSP Les Rois du Sahel',
        channelDescription:
            'Notifications officielles d\'absences, bulletins, scolarité et communiqués de la direction.',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        ticker: 'CSP Les Rois du Sahel',
        styleInformation: BigTextStyleInformation(
          body,
          contentTitle: title,
          summaryText: 'CSP Les Rois du Sahel · ${category ?? "Information"}',
        ),
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      final details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
        macOS: iosDetails,
      );

      await _plugin.show(id, title, body, details);
    } catch (_) {}
  }
}

