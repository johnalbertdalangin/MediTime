import 'package:flutter/material.dart';
import 'reminder_notifications.dart';
import 'models.dart';
import 'store.dart';
import 'scope.dart';
import 'theme.dart';
import 'components.dart';
import 'flows.dart';
import 'reports.dart';
import 'preferences.dart';
import 'onboarding.dart';

class WelcomePage extends StatefulWidget {const WelcomePage({super.key});@override State<WelcomePage> createState()=>_WelcomeState();}
class _WelcomeState extends State<WelcomePage> {
  final email=TextEditingController();final password=TextEditingController();final form=GlobalKey<FormState>();
  @override void dispose(){email.dispose();password.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(backgroundColor:MT.bg,body:SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(24,40,24,22),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const SizedBox(height:8),
    const Align(alignment:Alignment.center,child:Wordmark()),
    const SizedBox(height:30),
    SageCard(color:MT.sage,radius:24,shadow:true,padding:const EdgeInsets.symmetric(horizontal:27,vertical:51),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[PageTitle('A little reminder.\nA lot of care.'),SizedBox(height:23),Text('For your people. For your pets.',style:TextStyle(color:MT.muted,fontSize:14))])),
    const SizedBox(height:44),const Text('Welcome back',style:TextStyle(color:MT.forest,fontSize:21,fontWeight:FontWeight.w700)),const SizedBox(height:22),Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      TextFormField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Email address',hintText:'you@example.com'),validator:(v)=>v==null||!v.contains('@')?'Enter a valid email address':null),const SizedBox(height:17),TextFormField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'Password',hintText:'••••••••••'),validator:(v)=>v==null||v.isEmpty?'Enter your password':null),
    ])),const SizedBox(height:51),GreenButton('Sign in',onPressed:(){
      if (!form.currentState!.validate()) return;
      final error = StoreScope.of(context).signIn(email.text, password.text);
      if (error != null) message(context,error);
    }),
    const SizedBox(height:14),
    GreenButton('Create a new account',light:true,onPressed:()=>openScreen(context,const SignUpPage())),
    const SizedBox(height:16),
  ]))));
}

class MainShell extends StatefulWidget {const MainShell({super.key});@override State<MainShell> createState()=>_MainShellState();}
class _MainShellState extends State<MainShell> {
  int tab=0;
  void setTab(int v){if(v==2){openScreen(context,const MedicationFormPage());return;}setState(()=>tab=v);}
  @override Widget build(BuildContext context){final widgets=[TodayPanel(onNavigate:setTab),CareCirclePanel(onNavigate:setTab),const SizedBox.shrink(),HistoryOverviewPanel(onNavigate:setTab),RemindersPanel(onNavigate:setTab)];return Scaffold(backgroundColor:MT.bg,body:SafeArea(child:widgets[tab]),bottomNavigationBar:SafeArea(top:false,child:Container(decoration:const BoxDecoration(border:Border(top:BorderSide(color:MT.border,width:.9)),color:MT.bg),padding:const EdgeInsets.fromLTRB(6,7,6,9),child:Row(children:[_nav(0,Icons.home_outlined,'Today'),_nav(1,Icons.people_outline,'Profiles'),_nav(2,Icons.add,'Add'),_nav(3,Icons.access_time_rounded,'History'),_nav(4,Icons.notifications_none_outlined,'Alerts')]))));}
  Widget _nav(int id,IconData ico,String title){final selected=tab==id;return Expanded(child:InkWell(onTap:()=>setTab(id),child:Column(mainAxisSize:MainAxisSize.min,children:[id==2?const CircleAvatar(radius:23,backgroundColor:MT.forest,child:Icon(Icons.add,size:32,color:MT.white)):SizedBox(height:46,child:Center(child:Icon(ico,size:24,color:MT.forest))),const SizedBox(height:3),Text(title,style:TextStyle(color:MT.forest,fontWeight:selected?FontWeight.w800:FontWeight.w400,fontSize:11.5))])));}
}

