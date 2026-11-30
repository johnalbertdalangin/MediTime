import 'package:flutter_test/flutter_test.dart';
import 'package:meditime/notification_dose_action.dart';

void main() {
  test('Review doses payload includes the correct scheduled medications', () {
    final payload = NotificationDoseAction.makePayload(
      email: 'caregiver@example.com',
      date: '2026-11-20',
      doses: [
        (medicationId: 'm1', profileId: 'human1', time: '20:00'),
        (medicationId: 'm2', profileId: 'pet1', time: '20:00'),
      ],
    );
    final entries = NotificationDoseAction.reviewEntries(
      payload, 'caregiver@example.com');
    expect(entries, hasLength(2));
    expect(entries.map((dose) => dose.profileId),
        containsAll(['human1', 'pet1']));
    expect(entries.map((dose) => dose.medicationId),
        containsAll(['m1', 'm2']));
    expect(NotificationDoseAction.reviewEntries(
        payload, 'someoneelse@example.com'), isEmpty);
  });
}
