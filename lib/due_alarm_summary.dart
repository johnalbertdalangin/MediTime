import 'models.dart';

typedef DueAlarmEntry = ({CareProfile profile, Medication medication});

/// Text for ONE alarm shared by everyone with medications due at this time.
/// Counts distinct humans/pets, not the number of medications.
class DueAlarmSummary {
  DueAlarmSummary._();

  static ({String title, String body, String actionLabel, int profiles}) build({
    required List<DueAlarmEntry> entries,
    required String time,
    required bool showProfileNames,
    required bool showMedicationNames,
  }) {
    if (entries.isEmpty) {
      return (title: 'Medication reminder', body: '', actionLabel: 'Mark all taken', profiles: 0);
    }
    final profiles = <String, CareProfile>{
      for (final entry in entries) entry.profile.id: entry.profile,
    }.values.toList();
    final people = profiles.where((p) => p.kind == ProfileKind.person).length;
    final pets = profiles.where((p) => p.kind == ProfileKind.pet).length;
    final types = [
      if (people > 0) '$people ${people == 1 ? 'person' : 'people'}',
      if (pets > 0) '$pets ${pets == 1 ? 'pet' : 'pets'}',
    ].join(' and ');
    final title = profiles.length == 1
        ? '${displayTime(time)} · Medication due${showProfileNames ? ' · ${profiles.first.name}' : ''}'
        : '${displayTime(time)} · $types have medication due';
    final descriptions = entries.map((e) {
      final name = showMedicationNames ? e.medication.name : 'Medication';
      return showProfileNames ? '${e.profile.name}: $name' : name;
    }).toList();
    final preview = descriptions.take(4).join('; ');
    final more = descriptions.length > 4 ? '; +${descriptions.length - 4} more' : '';
    final body = '${profiles.length} ${profiles.length == 1 ? 'profile' : 'profiles'}, '
        '${entries.length} ${entries.length == 1 ? 'dose' : 'doses'} due. $preview$more';
    return (
      title: title,
      body: body,
      actionLabel: 'Mark all taken',
      profiles: profiles.length,
    );
  }
}