class TodayPanel extends StatefulWidget {const TodayPanel({super.key,required this.onNavigate});final ValueChanged<int> onNavigate;@override State<TodayPanel> createState()=>_TodayState();}
class _TodayState extends State<TodayPanel> {DateTime date=DateTime.now();
  @override Widget build(BuildContext context){final s=StoreScope.of(context);final slots=s.slotsFor(s.currentProfileId,date);final done=slots.where((o)=>s.statusOf(o.medication.id,o.time,date)?.status==DoseStatus.taken).length;return Column(children:[PageHeader(logo:true,onSettings:()=>openScreen(context,const SettingsPage())),Expanded(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(24,4,24,20),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const PageTitle('Care starts\nwith a routine.'),const SizedBox(height:28),const ProfileSelector(),const SizedBox(height:18),
    SageCard(color:MT.forest,shadow:true,padding:const EdgeInsets.fromLTRB(20,14,20,18),child:Column(children:[Row(children:[Text('$done / ${slots.length}',style:const TextStyle(color:MT.white,fontSize:39,fontWeight:FontWeight.w800)),const SizedBox(width:20),Container(width:1,height:34,color:MT.mint),const SizedBox(width:20),const Expanded(child:Text('doses taken today',style:TextStyle(color:MT.white,fontSize:13)))]),const SizedBox(height:14),ClipRRect(borderRadius:BorderRadius.circular(40),child:LinearProgressIndicator(value:slots.isEmpty?0:done/slots.length,minHeight:9,color:MT.orange,backgroundColor:const Color(0xFF789F88)))])),
    const SizedBox(height:18),_WeekStrip(selected:date,onSelected:(value)=>setState(()=>date=value)),
    const SizedBox(height:17),SectionHeader('Your schedule',action:'View all',onAction:()=>openScreen(context,DailySchedulePage(initialDate:date))),const SizedBox(height:12),if(slots.isEmpty)const SageCard(child:Text('No medications scheduled for this day.')),
    ...slots.take(2).map((o)=>Padding(padding:const EdgeInsets.only(bottom:12),child:MedicationTile(medication:o.medication,time:o.time,date:date,record:s.statusOf(o.medication.id,o.time,date),onTap:()=>openScreen(context,MedicationDetailPage(medicationId:o.medication.id)),onRecord:()=>openScreen(context,DoseLogPage(medicationId:o.medication.id,time:o.time,date:date))))),
    if(slots.length>2)Text('${slots.length-2} more reminder${slots.length-2==1?'':'s'} at ${displayTime(slots[2].time)}',style:const TextStyle(color:MT.muted,fontSize:12)),
  ])))]);}
}

/// Full daily schedule; unlike the medication directory, this shows every dose
/// slot for the selected date, including separate morning/evening doses.
class DailySchedulePage extends StatefulWidget {
  const DailySchedulePage({super.key,required this.initialDate});
  final DateTime initialDate;
  @override State<DailySchedulePage> createState()=>_DailySchedulePageState();
}
class _DailySchedulePageState extends State<DailySchedulePage> {
  late DateTime selectedDate;
  @override void initState(){super.initState();selectedDate=widget.initialDate;}
  @override Widget build(BuildContext context){
    final s=StoreScope.of(context);
    final slots=s.slotsFor(s.currentProfileId,selectedDate);
    final taken=slots.where((o)=>s.statusOf(o.medication.id,o.time,selectedDate)?.status==DoseStatus.taken).length;
    return PageFrame(children:[
      const PageTitle('Your daily\nschedule.'),
      const SizedBox(height:20),const ProfileSelector(),const SizedBox(height:18),
      _WeekStrip(selected:selectedDate,onSelected:(day)=>setState(()=>selectedDate=day)),
      const SizedBox(height:22),
      SectionHeader('Scheduled doses',count:'$taken / ${slots.length} taken'),
      const SizedBox(height:13),
      if(slots.isEmpty)const SageCard(child:Text('No scheduled doses today. Weekly medicines only appear on their scheduled day. As-needed medicines are recorded from their details.')),
      for(final dose in slots)Padding(padding:const EdgeInsets.only(bottom:12),
        child:MedicationTile(
          medication:dose.medication,time:dose.time,date:selectedDate,
          record:s.statusOf(dose.medication.id,dose.time,selectedDate),
          onTap:()=>openScreen(context,MedicationDetailPage(medicationId:dose.medication.id)),
          onRecord:()=>openScreen(context,DoseLogPage(medicationId:dose.medication.id,time:dose.time,date:selectedDate)),
        )),
      const SizedBox(height:16),
      GreenButton('Manage medications',light:true,onPressed:()=>openScreen(context,const MedicationListPage())),
    ]);
  }
}

