import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/models.dart';
import 'package:meditime/notification_dose_action.dart';
import 'package:meditime/reminder_notifications.dart';
import 'package:meditime/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<({MediStore store, String one, String both, DateTime when})>
      fixture() async {
    SharedPreferences.setMockInitialValues({});
    final s = await MediStore.load();
    expect(s.signUp(name: 'Owner', address: 'test@example.test',
      password: 'strongPassword123'), isNull);
    s.addProfile(CareProfile(id: 'human', name: 'Patient',
      kind: ProfileKind.person));
    s.addProfile(CareProfile(id: 'pet', name: 'Buddy',
      kind: ProfileKind.pet));
    final when = DateTime.now().add(const Duration(days: 2));
    final day = dateKey(when);
    s.saveMedication(Medication(id: 'm-one', profileId: 'human',
      name: 'Tablet', dosage: '1 tablet', times: ['09:00'],
      startDate: day, endDate: day));
    s.saveMedication(Medication(id: 'm-two', profileId: 'pet',
      name: 'Drops', dosage: '2 drops', times: ['09:00'],
      startDate: day, endDate: day));
    await s.flushRecords();
    final one = NotificationDoseAction.makePayload(email: s.email,
      date: day, doses: [
        (medicationId: 'm-one', profileId: 'human', time: '09:00'),
      ]);
    final both = NotificationDoseAction.makePayload(email: s.email,
      date: day, doses: [
        (medicationId: 'm-one', profileId: 'human', time: '09:00'),
        (medicationId: 'm-two', profileId: 'pet', time: '09:00'),
      ]);
    return (store: s, one: one, both: both, when: when);
  }

  for (final decision in [DoseStatus.taken, DoseStatus.skipped]) {
    test('Visible $decision saves a single dose and survives restart', () async {
      final f = await fixture();
      expect(await ReminderNotifications.recordVisibleDecision(
        store: f.store, payload: f.one, status: decision), isTrue);
      expect(f.store.statusOf('m-one', '09:00', f.when)?.status, decision);
      final reopened = await MediStore.load();
      expect(reopened.statusOf('m-one', '09:00', f.when)?.status, decision);
      expect(reopened.statusOf('m-two', '09:00', f.when), isNull);
    });

    test('Visible $decision saves both person and pet in one group', () async {
      final f = await fixture();
      expect(await ReminderNotifications.recordVisibleDecision(
        store: f.store, payload: f.both, status: decision), isTrue);
      final reopened = await MediStore.load();
      expect(reopened.logsFor('human').single.status, decision);
      expect(reopened.logsFor('pet').single.status, decision);
      expect(reopened.doses, hasLength(2));
    });
  }

  test('Skip cannot change a previously saved Taken decision', () async {
    final f = await fixture();
    expect(await ReminderNotifications.recordVisibleDecision(
      store: f.store, payload: f.one, status: DoseStatus.taken), isTrue);
    expect(await ReminderNotifications.recordVisibleDecision(
      store: f.store, payload: f.one, status: DoseStatus.skipped), isFalse);
    final reopened = await MediStore.load();
    expect(reopened.statusOf('m-one', '09:00', f.when)?.status, DoseStatus.taken);
  });

  test('Taken cannot change a previously saved Skip decision', () async {
    final f = await fixture();
    expect(await ReminderNotifications.recordVisibleDecision(
      store: f.store, payload: f.one, status: DoseStatus.skipped), isTrue);
    expect(await ReminderNotifications.recordVisibleDecision(
      store: f.store, payload: f.one, status: DoseStatus.taken), isFalse);
    final reopened = await MediStore.load();
    expect(reopened.statusOf('m-one', '09:00', f.when)?.status, DoseStatus.skipped);
  });

  test('Partial grouped decision cannot be acknowledged as full success', () async {
    final f = await fixture();
    final invalid = NotificationDoseAction.makePayload(email: f.store.email,
      date: dateKey(f.when), doses: [
        (medicationId: 'm-one', profileId: 'human', time: '09:00'),
        (medicationId: 'missing', profileId: 'pet', time: '09:00'),
      ]);
    expect(await ReminderNotifications.recordVisibleDecision(
      store: f.store, payload: invalid, status: DoseStatus.taken), isFalse);
    expect(await NotificationDoseAction.areAllResolved(invalid), isFalse);
  });

  test('A queued Skip must not acknowledge a stale Taken tap', () async {
    final f = await fixture();
    expect(await NotificationDoseAction.saveSkipped(f.one), 1);
    expect(await NotificationDoseAction.areAllResolvedAs(f.one, 'taken'), isFalse);
    expect(await NotificationDoseAction.areAllResolvedAs(f.one, 'skipped'), isTrue);
    expect(await NotificationDoseAction.saveTaken(f.one), 0);
    await f.store.reloadNotificationHistory();
    expect(f.store.statusOf('m-one', '09:00', f.when)?.status,
        DoseStatus.skipped);
  });

  test('A queued Taken must not acknowledge a stale Skip tap', () async {
    final f = await fixture();
    expect(await NotificationDoseAction.saveTaken(f.one), 1);
    expect(await NotificationDoseAction.areAllResolvedAs(f.one, 'skipped'), isFalse);
    expect(await NotificationDoseAction.areAllResolvedAs(f.one, 'taken'), isTrue);
    expect(await NotificationDoseAction.saveSkipped(f.one), 0);
    await f.store.reloadNotificationHistory();
    expect(f.store.statusOf('m-one', '09:00', f.when)?.status,
        DoseStatus.taken);
  });

  test('Another local account cannot save the old account alarm', () async {
    final f = await fixture();
    f.store.logout();
    expect(f.store.signUp(name: 'New', address: 'new@example.test',
        password: 'strongPassword123'), isNull);
    await f.store.flushRecords();
    expect(await ReminderNotifications.recordVisibleDecision(
      store: f.store, payload: f.one, status: DoseStatus.taken), isFalse);
  });
}
