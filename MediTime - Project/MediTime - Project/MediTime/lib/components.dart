import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'models.dart';
import 'profile_photo.dart';
import 'store.dart';
import 'scope.dart';
import 'theme.dart';

void openScreen(BuildContext context,Widget page) => Navigator.of(context).push(MaterialPageRoute(builder:(_)=>page));
void message(BuildContext c,String text)=>ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(text),backgroundColor:MT.forest));

class CapsuleMark extends StatelessWidget {
  const CapsuleMark({super.key,this.size=24});final double size;
  @override Widget build(BuildContext context)=>SizedBox(width:size,height:size,child:CustomPaint(painter:_PillPainter()));
}
class _PillPainter extends CustomPainter {
  @override void paint(Canvas canvas,Size size){
    canvas.save();canvas.translate(size.width/2,size.height/2);canvas.rotate(.65);
    final r=RRect.fromRectAndRadius(Rect.fromLTWH(-size.width*.28,-size.height*.44,size.width*.56,size.height*.88),Radius.circular(size.width*.27));
    final fill=Paint()..color=MT.white;canvas.drawRRect(r,fill);
    final bottom=Path()..addRRect(r);canvas.save();canvas.clipPath(bottom);
    canvas.drawRect(Rect.fromLTWH(-size.width/2,0,size.width,size.height),Paint()..color=const Color(0xFFE7B46F));
    canvas.restore();canvas.drawLine(Offset(-size.width*.28,0),Offset(size.width*.28,0),Paint()..color=MT.forest..strokeWidth=1.6);
    canvas.drawRRect(r,Paint()..color=MT.forest..style=PaintingStyle.stroke..strokeWidth=2.3);canvas.restore();
  }
  @override bool shouldRepaint(covariant CustomPainter oldDelegate)=>false;
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key});
  @override Widget build(BuildContext context)=>Row(mainAxisSize:MainAxisSize.min,children:[const CapsuleMark(size:23),const SizedBox(width:7),Text.rich(TextSpan(children:[const TextSpan(text:'Medi',style:TextStyle(color:MT.dark,fontSize:20,fontWeight:FontWeight.w800,letterSpacing:-0.6)),const TextSpan(text:'Time',style:TextStyle(color:MT.forest,fontSize:20,fontWeight:FontWeight.w800,letterSpacing:-0.6))]),maxLines:1,overflow:TextOverflow.visible)]);
}

class PageHeader extends StatelessWidget {
  const PageHeader({super.key,this.back=false,this.logo=false,this.bell=false,this.onBell,this.onSettings});
  final bool back,logo,bell;final VoidCallback? onBell,onSettings;
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.fromLTRB(24,7,24,10),child:SizedBox(height:43,child:Row(children:[if(logo)const Wordmark(),const Spacer(),if(onSettings!=null)IconButton(tooltip:'Account & settings',onPressed:onSettings,icon:const Icon(Icons.account_circle_outlined,size:25,color:MT.forest)),if(bell)Stack(clipBehavior:Clip.none,children:[IconButton(onPressed:onBell,icon:const Icon(Icons.notifications_none_rounded,size:25,color:MT.forest)),const Positioned(top:6,right:10,child:CircleAvatar(radius:4,backgroundColor:MT.orange))]),if(back)IconButton(icon:const Icon(Icons.chevron_left_rounded,color:MT.forest,size:28),onPressed:()=>Navigator.of(context).maybePop())])));
}

class PageFrame extends StatelessWidget {
  const PageFrame({super.key,required this.children,this.logo=false,this.back=true,this.bottom,this.scroll=true,this.onBell,this.bell=false,this.padding=const EdgeInsets.fromLTRB(24,10,24,24)});
  final List<Widget> children;final bool logo,back,scroll,bell;final Widget? bottom;final VoidCallback? onBell;final EdgeInsets padding;
  @override Widget build(BuildContext context)=>Scaffold(backgroundColor:MT.bg,body:SafeArea(child:Column(children:[PageHeader(logo:logo,back:back,bell:bell,onBell:onBell),Expanded(child:scroll?SingleChildScrollView(physics:const ClampingScrollPhysics(),padding:padding,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:children)):Padding(padding:padding,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:children))),if(bottom!=null && MediaQuery.viewInsetsOf(context).bottom==0)bottom!])),);
}

