import 'dart:io';
import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';
import 'store.dart';
import 'notification_dose_action.dart';
import 'due_alarm_summary.dart';
import 'reminder_visibility.dart';

// Called by Android even when the Flutter UI is closed. Keep this top-level
// callback reachable to release builds and never rely on an in-memory store.
@pragma('vm:entry-point')
Future<void> meditimeNotificationActionBackground(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (response.actionId == ReminderNotifications.dismissActionId ||
      response.actionId == NotificationDoseAction.actionId) {
    // Both buttons must persist the user's decision before removing the alarm.
    // The same payload includes every person/pet at this scheduled time.
    if (response.actionId == ReminderNotifications.dismissActionId) {
      await NotificationDoseAction.saveSkipped(response.payload);
    } else {
      await NotificationDoseAction.saveTaken(response.payload);
    }
    // Partial grouped writes must NEVER dismiss the full alarm. Every dose
    // needs either a durable queued action or an existing final record.
    final requested = response.actionId == ReminderNotifications.dismissActionId
        ? 'skipped' : 'taken';
    final resolved = await NotificationDoseAction.areAllResolvedAs(
        response.payload, requested);
    if (resolved) {
      await ReminderNotifications.stopAlarmSound();
      final plugin = FlutterLocalNotificationsPlugin();
      if (response.id != null) {
        try { await plugin.cancel(id: response.id!); } catch (_) {}
      }
      for (final id in NotificationDoseAction.missedNotificationIds(response.payload)) {
        try { await plugin.cancel(id: id); } catch (_) {}
      }
    }
    return;
  }
  // Ignore unknown action IDs.
}

class ReminderNotifications {
  ReminderNotifications._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static const MethodChannel _audio = MethodChannel('com.meditime.meditime/alarm_audio');
  static bool _initialized = false;

  /// Safely silence active audio independently of the dose decision.
  /// A native Stop sound button is also available in the notification shade.
  static Future<void> stopAlarmSound() async {
    if (!Platform.isAndroid) return;
    try { await _audio.invokeMethod<bool>('stopSound'); }
    catch (error) { debugPrint('Could not stop alarm audio: $error'); }
  }

  static Future<bool> isAlarmSoundPlaying() async {
    if (!Platform.isAndroid) return false;
    try { return await _audio.invokeMethod<bool>('isSoundPlaying') ?? false; }
    catch (_) { return false; }
  }

  static Future<int> _syncAudibleAlarms(List<_ReminderRequest> requests) async {
    if (!Platform.isAndroid) return 0;
    try {
      // Reserve OS alarm capacity for upcoming/missed Flutter reminders.
      // Native reports exactly how many 30-second alarms were accepted.
      return await _audio.invokeMethod<int>('syncAlarms', {
        'alarms': [
          for (final request in requests.where((r) => r.alarm).take(100))
            {'id': request.id, 'at': request.when.millisecondsSinceEpoch,
             'payload': request.payload ?? ''},
        ],
      }) ?? 0;
    } catch (error) {
      debugPrint('Could not schedule stoppable alarm sound: $error');
      return 0;
    }
  }
  static Future<void> _syncQueue = Future<void>.value();
  static String? _lastFingerprint;
  /// Set by the visible app; background actions persist independently.
  static Future<void> Function()? onTakenInForeground;
  static Future<void> Function(String payload)? onReviewRequested;
  static const reviewActionId = 'meditime_review_doses_v20';
  // Keep ID stable so old notifications remain actionable after upgrade.
  static const dismissActionId = 'meditime_dismiss_alarm_v235';
  static const stopSoundActionId = 'meditime_stop_sound_only_v239';
  static const _reviewPreferenceKey = 'meditime_pending_review_payload_v22';

