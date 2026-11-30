import 'package:flutter/material.dart';
import 'components.dart';
import 'models.dart';
import 'scope.dart';
import 'theme.dart';
import 'reports.dart';
import 'profile_photo.dart';

class ProfileDetailPage extends StatelessWidget {
  const ProfileDetailPage({super.key,required this.profileId});final String profileId;
  @override Widget build(BuildContext context){final s=StoreScope.of(context);final p=s.profile(profileId);if(p==null)return const Scaffold(body:Center(child:Text('Profile not found')));
    final meds=s.medicationFor(p.id);final slots=s.slotsFor(p.id,DateTime.now());final done=slots.where((o)=>s.statusOf(o.medication.id,o.time,DateTime.now())?.status==DoseStatus.taken).length;
    return PageFrame(logo:false,children:[PageTitle(p.kind==ProfileKind.pet?"${p.name}'s\ndaily care.":"${p.name.split(' ').first}'s\ndaily routine."),const SizedBox(height:32),ProfileTile(profile:p,subtitle:p.kind==ProfileKind.pet?'${p.species} · ${p.age} · ${p.breed}':'${p.relationship} · Human profile',onTap:()=>openScreen(context,p.kind==ProfileKind.pet?PetFormPage(existingId:p.id):PersonFormPage(existingId:p.id))),const SizedBox(height:22),SectionHeader('Your routine'),const SizedBox(height:14),SageCard(child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[_Stats('${meds.length}'.padLeft(2,'0'),'Medicines'),_Stats('$done'.padLeft(2,'0'),'Taken today'),_Stats('${slots.length}'.padLeft(2,'0'),'Doses today')])),const SizedBox(height:22),SectionHeader('Medications',action:'+ Add',onAction:()=>openScreen(context,MedicationFormPage(profileId:p.id))),const SizedBox(height:12),...meds.take(5).map((m)=>Padding(padding:const EdgeInsets.only(bottom:12),child:MedicationTile(medication:m,time:m.firstTime,record:s.statusOf(m.id,m.firstTime,DateTime.now()),onTap:()=>openScreen(context,MedicationDetailPage(medicationId:m.id))))),if(meds.isEmpty)const SageCard(child:Text('No medications have been recorded.')),if(meds.length>5)...[const SizedBox(height:8),GreenButton('View all ${meds.length} medications',light:true,onPressed:()=>openScreen(context,MedicationListPage(initialProfileId:p.id)))],const SizedBox(height:18),GreenButton('Record a dose',icon:Icons.check_circle_outline,onPressed:()=>openScreen(context,DoseEntryPage(initialProfileId:p.id))),const SizedBox(height:12),GreenButton('View medication history',light:true,icon:Icons.access_time_rounded,onPressed:()=>openScreen(context,HistoryLogPage(profileId:p.id))),const SizedBox(height:14),TextButton.icon(onPressed:()=>showDialog<void>(context:context,builder:(dialogContext)=>AlertDialog(title:const Text('Delete this profile?'),content:Text('Delete ${p.name}, including this profile’s medications and dose records? This cannot be undone.'),actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext),child:const Text('Cancel')),TextButton(onPressed:(){s.deleteProfile(p.id);Navigator.pop(dialogContext);Navigator.pop(context);},child:const Text('Delete profile',style:TextStyle(color:Colors.red)))])),icon:const Icon(Icons.delete_outline,color:Color(0xFFA64F43)),label:const Text('Delete profile',style:TextStyle(color:Color(0xFFA64F43)))),const SizedBox(height:18)]);
  }
}
class _Stats extends StatelessWidget{const _Stats(this.value,this.label);final String value,label;@override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(value,style:const TextStyle(color:MT.forest,fontSize:23,fontWeight:FontWeight.w700)),const SizedBox(height:5),Text(label,style:const TextStyle(color:MT.muted,fontSize:11))]);}