class PageTitle extends StatelessWidget {const PageTitle(this.text,{super.key,this.subtitle,this.compact=false});final String text;final String? subtitle;final bool compact;
  @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(text,style:TextStyle(color:MT.forest,fontSize:compact?30:34,fontWeight:FontWeight.w800,height:1.08,letterSpacing:-.9)),if(subtitle!=null)...[const SizedBox(height:15),Text(subtitle!,style:const TextStyle(color:MT.muted,fontSize:13.5,height:1.4))]]);
}
class SectionHeader extends StatelessWidget {const SectionHeader(this.title,{super.key,this.action,this.onAction,this.count});final String title;final String? action,count;final VoidCallback? onAction;
  @override Widget build(BuildContext context)=>Row(children:[Expanded(child:Text(title,style:const TextStyle(color:MT.forest,fontSize:20,fontWeight:FontWeight.w700))),if(count!=null)Text(count!,style:const TextStyle(color:MT.forest,fontWeight:FontWeight.w700)),if(action!=null)TextButton(onPressed:onAction,style:TextButton.styleFrom(foregroundColor:MT.forest),child:Text(action!,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:12)))]);
}

class SageCard extends StatelessWidget {
  const SageCard({super.key,required this.child,this.padding=const EdgeInsets.all(16),this.onTap,this.color=MT.sage,this.radius=15,this.outlined=false,this.shadow=false});
  final Widget child;final EdgeInsets padding;final VoidCallback? onTap;final Color color;final double radius;final bool outlined,shadow;
  @override Widget build(BuildContext context){final b=BoxDecoration(color:color,borderRadius:BorderRadius.circular(radius),border:outlined?Border.all(color:MT.border):null,boxShadow:shadow?[BoxShadow(color:Colors.black.withValues(alpha:.15),blurRadius:3,offset:const Offset(0,3))]:null);return Material(color:Colors.transparent,child:InkWell(borderRadius:BorderRadius.circular(radius),onTap:onTap,child:Ink(decoration:b,child:Padding(padding:padding,child:child))));}
}

class GreenButton extends StatelessWidget {
  const GreenButton(this.label,{super.key,required this.onPressed,this.icon,this.minHeight=47,this.light=false});
  final String label;final VoidCallback? onPressed;final IconData? icon;final double minHeight;final bool light;
  @override Widget build(BuildContext context)=>SizedBox(width:double.infinity,height:minHeight,child:ElevatedButton.icon(onPressed:onPressed,icon:icon==null?const SizedBox.shrink():Icon(icon,size:18),label:Text(label),style:ElevatedButton.styleFrom(backgroundColor:light?MT.sage:MT.forest,foregroundColor:light?MT.forest:MT.white,elevation:2,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)))));
}

class ToggleTabs extends StatelessWidget {const ToggleTabs({super.key,required this.items,required this.value,required this.onChange});final List<String> items;final int value;final ValueChanged<int> onChange;
  @override Widget build(BuildContext context)=>Row(children:[for(var i=0;i<items.length;i++)Expanded(child:Padding(padding:EdgeInsets.only(right:i==items.length-1?0:6),child:SageCard(color:i==value?MT.forest:MT.bg,outlined:false,onTap:()=>onChange(i),radius:10,shadow:true,padding:const EdgeInsets.symmetric(vertical:11,horizontal:4),child:Text(items[i],textAlign:TextAlign.center,style:TextStyle(fontSize:12.5,fontWeight:FontWeight.w700,color:i==value?MT.white:MT.forest)))))]);
}

class AvatarBadge extends StatelessWidget {const AvatarBadge({super.key,required this.profile,this.size=38});final CareProfile profile;final double size;
  @override Widget build(BuildContext context)=>ProfilePhotoAvatar(kind:profile.kind,photoBase64:profile.photoBase64,initials:profile.initials,size:size);
}

