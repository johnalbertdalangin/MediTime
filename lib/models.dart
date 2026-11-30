import 'package:flutter/material.dart';

String dateKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String monthShort(int m) => const ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'][m-1];
String monthLong(int m) => const ['January','February','March','April','May','June','July','August','September','October','November','December'][m-1];
String weekdayShort(int d) => const ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'][d-1];
String prettyDate(DateTime d) => '${weekdayShort(d.weekday)}, ${monthShort(d.month)} ${d.day}';
String shortDate(DateTime d) => '${monthShort(d.month)} ${d.day}, ${d.year}';
String displayTime(String time) {
  final s=time.split(':'); if(s.length!=2)return time;
  final h=int.tryParse(s[0])??8; final minute=int.tryParse(s[1])??0;
  return '${h%12==0?12:h%12}:${minute.toString().padLeft(2,'0')} ${h>=12?'PM':'AM'}';
}
TimeOfDay parseTime(String s) {final a=s.split(':');return TimeOfDay(hour:int.tryParse(a.first)??8,minute:a.length==2?(int.tryParse(a[1])??0):0);}
String storeTime(TimeOfDay t) => '${t.hour.toString().padLeft(2,'0')}:${t.minute.toString().padLeft(2,'0')}';
String makeId(String prefix) => '${prefix}_${DateTime.now().microsecondsSinceEpoch}';

enum ProfileKind { person, pet }

class CareProfile {
  CareProfile({required this.id,required this.name,required this.kind,this.relationship='You',this.species='Dog',this.breed='Mixed',this.age='4 years',this.photoBase64,this.ownerProfileId=''});
  final String id;
  String name;
  ProfileKind kind;
  String relationship;
  String species;
  String breed;
  String age;
  String? photoBase64;
  /// Optional human care-circle owner; empty means this pet is independent.
  String ownerProfileId;
  String get initials { final parts=name.trim().split(RegExp(r'\s+')); return parts.take(2).map((s)=>s.isEmpty?'':s[0].toUpperCase()).join(); }
  String get subtitle => kind==ProfileKind.person ? relationship : '$species · $age';
  Map<String,dynamic> toJson()=>{'id':id,'name':name,'kind':kind.name,'relationship':relationship,'species':species,'breed':breed,'age':age,'photoBase64':photoBase64,'ownerProfileId':ownerProfileId};
  factory CareProfile.fromJson(Map<String,dynamic> j)=>CareProfile(id:'${j['id']}',name:'${j['name']??'Unknown'}',kind:j['kind']=='pet'?ProfileKind.pet:ProfileKind.person,relationship:'${j['relationship']??'You'}',species:'${j['species']??'Dog'}',breed:'${j['breed']??'Mixed'}',age:'${j['age']??'4 years'}',photoBase64:(j['photoBase64'] is String) ? j['photoBase64'] as String : null,ownerProfileId:'${j['ownerProfileId']??''}');
}