class CareCirclePanel extends StatefulWidget {
  const CareCirclePanel({super.key, required this.onNavigate});
  final ValueChanged<int> onNavigate;
  @override State<CareCirclePanel> createState()=>_CareCircleState();
}
class _CareCircleState extends State<CareCirclePanel> {
  int selected=0;
  final searchController=TextEditingController();
  String searchQuery='';
  @override void dispose(){searchController.dispose();super.dispose();}
  @override Widget build(BuildContext context) {
    final s=StoreScope.of(context);
    final query=searchQuery.trim().toLowerCase();
    final people=s.profiles.where((p)=>p.kind==ProfileKind.person && (query.isEmpty || '${p.name} ${p.relationship}'.toLowerCase().contains(query))).toList();
    final pets=s.profiles.where((p)=>p.kind==ProfileKind.pet && (query.isEmpty || '${p.name} ${p.species} ${p.breed}'.toLowerCase().contains(query))).toList();
    return Column(children:[
      const PageHeader(logo:true,back:false),
      Expanded(child:SingleChildScrollView(
        padding:const EdgeInsets.fromLTRB(24,5,24,20),
        child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          const PageTitle('A place for\neveryone.'),
          const SizedBox(height:35),
          SageCard(
            color:MT.bg,shadow:true,outlined:true,padding:const EdgeInsets.all(4),
            child:Row(children:[
              for (var i=0;i<2;i++) Expanded(child:InkWell(
                onTap:()=>setState(()=>selected=i),
                child:Container(
                  height:43,
                  decoration:BoxDecoration(color:selected==i?MT.forest:null,borderRadius:BorderRadius.circular(9)),
                  child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[
                    Icon(i==0?Icons.people_outline:Icons.pets_outlined,color:selected==i?MT.white:MT.forest),
                    const SizedBox(width:10),
                    Text(i==0?'People':'Pets',style:TextStyle(fontWeight:FontWeight.w700,color:selected==i?MT.white:MT.forest)),
                  ]),
                ),
              )),
            ]),
          ),
          const SizedBox(height:18),
          TextField(
            controller:searchController,
            onChanged:(value)=>setState(()=>searchQuery=value),
            decoration:InputDecoration(
              hintText:'Search profiles',
              prefixIcon:const Icon(Icons.search,color:MT.muted),
              suffixIcon:searchQuery.isEmpty?null:IconButton(icon:const Icon(Icons.close),onPressed:(){searchController.clear();setState(()=>searchQuery='');}),
              filled:true,fillColor:const Color(0xFFFFFEFB),
              border:OutlineInputBorder(borderRadius:BorderRadius.circular(13),borderSide:const BorderSide(color:MT.border)),
              enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(13),borderSide:const BorderSide(color:MT.border)),
            ),
          ),
          const SizedBox(height:22),
          if(selected==0)...[
            const SectionHeader('People'),const SizedBox(height:15),
            for(final p in people)Padding(
              padding:const EdgeInsets.only(bottom:13),
              child:ProfileTile(profile:p,subtitle:'${p.relationship} · ${s.medicationFor(p.id).length} medications',onTap:()=>openScreen(context,ProfileDetailPage(profileId:p.id))),
            ),
            const SizedBox(height:16),
          ],
          if(selected==1)...[
            const SectionHeader('Pets'),const SizedBox(height:15),
            for(final p in pets)Padding(
              padding:const EdgeInsets.only(bottom:13),
              child:ProfileTile(profile:p,subtitle:'${p.species} · ${s.medicationFor(p.id).length} medications',onTap:()=>openScreen(context,ProfileDetailPage(profileId:p.id))),
            ),
          ],
          const SizedBox(height:24),
          GreenButton('Add a person or pet',icon:Icons.people_outline,onPressed:()=>showModalBottomSheet<void>(
            context:context,showDragHandle:true,backgroundColor:MT.bg,
            builder:(sheetContext)=>SafeArea(child:Padding(
              padding:const EdgeInsets.fromLTRB(24,10,24,30),
              child:Column(mainAxisSize:MainAxisSize.min,children:[
                const SectionHeader('Who are you caring for?'),
                const SizedBox(height:20),
                GreenButton('Add a person',onPressed:(){
                  Navigator.pop(sheetContext);
                  openScreen(context,const PersonFormPage());
                }),
                const SizedBox(height:12),
                GreenButton('Add a pet',light:true,onPressed:(){
                  Navigator.pop(sheetContext);
                  openScreen(context,const PetFormPage());
                }),
              ]),
            )),
          )),
        ]),
      )),
    ]);
  }
}

