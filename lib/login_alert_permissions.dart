import 'dart:io';

import 'package:flutter/services.dart';

import 'reminder_notifications.dart';

/// Android app-level notification and exact-alarm permissions.
/// Application preferences are separate and are never silently changed here.
class LoginAlertPermissionStatus {
  const LoginAlertPermissionStatus({
    required this.notificationsAllowed,
    required this.exactAlarmsAllowed,
  });

  final bool notificationsAllowed;
  final bool exactAlarmsAllowed;

  bool get fullyEnabled => notificationsAllowed && exactAlarmsAllowed;

  String get explanation {
    if (!notificationsAllowed && !exactAlarmsAllowed) {
      return 'Notifications and precise medication alarms are currently off. '
          'Enable them so MediTime can remind you when a dose is due.';
    }
    if (!notificationsAllowed) {
      return 'Phone notifications are off for MediTime. Allow them to receive '
          'medication reminders, even when another profile is selected.';
    }
    return 'Precise medication alarms are not enabled. Android may delay '
        'scheduled dose reminders until you allow Alarms & reminders access.';
  }
}

/// Keeping the permission checks injectable makes the login flow testable
/// without a real Android device or platform channels.
abstract class LoginAlertPermissions {
  Future<LoginAlertPermissionStatus> status();
  Future<LoginAlertPermissionStatus> enable();
  Future<void> openSettings(LoginAlertPermissionStatus current);
}

class AndroidLoginAlertPermissions implements LoginAlertPermissions {
  const AndroidLoginAlertPermissions();

  static const MethodChannel _settings =
      MethodChannel('com.meditime.meditime/alert_settings');

  @override
  Future<LoginAlertPermissionStatus> status() async {
    // MediTime targets Android. Do not try to display an Android permissions
    // prompt on desktop, web, or the Flutter widget-test environment.
    if (!Platform.isAndroid) {
      return const LoginAlertPermissionStatus(
        notificationsAllowed: true,
        exactAlarmsAllowed: true,
      );
    }
    final notifications = await ReminderNotifications.notificationsPermitted();
    final exact = await ReminderNotifications.exactAlarmPermitted();
    return LoginAlertPermissionStatus(
      notificationsAllowed: notifications,
      exactAlarmsAllowed: exact,
    );
  }

  @override
  Future<LoginAlertPermissionStatus> enable() async {
    if (Platform.isAndroid) {
      // force:true allows retrying on each login. Android itself decides if
      // it can show the system prompt again or requires Settings instead.
      await ReminderNotifications.requestPermissions(force: true);
    }
    return status();
  }

  @override
  Future<void> openSettings(LoginAlertPermissionStatus current) async {
    if (!Platform.isAndroid) return;
    await _settings.invokeMethod<void>(
      current.notificationsAllowed
          ? 'openExactAlarmSettings'
          : 'openNotificationSettings',
    );
  }
}
