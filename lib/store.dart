import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';
import 'edition.dart';

class MediStore extends ChangeNotifier {
  MediStore(this._preferences);
  final SharedPreferences _preferences;
  List<CareProfile> profiles=[];
  List<Medication> medications=[];
  List<DoseRecord> doses=[];
  // Rebuilt only when a dose dataset changes, rather than scanning years of
  // records for every tile on Home, Alerts and the daily calendar.
  Map<String, DoseRecord>? _doseIndex;
  String? lastSaveError;
  static String _doseKey(String medId, String date, String time) =>
      '$medId|$date|$time';
  void _invalidateDoseIndex() => _doseIndex = null;

  bool signedIn=false;
  String email='';
  String currentProfileId='';
  bool allMedicationReminders=true;
  bool showProfileNames=true;
  bool showMedicationNames=true;
  bool playSound=true;
  bool alarmSound=true;
  bool alarmEnabled=true;
  bool notificationEnabled=true;
  // A lightweight change counter used by the Android reminder planner.
  int reminderRevision = 0;
  static Future<void> _globalPersistence = Future<void>.value();
  Future<void> _pendingPersistence = Future<void>.value();
  DateTime? _lastMissedCheck;
  DateTime? lastBackupAt;
  bool get backupDue => signedIn && (lastBackupAt == null ||
      DateTime.now().difference(lastBackupAt!).inDays >= 7);
  void backupExported() {
    lastBackupAt = DateTime.now();
    _save();
  }
  String get _selectedPreferenceKey => 'meditime_selected_profile_$email';

  // Each locally-created account has its own separate medication dataset.
  // This is on-device prototype authentication, NOT secure cloud login.
  static const _accountsKey = 'meditime_local_accounts_v2';
  static const _sessionKey = 'meditime_local_session_v2';
  static const _legacyKey = 'meditime_exact_v1';
  static const _demoEmail = 'demo@meditime.local';
  final Map<String, dynamic> _accounts = {};
  String displayName = '';
  bool get isDemo => signedIn && email == _demoEmail;

  static Future<MediStore> load() async {
    await _globalPersistence;
    final prefs = await SharedPreferences.getInstance();
    final s = MediStore(prefs);
    final raw = prefs.getString(_accountsKey);
    if (raw != null) {
      try {
        final saved = jsonDecode(raw);
        if (saved is Map) {
          for (final entry in saved.entries) {
            if (entry.value is Map) {
              s._accounts[entry.key.toString()] =
                  Map<String, dynamic>.from(entry.value as Map);
            }
          }
        }
      } catch (_) {
        // Invalid account storage is never replaced by sample medication data.
      }
    }
    final active = prefs.getString(_sessionKey);
    if (!kMediTimeDemoEdition && active == _demoEmail) {
      // A personal edition should never reopen a demo session left by a
      // previously installed sample build with the same historic app ID.
      await prefs.remove(_sessionKey);
    } else if (active != null && s._accounts.containsKey(active)) {
      s._activate(active, persistSession: false);
      await s.reloadNotificationHistory();
      await s.reconcileMissedDoses();
    }
    return s;
  }

