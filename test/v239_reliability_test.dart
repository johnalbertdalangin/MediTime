import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/models.dart';
import 'package:meditime/notification_dose_action.dart';
import 'package:meditime/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<({MediStore store, String payload})> sample() async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    expect(store.signUp(name: 'Test owner', address: 'owner@example.test',
        password: 'testingPass123'), isNull);
    store.addProfile(CareProfile(id: 'person', name: 'Alex',
        kind: ProfileKind.person));
    store.addProfile(CareProfile(id: 'pet', name: 'Buddy',
        kind: ProfileKind.pet, ownerProfileId: 'person'));
    store.saveMedication(Medication(id: 'm1', profileId: 'person',
        name: 'Original pill', dosage: '1 tablet', times: ['20:00']));
    store.saveMedication(Medication(id: 'm2', profileId: 'pet',
        name: 'Pet tablet', dosage: '2 tablets', times: ['20:00']));
    await store.flushRecords();
    return (store: store, payload: NotificationDoseAction.makePayload(
      email: store.email, date: '2026-11-21', doses: [
        (medicationId: 'm1', profileId: 'person', time: '20:00'),
        (medicationId: 'm2', profileId: 'pet', time: '20:00'),
      ],
    ));
  }

  test('Mark all taken persists two separate owner records and action times', () async {
    final data = await sample();
    expect(await NotificationDoseAction.saveTaken(data.payload), 2);
    expect(await NotificationDoseAction.saveTaken(data.payload), 0);
    expect(await data.store.reloadNotificationHistory(), isTrue);
    expect(data.store.doses, hasLength(2));
    expect(data.store.doses.map((r) => r.profileId).toSet(), {'person', 'pet'});
    expect(data.store.doses.every((r) => r.status == DoseStatus.taken), isTrue);
    expect(data.store.doses.every((r) => r.recordedAt.isNotEmpty), isTrue);
  });

  test('Skip all doses persists and preserves an existing Taken decision', () async {
    final data = await sample();
    final date = DateTime(2026, 11, 21);
    data.store.recordDose('m1', '20:00', date, DoseStatus.taken);
    data.store.recordDose('m2', '20:00', date, DoseStatus.missed);
    await data.store.flushRecords();
    expect(await NotificationDoseAction.saveSkipped(data.payload), 1);
    expect(await data.store.reloadNotificationHistory(), isTrue);
    expect(data.store.statusOf('m1', '20:00', date)!.status, DoseStatus.taken);
    expect(data.store.statusOf('m2', '20:00', date)!.status, DoseStatus.skipped);
    expect(await NotificationDoseAction.saveSkipped(data.payload), 0);
  });

  test('Unknown account notifications never modify another account', () async {
    final data = await sample();
    data.store.logout();
    expect(data.store.signUp(name: 'Other owner', address: 'other@example.test',
        password: 'testingPass123'), isNull);
    await data.store.flushRecords();
    expect(await NotificationDoseAction.saveTaken(data.payload), 0);
    expect(data.store.doses, isEmpty);
  });

  test('dose index updates when medication history is changed', () async {
    final data = await sample();
    final date = DateTime(2026, 11, 21);
    expect(data.store.statusOf('m1', '20:00', date), isNull);
    data.store.recordDose('m1', '20:00', date, DoseStatus.taken);
    expect(data.store.statusOf('m1', '20:00', date)?.status, DoseStatus.taken);
    data.store.recordDose('m1', '20:00', date, DoseStatus.skipped);
    expect(data.store.statusOf('m1', '20:00', date)?.status, DoseStatus.skipped);
    expect(data.store.logsFor('person'), hasLength(1));
  });

  test('backup prompt timestamp is saved and restored', () async {
    final data = await sample();
    expect(data.store.backupDue, isTrue);
    data.store.backupExported();
    await data.store.flushRecords();
    expect(data.store.backupDue, isFalse);
    final reload = await MediStore.load();
    expect(reload.backupDue, isFalse);
    expect(reload.lastBackupAt, isNotNull);
  });
}