class HistoryOverviewPanel extends StatefulWidget {const HistoryOverviewPanel({super.key,required this.onNavigate});final ValueChanged<int> onNavigate;@override State<HistoryOverviewPanel> createState()=>_HistoryOverviewState();}
class _HistoryOverviewState extends State<HistoryOverviewPanel>{DateTime weekEnd=DateTime.now();
  @override Widget build(BuildContext context){final s=StoreScope.of(context);final start=weekEnd.subtract(const Duration(days:6));final logs=s.logsFor(s.currentProfileId,start:start,end:weekEnd);final taken=logs.where((e)=>e.status==DoseStatus.taken).length,missed=logs.where((e)=>e.status==DoseStatus.missed).length,skipped=logs.where((e)=>e.status==DoseStatus.skipped).length;
    return Column(children:[const PageHeader(logo:true),Expanded(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(24,2,24,20),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const PageTitle('Small steps.\nSteady care.'),const SizedBox(height:19),const ProfileSelector(),const SizedBox(height:13),SageCard(padding:const EdgeInsets.symmetric(vertical:10,horizontal:16),child:Row(children:[IconButton(onPressed:()=>setState(()=>weekEnd=weekEnd.subtract(const Duration(days:7))),icon:const Icon(Icons.chevron_left_rounded,size:20,color:MT.forest)),Expanded(child:Text('${monthShort(start.month)} ${start.day} – ${monthShort(weekEnd.month)} ${weekEnd.day}, ${weekEnd.year}',textAlign:TextAlign.center,style:const TextStyle(fontWeight:FontWeight.w700,color:MT.forest,fontSize:13))),IconButton(onPressed:()=>setState(()=>weekEnd=weekEnd.add(const Duration(days:7))),icon:const Icon(Icons.chevron_right_rounded,size:20,color:MT.forest))])),
      const SizedBox(height:12),SageCard(child:Row(mainAxisAlignment:MainAxisAlignment.spaceAround,children:[_Metric('$taken','Taken'),_Metric('$missed','Missed'),_Metric('$skipped','Skipped')])),const SizedBox(height:13),Text('Total ${logs.length} doses',style:const TextStyle(color:MT.muted,fontSize:12)),const SizedBox(height:15),SageCard(padding:const EdgeInsets.fromLTRB(14,22,14,10),child:SizedBox(height:115,child:Row(crossAxisAlignment:CrossAxisAlignment.end,children:[for(int i=0;i<7;i++)Expanded(child:Builder(builder:(context){final d=start.add(Duration(days:i));final count=s.logsFor(s.currentProfileId,start:d,end:d).where((r)=>r.status==DoseStatus.taken).length;return Column(mainAxisAlignment:MainAxisAlignment.end,children:[Text('$count',style:const TextStyle(color:MT.muted,fontSize:10)),const SizedBox(height:4),Container(width:24,height:20.0+(count*12.0).clamp(0.0,62.0).toDouble(),color:MT.sage,child:Align(alignment:Alignment.bottomCenter,child:Container(height:(count*12.0).clamp(0.0,62.0).toDouble(),width:24,decoration:BoxDecoration(color:MT.forest.withValues(alpha:.75),borderRadius:BorderRadius.circular(5))))),const SizedBox(height:7),Text(weekdayShort(d.weekday)[0],style:const TextStyle(color:MT.muted,fontSize:10))]);} ))]))),
      const SizedBox(height:17),SectionHeader('Recent records',action:'View all',onAction:()=>openScreen(context,const HistoryLogPage())),const SizedBox(height:9),...logs.take(3).map((r){final m=s.med(r.medicationId);if(m==null)return const SizedBox.shrink();return Padding(padding:const EdgeInsets.only(bottom:10),child:MedicationTile(medication:m,time:r.time,record:r,compact:true,onTap:()=>openScreen(context,DoseLogPage(medicationId:m.id,time:r.time,date:DateTime.parse(r.date)))));}),
      const SizedBox(height:12),GreenButton('Create PDF report',icon:Icons.description_outlined,onPressed:()=>openScreen(context,const PrintSelectionPage())),
    ])))]);
  }
}
class _Metric extends StatelessWidget {const _Metric(this.value,this.label);final String value,label;@override Widget build(BuildContext context)=>Column(children:[Text(value,style:const TextStyle(color:MT.forest,fontSize:28,fontWeight:FontWeight.w800)),Text(label,style:const TextStyle(color:MT.muted,fontSize:11))]);}

