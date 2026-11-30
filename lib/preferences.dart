import 'profile_manager.dart';
import 'edition.dart';
import 'data_backup_page.dart';
import 'package:flutter/material.dart';
import 'reminder_notifications.dart';
import 'components.dart';
import 'scope.dart';
import 'theme.dart';
import 'flows.dart';
import 'reports.dart';

/// Confirm sign-out and return to the welcome page without removing
/// any of the account's saved profiles, medications, or dose records.
Future<void> confirmSignOut(BuildContext context) async {
  final store = StoreScope.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: MT.bg,
      title: const Text('Sign out of MediTime?'),
      content: const Text(
        'You can sign back in to access your care routines and records.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Sign out'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  // Clear every route above the root before switching its auth state.
  Navigator.of(context).popUntil((route) => route.isFirst);
  store.logout();
}

class ReminderSettingsPage extends StatelessWidget {
  const ReminderSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return PageFrame(children: [
      const PageTitle('Reminders,\nyour way.',
          subtitle: 'Make your routine feel just right.'),
      const SizedBox(height: 26),
      _SettingToggle(
        title: 'All medication reminders',
        subtitle: 'Manage reminders for every routine',
        value: s.allMedicationReminders,
        onChange: (v) async {
          if (v) {
            final allowed = await ReminderNotifications.requestPermissions(force: true);
            if (!context.mounted) return;
            if (!allowed) {
              message(context, 'Allow notifications and exact alarms to receive medication alerts.');
              return;
            }
          }
          s.updateReminders(all: v);
          await ReminderNotifications.sync(s, force: true);
        },
      ),
      const SizedBox(height: 14),
      _SettingToggle(
        title: 'Dose-time alarm',
        subtitle: 'Alert at the actual scheduled dose time',
        value: s.alarmEnabled,
        onChange: (v) => s.updateReminders(alarms: v),
      ),
      const SizedBox(height: 14),
      _SettingToggle(
        title: 'Upcoming and missed notifications',
        subtitle: '30 minutes before and 60 minutes after',
        value: s.notificationEnabled,
        onChange: (v) => s.updateReminders(notifications: v),
      ),
      const SizedBox(height: 14),
      _SettingToggle(
        title: 'Show profile name',
        subtitle: 'Know who each dose belongs to',
        value: s.showProfileNames,
        onChange: (v) => s.updateReminders(names: v),
      ),
      const SizedBox(height: 14),
      _SettingToggle(
        title: 'Show medication name',
        subtitle: 'Include the medication in an alert',
        value: s.showMedicationNames,
        onChange: (v) => s.updateReminders(medicationNames: v),
      ),
      const SizedBox(height: 14),
      _SettingToggle(
        title: 'Notification sound',
        subtitle: 'Sound for upcoming and missed notifications',
        value: s.playSound,
        onChange: (v) => s.updateReminders(sound: v),
      ),
      const SizedBox(height: 14),
      _SettingToggle(
        title: 'Alarm sound',
        subtitle: 'Sound and vibration when a dose is due',
        value: s.alarmSound,
        onChange: (v) => s.updateReminders(alarmSoundEnabled: v),
      ),
      const SizedBox(height: 21),
      const SectionHeader('Test your phone alerts'),
      const SizedBox(height: 11),
      GreenButton('Send test notification', light: true,
        onPressed: () async {
          try {
            final ok = await ReminderNotifications.sendTest(alarm: false, sound: s.playSound);
            if (context.mounted) message(context, ok ? 'Test notification sent. Check your notification shade.' : 'Enable notifications in Android settings first.');
          } catch (_) {
            if (context.mounted) message(context, 'The phone could not show the test notification. Check permissions.');
          }
        }),
      const SizedBox(height: 10),
      GreenButton('Test dose-time alarm', light: true,
        onPressed: () async {
          try {
            final ok = await ReminderNotifications.sendTest(alarm: true, sound: s.alarmSound);
            if (context.mounted) message(context, ok ? 'Test alarm sent. Check sound and vibration settings.' : 'Enable notifications in Android settings first.');
          } catch (_) {
            if (context.mounted) message(context, 'The phone could not show the test alarm. Check permissions.');
          }
        }),
      const SizedBox(height: 10),
      GreenButton('Schedule a 2-minute alarm test', light: true,
        onPressed: () async {
          try {
            final ok = await ReminderNotifications.scheduleDelayedTest(
              alarm: true, sound: s.alarmSound);
            if (context.mounted) message(context, ok
              ? 'Scheduled for 2 minutes from now. Lock the phone to test background alerts.'
              : 'Could not schedule the test. Check Android permission settings.');
          } catch (_) {
            if (context.mounted) message(context, 'Could not schedule the test alarm.');
          }
        }),
      const SizedBox(height: 10),
      GreenButton('Check Android reminder status', light: true,
        onPressed: () async {
          try {
            final allowed = await ReminderNotifications.notificationsPermitted();
            final exact = await ReminderNotifications.exactAlarmPermitted();
            final count = await ReminderNotifications.pendingCount();
            final coverage = await ReminderNotifications.queueCoverage();
            if (context.mounted) message(context,
              'Notifications: ${allowed ? 'allowed' : 'blocked'} · '
              'Exact alarms: ${exact ? 'allowed' : 'not allowed'} · '
              '$count pending Android alerts. $coverage.');
          } catch (_) {
            if (context.mounted) message(context, 'Could not read Android alert status.');
          }
        }),
      const SizedBox(height: 10),
      const Text('Delivery depends on Android permissions, battery restrictions, Do Not Disturb, and device sound settings. Exact alarm permission gives the best timing.',
        style: TextStyle(fontSize: 11, color: MT.muted)),
      const SizedBox(height: 30),
    ]);
  }
}

