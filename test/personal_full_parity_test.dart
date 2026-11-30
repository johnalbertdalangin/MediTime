import 'package:flutter_test/flutter_test.dart';
import 'package:meditime/edition.dart';
import 'package:meditime/reminder_notifications.dart';
import 'package:meditime/notification_dose_action.dart';
import 'package:meditime/models.dart';

void main() {
  test('Personal keeps grouped notification actions without demo entry', () {
    expect(kMediTimeDemoEdition, isFalse);
    expect(ReminderNotifications.dismissActionId, isNotEmpty);
    expect(ReminderNotifications.stopSoundActionId, isNotEmpty);
    expect(NotificationDoseAction.actionId, isNotEmpty);
    expect(DoseStatus.values.map((s) => s.name).toSet(),
      containsAll(<String>['taken', 'missed', 'skipped']));
  });
}