class ProfileTile extends StatelessWidget {const ProfileTile({super.key,required this.profile,required this.onTap,this.subtitle});final CareProfile profile;final VoidCallback onTap;final String? subtitle;
  @override Widget build(BuildContext context)=>SageCard(onTap:onTap,child:Row(children:[AvatarBadge(profile:profile,size:43),const SizedBox(width:13),Container(width:1,height:43,color:MT.border),const SizedBox(width:13),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(profile.name,style:const TextStyle(fontSize:16,fontWeight:FontWeight.w700,color:MT.dark)),const SizedBox(height:3),Text(subtitle??profile.subtitle,style:const TextStyle(fontSize:12.5,color:MT.dark))])),const Icon(Icons.chevron_right,color:MT.forest,size:22)]));
}

class ProfileSelector extends StatelessWidget {
  const ProfileSelector({super.key,this.profileId,this.onSelected});
  final String? profileId;
  final ValueChanged<String>? onSelected;
  @override
  Widget build(BuildContext context) {
    final s=StoreScope.of(context);
    final selected=s.profile(profileId??s.currentProfileId)??s.selectedProfile;
    return SageCard(
      color:MT.bg,outlined:true,shadow:true,padding:const EdgeInsets.all(10),
      onTap:()=>showModalBottomSheet<void>(
        context:context,backgroundColor:MT.bg,showDragHandle:true,
        builder:(ctx)=>SafeArea(
          child:Padding(
            padding:const EdgeInsets.all(20),
            child:Column(mainAxisSize:MainAxisSize.min,children:[
              const SectionHeader('Choose a profile'),
              const SizedBox(height:14),
              ConstrainedBox(
                constraints:BoxConstraints(maxHeight:MediaQuery.sizeOf(ctx).height*.65),
                child:ListView.builder(
                  shrinkWrap:true,
                  itemCount:s.profiles.length,
                  itemBuilder:(context,index){
                    final p=s.profiles[index];
                    return Column(mainAxisSize:MainAxisSize.min,children:[
                      ListTile(
                        leading:AvatarBadge(profile:p),
                        title:Text(p.name),
                        subtitle:Text(p.kind==ProfileKind.pet?'Pet':'Person'),
                        onTap:(){
                          Navigator.pop(ctx);
                          if(onSelected!=null){onSelected!(p.id);}else{s.selectProfile(p.id);}
                        },
                      ),
                      const Divider(color:MT.border),
                    ]);
                  },
                ),
              ),
            ]),
          ),
        ),
      ),
      child:Row(children:[
        AvatarBadge(profile:selected,size:35),
        const SizedBox(width:10),
        Expanded(child:Text(selected.name,style:const TextStyle(color:MT.dark,fontSize:14,fontWeight:FontWeight.w700))),
        const Icon(Icons.keyboard_arrow_down_rounded,color:MT.forest),
      ]),
    );
  }
}

class StatusPill extends StatelessWidget {const StatusPill({super.key,required this.text,this.taken=false,this.missed=false});final String text;final bool taken,missed;
  @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.symmetric(vertical:6,horizontal:10),decoration:BoxDecoration(color:taken?MT.mint:MT.peach,borderRadius:BorderRadius.circular(20)),child:Row(mainAxisSize:MainAxisSize.min,children:[if(taken)...[const Icon(Icons.check,size:14,color:MT.forest),const SizedBox(width:4)],Text(text,style:TextStyle(fontSize:11,color:taken?MT.forest:const Color(0xFF70452D),fontWeight:FontWeight.w600))]));
}

class MedicationTile extends StatefulWidget {
  const MedicationTile({super.key,required this.medication,required this.time,this.date,this.now,this.record,this.onTap,this.onRecord,this.compact=false});
  final Medication medication;
  final String time;
  final DateTime? date;
  final DateTime? now;
  final DoseRecord? record;
  final VoidCallback? onTap,onRecord;
  final bool compact;

  @override State<MedicationTile> createState()=>_MedicationTileState();
}

class _MedicationTileState extends State<MedicationTile> {
  Timer? _refreshTimer;

