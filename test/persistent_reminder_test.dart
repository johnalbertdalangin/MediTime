import 'package:flutter_test/flutter_test.dart';
import 'package:meditime/reminder_visibility.dart';

void main() {
  final now = DateTime(2026, 11, 21, 9, 0);

  test('due alarm stays eligible after firing while not recorded', () {
    expect(DueAlarmVisibility.isRecentlyDue(
        now: now, due: now.subtract(const Duration(minutes: 2)),
        isRecorded: false), isTrue);
    expect(DueAlarmVisibility.isRecentlyDue(
        now: now, due: now.subtract(const Duration(minutes: 2)),
        isRecorded: true), isFalse);
  });

  test('future alarms and alarms older than 24 hours are not retained', () {
    expect(DueAlarmVisibility.isRecentlyDue(
        now: now, due: now.add(const Duration(minutes: 1)),
        isRecorded: false), isFalse);
    expect(DueAlarmVisibility.isRecentlyDue(
        now: now, due: now.subtract(const Duration(hours: 25)),
        isRecorded: false), isFalse);
  });

  test('re-sync preserves only previously managed delivered alarms', () {
    final result = DueAlarmVisibility.deliveredToKeep(
      managed: {101, 102, 103},
      pending: {102, 900},
      recentlyDue: {101, 102, 999},
    );
    expect(result, {101});
  });
}
