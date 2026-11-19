import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';
import 'store.dart';

class ReminderNotifications {
  ReminderNotifications._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static Future<void> _syncQueue = Future<void>.value();
  static String? _lastFingerprint;

  static Future<void> initialize() async {
    if (_initialized || !Platform.isAndroid) return;
    tz_data.initializeTimeZones();
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _initialized = true;
  }

  static Future<bool> requestPermissions({bool force = false}) async {
    await initialize();
    if (!Platform.isAndroid) return false;
    final preferences = await SharedPreferences.getInstance();
    const promptKey = 'meditime_notification_permission_prompted_v2';
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    var notificationsAllowed =
        await android?.areNotificationsEnabled() ?? false;
    if (!force && preferences.getBool(promptKey) == true) {
      final exactAllowed =
          await android?.canScheduleExactNotifications() ?? false;
      return notificationsAllowed && exactAllowed;
    }
    await preferences.setBool(promptKey, true);

    // Android 12 and earlier have no POST_NOTIFICATIONS runtime prompt. Their
    // notifications are enabled by default, so only request that permission if
    // notifications are currently blocked (Android 13+).
    if (!notificationsAllowed) {
      notificationsAllowed =
          await android?.requestNotificationsPermission() ?? false;
    }
    if (!notificationsAllowed) return false;

    // Exact alarms are needed for the requested medication times. Android may
    // take the user to system settings to grant this special app access.
    final exactAllowed =
        await android?.canScheduleExactNotifications() ?? false;
    if (exactAllowed) return true;
    return await android?.requestExactAlarmsPermission() ?? false;
  }

  static Future<void> sync(MediStore store, {bool force = false}) {
    _syncQueue = _syncQueue.then((_) => _sync(store, force: force));
    return _syncQueue;
  }

  static Future<void> _sync(MediStore store, {required bool force}) async {
    await initialize();
    if (!_initialized) return;
    final fingerprint = _fingerprint(store);
    if (!force && fingerprint == _lastFingerprint) return;
    _lastFingerprint = fingerprint;

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final allowed = await android?.areNotificationsEnabled() ?? false;
    final exactAlarmsAllowed =
        await android?.canScheduleExactNotifications() ?? false;
    final preferences = await SharedPreferences.getInstance();
    const upcomingKey = 'meditime_upcoming_notification_ids_v1';
    final scheduledUpcomingIds =
        (preferences.getStringList(upcomingKey) ?? <String>[]).toSet();
    if (!allowed || !exactAlarmsAllowed) {
      if (store.signedIn && store.allMedicationReminders) {
        store.updateReminders(all: false);
      }
      await _plugin.cancelAll();
      await preferences.remove(upcomingKey);
      return;
    }
    if (!store.signedIn || !store.allMedicationReminders) {
      await _plugin.cancelAll();
      await preferences.remove(upcomingKey);
      return;
    }

    final pending = await _plugin.pendingNotificationRequests();
    final pendingIds = pending.map((request) => request.id).toSet();
    final now = DateTime.now();
    final requests = <_ReminderRequest>[];
    final desiredIds = <int>{};
    final currentUpcomingIds = <String>{};
    for (var dayOffset = 0; dayOffset < 7; dayOffset++) {
      final day = DateTime(now.year, now.month, now.day + dayOffset);
      for (final profile in store.profiles) {
        for (final slot in store.slotsFor(profile.id, day)) {
          if (store.statusOf(slot.medication.id, slot.time, day) != null) {
            continue;
          }
          final dueAt = scheduledDateTime(day, slot.time);
          final details = _detailsFor(slot.medication);
          final heading = '${displayTime(slot.time)} - ${profile.name}: '
              '${slot.medication.name}';
          final events = <(String, DateTime)>[
            ('Upcoming', dueAt.subtract(const Duration(minutes: 30))),
            ('Due', dueAt),
            ('Missed', dueAt.add(const Duration(minutes: 60))),
          ];
          for (final (status, time) in events) {
            final id = _notificationId(slot.medication.id, day, slot.time, status);
            var notificationTime = time;
            if (status == 'Upcoming') {
              final upcomingWindowStart = dueAt.subtract(const Duration(minutes: 30));
              if (!now.isBefore(dueAt)) continue;
              final marker = id.toString();
              currentUpcomingIds.add(marker);
              if (scheduledUpcomingIds.contains(marker)) {
                desiredIds.add(id);
                continue;
              }
              notificationTime = now.isBefore(upcomingWindowStart)
                  ? upcomingWindowStart
                  : now.add(const Duration(seconds: 1));
              scheduledUpcomingIds.add(marker);
            } else if (!time.isAfter(now)) {
              continue;
            }
            desiredIds.add(id);
            requests.add(_ReminderRequest(
              id: id,
              title: heading,
              body: 'Details: $details\nStatus: $status',
              when: notificationTime,
            ));
          }
        }
      }
    }

    await preferences.setStringList(upcomingKey, currentUpcomingIds.toList());
    for (final pendingId in pendingIds.difference(desiredIds)) {
      await _plugin.cancel(id: pendingId);
    }

    // Keep below Android/OEM alarm limits; earliest events are scheduled first.
    requests.sort((a, b) => a.when.compareTo(b.when));
    for (final request in requests.take(450)) {
      await _plugin.zonedSchedule(
        id: request.id,
        title: request.title,
        body: request.body,
        scheduledDate: tz.TZDateTime.from(request.when, tz.local),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'medication_schedule',
            'Medication schedule',
            channelDescription: 'Upcoming, due, and missed medication doses',
            importance: Importance.max,
            priority: Priority.high,
            category: AndroidNotificationCategory.reminder,
            styleInformation: BigTextStyleInformation(request.body),
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: 'medication:${request.id}',
      );
    }
  }

  static String _detailsFor(Medication medication) {
    final parts = <String>[
      if (medication.dosage.trim().isNotEmpty) medication.dosage.trim(),
      if (medication.instructions.trim().isNotEmpty &&
          medication.instructions.trim() != medication.dosage.trim())
        medication.instructions.trim(),
    ];
    return parts.isEmpty ? 'Scheduled medication dose.' : parts.join(' · ');
  }

  static int _notificationId(
      String medicationId, DateTime date, String time, String status) {
    final value = '$medicationId|${dateKey(date)}|$time|$status';
    var hash = 0x811c9dc5;
    for (final codeUnit in value.codeUnits) {
      hash = ((hash ^ codeUnit) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  static String _fingerprint(MediStore store) =>
      '${store.signedIn}|${store.email}|${store.allMedicationReminders}|'
      '${store.profiles.map((p) => p.toJson()).toList()}|'
      '${store.medications.map((m) => m.toJson()).toList()}|'
      '${store.doses.map((d) => d.toJson()).toList()}';
}

class _ReminderRequest {
  const _ReminderRequest({
    required this.id,
    required this.title,
    required this.body,
    required this.when,
  });
  final int id;
  final String title;
  final String body;
  final DateTime when;
}