  @override void initState(){super.initState();_startRefreshTimer();}
  @override void didUpdateWidget(covariant MedicationTile oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.date!=widget.date||oldWidget.time!=widget.time||oldWidget.now!=widget.now){_startRefreshTimer();}}
  void _startRefreshTimer(){
    _refreshTimer?.cancel();
    if(widget.date==null||widget.now!=null)return;
    _refreshTimer=Timer.periodic(const Duration(seconds:30),(_)=>mounted?setState((){}):null);
  }
  @override void dispose(){_refreshTimer?.cancel();super.dispose();}

  @override Widget build(BuildContext context) {
    final medication=widget.medication;
    final time=widget.time;
    final record=widget.record;
    final date=widget.date;
    final isTaken=record?.status==DoseStatus.taken;
    final status=record?.status;
    final doseState = date == null ? null : scheduledDoseState(
      scheduledAt: scheduledDateTime(date, time),
      now: widget.now ?? DateTime.now(),
    );
    final statusText=status==DoseStatus.taken?'Taken':status==DoseStatus.missed?'Missed':status==DoseStatus.skipped?'Skipped':switch(doseState){
      ScheduledDoseState.upcoming=>'Upcoming',
      ScheduledDoseState.due=>'Due',
      ScheduledDoseState.overdue=>'Overdue',
      ScheduledDoseState.missed=>'Missed',
      null=>'Upcoming',
    };
    return SageCard(
      onTap:widget.onTap,
      padding:EdgeInsets.symmetric(horizontal:14,vertical:widget.compact?12:15),
      child:Row(children:[
        const Icon(Icons.medication_outlined,color:MT.forest,size:28),
        const SizedBox(width:13),
        Container(color:MT.border,height:38,width:1),
        const SizedBox(width:13),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(medication.name,style:const TextStyle(fontWeight:FontWeight.w700,color:MT.dark,fontSize:15)),
          const SizedBox(height:4),
          Text('${medication.dosage} · ${displayTime(time)}',style:const TextStyle(color:MT.dark,fontSize:12.5)),
        ])),
        const SizedBox(width:5),
        Column(mainAxisSize:MainAxisSize.min,children:[
          StatusPill(text:statusText,taken:isTaken,missed:status==DoseStatus.missed||doseState==ScheduledDoseState.missed),
          if(widget.onRecord!=null&&!isTaken)...[
            const SizedBox(height:9),
            SizedBox(height:30,child:ElevatedButton(
              onPressed:widget.onRecord,
              style:ElevatedButton.styleFrom(
                minimumSize: const Size(0,30),
                padding:const EdgeInsets.symmetric(horizontal:12),
                backgroundColor:MT.forest,
                foregroundColor:MT.white,
                shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(9)),
              ),
              child:const Text('Record dose',style:TextStyle(fontSize:11)),
            )),
          ],
        ]),
      ]),
    );
  }
}

class FormCaption extends StatelessWidget {const FormCaption(this.text,{super.key});final String text;@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.only(bottom:7),child:Text(text,style:const TextStyle(color:MT.forest,fontSize:12.5,fontWeight:FontWeight.w700)));}
class InputField extends StatelessWidget {
  const InputField({super.key,required this.label,required this.controller,this.hint='',this.lines=1,this.required=false,this.numericOnly=false,this.maxNumericValue});
  final String label,hint;
  final TextEditingController controller;
  final int lines;
  final bool required,numericOnly;
  final int? maxNumericValue;
  @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    FormCaption(label),
    TextFormField(controller:controller,maxLines:lines,
      keyboardType:numericOnly?TextInputType.number:null,
      inputFormatters:numericOnly?[FilteringTextInputFormatter.digitsOnly]:null,
      validator:(value){final text=value?.trim()??'';if(required&&text.isEmpty)return 'Required';if(numericOnly&&text.isNotEmpty){final number=int.tryParse(text);if(number==null)return 'Enter a valid number.';if(maxNumericValue!=null&&number>maxNumericValue!)return 'Age cannot exceed $maxNumericValue.';}return null;},
      decoration:InputDecoration(hintText:hint)),
  ]);
}
