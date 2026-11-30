import 'package:flutter_test/flutter_test.dart';
import 'package:meditime/due_alarm_summary.dart';
import 'package:meditime/models.dart';
import 'package:meditime/notification_dose_action.dart';

void main() {
  final human = CareProfile(id: 'h1', name: 'Alex', kind: ProfileKind.person);
  final pet = CareProfile(id: 'p1', name: 'Buddy', kind: ProfileKind.pet);
  final humanMedicine = Medication(id: 'med-1', profileId: 'h1',
      name: 'Vitamin D', dosage: '1 capsule', times: ['20:00']);
  final petMedicine = Medication(id: 'med-2', profileId: 'p1',
      name: 'Vet medicine', dosage: '1 tablet', times: ['20:00']);

  final account = {
    'caregiver@example.com': {
      'displayName': 'Caregiver',
      'data': {
        'profiles': [human.toJson(), pet.toJson()],
        'medications': [humanMedicine.toJson(), petMedicine.toJson()],
        'doses': <dynamic>[],
      },
    },
    'other@example.com': {
      'data': {'medications': <dynamic>[], 'doses': <dynamic>[]},
    },
  };

  test('same-time person+pet alarm shows distinct profile and dose counts', () {
    final summary = DueAlarmSummary.build(
      time: '20:00', showProfileNames: true, showMedicationNames: true,
      entries: [
        (profile: human, medication: humanMedicine),
        (profile: pet, medication: petMedicine),
      ],
    );
    expect(summary.profiles, 2);
    expect(summary.title, contains('1 person and 1 pet'));
    expect(summary.body, contains('2 profiles, 2 doses'));
    expect(summary.body, contains('Alex: Vitamin D'));
    expect(summary.body, contains('Buddy: Vet medicine'));
    expect(summary.actionLabel, 'Mark all taken');
  });

  test('same person with two doses is counted as ONE profile', () {
    final second = Medication(id: 'med-3', profileId: 'h1',
        name: 'Tablet B', dosage: '1 tablet', times: ['20:00']);
    final summary = DueAlarmSummary.build(
      time: '20:00', showProfileNames: false, showMedicationNames: false,
      entries: [
        (profile: human, medication: humanMedicine),
        (profile: human, medication: second),
      ],
    );
    expect(summary.profiles, 1);
    expect(summary.body, contains('1 profile, 2 doses'));
    expect(summary.body, isNot(contains('Alex')));
    expect(summary.body, isNot(contains('Vitamin D')));
    expect(summary.actionLabel, 'Mark all taken');
  });

  test('single-dose alarm offers Mark all taken', () {
    final summary = DueAlarmSummary.build(
      time: '20:00', showProfileNames: true, showMedicationNames: true,
      entries: [(profile: human, medication: humanMedicine)],
    );
    expect(summary.actionLabel, 'Mark all taken');
  });

  test('taken action saves both scheduled doses to the correct account', () {
    final payload = NotificationDoseAction.makePayload(
      email: 'caregiver@example.com', date: '2026-11-20',
      doses: [
        (medicationId: 'med-1', profileId: 'h1', time: '20:00'),
        (medicationId: 'med-2', profileId: 'p1', time: '20:00'),
      ],
    );
    final result = NotificationDoseAction.updateAccounts(
      accounts: Map<String, dynamic>.from(account),
      activeEmail: 'caregiver@example.com', payload: payload,
    );
    expect(result.saved, 2);
    final records = (result.accounts['caregiver@example.com'] as Map)['data']['doses'] as List;
    expect(records.length, 2);
    expect(records.map((record) => record['status']), everyElement('taken'));
    expect(records.map((record) => record['profileId']), containsAll(['h1', 'p1']));
    final other = (result.accounts['other@example.com'] as Map)['data']['doses'] as List;
    expect(other, isEmpty);
    expect(NotificationDoseAction.missedNotificationIds(payload).length, 2);
  });

  test('duplicate action is idempotent and does not override skipped', () {
    final payload = NotificationDoseAction.makePayload(
      email: 'caregiver@example.com', date: '2026-11-20',
      doses: [(medicationId: 'med-1', profileId: 'h1', time: '20:00')],
    );
    final once = NotificationDoseAction.updateAccounts(
      accounts: Map<String, dynamic>.from(account),
      activeEmail: 'caregiver@example.com', payload: payload,
    );
    final twice = NotificationDoseAction.updateAccounts(
      accounts: once.accounts, activeEmail: 'caregiver@example.com',
      payload: payload,
    );
    expect(once.saved, 1);
    expect(twice.saved, 0);
    final dose = ((twice.accounts['caregiver@example.com'] as Map)['data']['doses'] as List).single;
    dose['status'] = 'skipped';
    final third = NotificationDoseAction.updateAccounts(
      accounts: twice.accounts, activeEmail: 'caregiver@example.com',
      payload: payload,
    );
    expect(third.saved, 0);
    final saved = ((third.accounts['caregiver@example.com'] as Map)['data']['doses'] as List).single;
    expect(saved['status'], 'skipped');
  });

  test('a notification from another account cannot write this account', () {
    final payload = NotificationDoseAction.makePayload(
      email: 'caregiver@example.com', date: '2026-11-20',
      doses: [(medicationId: 'med-1', profileId: 'h1', time: '20:00')],
    );
    final changed = NotificationDoseAction.updateAccounts(
      accounts: Map<String, dynamic>.from(account),
      activeEmail: 'other@example.com', payload: payload,
    );
    expect(changed.saved, 0);
  });
}