class PersonFormPage extends StatefulWidget{const PersonFormPage({super.key,this.existingId});final String? existingId;@override State<PersonFormPage> createState()=>_PersonFormState();}
class _PersonFormState extends State<PersonFormPage>{final form=GlobalKey<FormState>();final name=TextEditingController(),relationship=TextEditingController(),age=TextEditingController();bool initialized=false;String? photoBase64;
  @override void didChangeDependencies(){super.didChangeDependencies();if(initialized)return;initialized=true;final id=widget.existingId;if(id!=null){final p=StoreScope.of(context).profile(id);if(p!=null){name.text=p.name;relationship.text=p.relationship;age.text=p.age.replaceAll(RegExp(r'[^0-9]'), '');photoBase64=p.photoBase64;}}}
  @override void dispose(){name.dispose();relationship.dispose();age.dispose();super.dispose();}
  @override Widget build(BuildContext context){final existing=widget.existingId!=null;return PageFrame(children:[PageTitle(existing?'Edit their\nprofile.':'Make room\nfor someone.'),const SizedBox(height:33),ProfilePhotoField(kind:ProfileKind.person,photoBase64:photoBase64,onChanged:(value)=>setState(()=>photoBase64=value)),const SizedBox(height:28),Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[InputField(label:'Full name',controller:name,hint:'Enter full name',required:true),const SizedBox(height:20),InputField(label:'Relationship',controller:relationship,hint:'e.g., Parent, Child, Self'),const SizedBox(height:20),InputField(label:'Age (optional)',controller:age,hint:'Enter age in years',numericOnly:true,maxNumericValue:125)])),const SizedBox(height:28),SageCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('A separate space for their care.',style:TextStyle(color:MT.forest,fontSize:15,fontWeight:FontWeight.w700)),const SizedBox(height:10),const Text('Medication schedules and records stay with this profile.',style:TextStyle(color:MT.muted,fontSize:12.5,height:1.5))])),const SizedBox(height:30)],bottom:Padding(padding:const EdgeInsets.fromLTRB(24,12,24,18),child:GreenButton(existing?'Save profile':'Create human profile',onPressed:(){if(!form.currentState!.validate())return;final s=StoreScope.of(context);final p=existing?s.profile(widget.existingId!):null;if(p==null){s.addProfile(CareProfile(id:makeId('person'),name:name.text.trim(),kind:ProfileKind.person,relationship:relationship.text.trim().isEmpty?'Family':relationship.text.trim(),age:age.text.trim(),photoBase64:photoBase64));}else{p.name=name.text.trim();p.relationship=relationship.text.trim();p.age=age.text.trim();p.photoBase64=photoBase64;s.updateProfile(p);}Navigator.pop(context);})));}
}

class PetFormPage extends StatefulWidget {
  const PetFormPage({super.key, this.existingId});
  final String? existingId;
  @override State<PetFormPage> createState() => _PetFormState();
}
class _PetFormState extends State<PetFormPage> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(), breed = TextEditingController(),
      age = TextEditingController();
  String species = 'Dog';
  String ownerProfileId = '';
  String? photoBase64;
  bool initialized = false;

  @override void didChangeDependencies() {
    super.didChangeDependencies();
    if (initialized) return;
    initialized = true;
    final p = widget.existingId == null
        ? null : StoreScope.of(context).profile(widget.existingId!);
    if (p != null) {
      name.text = p.name;
      breed.text = p.breed;
      age.text = p.age.replaceAll(RegExp(r'[^0-9]'), '');
      species = p.species;
      photoBase64 = p.photoBase64;
      ownerProfileId = p.ownerProfileId;
    }
  }
  @override void dispose() {
    name.dispose(); breed.dispose(); age.dispose(); super.dispose();
  }

  @override Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final humans = store.profiles.where((p) => p.kind == ProfileKind.person).toList();
    final selectedOwner = humans.any((p) => p.id == ownerProfileId)
      ? ownerProfileId : '';
    return PageFrame(children: [
      PageTitle(widget.existingId == null ? 'Make room\nfor a pet.' : 'Edit their\npet profile.'),
      const SizedBox(height: 28),
      ProfilePhotoField(kind: ProfileKind.pet, photoBase64: photoBase64,
        onChanged: (value) => setState(() => photoBase64 = value)),
      const SizedBox(height: 24),
      Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InputField(label: 'Pet name', controller: name, hint: 'e.g., Buddy', required: true),
        const SizedBox(height: 20),
        const FormCaption('Species'),
        DropdownButtonFormField<String>(initialValue: species, isExpanded: true,
          decoration: const InputDecoration(),
          items: ['Dog', 'Cat', 'Bird', 'Rabbit', 'Other']
            .map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
          onChanged: (v) => setState(() => species = v ?? 'Dog')),
        const SizedBox(height: 20),
        InputField(label: 'Breed (optional)', controller: breed, hint: 'e.g., Mixed'),
        const SizedBox(height: 20),
        InputField(label: 'Age (optional)', controller: age,
          hint: 'Enter age in years', numericOnly: true, maxNumericValue: 125),
        const SizedBox(height: 20),
        const FormCaption('Associated human (optional)'),
        DropdownButtonFormField<String>(
          key: ValueKey('pet-owner-$selectedOwner'),
          initialValue: selectedOwner, isExpanded: true,
          decoration: const InputDecoration(),
          items: [
            const DropdownMenuItem(value: '', child: Text('Independent pet profile')),
            ...humans.map((p) => DropdownMenuItem(value: p.id,
              child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis))),
          ],
          onChanged: (v) => setState(() => ownerProfileId = v ?? ''),
        ),
        const SizedBox(height: 9),
        const Text('An associated pet will appear with this person in Alerts. Other pets will not be mixed in.',
          style: TextStyle(color: MT.muted, fontSize: 11.5)),
      ])),
      const SizedBox(height: 24),
    ], bottom: Padding(padding: const EdgeInsets.fromLTRB(24, 9, 24, 22),
      child: GreenButton(widget.existingId == null ? 'Create pet profile' : 'Save pet profile',
        onPressed: () {
          if (!form.currentState!.validate()) return;
          final p = widget.existingId == null ? null : store.profile(widget.existingId!);
          if (p == null) {
            store.addProfile(CareProfile(id: makeId('pet'), name: name.text.trim(),
              kind: ProfileKind.pet, species: species,
              breed: breed.text.trim(), age: age.text.trim(),
              photoBase64: photoBase64, ownerProfileId: selectedOwner));
          } else {
            p.name = name.text.trim(); p.species = species;
            p.breed = breed.text.trim(); p.age = age.text.trim();
            p.photoBase64 = photoBase64; p.ownerProfileId = selectedOwner;
            store.updateProfile(p);
          }
          Navigator.pop(context);
        })),
    );
  }
}

