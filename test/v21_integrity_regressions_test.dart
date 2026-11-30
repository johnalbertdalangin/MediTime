import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/store.dart';
import 'package:meditime/models.dart';
import 'package:meditime/notification_dose_action.dart';
import 'package:meditime/flows.dart';
import 'package:meditime/scope.dart';
import 'package:meditime/theme.dart';

Future<MediStore> createCareStore() async {
  SharedPreferences.setMockInitialValues({});
  final store = await MediStore.load();
  expect(store.signUp(name: 'Backup Tester', address: 'backup@example.com',
    password: 'SamplePass123'), isNull);
  store.addProfile(CareProfile(id: 'person-a', name: 'Person A',
    kind: ProfileKind.person));
  store.addProfile(CareProfile(id: 'person-b', name: 'Person B',
    kind: ProfileKind.person));
  store.saveMedication(Medication(id: 'multi', profileId: 'person-a',
    name: 'Old label', dosage: '100 mg', times: ['08:00', '20:00'],
    startDate: '2026-11-20',
    scheduleUpdatedAt: '2026-11-20T07:00:00'));
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('changing medication preserves recorded historical name and dosage', () async {
    final store = await createCareStore();
    final date = DateTime(2026, 11, 20);
    store.recordDose('multi', '08:00', date, DoseStatus.taken);
    store.saveMedication(Medication(id: 'multi', profileId: 'person-a',
      name: 'New label', dosage: '200 mg', times: ['08:00', '20:00'],
      startDate: '2026-11-20'));
    final historical = store.logsFor('person-a').single;
    expect(historical.medicationName, 'Old label');
    expect(historical.medicationDosage, '100 mg');
    store.recordDose('multi', '08:00', date, DoseStatus.skipped);
    expect(store.logsFor('person-a').single.medicationName, 'Old label');
    expect(store.logsFor('person-a').single.status, DoseStatus.skipped);
  });

  test('moving medication does not steal a previous patient record', () async {
    final store = await createCareStore();
    store.recordDose('multi', '08:00', DateTime(2026, 11, 20), DoseStatus.taken);
    store.saveMedication(Medication(id: 'multi', profileId: 'person-b',
      name: 'Old label', dosage: '100 mg', times: ['08:00', '20:00']));
    expect(store.logsFor('person-a').length, 1);
    expect(store.logsFor('person-b'), isEmpty);
    expect(store.med('multi'), isNull);
    final newMed = store.medicationFor('person-b').single;
    expect(newMed.id, isNot('multi'));
    store.recordDose(newMed.id, '08:00', DateTime(2026, 11, 20), DoseStatus.taken);
    expect(store.logsFor('person-a').length, 1);
    expect(store.logsFor('person-b').length, 1);
  });

  test('historical deleted-medication record can be corrected', () async {
    final store = await createCareStore();
    final date = DateTime(2026, 11, 20);
    store.recordDose('multi', '20:00', date, DoseStatus.missed);
    store.deleteMedication('multi');
    expect(store.med('multi'), isNull);
    store.recordDose('multi', '20:00', date, DoseStatus.taken);
    expect(store.logsFor('person-a').single.status, DoseStatus.taken);
    expect(store.logsFor('person-a').single.medicationName, 'Old label');
  });

  test('due doses are reconciled to Missed once, and manual entries win', () async {
    final store = await createCareStore();
    final at = DateTime(2026, 11, 20, 10, 0);
    final added = await store.reconcileMissedDoses(at: at);
    expect(added, 1); // 08:00 overdue; 20:00 is still in the future
    expect(store.statusOf('multi', '08:00', at)?.status, DoseStatus.missed);
    expect(await store.reconcileMissedDoses(at: at), 0);
    store.recordDose('multi', '08:00', at, DoseStatus.taken);
    expect(await store.reconcileMissedDoses(
      at: at.add(const Duration(minutes: 10))), 0);
    expect(store.statusOf('multi', '08:00', at)?.status, DoseStatus.taken);
  });

  test('background Taken mailbox merges without overwriting newer medicine edits', () async {
    final store = await createCareStore();
    final prefs = await SharedPreferences.getInstance();
    final key = NotificationDoseAction.pendingKey(store.email,
      'multi', '2026-11-20', '08:00');
    await prefs.setString(key, jsonEncode({
      'medicationId': 'multi', 'profileId': 'person-a',
      'date': '2026-11-20', 'time': '08:00', 'status': 'taken',
      'medicationName': 'Old label', 'medicationDosage': '100 mg',
    }));
    store.saveMedication(Medication(id: 'multi', profileId: 'person-a',
      name: 'Updated', dosage: '200 mg', times: ['08:00', '20:00']));
    expect(await store.reloadNotificationHistory(), isTrue);
    expect(store.med('multi')!.name, 'Updated');
    expect(store.logsFor('person-a').single.medicationName, 'Old label');
    expect(prefs.containsKey(key), isFalse);
  });

  test('backup/restore roundtrip and wrong account validation', () async {
    final store = await createCareStore();
    store.recordDose('multi', '08:00', DateTime(2026, 11, 20), DoseStatus.taken);
    final backup = store.exportBackupJson();
    store.deleteMedication('multi');
    expect(store.med('multi'), isNull);
    expect(store.restoreBackupJson(backup), isNull);
    expect(store.med('multi')?.times, ['08:00', '20:00']);
    expect(store.logsFor('person-a').single.status, DoseStatus.taken);
    final wrong = jsonDecode(backup) as Map<String, dynamic>;
    wrong['email'] = 'other@example.com';
    expect(store.restoreBackupJson(jsonEncode(wrong)), contains('different account'));
    expect(store.med('multi'), isNotNull);
  });

  testWidgets('medication editor preserves existing multiple daily times', (tester) async {
    final store = await createCareStore();
    await tester.pumpWidget(StoreScope(store: store,
      child: MaterialApp(theme: MT.theme,
        home: const MedicationFormPage(medicationId: 'multi'))));
    await tester.pumpAndSettle();
    expect(find.text('Add another daily time'), findsOneWidget);
    expect(find.text('8:00 PM'), findsWidgets);
    await tester.ensureVisible(find.text('Save medication'));
    await tester.tap(find.text('Save medication'));
    await tester.pumpAndSettle();
    expect(store.med('multi')?.times, ['08:00', '20:00']);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
