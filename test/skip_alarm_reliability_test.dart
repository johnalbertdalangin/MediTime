import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/models.dart';
import 'package:meditime/notification_dose_action.dart';
import 'package:meditime/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<({MediStore store, String payload})> createAccount() async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    expect(store.signUp(name: 'Owner', address: 'skip@example.test',
        password: 'securePassword123'), isNull);
    store.addProfile(CareProfile(id: 'human', name: 'Patient',
        kind: ProfileKind.person));
    store.addProfile(CareProfile(id: 'pet', name: 'Buddy',
        kind: ProfileKind.pet));
    // Future-only fixtures prevent automatic missed-dose catch-up from
    // creating unrelated historical entries during a restart test.
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final dayKey = dateKey(tomorrow);
    store.saveMedication(Medication(id: 'one', profileId: 'human',
        name: 'Medicine A', dosage: '1 tablet', times: ['09:00'],
        startDate: dayKey, endDate: dayKey));
    store.saveMedication(Medication(id: 'two', profileId: 'pet',
        name: 'Medicine B', dosage: '2 drops', times: ['09:00'],
        startDate: dayKey, endDate: dayKey));
    await store.flushRecords();
    return (store: store, payload: NotificationDoseAction.makePayload(
      email: store.email, date: dayKey, doses: [
        (medicationId: 'one', profileId: 'human', time: '09:00'),
      ],
    ));
  }

  test('Skip one dose survives app restart and does not change another dose', () async {
    final data = await createAccount();
    expect(await NotificationDoseAction.saveSkipped(data.payload), 1);
    final restarted = await MediStore.load();
    expect(restarted.logsFor('human').single.status, DoseStatus.skipped);
    expect(restarted.logsFor('pet'), isEmpty);
    await restarted.flushRecords();
    final reopened = await MediStore.load();
    expect(reopened.logsFor('human').single.status, DoseStatus.skipped);
  });

  test('Skip overrides an automatic Missed record, never a Taken record', () async {
    final data = await createAccount();
    final date = DateTime.now().add(const Duration(days: 1));
    data.store.recordDose('one', '09:00', date, DoseStatus.missed);
    await data.store.flushRecords();
    expect(await NotificationDoseAction.saveSkipped(data.payload), 1);
    await data.store.reloadNotificationHistory();
    expect(data.store.logsFor('human').single.status, DoseStatus.skipped);
    expect(await NotificationDoseAction.saveTaken(data.payload), 0);
    await data.store.flushRecords();
    final restarted = await MediStore.load();
    expect(restarted.logsFor('human').single.status, DoseStatus.skipped);
  });

  test('Skip does not overwrite a deliberate Taken decision', () async {
    final data = await createAccount();
    final date = DateTime.now().add(const Duration(days: 1));
    data.store.recordDose('one', '09:00', date, DoseStatus.taken);
    await data.store.flushRecords();
    expect(await NotificationDoseAction.saveSkipped(data.payload), 0);
    await data.store.reloadNotificationHistory();
    expect(data.store.logsFor('human').single.status, DoseStatus.taken);
  });

  test('A second Skip is idempotent, including after history sync', () async {
    final data = await createAccount();
    expect(await NotificationDoseAction.saveSkipped(data.payload), 1);
    expect(await NotificationDoseAction.saveSkipped(data.payload), 0);
    expect(await NotificationDoseAction.areAllResolved(data.payload), isTrue);
    await data.store.reloadNotificationHistory();
    expect(await NotificationDoseAction.saveSkipped(data.payload), 0);
    expect(data.store.logsFor('human'), hasLength(1));
  });

  test('Grouped Skip saves every human/pet dose with correct profile', () async {
    final data = await createAccount();
    final grouped = NotificationDoseAction.makePayload(
      email: data.store.email, date: dateKey(DateTime.now().add(const Duration(days: 1))), doses: [
        (medicationId: 'one', profileId: 'human', time: '09:00'),
        (medicationId: 'two', profileId: 'pet', time: '09:00'),
      ],
    );
    expect(await NotificationDoseAction.saveSkipped(grouped), 2);
    await data.store.reloadNotificationHistory();
    expect(data.store.logsFor('human').single.status, DoseStatus.skipped);
    expect(data.store.logsFor('pet').single.status, DoseStatus.skipped);
    expect(NotificationDoseAction.missedNotificationIds(grouped), hasLength(2));
  });

  test('A notification for another account cannot skip this account', () async {
    final data = await createAccount();
    data.store.logout();
    expect(data.store.signUp(name: 'Other', address: 'other@example.test',
        password: 'securePassword123'), isNull);
    await data.store.flushRecords();
    expect(await NotificationDoseAction.saveSkipped(data.payload), 0);
  });
}