class MedicationListPage extends StatefulWidget {
  const MedicationListPage({super.key, this.initialProfileId});
  final String? initialProfileId;
  @override State<MedicationListPage> createState() => _MedicationListState();
}
class _MedicationListState extends State<MedicationListPage> {
  int filter = 0;
  String? profileId;
  int page = 0;
  static const pageSize = 8;
  @override Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final selected = profileId ?? widget.initialProfileId ?? s.currentProfileId;
    final now = DateTime.now();
    final finished = s.logsFor(selected, start: now, end: now)
      .where((r) => r.status == DoseStatus.taken)
      .map((r) => r.medicationId).toSet();
    final meds = s.medicationFor(selected, includeArchived: filter == 2)
      .where((m) {
        if (filter == 0) return !m.archived;
        if (filter == 1) return finished.contains(m.id);
        return true;
      }).toList();
    final safePage = page.clamp(0, meds.isEmpty ? 0 : (meds.length - 1) ~/ pageSize).toInt();
    return PageFrame(logo: true, children: [
      const PageTitle('A clear list.\nA calmer routine.'),
      const SizedBox(height: 22),
      ProfileSelector(profileId: selected,
        onSelected: (v) => setState(() { profileId = v; page = 0; })),
      const SizedBox(height: 18),
      ToggleTabs(items: const ['Active', 'Completed', 'All'], value: filter,
        onChange: (i) => setState(() { filter = i; page = 0; })),
      const SizedBox(height: 20),
      SectionHeader(filter == 0 ? 'Active medications' : filter == 1
          ? 'Completed today' : 'All medications', count: '${meds.length}'),
      const SizedBox(height: 13),
      for (final m in meds.skip(safePage * pageSize).take(pageSize))
        Padding(padding: const EdgeInsets.only(bottom: 13),
          child: MedicationTile(medication: m, time: m.firstTime,
            record: s.statusOf(m.id, m.firstTime, DateTime.now()),
            onTap: () => openScreen(context, MedicationDetailPage(medicationId: m.id)),
            onRecord: () => openScreen(context, DoseEntryPage(
              initialProfileId: m.profileId, medicationId: m.id)))),
      if (meds.isEmpty) const SageCard(child: Text('No medications in this category.')),
      PageControls(page: safePage, totalItems: meds.length, pageSize: pageSize,
        onChanged: (v) => setState(() => page = v)),
      const SizedBox(height: 15),
      GreenButton('Add medication', icon: Icons.add,
        onPressed: () => openScreen(context, MedicationFormPage(profileId: selected))),
    ]);
  }
}

