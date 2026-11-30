import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/models.dart';
import 'package:meditime/notification_dose_action.dart';
import 'package:meditime/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<({MediStore store, String payload})> createSingle() async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    expect(store.signUp(name: 'Owner', address: 'one@example.test',
        password: 'testPassword123'), isNull);
    store.addProfile(CareProfile(id: 'person', name: 'Patient',
        kind: ProfileKind.person));
    store.saveMedication(Medication(id: 'single', profileId: 'person',
        name: 'One medicine', dosage: '1 tablet', times: ['20:00']));
    await store.flushRecords();
    return (store: store, payload: NotificationDoseAction.makePayload(
      email: store.email, date: '2026-11-21', doses: [
        (medicationId: 'single', profileId: 'person', time: '20:00'),
      ],
    ));
  }

  test('One due medicine: Taken persists after app reload', () async {
    final data = await createSingle();
    expect(NotificationDoseAction.reviewEntries(data.payload, data.store.email), hasLength(1));
    expect(await NotificationDoseAction.saveTaken(data.payload), 1);
    expect(await NotificationDoseAction.areAllResolved(data.payload), isTrue);
    await data.store.reloadNotificationHistory();
    expect(data.store.doses, hasLength(1));
    expect(data.store.doses.single.status, DoseStatus.taken);
    expect(await NotificationDoseAction.saveTaken(data.payload), 0);
  });

  test('One due medicine: Skip persists after app reload', () async {
    final data = await createSingle();
    expect(await NotificationDoseAction.saveSkipped(data.payload), 1);
    await data.store.reloadNotificationHistory();
    expect(data.store.doses, hasLength(1));
    expect(data.store.doses.single.status, DoseStatus.skipped);
    expect(await NotificationDoseAction.saveSkipped(data.payload), 0);
  });

  test('One due medicine: skipped dose cannot accidentally change to Taken', () async {
    final data = await createSingle();
    expect(await NotificationDoseAction.saveSkipped(data.payload), 1);
    expect(await NotificationDoseAction.saveTaken(data.payload), 0);
    await data.store.reloadNotificationHistory();
    expect(data.store.doses.single.status, DoseStatus.skipped);
  });

  test('One due medicine: no decision is saved to another account', () async {
    final data = await createSingle();
    data.store.logout();
    expect(data.store.signUp(name: 'Other', address: 'other@example.test',
        password: 'testPassword123'), isNull);
    await data.store.flushRecords();
    expect(await NotificationDoseAction.saveTaken(data.payload), 0);
    expect(await NotificationDoseAction.saveSkipped(data.payload), 0);
  });
}
