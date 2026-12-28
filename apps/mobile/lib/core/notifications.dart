import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'format.dart';
import 'models.dart';

/// Schedules a phone notification at each open reminder's due time.
class ReminderNotifications {
  ReminderNotifications._();
  static final instance = ReminderNotifications._();
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  void Function(String customerId)? onOpen;

  static bool get _supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> init() async {
    if (!_supported) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Permission is asked for when the first reminder is set, not at launch.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload case final id?) onOpen?.call(id);
      },
    );
    _ready = true;
  }

  /// The customer whose notification launched the app, if any.
  Future<String?> launchCustomerId() async {
    if (!_ready) return null;
    final details = await _plugin.getNotificationAppLaunchDetails();
    return details?.didNotificationLaunchApp ?? false ? details?.notificationResponse?.payload : null;
  }

  Future<void> askPermission() async {
    if (!_ready) return;
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, sound: true);
  }

  Future<void> sync(List<Reminder> reminders) async {
    if (!_ready) return;
    await _plugin.cancelAllPendingNotifications();
    final now = DateTime.now();
    final next = reminders.where((r) => !r.isDone && r.dueAt.isAfter(now)).toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    // iOS keeps at most 64 pending notifications.
    for (final (i, r) in next.take(60).indexed) {
      final amount = r.amount == null ? '' : ' ${formatMoney(r.amount!)}.';
      await _plugin.zonedSchedule(
        id: i,
        title: 'Payment reminder: ${r.customerName}',
        body: '${r.description}.$amount',
        payload: r.customerId,
        scheduledDate: tz.TZDateTime.from(r.dueAt, tz.UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('reminders', 'Payment reminders', importance: Importance.high, priority: Priority.high),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  Future<void> clear() async {
    if (_ready) await _plugin.cancelAll();
  }
}