class MedicationFormPage extends StatefulWidget{const MedicationFormPage({super.key,this.medicationId,this.profileId});final String? medicationId,profileId;@override State<MedicationFormPage> createState()=>_MedicationFormState();}
class _MedicationFormState extends State<MedicationFormPage>{
  final form=GlobalKey<FormState>();
  final name=TextEditingController(),dosage=TextEditingController(),instructions=TextEditingController(),reason=TextEditingController(),notes=TextEditingController();
  late DateTime start;
  DateTime? end;
  TimeOfDay time=TimeOfDay.now();
  List<TimeOfDay> dailyTimes = [TimeOfDay.now()];
  String frequency='Daily',selectedProfileId='';
  int? dosesPerDay;
  int? intervalHours;
  bool startTimeChosen=false;
  List<int> weekdays=[];
  bool initialized=false;

  @override void didChangeDependencies(){
    super.didChangeDependencies();
    if(initialized)return;
    initialized=true;
    final s=StoreScope.of(context);
    selectedProfileId=widget.profileId??s.currentProfileId;
    start=DateTime.now();
    time=TimeOfDay.now();
    dailyTimes = [time];
    weekdays=[start.weekday];
    final m=widget.medicationId==null?null:s.med(widget.medicationId!);
    if(m!=null){
      selectedProfileId=m.profileId;name.text=m.name;dosage.text=m.dosage;instructions.text=m.instructions;reason.text=m.reason;notes.text=m.notes;
      time=parseTime(m.firstTime);
      dailyTimes=m.times.isEmpty ? [time] : m.times.map(parseTime).toList();
      frequency=m.frequency;dosesPerDay=m.dosesPerDay.clamp(1,12).toInt();intervalHours=m.intervalHours;startTimeChosen=true;
      if(frequency=='Several times daily')intervalHours=intervalHours!.clamp(1,24~/dosesPerDay!).toInt();
      start=DateTime.tryParse(m.startDate)??DateTime.now();end=DateTime.tryParse(m.endDate);
      weekdays=m.weekdays.isNotEmpty?List<int>.from(m.weekdays):[start.weekday];
    }
  }
  @override void dispose(){name.dispose();dosage.dispose();instructions.dispose();reason.dispose();notes.dispose();super.dispose();}
  Future<void> datePicker(bool isEnd) async {final date=await showDatePicker(context:context,initialDate:isEnd?(end??start):start,firstDate:DateTime(2020),lastDate:DateTime(2100));if(date!=null)setState((){if(isEnd){end=date;}else{start=date;}});}
  Future<void> pickTime() async {final value=await showTimePicker(context:context,initialTime:time);if(value!=null)setState((){final changed=storeTime(time)!=storeTime(value);time=value;if(frequency=='Daily'){dailyTimes[0]=value;}if(frequency=='Several times daily'){if(!startTimeChosen){startTimeChosen=true;}else if(changed){dosesPerDay=null;intervalHours=null;}}});}
  Future<void> addDailyTime() async {
    final chosen = await showTimePicker(context: context, initialTime: TimeOfDay.now(),
      helpText: 'Add another scheduled time');
    if (!mounted || chosen == null) return;
    if (dailyTimes.any((t) => storeTime(t) == storeTime(chosen))) {
      message(context, 'This time is already included.'); return;
    }
    setState(() => dailyTimes.add(chosen));
  }

