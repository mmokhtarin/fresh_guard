// Requirements: FR-08 | NFR-06 (mockable interface)
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/incident_log.dart';

/// Abstract contract for OS-level alerts so providers can be unit-tested with
/// a fake (no Android plugin needed in CI).
abstract class INotificationService {
  /// Creates the Android notification channel and asks for permission.
  Future<void> init();

  /// Plays the alert sound, vibrates and shows an OS notification (FR-08).
  Future<void> showBreachNotification({
    required String roomName,
    required String parameter,
    required double value,
    String unit = '',
  });
}

/// `flutter_local_notifications` implementation of [INotificationService].
///
/// If the user has disabled notifications the OS silently drops the alert;
/// the in-app red banner and the Alerts badge still appear (FR-08 exception).
class NotificationService implements INotificationService {
  static const String channelId = 'fg_breach_alerts';
  static const String channelName = 'Breach alerts';
  static const String channelDescription =
      'Critical cold room threshold breaches';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialised = false;

  NotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  @override
  Future<void> init() async {
    if (_initialised) return;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    await _plugin.initialize(
      settings: const InitializationSettings(android: androidSettings),
    );

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelId,
        channelName,
        description: channelDescription,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      ),
    );
    // Android 13+ runtime permission. A refusal is not an error.
    await android?.requestNotificationsPermission();
    _initialised = true;
  }

  @override
  Future<void> showBreachNotification({
    required String roomName,
    required String parameter,
    required double value,
    String unit = '',
  }) async {
    if (!_initialised) await init();

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        playSound: true,
        enableVibration: true,
      ),
    );
    // Same room + parameter reuses the id, so repeats replace the old alert.
    final id = '$roomName|$parameter'.hashCode & 0x7FFFFFFF;
    await _plugin.show(
      id: id,
      title: breachHeadline(roomName, parameter, value, unit),
      body: 'Open FreshGuard to acknowledge the incident.',
      notificationDetails: details,
    );
  }
}
