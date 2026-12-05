import 'dart:io';

import 'package:day_night_time_picker/lib/state/time.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:mac_track/config/constants.dart';
import 'package:mac_track/models/reminder_item.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

const String _reminderChannelId = 'mactrack_reminders_v2';
const String _reminderChannelName = 'MacTrack Reminders';
bool _notificationsInitialized = false;

tz.Location _resolveLocalLocation() {
  final offsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
  if (offsetMs == 19800000 &&
      tz.timeZoneDatabase.locations.containsKey('Asia/Kolkata')) {
    return tz.getLocation('Asia/Kolkata');
  }
  for (final loc in tz.timeZoneDatabase.locations.values) {
    if (loc.currentTimeZone.offset == offsetMs) {
      return loc;
    }
  }
  return tz.UTC;
}

/// Call this ONCE in main()
Future<void> initializeNotifications() async {
  if (_notificationsInitialized) return;
  tz.initializeTimeZones();
  tz.setLocalLocation(_resolveLocalLocation());

  const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
  const initializationSettings = InitializationSettings(android: androidInit);

  await flutterLocalNotificationsPlugin.initialize(initializationSettings);

  if (!kIsWeb && Platform.isAndroid) {
    final androidPlugin = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        _reminderChannelId,
        _reminderChannelName,
        description: 'Scheduled expense & bill reminder alerts',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      ),
    );
  }
  _notificationsInitialized = true;
}

Future<bool> ensureNotificationPermissions() async {
  if (kIsWeb || !Platform.isAndroid) return true;
  final androidPlugin = flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
  if (androidPlugin == null) return true;

  bool enabled = await androidPlugin.areNotificationsEnabled() ?? false;
  if (!enabled) {
    enabled = await androidPlugin.requestNotificationsPermission() ?? false;
  }

  final canExact = await androidPlugin.canScheduleExactNotifications() ?? true;
  if (!canExact) {
    await androidPlugin.requestExactAlarmsPermission();
  }
  return enabled;
}

class Reminders {
  static const int _maxCustomSlots = 12;

  static int _baseId(String documentId) => (documentId.hashCode & 0x0FFFFFFF);

  static NotificationDetails _notificationDetails(String title, String body) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _reminderChannelId,
        _reminderChannelName,
        channelDescription: 'Scheduled expense & bill reminder alerts',
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        enableVibration: true,
        visibility: NotificationVisibility.public,
        category: AndroidNotificationCategory.reminder,
        styleInformation: BigTextStyleInformation(body),
      ),
    );
  }

  static Future<void> _zonedScheduleWithFallback({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledTime,
    required NotificationDetails details,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    // Prefer alarmClock so Samsung One UI / Android delivers reminders reliably
    // even when the app is swiped from recents or in low-power mode.
    const modes = [
      AndroidScheduleMode.alarmClock,
      AndroidScheduleMode.exactAllowWhileIdle,
      AndroidScheduleMode.inexactAllowWhileIdle,
    ];
    for (int i = 0; i < modes.length; i++) {
      try {
        await flutterLocalNotificationsPlugin.zonedSchedule(
          id,
          title,
          body,
          scheduledTime,
          details,
          matchDateTimeComponents: matchDateTimeComponents,
          androidScheduleMode: modes[i],
        );
        return;
      } catch (_) {
        if (i == modes.length - 1) rethrow;
      }
    }
  }

  static Future<bool> scheduleReminderItem(
    ReminderItem item, {
    bool requestPermissions = true,
  }) async {
    await initializeNotifications();
    await cancelReminder(item.id);
    if (!item.isActive) return true;

    final now = DateTime.now();
    if (item.isExpiredAt(now)) return false;

    if (requestPermissions) {
      await ensureNotificationPermissions();
    }
    final baseId = _baseId(item.id);
    final tzNow = tz.TZDateTime.now(tz.local);

    if (item.frequency == AppConstants.reminderCustom) {
      final step = item.customIntervalDays < 1 ? 1 : item.customIntervalDays;
      DateTime? cursor = item.nextFireTime(now);
      int slot = 0;

      while (cursor != null && slot < _maxCustomSlots) {
        if (item.expiresAt != null) {
          final expEnd = DateTime(
            item.expiresAt!.year,
            item.expiresAt!.month,
            item.expiresAt!.day,
            23,
            59,
            59,
          );
          if (cursor.isAfter(expEnd)) break;
        }

        final body =
            'Reminder: "${item.title}" (every $step day${step == 1 ? '' : 's'}).';
        final tzTime = tz.TZDateTime.from(cursor, tz.local);
        if (tzTime.isAfter(tzNow)) {
          await _zonedScheduleWithFallback(
            id: baseId + slot,
            title: item.title,
            body: body,
            scheduledTime: tzTime,
            details: _notificationDetails(item.title, body),
          );
          slot++;
        }
        cursor = cursor.add(Duration(days: step));
      }
      return slot > 0;
    }

    final nextFire = item.nextFireTime(now);
    if (nextFire == null) return false;
    var tzTime = tz.TZDateTime.from(nextFire, tz.local);
    if (!tzTime.isAfter(tzNow)) {
      tzTime = tzNow.add(const Duration(seconds: 5));
    }

    if (item.frequency == AppConstants.reminderOnce) {
      final body = 'Reminder: "${item.title}" is due now.';
      await _zonedScheduleWithFallback(
        id: baseId,
        title: item.title,
        body: body,
        scheduledTime: tzTime,
        details: _notificationDetails(item.title, body),
      );
      return true;
    }

    final body = 'Recurring ${item.frequency.toLowerCase()} reminder: "${item.title}".';
    await _zonedScheduleWithFallback(
      id: baseId,
      title: item.title,
      body: body,
      scheduledTime: tzTime,
      details: _notificationDetails(item.title, body),
      matchDateTimeComponents: _getDateTimeComponents(item.frequency),
    );
    return true;
  }

  /// Legacy compatibility helper
  static Future<bool> setReminder({
    required String documentId,
    required Time time,
    required String type,
    required String reminderName,
    int customIntervalDays = 3,
    DateTime? expiresAt,
  }) async {
    final now = DateTime.now();
    var start = DateTime(
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (!start.isAfter(now)) {
      start = start.add(const Duration(days: 1));
    }
    return scheduleReminderItem(
      ReminderItem(
        id: documentId,
        title: reminderName,
        frequency: type,
        customIntervalDays: customIntervalDays,
        hour: time.hour,
        minute: time.minute,
        startDate: start,
        expiresAt: expiresAt,
        isActive: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  static DateTimeComponents? _getDateTimeComponents(String type) {
    switch (type) {
      case AppConstants.reminderDaily:
        return DateTimeComponents.time;
      case AppConstants.reminderWeekly:
        return DateTimeComponents.dayOfWeekAndTime;
      case AppConstants.reminderMonthly:
        return DateTimeComponents.dayOfMonthAndTime;
      case AppConstants.reminderYearly:
        return DateTimeComponents.dateAndTime;
      default:
        return null;
    }
  }

  static Future<void> cancelReminder(String documentId) async {
    final baseId = _baseId(documentId);
    for (int i = 0; i < _maxCustomSlots; i++) {
      await flutterLocalNotificationsPlugin.cancel(baseId + i);
    }
  }

  static Future<void> cancelAllReminders() async {
    await initializeNotifications();
    await flutterLocalNotificationsPlugin.cancelAll();
  }
}
