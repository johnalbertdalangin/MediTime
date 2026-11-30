import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'components.dart';
import 'scope.dart';
import 'theme.dart';

/// Files are saved/opened through Android's native document picker.
/// No external service receives the care data.
class DataBackupPage extends StatefulWidget {
  const DataBackupPage({super.key});
  @override State<DataBackupPage> createState() => _DataBackupPageState();
}
class _DataBackupPageState extends State<DataBackupPage> {
  static const channel = MethodChannel('com.meditime.meditime/backup');
  bool busy = false;
  Future<void> exportFile() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final store = StoreScope.of(context);
      final json = store.exportBackupJson();
      final result = await channel.invokeMethod<bool>('saveBackup', {'json': json});
      if (result == true) store.backupExported();
      if (mounted) message(context, result == true
        ? 'Backup saved to the selected location.' : 'Backup cancelled.');
    } on PlatformException catch (e) {
      if (mounted) message(context, 'Could not save backup: ${e.message ?? e.code}');
    } finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> restoreFile() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final raw = await channel.invokeMethod<String>('openBackup');
      if (!mounted || raw == null) return;
      final store = StoreScope.of(context);
      final accepted = await showDialog<bool>(context: context, builder: (dialog) =>
        AlertDialog(title: const Text('Replace your care records?'),
          content: const Text('Restoring this backup will replace all profiles, medications, '
            'photos and dose history in your CURRENT local account. This cannot be undone. '
            'Export your current records first.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Restore backup')),
          ]));
      if (accepted != true || !mounted) return;
      final error = store.restoreBackupJson(raw);
      if (!mounted) return;
      if (error != null) { message(context, error); return; }
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).popUntil((r) => r.isFirst);
      messenger.showSnackBar(const SnackBar(
        content: Text('Care records restored. Review your reminder settings.')));
    } on PlatformException catch (e) {
      if (mounted) message(context, 'Could not open backup: ${e.message ?? e.code}');
    } finally { if (mounted) setState(() => busy = false); }
  }
  @override Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return PageFrame(children: [
      const PageTitle('Keep your care records safe.'),
      const SizedBox(height: 15),
      Text('${s.profiles.length} profiles · ${s.medications.length} medications · '
        '${s.doses.length} recorded doses',
        style: const TextStyle(color: MT.muted)),
      const SizedBox(height: 14),
      if (s.backupDue) const SageCard(color: MT.peach, child: Text(
        'Backup recommended: export your care records before upgrading or clearing app data.')),
      if (!s.backupDue && s.lastBackupAt != null) Text(
        'Last exported: ${s.lastBackupAt!.toLocal().toString().split('.').first}',
        style: const TextStyle(color: MT.muted, fontSize: 12)),
      const SizedBox(height: 24),
      const SageCard(child: Text('Backups are saved as plain JSON files. '
        'They may contain names, medication details and profile photos. '
        'Choose a private folder and do not share the file publicly.')),
      const SizedBox(height: 18),
      GreenButton('Export care backup (.json)', icon: Icons.save_alt_rounded,
        onPressed: busy ? () {} : exportFile),
      const SizedBox(height: 12),
      GreenButton('Restore care backup', light: true,
        icon: Icons.restore_rounded, onPressed: busy ? () {} : restoreFile),
      const SizedBox(height: 16),
      const Text('A backup restores only to the same signed-in email account. '
        'After reinstalling MediTime, recreate that local account with the same email, '
        'then restore your backup.',
        style: TextStyle(color: MT.muted, fontSize: 12)),
    ]);
  }
}