  /// Collect standalone notification-action entries before scheduling or
  /// displaying History. Each action has its own preference key, so background
  /// engines never rewrite the account JSON while the UI is editing it.
  Future<bool> reloadNotificationHistory() async {
    if (!signedIn) return false;
    await _pendingPersistence;
    await _preferences.reload();
    var changed = false;
    // Migration: v2.0 notification actions wrote directly into accounts.
    final raw = _preferences.getString(_accountsKey);
    if (raw != null) {
      try {
        final all = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        final account = all[email];
        if (account is Map && account['data'] is Map) {
          final old = Map<String, dynamic>.from(account['data'] as Map);
          for (final value in (old['doses'] as List? ?? const [])) {
            if (value is! Map) continue;
            final record = DoseRecord.fromJson(Map<String, dynamic>.from(value));
            if (statusOf(record.medicationId, record.time,
                    DateTime.tryParse(record.date) ?? DateTime(1900)) == null) {
              doses.add(record);
              changed = true;
            }
          }
        }
        // Keep the UI's data current when the background engine has written a
        // historical action, but never discard in-memory changes.
      } catch (_) {}
    }
    final prefix = 'meditime_pending_taken_v21_${_notificationAccountMarker(email)}_';
    final keys = _preferences.getKeys().where((k) => k.startsWith(prefix)).toList();
    final consumed = <String>[];
    for (final key in keys) {
      final rawRecord = _preferences.getString(key);
      if (rawRecord == null) continue;
      try {
        final record = DoseRecord.fromJson(
          Map<String, dynamic>.from(jsonDecode(rawRecord) as Map));
        final medication = med(record.medicationId);
        if (medication == null || medication.profileId != record.profileId ||
            profile(record.profileId) == null) {
          // A removed/reassigned medication cannot create a new record.
          consumed.add(key);
          continue;
        }
        if (record.status != DoseStatus.taken &&
            record.status != DoseStatus.skipped) {
          consumed.add(key);
          continue;
        }
        final existing = statusOf(record.medicationId, record.time,
            DateTime.tryParse(record.date) ?? DateTime(1900));
        if (existing == null || existing.status == DoseStatus.missed) {
          if (existing != null) doses.remove(existing);
          // Preserve the original historical label and owner on correction.
          doses.add(DoseRecord(medicationId: record.medicationId,
            profileId: existing?.profileId ?? record.profileId,
            date: record.date, time: record.time, status: record.status,
            medicationName: existing?.medicationName.isNotEmpty == true
              ? existing!.medicationName : record.medicationName,
            medicationDosage: existing?.medicationDosage.isNotEmpty == true
              ? existing!.medicationDosage : record.medicationDosage,
            recordedAt: record.recordedAt));
          changed = true;
        }
        consumed.add(key);
      } catch (_) { consumed.add(key); }
    }
    // If disk persistence previously failed, retry a complete snapshot even
    // when the queued action already exists in the in-memory History.
    if (changed || (consumed.isNotEmpty && lastSaveError != null)) _save();
    await _pendingPersistence; // Save first; only then acknowledge the actions.
    // Never consume a native Skip/Taken action if the History write failed.
    // It must remain replayable on the next launch once storage is available.
    if (lastSaveError == null) {
      for (final key in consumed) { await _preferences.remove(key); }
    }
    if (changed) notifyListeners();
    return changed;
  }