  /// Save navigation data outside Dart memory, so opening the app from a
  /// notification survives process death, a background Flutter engine, and
  /// the login screen. Only grouped dose payloads can be saved here.
  static Future<void> rememberReviewPayload(String? payload) async {
    if (payload == null || payload.isEmpty) return;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map || decoded['v'] != 20 ||
          decoded['account'] is! String || decoded['date'] is! String ||
          decoded['doses'] is! List || (decoded['doses'] as List).isEmpty) return;
    } catch (_) { return; }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_reviewPreferenceKey, payload);
  }

  /// Do not delete until the main navigator is mounted and the account that
  /// owns the alarm is signed in. A mismatched account never sees the doses.
  static Future<String?> peekPendingReview() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return prefs.getString(_reviewPreferenceKey);
  }

  static Future<void> clearPendingReview(String payload) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    if (prefs.getString(_reviewPreferenceKey) == payload) {
      await prefs.remove(_reviewPreferenceKey);
    }
  }

  /// A main-isolate action is more reliable on Android than relying only on
  /// a separate background engine to update History. Notification actions
  /// deliberately open MediTime so the user can see the recorded decision.
  /// The same handler also processes cold-start launch details and older
  /// background notifications without duplicating records.
  static Future<int> processDoseAction(NotificationResponse response,
      {bool notifyForeground = true}) async {
    final action = response.actionId;
    if (action == stopSoundActionId) {
      await stopAlarmSound();
      return 0;
    }
    if (action != dismissActionId &&
        action != NotificationDoseAction.actionId) return 0;
    // Never silence and dismiss an unresolved alarm before the decision was
    // durably queued. A failure leaves the notification retryable.
    final saved = action == dismissActionId
        ? await NotificationDoseAction.saveSkipped(response.payload)
        : await NotificationDoseAction.saveTaken(response.payload);
    if (!(await NotificationDoseAction.areAllResolvedAs(response.payload,
        action == dismissActionId ? 'skipped' : 'taken'))) {
      // A mismatched account or failed write must never be shown as success.
      debugPrint('MediTime dose action could not record: $action');
      return 0;
    }
    await stopAlarmSound();
    if (response.id != null) {
      try { await _plugin.cancel(id: response.id!); }
      catch (error) { debugPrint('Could not clear handled alarm: $error'); }
    }
    for (final id in NotificationDoseAction.missedNotificationIds(response.payload)) {
      try { await _plugin.cancel(id: id); }
      catch (error) { debugPrint('Could not clear missed reminder: $error'); }
    }
    if (notifyForeground) {
      final onRecorded = onTakenInForeground;
      if (onRecorded != null) await onRecorded();
    }
    return saved;
  }

  /// One reliable path for Taken and Skip from the visible alarm banner.
  /// Queue an immutable dose decision exactly like Android notification
  /// buttons, reconcile it into History and verify the saved status BEFORE
  /// silencing/dismissing the alarm. A failed/partial save remains retryable.
  static Future<bool> recordVisibleDecision({
    required MediStore store,
    required String payload,
    required DoseStatus status,
  }) async {
    if (!store.signedIn ||
        (status != DoseStatus.taken && status != DoseStatus.skipped)) return false;
    final entries = NotificationDoseAction.reviewEntries(payload, store.email);
    if (entries.isEmpty) return false;
    try {
      await store.flushRecords();
      if (store.lastSaveError != null) return false;
      // A notification receiver may already have queued a decision. Read it
      // before attempting an opposite decision from the foreground UI.
      await store.reloadNotificationHistory();
      if (store.lastSaveError != null) return false;
      for (final entry in entries) {
        final existing = store.statusOf(entry.medicationId, entry.time,
            DateTime.parse(entry.date));
        if (existing != null && existing.status != DoseStatus.missed &&
            existing.status != status) return false;
      }
      if (status == DoseStatus.taken) {
        await NotificationDoseAction.saveTaken(payload);
      } else {
        await NotificationDoseAction.saveSkipped(payload);
      }
      // saveTaken/saveSkipped may have written only part of a group if local
      // storage became unavailable. Never report or dismiss partial success.
      if (!(await NotificationDoseAction.areAllResolvedAs(payload,
          status == DoseStatus.taken ? 'taken' : 'skipped'))) return false;
      await store.reloadNotificationHistory();
      await store.flushRecords();
      if (store.lastSaveError != null) return false;
      if (!entries.every((entry) =>
          store.statusOf(entry.medicationId, entry.time,
              DateTime.parse(entry.date))?.status == status)) return false;
      // History is confirmed on disk. Sound and Android notifications are
      // follow-up cleanup; cleanup failures must not undo a saved decision.
      await stopAlarmSound();
      for (final id in NotificationDoseAction.missedNotificationIds(payload)) {
        try { await _plugin.cancel(id: id); }
        catch (error) { debugPrint('Could not cancel resolved Missed alert: $error'); }
      }
      try { await sync(store, force: true); }
      catch (error) { debugPrint('Could not refresh resolved alarms: $error'); }
      return true;
    } catch (error) {
      debugPrint('Could not save visible medication decision: $error');
      return false;
    }
  }

  static Future<void> initialize() async {
    if (_initialized || !Platform.isAndroid) return;
    tz_data.initializeTimeZones();
    await refreshTimezone();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_medication'),
      ),
      onDidReceiveNotificationResponse: (response) async {
        try { await processDoseAction(response); }
        catch (error) { debugPrint('Could not record notification action: $error'); }
      },
      onDidReceiveBackgroundNotificationResponse: meditimeNotificationActionBackground,
    );
    _initialized = true;
    // Flutter does not necessarily invoke the live callback when an Android
    // action launches a terminated app. Process that launching action before
    // MediStore loads, so History will see the decision on first render.
    try {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final response = launch?.notificationResponse;
      if (response != null &&
          (response.actionId == dismissActionId ||
           response.actionId == NotificationDoseAction.actionId ||
           response.actionId == stopSoundActionId)) {
        await processDoseAction(response, notifyForeground: false);
      }
    } catch (error) {
      debugPrint('Could not recover notification launch action: $error');
    }
  }

  static Future<void> refreshTimezone() async {
    if (!Platform.isAndroid) return;
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      // tz.local remains usable when the device reports an unknown timezone.
    }
  }

  static Future<bool> notificationsPermitted() async {
    await initialize();
    if (!_initialized) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.areNotificationsEnabled() ?? false;
  }

  static Future<bool> exactAlarmPermitted() async {
    await initialize();
    if (!_initialized) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.canScheduleExactNotifications() ?? false;
  }

  static Future<bool> requestPermissions({bool force = false}) async {
    await initialize();
    if (!_initialized) return false;
    final prefs = await SharedPreferences.getInstance();
    const prompted = 'meditime_notification_permission_prompted_v3';
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    var allowed = await android?.areNotificationsEnabled() ?? false;
    if (force || prefs.getBool(prompted) != true) {
      await prefs.setBool(prompted, true);
      if (!allowed) {
        allowed = await android?.requestNotificationsPermission() ?? false;
      }
      if (allowed && !(await android?.canScheduleExactNotifications() ?? false)) {
        await android?.requestExactAlarmsPermission();
      }
    }
    return allowed;
  }

  static Future<void> sync(MediStore store, {bool force = false}) {
    // A failed plugin call must not permanently poison the queue.
    _syncQueue = _syncQueue.catchError((Object _) {}).then((_) => _sync(store, force: force));
    return _syncQueue;
  }

  static Future<void> _sync(MediStore store, {required bool force}) async {
    await initialize();
    if (!_initialized) return;
    if (force) await refreshTimezone();
    final fingerprint = _fingerprint(store);
    if (!force && fingerprint == _lastFingerprint) return;

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final permitted = await android?.areNotificationsEnabled() ?? false;
    if (!permitted || !store.signedIn || !store.allMedicationReminders) {
      await _syncAudibleAlarms(const []);
      await stopAlarmSound();
      await _plugin.cancelAll();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('meditime_managed_ids_v17');
      await prefs.remove('meditime_request_signatures_v17');
      await prefs.remove('meditime_queue_requested_v17');
      await prefs.remove('meditime_queue_scheduled_v17');
      if (!store.signedIn) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('meditime_upcoming_notification_ids_v2');
      }
      _lastFingerprint = fingerprint;
      return;
    }
    final exact = await android?.canScheduleExactNotifications() ?? false;
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('meditime_alarm_migration_v17') != true) {
      await _plugin.cancelAll(); // replace old v1.6 channels/IDs once
      await prefs.setBool('meditime_alarm_migration_v17', true);
    }
    const key = 'meditime_upcoming_notification_ids_v2';
    final alertedUpcoming = (prefs.getStringList(key) ?? <String>[]).toSet();
    final pending = (await _plugin.pendingNotificationRequests())
        .map((n) => n.id).toSet();
    final now = DateTime.now();
    final requests = <_ReminderRequest>[];
    final groupedDue = <String, List<_DueDose>>{};
    // Track alarms that have already fired but have not been recorded yet.
    // Re-syncing the future queue must not remove them from the shade.
    final recentlyDueUnresolvedIds = <int>{};
    final stillRelevantMarkers = <String>{};
    // Dose lookups must be O(1) even with years of records.
    final recorded = store.doses.map((r) =>
      '${r.medicationId}|${r.time}|${r.date}').toSet();

    // All profiles are scheduled regardless of the profile currently shown.
    // Look ahead 30 days; the finite OS queue still needs periodic app openings
    // when a care circle has many medications.
    for (var offset = -1; offset < 30; offset++) {
      final date = DateTime(now.year, now.month, now.day + offset);
      for (final profile in store.profiles) {
        for (final dose in store.slotsFor(profile.id, date)) {
          if (recorded.contains('${dose.medication.id}|${dose.time}|${dateKey(date)}')) continue;
          final due = scheduledDateTime(date, dose.time);
          if (store.alarmEnabled && DueAlarmVisibility.isRecentlyDue(
            now: now, due: due, isRecorded: false,
          )) {
            recentlyDueUnresolvedIds.add(
              _notificationId('combined_due_v20', date, dose.time, 'Due'),
            );
          }
          final titleParts = <String>[
            displayTime(dose.time),
            if (store.showProfileNames) profile.name,
            if (store.showMedicationNames) dose.medication.name,
          ];
          final title = titleParts.join(' · ');
          final instructions = <String>[
            if (dose.medication.dosage.trim().isNotEmpty) dose.medication.dosage.trim(),
            if (dose.medication.instructions.trim().isNotEmpty) dose.medication.instructions.trim(),
          ].toSet().join(' · ');
          // Collect all medications due at the same wall-clock time into ONE
          // alarm, regardless of the currently selected person/pet.
          if (store.alarmEnabled && due.isAfter(now)) {
            final groupKey = '${dateKey(date)}|${dose.time}';
            groupedDue.putIfAbsent(groupKey, () => []).add(_DueDose(profile, dose));
          }
          final events = <(String, DateTime)>[
            if (store.notificationEnabled) ('Upcoming', due.subtract(const Duration(minutes: 30))),
            if (store.notificationEnabled) ('Missed', due.add(const Duration(minutes: 60))),
          ];
          for (final (event, scheduled) in events) {
            final id = _notificationId(dose.medication.id, date, dose.time, event);
            var when = scheduled;
            if (event == 'Upcoming') {
              if (!now.isBefore(due)) continue;
              final marker = id.toString();
              stillRelevantMarkers.add(marker);
              if (scheduled.isAfter(now)) {
                // Scheduled in the future: if the OS dropped it, restore it.
                alertedUpcoming.remove(marker);
                when = scheduled;
              } else {
                // The pre-alert window has already started. Show it once soon.
                if (alertedUpcoming.contains(marker) && !pending.contains(id)) {
                  continue;
                }
                when = now.add(const Duration(seconds: 3));
                alertedUpcoming.add(marker);
              }
            } else if (!scheduled.isAfter(now)) {
              continue;
            }
            requests.add(_ReminderRequest(
              id: id,
              title: title,
              body: '$event reminder. ${instructions.isEmpty ? '' : instructions}',
              when: when,
              alarm: false,
            ));
          }
        }
      }
    }
    // One audible alarm per timeslot. Different people and pets are both
    // represented in the title/body. The Taken action applies to ALL doses
    // in that notification (clearly labelled for grouped alerts).
    for (final entry in groupedDue.entries) {
      final group = entry.value;
      if (group.isEmpty) continue;
      final dueDate = group.first.dose.date;
      final time = group.first.dose.time;
      final summary = DueAlarmSummary.build(
        entries: [for (final d in group) (
          profile: d.profile,
          medication: d.dose.medication,
        )],
        time: time,
        showProfileNames: store.showProfileNames,
        showMedicationNames: store.showMedicationNames,
      );
      requests.add(_ReminderRequest(
        id: _notificationId('combined_due_v20', dueDate, time, 'Due'),
        title: summary.title,
        body: '${summary.body}\n${group.length == 1 ? 'Skip dose' : 'Skip all doses'} records ${group.length == 1 ? 'this dose' : 'these doses'} as Skipped.',
        when: scheduledDateTime(dueDate, time),
        alarm: true,
        payload: NotificationDoseAction.makePayload(
          email: store.email,
          date: dateKey(dueDate),
          doses: [for (final d in group) (
            medicationId: d.dose.medication.id,
            profileId: d.profile.id,
            time: time,
          )],
        ),
        actionLabel: group.length == 1 ? 'Mark taken' : summary.actionLabel,
      ));
    }
    // Prioritize due-time alarms ahead of optional pre-/post-dose messages.
    // Within each group, always keep the nearest upcoming events first.
    requests.sort((a, b) => a.when.compareTo(b.when));
    // Leave headroom for <=100 native audio alarms and OS-specific limits.
    const maxPending = 300;
    final chosen = <_ReminderRequest>[
      ...requests.where((r) => r.alarm).take(maxPending),
    ];
    chosen.addAll(requests.where((r) => !r.alarm).take(maxPending - chosen.length));
    final scheduledWantedIds = chosen.map((e) => e.id).toSet();
    // Only schedule native audio after Android confirms the matching dose
    // notification request. Otherwise an audible alarm has no decision buttons.

    // Track only MediTime's own scheduled IDs. Never delete a test reminder
    // when editing a medicine or switching profiles.
    const managedKey = 'meditime_managed_ids_v17';
    const signaturesKey = 'meditime_request_signatures_v17';
    final managed = (prefs.getStringList(managedKey) ?? <String>[])
      .map(int.tryParse).whereType<int>().toSet();
    Map<String, dynamic> previousSignatures = {};
    try {
      final parsed = jsonDecode(prefs.getString(signaturesKey) ?? '{}');
      if (parsed is Map) previousSignatures = Map<String, dynamic>.from(parsed);
    } catch (_) {}
    // Pending requests disappear after firing. Keep their delivered notification
    // (if the dose is still outstanding), without scheduling it again.
    final deliveredToKeep = DueAlarmVisibility.deliveredToKeep(
      managed: managed, pending: pending, recentlyDue: recentlyDueUnresolvedIds,
    );
    final wantedIds = {...scheduledWantedIds, ...deliveredToKeep};
    for (final id in managed.difference(wantedIds)) {
      await _plugin.cancel(id: id);
    }
    final newSignatures = <String, String>{
      for (final id in deliveredToKeep)
        if (previousSignatures[id.toString()] is String)
          id.toString(): previousSignatures[id.toString()] as String,
    };
    final scheduledAlarmIds = <int>{};
    var failedSchedules = 0;
    for (final request in chosen) {
      final audible = request.alarm ? store.alarmSound : store.playSound;
      final channel = request.alarm
          ? (audible ? 'meditime_dose_alarm_controlled_chime_v238' : 'meditime_dose_alarm_controlled_silent_v238')
          : (audible ? 'meditime_updates_sound_v17' : 'meditime_updates_silent_v17');
      // Version marker forces Android to refresh future action intent routing
      // after moving from background-only actions to main-app actions.
      final signature = 'actions_v2312_decisions|${request.title}|${request.body}|${request.when.toIso8601String()}|$channel|$mode|${request.payload}|${request.actionLabel}';
      final idText = request.id.toString();
      if (pending.contains(request.id) && previousSignatures[idText] == signature) {
        newSignatures[idText] = signature;
        if (request.alarm) scheduledAlarmIds.add(request.id);
        continue;
      }
      final details = NotificationDetails(android: AndroidNotificationDetails(
        channel,
        request.alarm ? 'Medication alarms' : 'Medication notifications',
        channelDescription: request.alarm ? 'Dose-time alerts' : 'Upcoming and missed dose reminders',
        importance: Importance.max,
        priority: Priority.high,
        category: request.alarm ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.reminder,
        audioAttributesUsage: request.alarm ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
        // A dose alarm stays in the notification shade until Taken, a
        // recorded resolution, or explicit Skip. Android still controls
        // how long its temporary heads-up banner is shown.
        ongoing: request.alarm,
        autoCancel: false,
        playSound: audible,
        sound: request.alarm && audible
          ? const RawResourceAndroidNotificationSound('meditime_dose_chime') : null,
        enableVibration: audible,
        styleInformation: BigTextStyleInformation(request.body),
        actions: request.alarm && request.payload != null
            ? [
                AndroidNotificationAction(NotificationDoseAction.actionId,
                  request.actionLabel ?? 'Mark all taken',
                  showsUserInterface: true, cancelNotification: false),
                AndroidNotificationAction(dismissActionId,
                  request.actionLabel == 'Mark taken' ? 'Skip dose' : 'Skip all doses', showsUserInterface: true,
                  // Do not clear the alarm before Skipped is persisted.
                  cancelNotification: false),
                const AndroidNotificationAction(stopSoundActionId,
                  'Stop sound', showsUserInterface: true,
                  cancelNotification: false),
              ]
            : const [],
      ));
      Future<void> schedule(AndroidScheduleMode m) => _plugin.zonedSchedule(
        id: request.id, title: request.title, body: request.body,
        scheduledDate: tz.TZDateTime.from(request.when, tz.local),
        notificationDetails: details, androidScheduleMode: m,
        payload: request.payload ?? 'medication:${request.id}',
      );
      try {
        await schedule(mode);
        newSignatures[idText] = signature;
        if (request.alarm) scheduledAlarmIds.add(request.id);
      } catch (error) {
        // Exact access may be revoked during scheduling. Record the fallback
        // as a success but do not disguise its lower precision.
        var fellBack = false;
        if (mode == AndroidScheduleMode.exactAllowWhileIdle) {
          try {
            await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
            fellBack = true;
            if (request.alarm) scheduledAlarmIds.add(request.id);
            // This signature deliberately differs from the exact request,
            // prompting a retry when exact-alarm access is restored.
            newSignatures[idText] = 'inexact|$signature';
          } catch (fallbackError) {
            debugPrint('Reminder ${request.id} failed: $fallbackError');
          }
        }
        if (!fellBack) {
          failedSchedules++;
          debugPrint('Reminder ${request.id} could not be scheduled: $error');
        }
      }
    }
    // Each native 30-second playback alarm is tied to an Android reminder
    // that successfully entered the system queue. Never start sound alone.
    final audibleRequests = chosen.where((request) =>
      request.alarm && scheduledAlarmIds.contains(request.id)).toList();
    final audibleCount = store.alarmSound
      ? await _syncAudibleAlarms(audibleRequests) : await _syncAudibleAlarms(const []);
    await prefs.setInt('meditime_queue_audio_eligible_v239',
      store.alarmSound ? audibleRequests.length : 0);
    await prefs.setInt('meditime_queue_audio_scheduled_v239', audibleCount);
    await prefs.setInt('meditime_queue_failed_v239', failedSchedules);
    await prefs.setInt('meditime_queue_requested_v17', requests.length);
    await prefs.setInt('meditime_queue_scheduled_v17', newSignatures.length);
    await prefs.setStringList(managedKey,
      newSignatures.keys.toList());
    await prefs.setString(signaturesKey, jsonEncode(newSignatures));
    await prefs.setStringList(key,
      alertedUpcoming.intersection(stillRelevantMarkers).toList());
    _lastFingerprint = fingerprint;
  }

  /// Fires an immediate on-device notification so users can verify permissions,
  /// channel sounds and Android notification settings without waiting for a dose.
  static Future<bool> sendTest({required bool alarm, required bool sound}) async {
    if (!(await notificationsPermitted()) &&
        !(await requestPermissions(force: true))) return false;
    final channel = alarm
        ? (sound ? 'meditime_dose_alarm_controlled_chime_v238' : 'meditime_dose_alarm_controlled_silent_v238')
        : (sound ? 'meditime_updates_sound_v17' : 'meditime_updates_silent_v17');
    if (alarm && sound && Platform.isAndroid) {
      try { await _audio.invokeMethod<bool>('playTestSound'); }
      catch (error) { debugPrint('Test alarm audio could not play: $error'); }
    }
    await _plugin.show(
      id: alarm ? 1987001 : 1987002,
      title: alarm ? 'MediTime · Test alarm' : 'MediTime · Test notification',
      body: alarm ? 'Your scheduled dose alarm is ready.' : 'Upcoming medication reminders are ready.',
      notificationDetails: NotificationDetails(android: AndroidNotificationDetails(
        channel, alarm ? 'Medication alarms' : 'Medication notifications',
        channelDescription: alarm ? 'Dose-time alerts' : 'Upcoming and missed dose reminders',
        importance: Importance.max,
        priority: Priority.high,
        category: alarm ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.reminder,
        audioAttributesUsage: alarm ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
        playSound: sound, enableVibration: sound,
        sound: alarm && sound
          ? const RawResourceAndroidNotificationSound('meditime_dose_chime') : null,
      )),
    );
    return true;
  }

  /// Inspect the Android pending list without claiming the OS delivered it.
  static Future<String> queueCoverage() async {
    final prefs = await SharedPreferences.getInstance();
    final planned = prefs.getInt('meditime_queue_requested_v17') ?? 0;
    final queued = prefs.getInt('meditime_queue_scheduled_v17') ?? 0;
    final soundEligible = prefs.getInt('meditime_queue_audio_eligible_v239') ?? 0;
    final soundQueued = prefs.getInt('meditime_queue_audio_scheduled_v239') ?? 0;
    final failures = prefs.getInt('meditime_queue_failed_v239') ?? 0;
    return '$queued of $planned reminders queued; '
      '$soundQueued of $soundEligible stoppable alarms queued; '
      '$failures scheduling failures.'
      '${planned > queued || soundEligible > soundQueued ? ' Some future reminders need rescheduling or an app reopening.' : ''}';
  }

  static Future<int> pendingCount() async {
    await initialize();
    if (!_initialized) return 0;
    return (await _plugin.pendingNotificationRequests()).length;
  }

  /// The user can lock the device for two minutes to test background delivery.
  /// Test IDs are separate from the managed medication queue.
  static Future<bool> scheduleDelayedTest({required bool alarm, required bool sound}) async {
    if (!(await notificationsPermitted()) &&
        !(await requestPermissions(force: true))) return false;
    await refreshTimezone();
    final when = DateTime.now().add(const Duration(minutes: 2));
    final exact = await exactAlarmPermitted();
    final details = NotificationDetails(android: AndroidNotificationDetails(
      alarm ? (sound ? 'meditime_dose_alarm_controlled_chime_v238' : 'meditime_dose_alarm_controlled_silent_v238')
            : (sound ? 'meditime_updates_sound_v17' : 'meditime_updates_silent_v17'),
      alarm ? 'Medication alarms' : 'Medication notifications',
      channelDescription: alarm ? 'Dose-time alerts' : 'Upcoming and missed dose reminders',
      importance: Importance.max, priority: Priority.high,
      category: alarm ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.reminder,
      audioAttributesUsage: alarm ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
      playSound: sound, enableVibration: sound,
      sound: alarm && sound ? const RawResourceAndroidNotificationSound('meditime_dose_chime') : null,
    ));
    Future<void> schedule(AndroidScheduleMode mode) => _plugin.zonedSchedule(
      id: 1987101, title: 'MediTime · 2-minute background test',
      body: 'This notification was scheduled two minutes ago.',
      scheduledDate: tz.TZDateTime.from(when, tz.local),
      notificationDetails: details, androidScheduleMode: mode,
    );
    try {
      await schedule(exact ? AndroidScheduleMode.exactAllowWhileIdle
                           : AndroidScheduleMode.inexactAllowWhileIdle);
    } catch (_) {
      try { await schedule(AndroidScheduleMode.inexactAllowWhileIdle); }
      catch (_) { return false; }
    }
    if (alarm && sound && Platform.isAndroid) {
      try {
        await _audio.invokeMethod<bool>('scheduleTestSound',
          {'at': when.millisecondsSinceEpoch});
      } catch (error) {
        debugPrint('Could not schedule test audio: $error');
      }
    }
    return true;
  }

  static int _notificationId(String medicationId, DateTime date,
      String time, String status) {
    final value = '$medicationId|${dateKey(date)}|$time|$status';
    var hash = 0x811c9dc5;
    for (final char in value.codeUnits) {
      hash = ((hash ^ char) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  static String _fingerprint(MediStore s) =>
      '${s.signedIn}|${s.email}|${s.reminderRevision}|'
      '${s.allMedicationReminders}|${s.alarmEnabled}|${s.notificationEnabled}|'
      '${s.alarmSound}|${s.playSound}|${s.showMedicationNames}|${s.showProfileNames}';

}

class _DueDose {
  const _DueDose(this.profile, this.dose);
  final CareProfile profile;
  final DoseSlot dose;
}

class _ReminderRequest {
  const _ReminderRequest({required this.id, required this.title,
      required this.body, required this.when, required this.alarm,
      this.payload, this.actionLabel});
  final int id;
  final String title, body;
  final DateTime when;
  final bool alarm;
  final String? payload;
  final String? actionLabel;
}
