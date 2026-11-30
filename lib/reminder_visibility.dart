/// Pure rules for leaving a delivered medication alarm visible while the
/// Flutter app re-schedules future reminders.
class DueAlarmVisibility {
  DueAlarmVisibility._();

  /// Keep an unresolved dose alarm available for up to 24 hours after it
  /// fires. A Taken/Skipped/Missed record resolves the slot.
  static bool isRecentlyDue({
    required DateTime now,
    required DateTime due,
    required bool isRecorded,
  }) {
    if (isRecorded) return false;
    final elapsed = now.difference(due);
    return !elapsed.isNegative && elapsed < const Duration(hours: 24);
  }

  /// Only an alarm that WAS scheduled by MediTime and is no longer pending
  /// can be a delivered alarm. Never reschedule an already-fired alarm.
  static Set<int> deliveredToKeep({
    required Set<int> managed,
    required Set<int> pending,
    required Set<int> recentlyDue,
  }) => managed.intersection(recentlyDue).difference(pending);
}
