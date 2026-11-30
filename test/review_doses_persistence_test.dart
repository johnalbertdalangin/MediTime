import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/notification_dose_action.dart';
import 'package:meditime/reminder_notifications.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Review Doses notification payload survives preference reload', () async {
    SharedPreferences.setMockInitialValues({});
    final payload = NotificationDoseAction.makePayload(
      email: 'caregiver@example.com', date: '2026-11-20',
      doses: [(medicationId: 'medicine', profileId: 'human', time: '20:00')],
    );

    await ReminderNotifications.rememberReviewPayload(payload);
    expect(await ReminderNotifications.peekPendingReview(), payload);
    // Incorrect acknowledgement must not discard a valid pending review.
    await ReminderNotifications.clearPendingReview('another notification');
    expect(await ReminderNotifications.peekPendingReview(), payload);
    await ReminderNotifications.clearPendingReview(payload);
    expect(await ReminderNotifications.peekPendingReview(), isNull);
  });

  test('Rejects invalid payloads rather than navigating to the wrong account', () async {
    SharedPreferences.setMockInitialValues({});
    await ReminderNotifications.rememberReviewPayload('this is not JSON');
    expect(await ReminderNotifications.peekPendingReview(), isNull);
    await ReminderNotifications.rememberReviewPayload('{}');
    expect(await ReminderNotifications.peekPendingReview(), isNull);
  });
}
