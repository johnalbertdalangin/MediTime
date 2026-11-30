import 'package:flutter/material.dart';
import 'components.dart';
import 'flows.dart';
import 'scope.dart';
import 'theme.dart';

/// One quick-create menu for the whole app. All entries open the existing
/// forms, so validation and persistence remain in one place.
Future<void> showMediQuickActions(BuildContext context) async {
  final store = StoreScope.of(context);
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: MT.bg,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
        child: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Quick actions', style: TextStyle(
            fontWeight: FontWeight.w700, color: MT.forest, fontSize: 21)),
          const SizedBox(height: 5),
          const Text('Choose what you need to do.', style:
            TextStyle(color: MT.muted, fontSize: 13)),
          const SizedBox(height: 18),
          _QuickAction(icon: Icons.medication_outlined,
            title: 'Add medication', subtitle: 'Create a new schedule',
            onTap: () {
              Navigator.pop(sheetContext);
              openScreen(context, MedicationFormPage(profileId: store.currentProfileId));
            }),
          const SizedBox(height: 8),
          _QuickAction(icon: Icons.check_circle_outline,
            title: 'Record dose', subtitle: 'Taken, Missed, or Skipped',
            onTap: () {
              Navigator.pop(sheetContext);
              openScreen(context, DoseEntryPage(initialProfileId: store.currentProfileId));
            }),
          const SizedBox(height: 8),
          _QuickAction(icon: Icons.person_add_alt_1_outlined,
            title: 'Add person', subtitle: 'Create a human care profile',
            onTap: () {
              Navigator.pop(sheetContext);
              openScreen(context, const PersonFormPage());
            }),
          const SizedBox(height: 8),
          _QuickAction(icon: Icons.pets_outlined,
            title: 'Add pet', subtitle: 'Create a pet care profile',
            onTap: () {
              Navigator.pop(sheetContext);
              openScreen(context, const PetFormPage());
            }),
        ]),
      )),
    ),
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.title,
    required this.subtitle, required this.onTap});
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;

  @override Widget build(BuildContext context) => SageCard(
    color: MT.sage, outlined: false,
    onTap: onTap,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
    child: Row(children: [
      Icon(icon, size: 24, color: MT.forest),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: MT.forest,
            fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 3),
          Text(subtitle, style: const TextStyle(color: MT.muted, fontSize: 12)),
        ])),
      const Icon(Icons.chevron_right_rounded, color: MT.forest),
    ]),
  );
}
