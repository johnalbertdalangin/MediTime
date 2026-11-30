import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// An Android notification action is delivered on an isolated Flutter engine.
/// Update the local account on disk, not an in-memory widget's MediStore.
/// The main app reloads the account on resume to show these History changes.
class NotificationDoseAction {
  NotificationDoseAction._();

  static const actionId = 'meditime_dose_taken_v20';
  static const accountsKey = 'meditime_local_accounts_v2';
  static const sessionKey = 'meditime_local_session_v2';

  /// Hash used only to avoid putting a login email in notification payloads.
  /// Not a cryptographic authentication mechanism.
  static String accountMarker(String email) {
    var hash = 0x811c9dc5;
    for (final code in email.codeUnits) {
      hash = ((hash ^ code) * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16);
  }

  static String makePayload({
    required String email,
    required String date,
    required List<({String medicationId, String profileId, String time})> doses,
  }) => jsonEncode({
    'v': 20,
    'account': accountMarker(email),
    'date': date,
    'doses': doses.map((dose) => {
      'medicationId': dose.medicationId,
      'profileId': dose.profileId,
      'time': dose.time,
    }).toList(),
  });

  /// Pure transformation for regression tests. Returns the number of changed
  /// Taken records. An explicit Taken tap can correct an automatic Missed
  /// entry. Existing Taken and Skipped records remain unchanged.
  static ({Map<String, dynamic> accounts, int saved}) updateAccounts({
    required Map<String, dynamic> accounts,
    required String? activeEmail,
    required String? payload,
    String status = 'taken',
  }) {
    if ((status != 'taken' && status != 'skipped') ||
        activeEmail == null || payload == null || !accounts.containsKey(activeEmail)) {
      return (accounts: accounts, saved: 0);
    }
    Map<String, dynamic> event;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map) return (accounts: accounts, saved: 0);
      event = Map<String, dynamic>.from(decoded);
    } catch (_) {
      return (accounts: accounts, saved: 0);
    }
    if (event['v'] != 20 || event['account'] != accountMarker(activeEmail)) {
      return (accounts: accounts, saved: 0);
    }
    final date = event['date'];
    if (date is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
        DateTime.tryParse(date) == null || event['doses'] is! List) {
      return (accounts: accounts, saved: 0);
    }
    final accountValue = accounts[activeEmail];
    if (accountValue is! Map) return (accounts: accounts, saved: 0);
    final account = Map<String, dynamic>.from(accountValue);
    final dataValue = account['data'];
    if (dataValue is! Map) return (accounts: accounts, saved: 0);
    final data = Map<String, dynamic>.from(dataValue);
    final medications = (data['medications'] as List? ?? const [])
        .whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
    final records = List<dynamic>.from(data['doses'] as List? ?? const []);
    var saved = 0;
    for (final item in event['doses'] as List) {
      if (item is! Map) continue;
      final medId = item['medicationId'];
      final profileId = item['profileId'];
      final time = item['time'];
      if (medId is! String || profileId is! String || time is! String ||
          !RegExp(r'^\d{2}:\d{2}$').hasMatch(time)) continue;
      final med = medications.where((m) => m['id'] == medId &&
          m['profileId'] == profileId && m['archived'] != true).firstOrNull;
      if (med == null) continue;
      // One record per medication/date/time. A later explicit Taken tap
      // corrects a Missed entry without introducing a duplicate.
      final existingIndex = records.indexWhere((r) => r is Map &&
          r['medicationId'] == medId && r['date'] == date && r['time'] == time);
      if (existingIndex >= 0) {
        final existing = Map<String, dynamic>.from(records[existingIndex] as Map);
        if (existing['status'] == 'missed') {
          records[existingIndex] = {...existing, 'status': status,
            'recordedAt': DateTime.now().toIso8601String()};
          saved++;
        }
        continue;
      }
      records.add({
        'medicationId': medId,
        'profileId': profileId,
        'date': date,
        'time': time,
        'status': status,
        'medicationName': med['name']?.toString() ?? '',
        'medicationDosage': med['dosage']?.toString() ?? '',
        'recordedAt': DateTime.now().toIso8601String(),
      });
      saved++;
    }
    if (saved != 0) {
      data['doses'] = records;
      account['data'] = data;
      accounts[activeEmail] = account;
    }
    return (accounts: accounts, saved: saved);
  }

  /// IDs of the post-dose "Missed" notifications that must also be cancelled
  /// after the Taken action. Otherwise a stale Missed alert may arrive later.
  static List<int> missedNotificationIds(String? payload) {
    if (payload == null) return const [];
    try {
      final event = jsonDecode(payload);
      if (event is! Map || event['v'] != 20 || event['date'] is! String ||
          event['doses'] is! List) return const [];
      final date = event['date'] as String;
      final ids = <int>{};
      for (final dose in event['doses'] as List) {
        if (dose is! Map || dose['medicationId'] is! String ||
            dose['time'] is! String) continue;
        ids.add(notificationId(dose['medicationId'] as String, date,
            dose['time'] as String, 'Missed'));
      }
      return ids.toList();
    } catch (_) {
      return const [];
    }
  }

  static int notificationId(String medicationId, String date, String time,
      String status) {
    var hash = 0x811c9dc5;
    for (final code in '$medicationId|$date|$time|$status'.codeUnits) {
      hash = ((hash ^ code) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  /// Doses represented by the notification. The same validation is used for
  /// navigation so a notification from another signed-in account is ignored.
  static List<({String medicationId, String profileId, String time, String date})>
      reviewEntries(String? payload, String email) {
    if (payload == null) return const [];
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map || decoded['v'] != 20 ||
          decoded['account'] != accountMarker(email) ||
          decoded['date'] is! String || decoded['doses'] is! List) return const [];
      final date = decoded['date'] as String;
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
          DateTime.tryParse(date) == null) return const [];
      return [
        for (final d in decoded['doses'] as List)
          if (d is Map && d['medicationId'] is String &&
              d['profileId'] is String && d['time'] is String &&
              RegExp(r'^\d{2}:\d{2}$').hasMatch(d['time'] as String))
            (medicationId: d['medicationId'] as String,
             profileId: d['profileId'] as String,
             time: d['time'] as String, date: date),
      ];
    } catch (_) { return const []; }
  }

  // Legacy key name is retained so older Taken actions are reconciled after
  // upgrading the app. New Skipped actions use this same per-dose key.
  static String pendingKey(String email, String medicationId,
      String date, String time) =>
    'meditime_pending_taken_v21_${accountMarker(email)}_'
    '${notificationId(medicationId, date, time, 'Taken')}';

  /// Write one immutable action per medication/date/time rather than editing
  /// the full account blob from a separate Flutter background engine.
  /// This prevents the notification handler from overwriting an open editor.
  /// True if every dose in this alert already has a final status, including
  /// an action that has been durably queued by a different Flutter isolate.
  /// This lets a duplicate tap remove a resolved persistent notification
  /// without altering a previous Taken or Skipped decision.
  static Future<bool> areAllResolved(String? payload) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final email = prefs.getString(sessionKey);
    if (email == null) return false;
    final entries = reviewEntries(payload, email);
    if (entries.isEmpty) return false;
    try {
      final raw = prefs.getString(accountsKey);
      if (raw == null) return false;
      final accounts = jsonDecode(raw);
      if (accounts is! Map || accounts[email] is! Map) return false;
      final data = accounts[email]['data'];
      if (data is! Map) return false;
      final records = data['doses'] as List? ?? const [];
      return entries.every((entry) {
        if (prefs.containsKey(pendingKey(email, entry.medicationId,
            entry.date, entry.time))) return true;
        return records.any((r) => r is Map &&
            r['medicationId'] == entry.medicationId &&
            r['profileId'] == entry.profileId &&
            r['date'] == entry.date && r['time'] == entry.time &&
            (r['status'] == 'taken' || r['status'] == 'skipped'));
      });
    } catch (_) { return false; }
  }

  /// Unlike areAllResolved(), this checks the requested outcome. A stale
  /// Taken tap must never be treated as successful when Skip was committed
  /// first (and vice versa), even if Android delivered both notifications.
  static Future<bool> areAllResolvedAs(String? payload, String status) async {
    if (status != 'taken' && status != 'skipped') return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final email = prefs.getString(sessionKey);
    if (email == null) return false;
    final entries = reviewEntries(payload, email);
    if (entries.isEmpty) return false;
    try {
      final accounts = jsonDecode(prefs.getString(accountsKey) ?? '{}');
      if (accounts is! Map || accounts[email] is! Map) return false;
      final data = accounts[email]['data'];
      if (data is! Map) return false;
      final records = data['doses'] as List? ?? const [];
      return entries.every((entry) {
        final key = pendingKey(email, entry.medicationId, entry.date,
            entry.time);
        final queued = prefs.getString(key);
        if (queued != null) {
          try {
            final record = jsonDecode(queued);
            if (record is! Map || record['status'] != status ||
                record['medicationId'] != entry.medicationId ||
                record['profileId'] != entry.profileId ||
                record['date'] != entry.date ||
                record['time'] != entry.time) return false;
            return true;
          } catch (_) { return false; }
        }
        return records.any((r) => r is Map &&
            r['medicationId'] == entry.medicationId &&
            r['profileId'] == entry.profileId &&
            r['date'] == entry.date && r['time'] == entry.time &&
            r['status'] == status);
      });
    } catch (_) { return false; }
  }

  static Future<int> saveTaken(String? payload) =>
      _saveDecision(payload, 'taken');

  /// Dismiss alert deliberately means the person/pet skipped every dose in
  /// this grouped notification. It is NOT a silent notification dismissal.
  static Future<int> saveSkipped(String? payload) =>
      _saveDecision(payload, 'skipped');

  static Future<int> _saveDecision(String? payload, String status) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final email = prefs.getString(sessionKey);
    final raw = prefs.getString(accountsKey);
    if (raw == null || email == null) return 0;
    try {
      final entries = reviewEntries(payload, email);
      if (entries.isEmpty) return 0;
      final accounts = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final account = accounts[email];
      if (account is! Map || account['data'] is! Map) return 0;
      final data = Map<String, dynamic>.from(account['data'] as Map);
      final meds = (data['medications'] as List? ?? const [])
          .whereType<Map>().toList();
      final recorded = (data['doses'] as List? ?? const [])
          .whereType<Map>().toList();
      var saved = 0;
      for (final entry in entries) {
        final med = meds.where((m) => m['id'] == entry.medicationId &&
          m['profileId'] == entry.profileId && m['archived'] != true)
          .firstOrNull;
        if (med == null) continue;
        // An explicit decision can correct an automatically Missed dose.
        // Never overwrite a deliberate Taken or Skipped dose.
        if (recorded.any((r) => r['medicationId'] == entry.medicationId &&
            r['date'] == entry.date && r['time'] == entry.time &&
            r['status'] != 'missed')) continue;
        final key = pendingKey(email, entry.medicationId, entry.date, entry.time);
        if (prefs.containsKey(key)) continue;
        final ok = await prefs.setString(key, jsonEncode({
          'medicationId': entry.medicationId, 'profileId': entry.profileId,
          'date': entry.date, 'time': entry.time, 'status': status,
          'medicationName': med['name']?.toString() ?? '',
          'medicationDosage': med['dosage']?.toString() ?? '',
          'recordedAt': DateTime.now().toIso8601String(),
        }));
        if (ok) saved++;
      }
      return saved;
    } catch (_) { return 0; }
  }
}