class Medication {
  Medication({required this.id,required this.profileId,required this.name,required this.dosage,required this.times,this.instructions='',this.reason='',this.notes='',this.frequency='Daily',this.startDate='',this.endDate='',this.intervalHours=12,this.dosesPerDay=3,this.weekdays=const [],this.archived=false,this.scheduleUpdatedAt=''});
  final String id;
  String profileId;
  String name;
  String dosage;
  List<String> times;
  String instructions;
  String reason;
  String notes;
  String frequency;
  String startDate;
  String endDate;
  int intervalHours;
  int dosesPerDay;
  List<int> weekdays;
  bool archived;
  /// Start of the current schedule revision, so newly edited routines do not
  /// retroactively create "missed" entries for earlier times.
  String scheduleUpdatedAt;
  String get firstTime => times.isEmpty?'08:00':times.first;
  String get scheduleDescription {
    if(frequency=='As needed')return 'Log when administered';
    if(frequency=='Several times daily')return '$dosesPerDay doses daily · starting ${displayTime(firstTime)} · every $intervalHours hour${intervalHours==1?'':'s'}';
    if(frequency=='Weekly'){
      final days=weekdays.isEmpty?'':weekdays.map(weekdayShort).join(', ');
      return 'Weekly${days.isEmpty?'':' · $days'} · ${displayTime(firstTime)}';
    }
    return 'Daily · ${times.isEmpty ? displayTime(firstTime) : times.map(displayTime).join(', ')}';
  }
  Map<String,dynamic> toJson()=>{'id':id,'profileId':profileId,'name':name,'dosage':dosage,'times':times,'instructions':instructions,'reason':reason,'notes':notes,'frequency':frequency,'startDate':startDate,'endDate':endDate,'intervalHours':intervalHours,'dosesPerDay':dosesPerDay,'weekdays':weekdays,'archived':archived,'scheduleUpdatedAt':scheduleUpdatedAt};
  factory Medication.fromJson(Map<String,dynamic> j) {
    final frequency='${j['frequency']??'Daily'}';
    final startDate='${j['startDate']??''}';
    final oldTimes=(j['times'] as List? ?? ['08:00']).map((e)=>e.toString()).toList();
    final oldStart=DateTime.tryParse(startDate);
    final oldInterval=((j['intervalHours'] as num?)?.toInt()??12).clamp(1,12).toInt();
    final dosesPerDay=(j['dosesPerDay'] as num?)?.toInt() ?? (frequency=='Twice daily'?2:frequency=='Several times daily'?24~/oldInterval:3);
    final savedDays=(j['weekdays'] as List?)?.map((e)=>int.tryParse('$e')??0).where((d)=>d>=1&&d<=7).toList();
    return Medication(
      id:'${j['id']}',profileId:'${j['profileId']}',name:'${j['name']??''}',dosage:'${j['dosage']??''}',times:oldTimes,
      instructions:'${j['instructions']??''}',reason:'${j['reason']??''}',notes:'${j['notes']??''}',
      frequency:frequency=='Twice daily'?'Several times daily':frequency,startDate:startDate,endDate:'${j['endDate']??''}',
      intervalHours:oldInterval,dosesPerDay:dosesPerDay.clamp(1,12).toInt(),
      weekdays:savedDays ?? (frequency=='Weekly'&&oldStart!=null?[oldStart.weekday]:const []),
      archived:j['archived']==true,scheduleUpdatedAt:'${j['scheduleUpdatedAt']??''}',
    );
  }
}

enum DoseStatus { taken, missed, skipped }
enum ScheduledDoseState { upcoming, due, overdue, missed }

ScheduledDoseState scheduledDoseState({required DateTime scheduledAt, required DateTime now}) {
  final elapsed = now.difference(scheduledAt);
  if (elapsed.isNegative) return ScheduledDoseState.upcoming;
  if (elapsed < const Duration(minutes: 15)) return ScheduledDoseState.due;
  if (elapsed < const Duration(minutes: 60)) return ScheduledDoseState.overdue;
  return ScheduledDoseState.missed;
}

DateTime scheduledDateTime(DateTime date, String time) {
  final parsed = parseTime(time);
  return DateTime(date.year, date.month, date.day, parsed.hour, parsed.minute);
}

class DoseRecord {
  DoseRecord({required this.medicationId, required this.profileId,
    required this.date, required this.time, required this.status,
    this.medicationName = '', this.medicationDosage = '', this.recordedAt = ''});
  final String medicationId;
  final String profileId;
  final String date;
  final String time;
  DoseStatus status;
  // Preserve a historical description if the medication is later removed.
  final String medicationName;
  final String medicationDosage;
  /// Actual time the decision was made, distinct from the scheduled slot.
  /// Legacy records have no action timestamp and remain readable.
  final String recordedAt;
  Map<String, dynamic> toJson() => {
    'medicationId': medicationId,
    'profileId': profileId,
    'date': date,
    'time': time,
    'status': status.name,
    'medicationName': medicationName,
    'medicationDosage': medicationDosage,
    'recordedAt': recordedAt,
  };
  factory DoseRecord.fromJson(Map<String, dynamic> j) => DoseRecord(
    medicationId: '${j['medicationId']}',
    profileId: '${j['profileId']}',
    date: '${j['date']}',
    time: '${j['time']}',
    status: DoseStatus.values.firstWhere(
      (s) => s.name == j['status'], orElse: () => DoseStatus.taken),
    medicationName: '${j['medicationName'] ?? ''}',
    medicationDosage: '${j['medicationDosage'] ?? ''}',
    recordedAt: '${j['recordedAt'] ?? ''}',
  );
}
class DoseSlot {
  const DoseSlot(this.medication,this.time,this.date);
  final Medication medication;
  final String time;
  final DateTime date;
}