  @override Widget build(BuildContext context){
    final s=StoreScope.of(context),existing=widget.medicationId==null?null:s.med(widget.medicationId!);
    const choices=['Daily','Several times daily','Weekly','As needed'];
    return PageFrame(children:[
      PageTitle(existing==null?'Add a medication.':'Edit medication.',subtitle:'Choose who this medication belongs to.'),const SizedBox(height:23),
      const FormCaption('Profile'),
      ProfileSelector(profileId:selectedProfileId,
        onSelected:(id)=>setState(()=>selectedProfileId=id)),
      const SizedBox(height:23),
      Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        InputField(label:'Medication name',controller:name,hint:'e.g., Vitamin D3',required:true),const SizedBox(height:16),
        InputField(label:'Dosage instructions',controller:dosage,hint:'e.g., 1 capsule after breakfast',required:true),const SizedBox(height:16),
        const FormCaption('Frequency'),DropdownButtonFormField<String>(isExpanded:true,initialValue:frequency,decoration:const InputDecoration(),items:choices.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){if(v!=null)setState((){if(v!=frequency&&v=='Several times daily'){startTimeChosen=false;dosesPerDay=null;intervalHours=null;}frequency=v;});}),
        const SizedBox(height:17),
        if(frequency=='Weekly')...[
            const FormCaption('Repeat on'),
            Wrap(spacing:5,runSpacing:0,children:[for(var day=1;day<=7;day++)FilterChip(label:Text(weekdayShort(day)),selected:weekdays.contains(day),onSelected:(selected)=>setState((){if(selected){weekdays.add(day);weekdays.sort();}else if(weekdays.length>1){weekdays.remove(day);}}))]),
            const SizedBox(height:13),
        ],
        Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[FormCaption(frequency=='Several times daily'?'Starting time':'Scheduled time'),_PickField(frequency=='Several times daily'&&!startTimeChosen?'e.g., 8:00 AM':displayTime(storeTime(time)),pickTime)]),
        if (frequency == 'Daily') ...[
          const SizedBox(height: 11),
          Wrap(spacing: 7, runSpacing: 5, children: [
            for (var i = 0; i < dailyTimes.length; i++)
              InputChip(label: Text(displayTime(storeTime(dailyTimes[i]))),
                onDeleted: dailyTimes.length == 1 ? null : () => setState(() {
                  dailyTimes.removeAt(i); time = dailyTimes.first;
                })),
          ]),
          TextButton.icon(onPressed: addDailyTime,
            icon: const Icon(Icons.add_alarm_outlined),
            label: const Text('Add another daily time')),
        ],
        if(frequency=='Several times daily')...[
          const SizedBox(height:14),
          Row(children:[
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[const FormCaption('Doses per day'),DropdownButtonFormField<int>(key:ValueKey('dose-count-$dosesPerDay'),isExpanded:true,initialValue:dosesPerDay,decoration:const InputDecoration(),hint:const Text('e.g., 3 doses',style:TextStyle(color:MT.muted,fontSize:13,fontWeight:FontWeight.normal)),items:[for(var count=1;count<=12;count++)DropdownMenuItem(value:count,child:Text('$count dose${count==1?'':'s'}'))],onChanged:startTimeChosen?(value){if(value!=null)setState((){dosesPerDay=value;intervalHours=null;});}:null)])),
            const SizedBox(width:15),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[const FormCaption('Time interval'),DropdownButtonFormField<int>(key:ValueKey('time-interval-$dosesPerDay-$intervalHours'),isExpanded:true,initialValue:intervalHours,decoration:const InputDecoration(),hint:const Text('e.g., Every 6 hours',style:TextStyle(color:MT.muted,fontSize:13,fontWeight:FontWeight.normal)),items:[for(var hours=1;hours<=12&&dosesPerDay!=null&&hours*dosesPerDay!<=24;hours++)DropdownMenuItem(value:hours,child:Text('Every $hours hour${hours==1?'':'s'}'))],onChanged:dosesPerDay!=null?(value){if(value!=null)setState(()=>intervalHours=value);}:null)])),
          ]),
        ],
        if(frequency=='Weekly')const Padding(padding:EdgeInsets.only(top:8),child:Text('The schedule repeats on the selected weekdays.',style:TextStyle(color:MT.muted,fontSize:11))),
        const SizedBox(height:17),
        Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[const FormCaption('Start date'),_PickField(shortDate(start),()=>datePicker(false))])),const SizedBox(width:15),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[const FormCaption('End date (optional)'),_PickField(end==null?'Choose date':shortDate(end!),()=>datePicker(true))]))]),
        const SizedBox(height:16),InputField(label:'Reason (optional)',controller:reason,hint:'e.g., Daily supplement'),const SizedBox(height:16),InputField(label:'Notes (optional)',controller:notes,hint:'Additional instructions'),const SizedBox(height:20),
      ])),const SizedBox(height:4),
    ],bottom:Padding(padding:const EdgeInsets.fromLTRB(24,8,24,17),child:GreenButton('Save medication',onPressed:(){
      if(!form.currentState!.validate())return;
      if(end!=null&&end!.isBefore(start)){message(context,'End date cannot be earlier than start date.');return;}
      if(frequency=='Several times daily'&&!startTimeChosen){message(context,'Choose a starting time.');return;}
      if(frequency=='Several times daily'&&(dosesPerDay==null||intervalHours==null)){message(context,'Choose doses per day and a time interval.');return;}
      final selectedDoseCount=dosesPerDay??3,selectedInterval=intervalHours??8;
      final medication=Medication(id:existing?.id??makeId('med'),profileId:selectedProfileId,name:name.text.trim(),dosage:dosage.text.trim(),times:frequency=='Daily' ? (dailyTimes.map(storeTime).toSet().toList()..sort()) : [storeTime(time)],frequency:frequency,intervalHours:selectedInterval,dosesPerDay:selectedDoseCount,weekdays:frequency=='Weekly'?List<int>.from(weekdays):const [],instructions:instructions.text.trim().isEmpty?dosage.text.trim():instructions.text.trim(),reason:reason.text.trim(),notes:notes.text.trim(),startDate:dateKey(start),endDate:end==null?'':dateKey(end!));
      s.saveMedication(medication);message(context,'Medication saved');Navigator.pop(context);
    })));
  }
}
class _PickField extends StatelessWidget{const _PickField(this.value,this.onTap);final String value;final VoidCallback onTap;@override Widget build(BuildContext context)=>InkWell(onTap:onTap,child:Container(height:49,decoration:BoxDecoration(border:Border.all(color:MT.border),borderRadius:BorderRadius.circular(11)),alignment:Alignment.centerLeft,padding:const EdgeInsets.symmetric(horizontal:12),child:Text(value,style:const TextStyle(fontSize:12,color:MT.muted))));}

