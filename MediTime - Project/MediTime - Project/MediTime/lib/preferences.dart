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
        title: 'Play notification sound',
        subtitle: 'Use a gentle sound with reminders',
        value: s.playSound,
        onChange: (v) => s.updateReminders(sound: v),
      ),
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
      const SizedBox(height: 27),
      const SectionHeader('Preferences'),
      const SizedBox(height: 14),
      _PreferenceTile(
        icon: Icons.people_outline_rounded,
        title: 'Care circle',
        subtitle: 'Manage people and pets',
        onTap: () => _showProfiles(context),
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
        icon: Icons.description_outlined,
        title: 'Data & storage',
        subtitle: 'Manage your care records',
        onTap: () => showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: MT.bg,
            title: const Text('Your care records'),
            content: Text(
              '${s.profiles.length} profiles, ${s.medications.length} medications, '
              'and ${s.doses.length} dose records.\n\n'
              'Your data is saved on this device. '
              'You can export your medication history as a report.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Close'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  openScreen(context, const PrintSelectionPage());
                },
                child: const Text('Export history'),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      _PreferenceTile(
        icon: Icons.favorite_border_rounded,
        title: 'About MediTime',
        subtitle: 'Version 1.4',
        onTap: () => showAboutDialog(
          context: context,
          applicationName: 'MediTime',
          applicationVersion: '1.4',
          children: const [
            Text('A little reminder. A lot of care.\n\n'
                'A simpler way to look after the people and pets you love.'),
          ],
        ),
      ),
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

  void _showProfiles(BuildContext context) {
    final s = StoreScope.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: MT.bg,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 26),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SectionHeader('Care circle'),
                const SizedBox(height: 14),
                ...s.profiles.map((p) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ProfileTile(
                        profile: p,
                        onTap: () {
                          Navigator.pop(sheetContext);
                          openScreen(context,
                              ProfileDetailPage(profileId: p.id));
                        },
                      ),
                    )),
                GreenButton('Create a human profile', onPressed: () {
                  Navigator.pop(sheetContext);
                  openScreen(context, const PersonFormPage());
                }),
                const SizedBox(height: 10),
                GreenButton('Create a pet profile', light: true, onPressed: () {
                  Navigator.pop(sheetContext);
                  openScreen(context, const PetFormPage());
                }),
              ],
            ),
          ),
        ),
      ),
    );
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