class _SettingToggle extends StatelessWidget {
  const _SettingToggle({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChange,
  });
  final String title, subtitle;
  final bool value;
  final ValueChanged<bool> onChange;

  @override
  Widget build(BuildContext context) => SageCard(
        shadow: true,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: MT.forest,
                        fontWeight: FontWeight.w700,
                        fontSize: 14)),
                const SizedBox(height: 8),
                Text(subtitle,
                    style: const TextStyle(color: MT.muted, fontSize: 11)),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: MT.forest,
            onChanged: onChange,
          ),
        ]),
      );
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return PageFrame(children: [
      const PageTitle('Make it\nyour routine.'),
      const SizedBox(height: 30),
      ProfileTile(
        profile: s.selectedProfile,
        subtitle: s.email,
        onTap: () => openScreen(
            context, ProfileDetailPage(profileId: s.currentProfileId)),
      ),
      const SizedBox(height: 22),
      if (s.lastSaveError != null) ...[
        SageCard(color: MT.peach, child: Text(s.lastSaveError!,
          style: const TextStyle(color: MT.dark))),
        const SizedBox(height: 14),
      ],
      if (s.backupDue) ...[
        const SageCard(color: MT.sage,
          child: Text('Backup recommended: your medication records are stored on this phone. '
            'Open Data & backup to export a copy.')),
        const SizedBox(height: 14),
      ],
      const SectionHeader('Preferences'),
      const SizedBox(height: 14),
      _PreferenceTile(
        icon: Icons.people_outline_rounded,
        title: 'Care circle',
        subtitle: 'Manage people and pets',
        onTap: () => openScreen(context, const ProfileManagerPage()),
      ),
      const SizedBox(height: 12),
      _PreferenceTile(
        icon: Icons.notifications_none_rounded,
        title: 'Medication notifications',
        subtitle: 'Personalize reminders',
        onTap: () => openScreen(context, const ReminderSettingsPage()),
      ),
      const SizedBox(height: 12),
      _PreferenceTile(
        icon: Icons.inventory_2_outlined,
        title: 'Data & backup',
        subtitle: 'Export or restore your local care records',
        onTap: () => openScreen(context, const DataBackupPage()),
      ),
      const SizedBox(height: 12),
      _PreferenceTile(
        icon: Icons.favorite_border_rounded,
        title: 'About MediTime',
        subtitle: kMediTimeDemoEdition ? 'Version 2.3.9 · Demo edition' : 'Version 2.3.9 · Personal edition',
        onTap: () => showAboutDialog(
          context: context,
          applicationName: 'MediTime',
          applicationVersion: kMediTimeDemoEdition ? '2.3.9 (Demo)' : '2.3.9 (Personal)',
          children: const [
            Text('A little reminder. A lot of care.\n\n'
                'A simpler way to look after the people and pets you love.'),
          ],
        ),
      ),
      if (kMediTimeDemoEdition && s.isDemo) ...[
        const SizedBox(height: 24),
        const SectionHeader('Sample account'),
        const SizedBox(height: 12),
        const SageCard(color: MT.sage, child: Text(
          'These are fictional profiles and records. Test the screens, reports, '
          'and reminders without entering personal medication information. '
          'Scheduled demo alerts can still sound on this phone.',
          style: TextStyle(color: MT.forest, fontSize: 12, height: 1.45))),
        const SizedBox(height: 12),
        GreenButton('Reset sample account', light: true,
          icon: Icons.restart_alt_rounded, onPressed: () async {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Reset all sample data?'),
              content: const Text('This replaces changes made in the sample account '
                  'with the original fictional profiles, medication schedules, and '
                  'history. It does not change real accounts.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel')),
                FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Reset sample')),
              ],
            ),
          );
          if (confirmed == true && context.mounted) {
            s.resetDemoData();
            message(context, 'Sample data reset. The grouped alarm is scheduled '
                'approximately 5 minutes from now.');
          }
        }),
      ],
      const SizedBox(height: 29),
      const SectionHeader('Account'),
      const SizedBox(height: 13),
      _PreferenceTile(
        icon: Icons.logout_rounded,
        title: 'Sign out',
        subtitle: 'Return to the welcome screen',
        onTap: () => confirmSignOut(context),
      ),
      const SizedBox(height: 28),
      const Text('Thoughtful care. One day at a time.',
          textAlign: TextAlign.center,
          style: TextStyle(
              color: MT.forest, fontSize: 13, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      const Text('People and pets. Separate records.',
          textAlign: TextAlign.center,
          style: TextStyle(color: MT.muted, fontSize: 11)),
      const SizedBox(height: 20),
    ]);
  }


}

class _PreferenceTile extends StatelessWidget {
  const _PreferenceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SageCard(
        shadow: true,
        onTap: onTap,
        child: Row(children: [
          Icon(icon, color: MT.forest, size: 27),
          const SizedBox(width: 14),
          Container(width: 1, height: 37, color: MT.border),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: MT.forest,
                        fontWeight: FontWeight.w700,
                        fontSize: 14)),
                const SizedBox(height: 6),
                Text(subtitle,
                    style: const TextStyle(
                        color: MT.muted, fontSize: 11.5)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: MT.forest),
        ]),
      );
}
