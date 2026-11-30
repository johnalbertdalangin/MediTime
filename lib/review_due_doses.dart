import 'package:flutter/material.dart';
import 'components.dart';
import 'flows.dart';
import 'models.dart';
import 'notification_dose_action.dart';
import 'scope.dart';
import 'theme.dart';

/// Notification body / Review doses opens every dose in a simultaneous alarm.
/// The payload is validated against the currently signed-in local account.
class ReviewDueDosesPage extends StatefulWidget {
  const ReviewDueDosesPage({super.key, required this.payload});
  final String payload;
  @override State<ReviewDueDosesPage> createState() => _ReviewDueDosesState();
}
class _ReviewDueDosesState extends State<ReviewDueDosesPage> {
  int page = 0;
  @override Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final entries = NotificationDoseAction.reviewEntries(widget.payload, s.email)
      .where((entry) {
        final medication = s.med(entry.medicationId);
        return medication != null && medication.profileId == entry.profileId;
      }).toList();
    const size = 8;
    final current = page.clamp(0, entries.isEmpty ? 0 : (entries.length - 1) ~/ size).toInt();
    return PageFrame(children: [
      const PageTitle('Review doses.', subtitle:
        'Choose each medication to save or correct its status.'),
      const SizedBox(height: 18),
      SectionHeader('Due together', count: '${entries.length} doses'),
      const SizedBox(height: 12),
      if (entries.isEmpty) const SageCard(child:
        Text('These doses are no longer available in this account.')),
      for (final entry in entries.skip(current * size).take(size))
        Padding(padding: const EdgeInsets.only(bottom: 12),
          child: Builder(builder: (context) {
            final m = s.med(entry.medicationId)!;
            final profile = s.profile(entry.profileId);
            final day = DateTime.parse(entry.date);
            final record = s.statusOf(m.id, entry.time, day);
            return SageCard(onTap: () => openScreen(context,
              DoseLogPage(medicationId: m.id, time: entry.time, date: day)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(profile?.name ?? 'Profile', style: const TextStyle(
                  fontWeight: FontWeight.w700, color: MT.forest)),
                const SizedBox(height: 6),
                Text('${m.name} · ${m.dosage}', style: const TextStyle(color: MT.dark)),
                const SizedBox(height: 6),
                Text('${displayTime(entry.time)} · ${record?.status.name.toUpperCase() ?? 'NOT RECORDED'} · Tap to update',
                  style: const TextStyle(color: MT.muted, fontSize: 12)),
              ]));
          })),
      PageControls(page: current, totalItems: entries.length,
        pageSize: size, onChanged: (v) => setState(() => page = v)),
    ]);
  }
}
