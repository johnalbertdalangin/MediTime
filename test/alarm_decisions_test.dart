import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/models.dart';
import 'package:meditime/store.dart';
import 'package:meditime/notification_dose_action.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<({MediStore store, String payload})> setup() async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    expect(store.signUp(name: 'Example', address: 'example@demo.test',
        password: 'safeTestPassword123'), isNull);
    store.addProfile(CareProfile(id: 'human', name: 'Human',
        kind: ProfileKind.person));
    store.addProfile(CareProfile(id: 'pet', name: 'Pet',
        kind: ProfileKind.pet));
    store.saveMedication(Medication(id: 'a', profileId: 'human',
        name: 'Sample tablet', dosage: '1', times: ['20:00']));
    store.saveMedication(Medication(id: 'b', profileId: 'pet',
        name: 'Sample pet tablet', dosage: '1', times: ['20:00']));
    await store.flushRecords();
    final payload = NotificationDoseAction.makePayload(
      email: store.email, date: '2026-11-21', doses: [
        (medicationId: 'a', profileId: 'human', time: '20:00'),
        (medicationId: 'b', profileId: 'pet', time: '20:00'),
      ]);
    return (store: store, payload: payload);
  }

  test('Mark all taken records all grouped doses in History', () async {
    final s = await setup();
    expect(await NotificationDoseAction.saveTaken(s.payload), 2);
    expect(await NotificationDoseAction.saveTaken(s.payload), 0);
    await s.store.reloadNotificationHistory();
    expect(s.store.doses.length, 2);
    expect(s.store.doses.every((r) => r.status == DoseStatus.taken), true);
    expect(s.store.doses.map((r) => r.profileId).toSet(), {'human', 'pet'});
  });

  test('resolved Taken actions can be safely replayed after process restart', () async {
    final s = await setup();
    expect(await NotificationDoseAction.areAllResolved(s.payload), false);
    expect(await NotificationDoseAction.saveTaken(s.payload), 2);
    expect(await NotificationDoseAction.areAllResolved(s.payload), true);
    await s.store.reloadNotificationHistory();
    expect(await NotificationDoseAction.areAllResolved(s.payload), true);
    expect(await NotificationDoseAction.saveTaken(s.payload), 0);
    expect(s.store.doses.length, 2);
  });

  test('Skip all doses records Skipped for every scheduled dose', () async {
    final s = await setup();
    expect(await NotificationDoseAction.saveSkipped(s.payload), 2);
    expect(await NotificationDoseAction.saveSkipped(s.payload), 0);
    await s.store.reloadNotificationHistory();
    expect(s.store.doses.length, 2);
    expect(s.store.doses.every((r) => r.status == DoseStatus.skipped), true);
    expect(s.store.doses.map((r) => r.profileId).toSet(), {'human', 'pet'});
  });

  test('Skipping can correct Missed but must not overwrite Taken', () async {
    final s = await setup();
    final date = DateTime(2026, 11, 21);
    s.store.recordDose('a', '20:00', date, DoseStatus.taken);
    s.store.recordDose('b', '20:00', date, DoseStatus.missed);
    await s.store.flushRecords();
    expect(await NotificationDoseAction.saveSkipped(s.payload), 1);
    await s.store.reloadNotificationHistory();
    expect(s.store.statusOf('a', '20:00', date)?.status, DoseStatus.taken);
    expect(s.store.statusOf('b', '20:00', date)?.status, DoseStatus.skipped);
  });

  test('An alert from a different account cannot change dose history', () async {
    final s = await setup();
    s.store.logout();
    expect(s.store.signUp(name: 'Someone else', address: 'other@demo.test',
        password: 'safeTestPassword123'), isNull);
    await s.store.flushRecords();
    expect(await NotificationDoseAction.saveSkipped(s.payload), 0);
    await s.store.reloadNotificationHistory();
    expect(s.store.doses, isEmpty);
  });
}