class MedicationDetailPage extends StatelessWidget{const MedicationDetailPage({super.key,required this.medicationId});final String medicationId;
  @override Widget build(BuildContext context){final s=StoreScope.of(context);final m=s.med(medicationId);if(m==null)return const Scaffold(body:Center(child:Text('Medication removed')));final profile=s.profile(m.profileId);final starting=m.startDate.isEmpty?'today':m.startDate;final ending=m.endDate.isEmpty?'No end date':'Ends ${m.endDate}';return PageFrame(children:[PageTitle('${m.name}.'),const SizedBox(height:24),ProfileSelector(profileId:m.profileId),const SizedBox(height:25),SageCard(padding:const EdgeInsets.all(21),child:Row(children:[const Icon(Icons.medication_outlined,color:MT.forest,size:37),const SizedBox(width:18),Container(color:MT.border,width:1,height:80),const SizedBox(width:18),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(m.dosage,style:const TextStyle(color:MT.forest,fontSize:25,fontWeight:FontWeight.w700)),const SizedBox(height:7),Text(m.scheduleDescription,style:const TextStyle(color:MT.forest,fontSize:13)),const SizedBox(height:7),StatusPill(text:m.archived?'Archived':'Active',taken:!m.archived)]))])),const SizedBox(height:24),const SectionHeader('Dosage instructions'),const SizedBox(height:12),SageCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(m.instructions.isEmpty?'Medication instructions':m.instructions,style:const TextStyle(color:MT.forest,fontSize:15,fontWeight:FontWeight.w700)),const SizedBox(height:9),Text('${m.dosage}. Follow the recorded prescription.',style:const TextStyle(color:MT.muted,fontSize:12,height:1.5))])),const SizedBox(height:23),const SectionHeader('Schedule'),const SizedBox(height:12),SageCard(child:Row(children:[const Icon(Icons.notifications_none_rounded,color:MT.forest),const SizedBox(width:16),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(m.scheduleDescription,style:const TextStyle(color:MT.forest,fontSize:14,fontWeight:FontWeight.w700)),const SizedBox(height:5),Text('Starts $starting · $ending',style:const TextStyle(color:MT.muted,fontSize:11.5)),const SizedBox(height:5),const Text('Phone reminders follow the saved dose time when notifications are enabled.',style:TextStyle(color:MT.muted,fontSize:11))]))])),const SizedBox(height:26),GreenButton('Record Taken / Missed / Skipped',icon:Icons.check_circle_outline,onPressed:()=>openScreen(context,DoseEntryPage(initialProfileId:m.profileId,medicationId:m.id))),const SizedBox(height:12),GreenButton('Edit medication',icon:Icons.edit_outlined,onPressed:()=>openScreen(context,MedicationFormPage(medicationId:m.id))),const SizedBox(height:14),TextButton(onPressed:()=>showDialog<void>(context:context,builder:(c)=>AlertDialog(title:const Text('Remove medication?'),content:Text('Remove ${m.name} from ${profile?.name??'the profile'}? Saved dose records will stay in History.'),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),TextButton(onPressed:(){s.deleteMedication(m.id);Navigator.pop(c);Navigator.pop(context);},child:const Text('Remove',style:TextStyle(color:Colors.red)))])),child:const Text('Remove medication',style:TextStyle(color:Color(0xFFA64F43))))]);}
}

/// A single place to choose a profile, date and scheduled dose to record.
/// Accessible from Home, History and each medication's details.
class DoseEntryPage extends StatefulWidget {
  const DoseEntryPage({super.key, this.initialProfileId, this.medicationId,
    this.initialDate});
  final String? initialProfileId;
  final String? medicationId;
  final DateTime? initialDate;

  @override
  State<DoseEntryPage> createState() => _DoseEntryPageState();
}