  static String _notificationAccountMarker(String email) {
    var hash = 0x811c9dc5;
    for (final code in email.codeUnits) {
      hash = ((hash ^ code) * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16);
  }

  /// A missed dose becomes part of History when the app loads or resumes.
  /// Android may delay background execution; this is explicitly a catch-up
  /// reconciliation, not a claim that closed-app data writes are guaranteed.
  Future<int> reconcileMissedDoses({DateTime? at}) async {
    if (!signedIn) return 0;
    final now = at ?? DateTime.now();
    final since = _lastMissedCheck ?? DateTime(now.year, now.month, now.day - 1);
    final begin = since.isBefore(now.subtract(const Duration(days: 90)))
      ? now.subtract(const Duration(days: 90)) : since;
    var count = 0;
    final known = doses.map((r) => '${r.medicationId}|${r.time}|${r.date}').toSet();
    if (!begin.isAfter(now)) {
      for (var day = DateTime(begin.year, begin.month, begin.day);
           !day.isAfter(now); day = DateTime(day.year, day.month, day.day + 1)) {
        for (final person in profiles) {
          for (final slot in slotsFor(person.id, day)) {
            final due = scheduledDateTime(day, slot.time);
            final expires = due.add(const Duration(minutes: 60));
            final revisedAt = DateTime.tryParse(slot.medication.scheduleUpdatedAt);
            if (due.isBefore(begin) || expires.isAfter(now) ||
                (revisedAt != null && due.isBefore(revisedAt))) continue;
            final key = '${slot.medication.id}|${slot.time}|${dateKey(day)}';
            if (!known.add(key)) continue;
            doses.add(DoseRecord(medicationId: slot.medication.id,
              profileId: person.id, date: dateKey(day), time: slot.time,
              status: DoseStatus.missed,
              medicationName: slot.medication.name,
              medicationDosage: slot.medication.dosage,
              recordedAt: DateTime.now().toIso8601String()));
            count++;
          }
        }
      }
    }
    _lastMissedCheck = now;
    _save();
    await _pendingPersistence;
    return count;
  }

  String _normaliseEmail(String input) => input.trim().toLowerCase();

  String _randomSalt() {
    final r = Random.secure();
    return List<int>.generate(24, (_) => r.nextInt(256))
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  String _passwordHash(String salt, String password) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  Map<String, dynamic> _emptyData() => {
        'profiles': <dynamic>[],
        'medications': <dynamic>[],
        'doses': <dynamic>[],
        'currentProfileId': '',
        'allMedicationReminders': true,
        'showProfileNames': true,
        'showMedicationNames': true,
        'playSound': true,
        'alarmSound': true,
        'alarmEnabled': true,
        'notificationEnabled': true,
        'lastMissedCheck': '',
        'lastBackupAt': '',
      };

  Map<String, dynamic> _currentData() => {
        'profiles': profiles.map((p) => p.toJson()).toList(),
        'medications': medications.map((m) => m.toJson()).toList(),
        'doses': doses.map((d) => d.toJson()).toList(),
        'currentProfileId': currentProfileId,
        'allMedicationReminders': allMedicationReminders,
        'showProfileNames': showProfileNames,
        'showMedicationNames': showMedicationNames,
        'playSound': playSound,
        'alarmSound': alarmSound,
        'alarmEnabled': alarmEnabled,
        'notificationEnabled': notificationEnabled,
        'lastMissedCheck': _lastMissedCheck?.toIso8601String() ?? '',
        'lastBackupAt': lastBackupAt?.toIso8601String() ?? '',
      };

  void _readData(Map<String, dynamic> data) {
    profiles = (data['profiles'] as List? ?? [])
        .whereType<Map>()
        .map((v) => CareProfile.fromJson(Map<String, dynamic>.from(v)))
        .toList();
    medications = (data['medications'] as List? ?? [])
        .whereType<Map>()
        .map((v) => Medication.fromJson(Map<String, dynamic>.from(v)))
        .toList();
    doses = (data['doses'] as List? ?? [])
        .whereType<Map>()
        .map((v) => DoseRecord.fromJson(Map<String, dynamic>.from(v)))
        .toList();
    _invalidateDoseIndex();
    currentProfileId = '${data['currentProfileId'] ?? ''}';
    if (profiles.isEmpty) {
      currentProfileId = '';
    } else if (profile(currentProfileId) == null) {
      currentProfileId = profiles.first.id;
    }
    allMedicationReminders = data['allMedicationReminders'] != false;
    showProfileNames = data['showProfileNames'] != false;
    showMedicationNames = data['showMedicationNames'] != false;
    playSound = data['playSound'] != false;
    alarmSound = data['alarmSound'] != false;
    alarmEnabled = data['alarmEnabled'] != false;
    notificationEnabled = data['notificationEnabled'] != false;
    _lastMissedCheck = DateTime.tryParse('${data['lastMissedCheck'] ?? ''}');
    lastBackupAt = DateTime.tryParse('${data['lastBackupAt'] ?? ''}');
  }

  void _activate(String id, {bool persistSession = true}) {
    final account = Map<String, dynamic>.from(_accounts[id] as Map);
    final data = account['data'];
    email = id;
    displayName = '${account['displayName'] ?? ''}';
    signedIn = true;
    _readData(data is Map ? Map<String, dynamic>.from(data) : _emptyData());
    final lastSelected = _preferences.getString(_selectedPreferenceKey);
    if (lastSelected != null && profile(lastSelected) != null) {
      currentProfileId = lastSelected;
    }
    reminderRevision++;
    if (persistSession) {
      _preferences.setString(_sessionKey, id);
      // Apply any offline notification actions and overdue dose statuses
      // immediately after login, not only after a later app resume.
      if (medications.isNotEmpty) {
        reloadNotificationHistory().then((_) => reconcileMissedDoses())
          .catchError((Object error) {
            debugPrint('MediTime sign-in reconciliation failed: $error');
          });
      }
    }
    notifyListeners();
  }

  /// Returns an error message, or null when account creation succeeded.
  /// A registered account starts with ZERO profiles, medications and records.
  String? signUp({required String name, required String address,
      required String password}) {
    final id = _normaliseEmail(address);
    if (name.trim().isEmpty) return 'Enter your name.';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(id)) {
      return 'Enter a valid email address.';
    }
    if (password.length < 8) return 'Use at least 8 characters for the password.';
    if (_accounts.containsKey(id)) return 'This email already has an account.';
    final salt = _randomSalt();
    _accounts[id] = {
      'displayName': name.trim(),
      'salt': salt,
      'passwordHash': _passwordHash(salt, password),
      'data': _emptyData(),
    };
    _queueAccountsWrite();
    _activate(id);
    return null;
  }

  /// Sign in to an existing *local* account; returns null on success.
  String? signIn(String address, String password) {
    final id = _normaliseEmail(address);
    final user = _accounts[id];
    if (user is! Map || id == _demoEmail) {
      return 'Account not found. Create an account first.';
    }
    final salt = '${user['salt'] ?? ''}';
    final expected = '${user['passwordHash'] ?? ''}';
    if (salt.isEmpty || expected != _passwordHash(salt, password)) {
      return 'Incorrect password.';
    }
    _activate(id);
    return null;
  }

  /// Optional sample mode. Prior v1 data remains available here without being
  /// mixed into newly registered accounts.
  void continueAsDemo() {
    if (!_accounts.containsKey(_demoEmail)) {
      Map<String, dynamic>? legacy;
      final raw = _preferences.getString(_legacyKey);
      if (raw != null) {
        try {
          final parsed = jsonDecode(raw);
          if (parsed is Map) legacy = Map<String, dynamic>.from(parsed);
        } catch (_) {}
      }
      _accounts[_demoEmail] = {
        'displayName': 'Demo',
        'data': legacy ?? _emptyData(),
      };
      _queueAccountsWrite();
      _activate(_demoEmail);
      if (legacy == null) seed();
    } else {
      _activate(_demoEmail);
    }
  }

  /// Rebuild only the isolated SAMPLE account. Never touch real accounts.
  /// Records are fictional and are not medical advice.
  void resetDemoData() {
    if (!isDemo) return;
    _readData(_emptyData());
    seed();
  }

  void seed() {
    if (!isDemo) return;
    final now = DateTime.now();
    final groupAt = now.add(const Duration(minutes: 5));
    final laterAt = now.add(const Duration(minutes: 18));
    String clock(DateTime value) => storeTime(TimeOfDay.fromDateTime(value));
    final sameTime = clock(groupAt);
    final laterTime = clock(laterAt);
    final groupDay = dateKey(groupAt);
    final laterDay = dateKey(laterAt);
    final revision = now.toIso8601String();
    // Eleven profiles deliberately exercise paging, selection, people/pet
    // ownership, linked pets, and PDF reports with a large care circle.
    profiles = [
      CareProfile(id: 'sample_alex', name: 'Alex Morgan', kind: ProfileKind.person, relationship: 'You'),
      CareProfile(id: 'sample_rose', name: 'Rose Morgan', kind: ProfileKind.person, relationship: 'Grandparent'),
      CareProfile(id: 'sample_jamie', name: 'Jamie Morgan', kind: ProfileKind.person, relationship: 'Family'),
      CareProfile(id: 'sample_sam', name: 'Sam Rivera', kind: ProfileKind.person, relationship: 'Family'),
      CareProfile(id: 'sample_mia', name: 'Mia Rivera', kind: ProfileKind.person, relationship: 'Family'),
      CareProfile(id: 'sample_leo', name: 'Leo Santos', kind: ProfileKind.person, relationship: 'Friend'),
      CareProfile(id: 'sample_noah', name: 'Noah Santos', kind: ProfileKind.person, relationship: 'Friend'),
      CareProfile(id: 'sample_buddy', name: 'Buddy', kind: ProfileKind.pet,
        species: 'Dog', breed: 'Mixed', age: '4 years', ownerProfileId: 'sample_alex'),
      CareProfile(id: 'sample_luna', name: 'Luna', kind: ProfileKind.pet,
        species: 'Cat', breed: 'Domestic shorthair', age: '3 years', ownerProfileId: 'sample_rose'),
      CareProfile(id: 'sample_mochi', name: 'Mochi', kind: ProfileKind.pet,
        species: 'Dog', breed: 'Mixed', age: '2 years', ownerProfileId: 'sample_jamie'),
      CareProfile(id: 'sample_coco', name: 'Coco', kind: ProfileKind.pet,
        species: 'Cat', breed: 'Mixed', age: '5 years'),
    ];
    // The four doses with the same time are intended to exercise combined
    // Android alerts. Start on the actual phone date of the future time so
    // this also works when the sample account is opened near midnight.
    medications = [
      Medication(id: 'sample_alarm_alex', profileId: 'sample_alex',
        name: 'SAMPLE - Alex dose', dosage: '1 practice tablet', times: [sameTime],
        instructions: 'Demo only - do not take medicine',
        reason: 'Grouped alarm test', startDate: groupDay, scheduleUpdatedAt: revision),
      Medication(id: 'sample_alarm_rose', profileId: 'sample_rose',
        name: 'SAMPLE - Rose dose', dosage: '1 practice tablet', times: [sameTime],
        instructions: 'Demo only - do not take medicine',
        reason: 'Grouped alarm test', startDate: groupDay, scheduleUpdatedAt: revision),
      Medication(id: 'sample_alarm_buddy', profileId: 'sample_buddy',
        name: 'SAMPLE - Buddy dose', dosage: '1 practice chew', times: [sameTime],
        instructions: 'Demo only - do not give to pets',
        reason: 'Grouped alarm test', startDate: groupDay, scheduleUpdatedAt: revision),
      Medication(id: 'sample_alarm_luna', profileId: 'sample_luna',
        name: 'SAMPLE - Luna dose', dosage: '1 practice treat', times: [sameTime],
        instructions: 'Demo only - do not give to pets',
        reason: 'Grouped alarm test', startDate: groupDay, scheduleUpdatedAt: revision),
      Medication(id: 'sample_later_jamie', profileId: 'sample_jamie',
        name: 'SAMPLE - Evening vitamin', dosage: '1 practice tablet', times: [laterTime],
        instructions: 'Test a second upcoming reminder',
        startDate: laterDay, scheduleUpdatedAt: revision),
      Medication(id: 'sample_daily_alex', profileId: 'sample_alex',
        name: 'SAMPLE - Daily routine', dosage: '1 practice capsule',
        times: ['00:00', '19:15'], instructions: 'Demo - two times each day',
        reason: 'Multiple daily schedules', scheduleUpdatedAt: revision),
      Medication(id: 'sample_daily_mia', profileId: 'sample_mia',
        name: 'SAMPLE - Morning routine', dosage: '1 practice tablet',
        times: ['09:30'], instructions: 'Demo only', scheduleUpdatedAt: revision),
      Medication(id: 'sample_daily_jamie', profileId: 'sample_jamie',
        name: 'SAMPLE - Daily check-in', dosage: '1 practice tablet',
        times: ['12:20'], instructions: 'Demo only', scheduleUpdatedAt: revision),
      Medication(id: 'sample_daily_mochi', profileId: 'sample_mochi',
        name: 'SAMPLE - Pet check-in', dosage: '1 practice treat',
        times: ['11:45'], instructions: 'Demo only', scheduleUpdatedAt: revision),
      Medication(id: 'sample_weekly_sam', profileId: 'sample_sam',
        name: 'SAMPLE - Weekly routine', dosage: '1 practice dose',
        times: ['10:45'], frequency: 'Weekly', weekdays: [now.weekday],
        startDate: dateKey(now), scheduleUpdatedAt: revision),
      Medication(id: 'sample_prn_leo', profileId: 'sample_leo',
        name: 'SAMPLE - As needed', dosage: '1 practice dose',
        times: ['12:00'], frequency: 'As needed',
        instructions: 'Record manually for this demo', scheduleUpdatedAt: revision),
      Medication(id: 'sample_coco', profileId: 'sample_coco',
        name: 'SAMPLE - Pet supplement', dosage: '1 practice treat',
        times: ['17:30'], instructions: 'Demo only', scheduleUpdatedAt: revision),
    ];
    final fixtureMeds = <String>[
      'sample_daily_alex', 'sample_daily_mia', 'sample_daily_jamie',
      'sample_coco', 'sample_daily_mochi',
    ];
    // Full history across 14 days, with every status represented. Store the
    // medication's original owner/name/dosage on each historical entry.
    doses = [];
    for (var daysAgo = 1; daysAgo <= 14; daysAgo++) {
      final date = dateKey(DateTime(now.year, now.month, now.day - daysAgo));
      for (var i = 0; i < fixtureMeds.length; i++) {
        final medItem = med(fixtureMeds[i])!;
        final status = (i + daysAgo) % 7 == 0
          ? DoseStatus.skipped
          : (i + daysAgo) % 4 == 0
            ? DoseStatus.missed
            : DoseStatus.taken;
        doses.add(DoseRecord(medicationId: medItem.id,
          profileId: medItem.profileId, date: date, time: medItem.firstTime,
          status: status, medicationName: medItem.name,
          medicationDosage: medItem.dosage));
      }
    }
    // A visible Taken record today while leaving the upcoming grouped
    // alarms unresolved and available for tapping Taken from the notification.
    final daily = med('sample_daily_alex')!;
    doses.add(DoseRecord(medicationId: daily.id, profileId: daily.profileId,
      date: dateKey(now), time: daily.firstTime, status: DoseStatus.taken,
      medicationName: daily.name, medicationDosage: daily.dosage));
    currentProfileId = 'sample_alex';
    // Avoid retroactive missed-dose generation against fictional history.
    _lastMissedCheck = now;
    allMedicationReminders = true;
    showProfileNames = true;
    showMedicationNames = true;
    alarmEnabled = true;
    notificationEnabled = true;
    playSound = true;
    alarmSound = true;
    _save();
  }
  /// Global in-isolate save queue, including signups and account switches.
  /// Ensures older snapshots never overwrite later account changes.
  void _queueAccountsWrite() {
    final snapshot = jsonEncode(_accounts);
    _globalPersistence = _globalPersistence.then((_) async {
      final ok = await _preferences.setString(_accountsKey, snapshot);
      if (!ok) throw StateError('Local storage rejected the medication records');
      lastSaveError = null;
    }).catchError((Object error) {
      lastSaveError = 'Saving medication data failed. Export a backup and '
          'check your phone storage before editing more records.';
      debugPrint('MediTime save failed: $error');
      notifyListeners();
    });
    _pendingPersistence = _globalPersistence;
  }
  Future<void> flushRecords() => _pendingPersistence;
  void _save() {
    if (!signedIn || !_accounts.containsKey(email)) {
      notifyListeners();
      return;
    }
    reminderRevision++;
    _invalidateDoseIndex();
    _preferences.setString(_selectedPreferenceKey, currentProfileId);
    final account = Map<String, dynamic>.from(_accounts[email] as Map);
    account['data'] = _currentData();
    _accounts[email] = account;
    _queueAccountsWrite();
    notifyListeners();
  }
  CareProfile get selectedProfile => profiles.firstWhere((p)=>p.id==currentProfileId,orElse:()=>profiles.first);
  CareProfile? profile(String id){for(final p in profiles){if(p.id==id)return p;}return null;}
  Medication? med(String id){for(final m in medications){if(m.id==id)return m;}return null;}
  List<Medication> medicationFor(String profileId,{bool includeArchived=false})=>medications.where((m)=>m.profileId==profileId&&(includeArchived||!m.archived)).toList();
  List<DoseSlot> slotsFor(String profileId,DateTime date){
    final result=<DoseSlot>[];
    final dayStart=DateTime(date.year,date.month,date.day);
    final dayEnd=dayStart.add(const Duration(days:1));
    for(final m in medicationFor(profileId)){
      final start=DateTime.tryParse(m.startDate);final end=DateTime.tryParse(m.endDate);
      if(start!=null&&dayStart.isBefore(DateTime(start.year,start.month,start.day)))continue;
      if(end!=null&&dayStart.isAfter(DateTime(end.year,end.month,end.day)))continue;
      // "As needed" doses are entered manually rather than displayed as daily reminders.
      if (m.frequency == 'As needed') continue;
      if (m.frequency == 'Weekly') {
        final days=m.weekdays.isNotEmpty?m.weekdays:(start==null?[dayStart.weekday]:[start.weekday]);
        if(!days.contains(dayStart.weekday))continue;
        result.add(DoseSlot(m,m.firstTime,date));
        continue;
      }
      if(m.frequency=='Several times daily'){
        final baseDate=start??DateTime(2000,1,1);
        final time=parseTime(m.firstTime);
        final anchor=DateTime(baseDate.year,baseDate.month,baseDate.day,time.hour,time.minute);
        final count=m.dosesPerDay.clamp(1,12).toInt();
        const cycleMinutes=24*60;
        final elapsed=dayStart.difference(anchor).inMinutes;
        final currentCycle=elapsed<=0?0:elapsed~/cycleMinutes;
        final firstCycle=(currentCycle-1).clamp(0,1<<30).toInt();
        for(var cycle=firstCycle;cycle<=currentCycle+1;cycle++){
          final cycleStart=anchor.add(Duration(minutes:cycle*cycleMinutes));
          for(var doseIndex=0;doseIndex<count;doseIndex++){
            final doseTime=cycleStart.add(Duration(hours:doseIndex*m.intervalHours.clamp(1,12).toInt()));
            if(!doseTime.isBefore(dayStart)&&doseTime.isBefore(dayEnd)){
              result.add(DoseSlot(m,storeTime(TimeOfDay(hour:doseTime.hour,minute:doseTime.minute)),date));
            }
          }
        }
      }else{
        for(final time in m.times){result.add(DoseSlot(m,time,date));}
      }
    }
    result.sort((a,b)=>a.time.compareTo(b.time));return result;
  }
  DoseRecord? statusOf(String medId, String time, DateTime date) {
    final indexed = _doseIndex;
    if (indexed == null || indexed.length != doses.length) {
      _doseIndex = {
        for (final record in doses)
          _doseKey(record.medicationId, record.date, record.time): record,
      };
    }
    return _doseIndex![_doseKey(medId, dateKey(date), time)];
  }
  List<DoseRecord> logsFor(String profileId,{DateTime? start,DateTime? end})=>doses.where((r){if(r.profileId!=profileId)return false;final d=DateTime.tryParse(r.date);if(d==null)return false;return (start==null||!d.isBefore(DateTime(start.year,start.month,start.day)))&&(end==null||!d.isAfter(DateTime(end.year,end.month,end.day)));}).toList()..sort((a,b){final d=b.date.compareTo(a.date);return d!=0?d:b.time.compareTo(a.time);});
  void recordDose(String medId, String time, DateTime date, DoseStatus status) {
    final medication = med(medId);
    final key = dateKey(date);
    final existing = doses.where((r) => r.medicationId == medId &&
      r.time == time && r.date == key).firstOrNull;
    if (medication == null && existing == null) return;
    doses.removeWhere((r) => r.medicationId == medId &&
      r.time == time && r.date == key);
    doses.add(DoseRecord(
      medicationId: medId,
      profileId: existing?.profileId ?? medication!.profileId,
      date: key, time: time, status: status,
      medicationName: existing?.medicationName.isNotEmpty == true
        ? existing!.medicationName : (medication?.name ?? ''),
      medicationDosage: existing?.medicationDosage.isNotEmpty == true
        ? existing!.medicationDosage : (medication?.dosage ?? ''),
      recordedAt: DateTime.now().toIso8601String(),
    ));
    _save();
  }
  /// Historical records can be corrected even after their medication was deleted.
  void updateHistoricalDose(DoseRecord old, DoseStatus status) {
    final idx = doses.indexOf(old);
    if (idx < 0) return;
    doses[idx] = DoseRecord(medicationId: old.medicationId,
      profileId: old.profileId, date: old.date, time: old.time,
      status: status, medicationName: old.medicationName,
      medicationDosage: old.medicationDosage,
      recordedAt: DateTime.now().toIso8601String());
    _save();
  }
  void logout() {
    signedIn = false;
    email = '';
    displayName = '';
    profiles = [];
    medications = [];
    doses = [];
    _invalidateDoseIndex();
    currentProfileId = '';
    _preferences.remove(_sessionKey);
    notifyListeners();
  }
  void selectProfile(String id){
    if(profile(id)==null || currentProfileId==id)return;
    currentProfileId=id;
    // Avoid reserializing every embedded profile photo on every profile switch.
    // A selected-profile change must also NOT cancel or reschedule medications.
    if(signedIn) _preferences.setString(_selectedPreferenceKey,id);
    notifyListeners();
  }
  void addProfile(CareProfile profile){profiles.add(profile);currentProfileId=profile.id;_save();}
  void updateProfile(CareProfile p){_save();}
  void deleteProfiles(Set<String> ids) {
    if (ids.isEmpty) return;
    profiles.removeWhere((p) => ids.contains(p.id));
    for (final p in profiles) {
      if (ids.contains(p.ownerProfileId)) p.ownerProfileId = '';
    }
    final removedMeds = medications.where((m) => ids.contains(m.profileId))
        .map((m) => m.id).toSet();
    medications.removeWhere((m) => ids.contains(m.profileId));
    doses.removeWhere((d) => ids.contains(d.profileId) || removedMeds.contains(d.medicationId));
    if (ids.contains(currentProfileId)) {
      currentProfileId = profiles.isEmpty ? '' : profiles.first.id;
    }
    _save();
  }
  void deleteProfile(String id){
    profiles.removeWhere((p)=>p.id==id);
    for (final p in profiles) {if(p.ownerProfileId==id)p.ownerProfileId='';}
    final removedMedicationIds=medications.where((m)=>m.profileId==id).map((m)=>m.id).toSet();
    medications.removeWhere((m)=>m.profileId==id);
    doses.removeWhere((d)=>d.profileId==id || removedMedicationIds.contains(d.medicationId));
    if(currentProfileId==id) currentProfileId=profiles.isEmpty?'':profiles.first.id;
    _save();
  }
  void saveMedication(Medication m){
    if(profile(m.profileId)==null)return;
    final idx=medications.indexWhere((e)=>e.id==m.id);
    if(idx<0){
      if (m.scheduleUpdatedAt.isEmpty) {
        m.scheduleUpdatedAt = DateTime.now().toIso8601String();
      }
      medications.add(m);
    }
    else {
      // Snapshot older labels/doses before editing or reassigning the medication.
      // Existing records remain with their ORIGINAL patient/pet.
      final previous = medications[idx];
      for (var i = 0; i < doses.length; i++) {
        final r = doses[i];
        if (r.medicationId != m.id) continue;
        if (r.medicationName.isNotEmpty && r.medicationDosage.isNotEmpty) continue;
        doses[i] = DoseRecord(medicationId: r.medicationId,
          profileId: r.profileId, date: r.date, time: r.time,
          status: r.status,
          medicationName: r.medicationName.isEmpty ? previous.name : r.medicationName,
          medicationDosage: r.medicationDosage.isEmpty ? previous.dosage : r.medicationDosage,
          recordedAt: r.recordedAt);
      }
      final previousSchedule = jsonEncode([
        previous.times, previous.frequency, previous.startDate,
        previous.endDate, previous.intervalHours, previous.dosesPerDay,
        previous.weekdays,
      ]);
      final nextSchedule = jsonEncode([
        m.times, m.frequency, m.startDate, m.endDate,
        m.intervalHours, m.dosesPerDay, m.weekdays,
      ]);
      m.scheduleUpdatedAt = previousSchedule == nextSchedule
        ? previous.scheduleUpdatedAt : DateTime.now().toIso8601String();
      if (previous.profileId != m.profileId) {
        m.scheduleUpdatedAt = DateTime.now().toIso8601String();
        // Moving care to another patient is a NEW medication assignment.
        // Reusing its ID would collide with that patient's historical doses.
        medications.removeAt(idx);
        medications.add(Medication.fromJson({
          ...m.toJson(), 'id': makeId('med'),
        }));
      } else {
        medications[idx]=m;
      }
    }
    _save();
  }
  void deleteMedication(String id) {
    final medication = med(id);
    if (medication == null) return;
    for (var i = 0; i < doses.length; i++) {
      final record = doses[i];
      if (record.medicationId != id) continue;
      if (record.medicationName.isNotEmpty) continue;
      doses[i] = DoseRecord(
        medicationId: record.medicationId,
        profileId: record.profileId,
        date: record.date,
        time: record.time,
        status: record.status,
        medicationName: medication.name,
        medicationDosage: medication.dosage,
        recordedAt: record.recordedAt,
      );
    }
    medications.removeWhere((m) => m.id == id);
    // Dose records must remain available to History and medical reports.
    _save();
  }
  /// Backup includes only the active account's care data, not credentials.
  /// File itself is plain JSON: users should keep it in a private location.
  String exportBackupJson() {
    if (!signedIn) throw StateError('Sign in before exporting a backup.');
    return const JsonEncoder.withIndent('  ').convert({
      'format': 'meditime-backup-v21',
      'email': email,
      'createdAt': DateTime.now().toIso8601String(),
      'data': _currentData(),
    });
  }

  /// Returns null on success; never modifies data for an invalid file.
  String? restoreBackupJson(String raw) {
    if (!signedIn) return 'Sign in before restoring a backup.';
    try {
      final parsed = jsonDecode(raw);
      if (parsed is! Map || parsed['format'] != 'meditime-backup-v21' ||
          parsed['email'] != email || parsed['data'] is! Map) {
        return 'This backup is invalid or belongs to a different account.';
      }
      final data = Map<String, dynamic>.from(parsed['data'] as Map);
      if (data['profiles'] is! List || data['medications'] is! List ||
          data['doses'] is! List) return 'This backup is missing required data.';
      // Validate every serialized object before replacing live account data.
      for (final v in data['profiles'] as List) {
        CareProfile.fromJson(Map<String, dynamic>.from(v as Map));
      }
      for (final v in data['medications'] as List) {
        Medication.fromJson(Map<String, dynamic>.from(v as Map));
      }
      for (final v in data['doses'] as List) {
        DoseRecord.fromJson(Map<String, dynamic>.from(v as Map));
      }
      _readData(data);
      // Restoring an older backup must not fabricate months of missed doses.
      _lastMissedCheck = DateTime.now();
      _save();
      return null;
    } catch (_) {
      return 'Could not read this backup. The current records were not replaced.';
    }
  }

  void updateReminders({bool? all, bool? names, bool? medicationNames,
      bool? sound, bool? alarmSoundEnabled, bool? alarms, bool? notifications}) {
    if (all != null) allMedicationReminders = all;
    if (names != null) showProfileNames = names;
    if (medicationNames != null) showMedicationNames = medicationNames;
    if (sound != null) playSound = sound;
    if (alarmSoundEnabled != null) alarmSound = alarmSoundEnabled;
    if (alarms != null) alarmEnabled = alarms;
    if (notifications != null) notificationEnabled = notifications;
    _save();
  }
}
