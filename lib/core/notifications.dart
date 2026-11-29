import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../features/planner/schedule.dart';

/// Local on-device reminders. Server push (FCM) is not used on the free plan because it needs Cloud Functions.
class NotificationsService {
  final _local = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    if (_ready) return;
    tzdata
        .initializeTimeZones(); // reminders use exact instants, so the device zone name is not needed
    await _local.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    _ready = true;
  }

  /// Ask at the right moment (end of onboarding).
  Future<bool> requestPermission() async {
    await init();
    final granted = await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    return granted ?? true;
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'due',
      'Service reminders',
      channelDescription: 'Maintenance and document reminders',
      importance: Importance.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  Future<void> scheduleDueReminders(
    String vehicle,
    List<ScheduleItem> items,
  ) async {
    try {
      await init();
      for (final s in items) {
        final due = s.nextDueDate;
        if (due == null ||
            s.status == 'ok' && due.difference(DateTime.now()).inDays > 14)
          continue;
        final when = due.subtract(const Duration(days: 7));
        if (when.isBefore(DateTime.now())) continue;
        await _local.zonedSchedule(
          s.key.hashCode & 0x7fffffff,
          'Service coming up',
          '$vehicle: ${s.label} is due around ${due.day}/${due.month}.',
          tz.TZDateTime.from(when, tz.local),
          _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    } catch (e) {
      debugPrint('Local reminders skipped: $e');
    }
  }

  Future<void> snooze(ScheduleItem s) async {
    await init();
    await _local.zonedSchedule(
      s.key.hashCode & 0x7fffffff,
      'Reminder',
      '${s.label} is still ${s.status == 'overdue' ? 'overdue' : 'due soon'}.',
      tz.TZDateTime.now(tz.local).add(const Duration(days: 7)),
      _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }
}

final notificationsProvider = Provider<NotificationsService>(
  (ref) => NotificationsService(),
);