class RemindersPanel extends StatelessWidget {const RemindersPanel({super.key,required this.onNavigate});final ValueChanged<int> onNavigate;
  @override Widget build(BuildContext context){final s=StoreScope.of(context);return Column(children:[const PageHeader(logo:true),Expanded(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(24,4,24,24),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const PageTitle('A gentle nudge.\nRight on time.'),const SizedBox(height:25),SageCard(child:Row(children:[const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Medication reminders',style:TextStyle(color:MT.forest,fontWeight:FontWeight.w700)),SizedBox(height:4),Text('Your daily care schedule',style:TextStyle(color:MT.muted,fontSize:12))])),Switch.adaptive(value:s.allMedicationReminders,activeTrackColor:MT.forest,onChanged:(v)async{if(v){final allowed=await ReminderNotifications.requestPermissions(force: true);if(!context.mounted)return;if(!allowed){message(context,'Allow notifications and exact alarms to receive medication alerts.');return;}}s.updateReminders(all:v);await ReminderNotifications.sync(s,force:true);})])),
    const SizedBox(height:18),
    SectionHeader('Today · ${s.selectedProfile.name}'),const SizedBox(height:10),...s.slotsFor(s.currentProfileId,DateTime.now()).map((o)=>Padding(padding:const EdgeInsets.only(bottom:10),child:MedicationTile(medication:o.medication,time:o.time,date:DateTime.now(),record:s.statusOf(o.medication.id,o.time,DateTime.now()),compact:true,onTap:()=>openScreen(context,DoseLogPage(medicationId:o.medication.id,time:o.time,date:DateTime.now()))))),
    if(!s.allMedicationReminders)const Padding(padding:EdgeInsets.symmetric(vertical:14),child:SageCard(child:Text('Reminders are turned off. Scheduled doses will still appear here for your records.'))),
    for(final pet in s.profiles.where((p)=>p.kind==ProfileKind.pet && p.id!=s.currentProfileId))...[
      const SizedBox(height:12),SectionHeader('${pet.name} · Pet'),const SizedBox(height:10),
      ...s.slotsFor(pet.id,DateTime.now()).take(2).map((o)=>Padding(padding:const EdgeInsets.only(bottom:10),child:MedicationTile(medication:o.medication,time:o.time,date:DateTime.now(),record:s.statusOf(o.medication.id,o.time,DateTime.now()),compact:true,onTap:()=>openScreen(context,DoseLogPage(medicationId:o.medication.id,time:o.time,date:DateTime.now()))))),
    ],
    const SizedBox(height:18),GreenButton('Reminder settings',light:true,icon:Icons.settings_outlined,onPressed:()=>openScreen(context,const ReminderSettingsPage())),const SizedBox(height:12),GreenButton('Preferences',light:true,icon:Icons.tune_rounded,onPressed:()=>openScreen(context,const SettingsPage())),
  ])))]);}
}


class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.selected, required this.onSelected});
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;
  @override Widget build(BuildContext context) {
    final weekStart=selected.subtract(Duration(days:selected.weekday%7));
    return SageCard(
      padding:const EdgeInsets.all(5),
      child:Row(children:[
        for(var i=0;i<7;i++)
          Expanded(child:Builder(builder:(context){
            final day=weekStart.add(Duration(days:i));
            final active=dateKey(day)==dateKey(selected);
            return InkWell(onTap:()=>onSelected(day),child:Container(
              padding:const EdgeInsets.symmetric(vertical:7),
              decoration:BoxDecoration(color:active?MT.forest:null,borderRadius:BorderRadius.circular(11)),
              child:Column(children:[
                Text(weekdayShort(day.weekday),style:TextStyle(color:active?MT.white:MT.forest,fontSize:11)),
                const SizedBox(height:7),
                Text('${day.day}',style:TextStyle(color:active?MT.white:MT.forest,fontSize:17,fontWeight:FontWeight.w700)),
              ]),
            ));
          })),
      ]),
    );
  }
}