class _DoseEntryPageState extends State<DoseEntryPage> {
  late DateTime selectedDate;
  String? selectedProfileId;
  bool initialized = false;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    final initial = widget.initialDate ?? today;
    selectedDate = initial.isAfter(today) ? today : initial;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (initialized) return;
    initialized = true;
    final s = StoreScope.of(context);
    final pinned = widget.medicationId == null ? null : s.med(widget.medicationId!);
    selectedProfileId = pinned?.profileId ?? widget.initialProfileId ?? s.currentProfileId;
  }

  Future<void> _chooseDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate.isAfter(now) ? now : selectedDate,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked != null && mounted) setState(() => selectedDate = picked);
  }

  Future<void> _recordAsNeeded(Medication medication) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      helpText: 'When was this dose given?',
    );
    if (!mounted || time == null) return;
    openScreen(context, DoseLogPage(
      medicationId: medication.id,
      time: storeTime(time),
      date: selectedDate,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final pinned = widget.medicationId == null ? null : s.med(widget.medicationId!);
    final pid = pinned?.profileId ?? selectedProfileId ?? s.currentProfileId;
    final allMeds = s.medicationFor(pid);
    final meds = pinned == null ? allMeds : allMeds.where((m) => m.id == pinned.id).toList();
    final allowed = meds.map((m) => m.id).toSet();
    final slots = s.slotsFor(pid, selectedDate)
      .where((slot) => allowed.contains(slot.medication.id)).toList();
    final asNeeded = meds.where((m) => m.frequency == 'As needed').toList();
    final logged = slots.where((slot) =>
      s.statusOf(slot.medication.id, slot.time, selectedDate) != null).length;

    return PageFrame(children: [
      const PageTitle('Record a\ndose.'),
      const SizedBox(height: 10),
      const Text('Choose the dose, then select Taken, Missed, or Skipped.',
        style: TextStyle(color: MT.muted, fontSize: 13)),
      const SizedBox(height: 23),
      const FormCaption('Person or pet'),
      if (pinned != null && s.profile(pid) != null)
        SageCard(child: Text(s.profile(pid)!.name,
          style: const TextStyle(color: MT.forest, fontWeight: FontWeight.w700)))
      else if (s.profiles.isNotEmpty)
        ProfileSelector(profileId: pid,
          onSelected: (id) => setState(() => selectedProfileId = id)),
      const SizedBox(height: 20),
      const FormCaption('Dose date'),
      SageCard(color: MT.bg, outlined: true,
        onTap: _chooseDate,
        child: Row(children: [
          const Icon(Icons.calendar_month_outlined, color: MT.forest),
          const SizedBox(width: 12),
          Expanded(child: Text(shortDate(selectedDate),
            style: const TextStyle(color: MT.forest, fontWeight: FontWeight.w700))),
          const Icon(Icons.edit_calendar_outlined, color: MT.forest),
        ])),
      const SizedBox(height: 22),
      SectionHeader('Scheduled doses', count: '$logged / ${slots.length} recorded'),
      const SizedBox(height: 11),
      for (final slot in slots)
        Padding(padding: const EdgeInsets.only(bottom: 11),
          child: MedicationTile(
            medication: slot.medication,
            time: slot.time,
            date: selectedDate,
            record: s.statusOf(slot.medication.id, slot.time, selectedDate),
            onTap: () => openScreen(context, DoseLogPage(
              medicationId: slot.medication.id,
              time: slot.time,
              date: selectedDate,
            )),
            onRecord: () => openScreen(context, DoseLogPage(
              medicationId: slot.medication.id,
              time: slot.time,
              date: selectedDate,
            )),
          )),
      if (slots.isEmpty)
        const SageCard(child: Text('No scheduled doses for this date. '
          'Try another date or check the medication schedule.')),
      if (asNeeded.isNotEmpty) ...[
        const SizedBox(height: 19),
        const SectionHeader('As-needed medications'),
        const SizedBox(height: 11),
        for (final medication in asNeeded)
          Padding(padding: const EdgeInsets.only(bottom: 11),
            child: SageCard(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(medication.name, style: const TextStyle(
                  color: MT.forest, fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 5),
                Text(medication.dosage,
                  style: const TextStyle(color: MT.muted, fontSize: 12)),
                const SizedBox(height: 9),
                GreenButton('Record as-needed dose',
                  onPressed: () => _recordAsNeeded(medication)),
              ],
            ))),
      ],
      if (allMeds.isEmpty) ...[
        const SizedBox(height: 18),
        GreenButton('Add medication', icon: Icons.add,
          onPressed: () => openScreen(context, MedicationFormPage(profileId: pid))),
      ],
      const SizedBox(height: 18),
      GreenButton('View medication history', light: true,
        icon: Icons.history,
        onPressed: () => openScreen(context, HistoryLogPage(profileId: pid))),
    ]);
  }
}

class DoseLogPage extends StatefulWidget {
  const DoseLogPage({super.key,required this.medicationId,required this.time,required this.date});
  final String medicationId,time;
  final DateTime date;
  @override State<DoseLogPage> createState()=>_DoseLogState();
}
class _DoseLogState extends State<DoseLogPage> {
  DoseStatus selected=DoseStatus.taken;
  bool initialized=false;
  @override void didChangeDependencies(){
    super.didChangeDependencies();
    if(initialized)return;
    initialized=true;
    selected=StoreScope.of(context).statusOf(widget.medicationId,widget.time,widget.date)?.status??DoseStatus.taken;
  }
  @override Widget build(BuildContext context) {
    final s=StoreScope.of(context);
    final m=s.med(widget.medicationId);
    final current=s.statusOf(widget.medicationId,widget.time,widget.date);
    if(m==null && current==null)return const Scaffold(body:Center(child:Text('Dose record not found')));
    final p=s.profile(current?.profileId ?? m!.profileId);
    return PageFrame(
      children:[
        const PageTitle('One dose.\nOne clear record.'),
        const SizedBox(height:19),
        Text('${p?.name??'Profile'} · ${prettyDate(widget.date)}',style:const TextStyle(color:MT.muted,fontSize:12)),
        const SizedBox(height:19),
        if (m != null)
          MedicationTile(medication:m,time:widget.time,record:current)
        else SageCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(current!.medicationName.isEmpty ? 'Removed medication' : current.medicationName,
            style: const TextStyle(color: MT.forest, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text('${current.medicationDosage} · ${displayTime(widget.time)}',
            style: const TextStyle(color: MT.muted)),
          const Text('Saved historical record · This medication was removed.',
            style: TextStyle(color: MT.muted, fontSize: 11)),
        ])),
        const SizedBox(height:25),
        const SectionHeader('Update dose status'),
        const SizedBox(height:13),
        for(final status in DoseStatus.values)Padding(
          padding:const EdgeInsets.only(bottom:15),
          child:InkWell(
            key: ValueKey('dose-status-${status.name}'),
            onTap:()=>setState(()=>selected=status),
            child:Container(
              padding:const EdgeInsets.symmetric(horizontal:17,vertical:19),
              decoration:BoxDecoration(
                color:status==selected?MT.sage:MT.bg,
                borderRadius:BorderRadius.circular(15),
                border:Border.all(color:status==selected?MT.forest:MT.border,width:status==selected?1.5:1),
              ),
              child:Row(children:[
                CircleAvatar(radius:13,backgroundColor:status==selected?MT.forest:MT.bg,child:status==selected
                  ?const Icon(Icons.check,color:MT.white,size:17)
                  :const Icon(Icons.circle_outlined,color:MT.border,size:20)),
                const SizedBox(width:19),
                Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  Text(status.name[0].toUpperCase()+status.name.substring(1),style:const TextStyle(color:MT.forest,fontSize:18,fontWeight:FontWeight.w700)),
                  const SizedBox(height:7),
                  Text(switch(status){
                    DoseStatus.taken=>'Medication was taken or given',
                    DoseStatus.missed=>'Scheduled dose was not taken',
                    DoseStatus.skipped=>'Intentionally not administered',
                  },style:const TextStyle(color:MT.muted,fontSize:12)),
                ])),
              ]),
            ),
          ),
        ),
        const SizedBox(height:14),
      ],
      bottom:Padding(
        padding:const EdgeInsets.fromLTRB(24,10,24,22),
        child:Column(mainAxisSize:MainAxisSize.min,children:[
          GreenButton('Save dose record',onPressed:(){
            final messenger = ScaffoldMessenger.of(context);
            s.recordDose(widget.medicationId,widget.time,widget.date,selected);
            Navigator.pop(context);
            messenger.showSnackBar(SnackBar(
              content: Text('Dose saved as ${selected.name.toUpperCase()}. '
                'You can review it in History.'),
              backgroundColor: MT.forest,
            ));
          }),
          const SizedBox(height:13),
          const Text('Records reflect the status you enter.',style:TextStyle(color:MT.muted,fontSize:11)),
        ]),
      ),
    );
  }
}
