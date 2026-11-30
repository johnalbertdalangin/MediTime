import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'components.dart';
import 'models.dart';
import 'scope.dart';
import 'store.dart';
import 'theme.dart';
import 'flows.dart';

class HistoryLogPage extends StatefulWidget {
  const HistoryLogPage({super.key, this.profileId});
  final String? profileId;
  @override
  State<HistoryLogPage> createState() => _HistoryLogState();
}

class _HistoryLogState extends State<HistoryLogPage> {
  int selected = 0;
  int page = 0;
  static const pageSize = 10;
  String? selectedProfileId;
  String? previousProfileId;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final pid = s.profile(selectedProfileId ?? '') != null
      ? selectedProfileId!
      : (s.profile(widget.profileId ?? '') != null
        ? widget.profileId!
        : s.currentProfileId);
    if (previousProfileId != pid) {
      page = 0;
      previousProfileId = pid;
    }
    final profile = s.profile(pid);
    final all = s.logsFor(pid).where((record) =>
      selected == 0 || record.status == DoseStatus.values[selected - 1]).toList();
    final safePage = page.clamp(0, all.isEmpty ? 0 : (all.length - 1) ~/ pageSize).toInt();
    final records = all.skip(safePage * pageSize).take(pageSize).toList();
    final days = <String, List<DoseRecord>>{};
    for (final record in records) {
      days.putIfAbsent(record.date, () => []).add(record);
    }
    return PageFrame(children: [
      const PageTitle('Every dose, in one place.'),
      const SizedBox(height: 14),
      if (s.profiles.isNotEmpty)
        ProfileSelector(profileId: pid, onSelected: (id) => setState(() {
          selectedProfileId = id;
          page = 0;
        })),
      const SizedBox(height: 15),
      Text('${profile?.name ?? 'Profile'} · ${all.length} saved record${all.length == 1 ? '' : 's'}',
        style: const TextStyle(color: MT.muted, fontSize: 13)),
      const SizedBox(height: 14),
      GreenButton('Record Taken / Missed / Skipped',
        icon: Icons.add_task_rounded,
        onPressed: () => openScreen(context, DoseEntryPage(initialProfileId: pid))),
      const SizedBox(height: 19),
      ToggleTabs(items: const ['All', 'Taken', 'Missed', 'Skipped'],
        value: selected, onChange: (i) => setState(() { selected = i; page = 0; })),
      const SizedBox(height: 18),
      if (records.isEmpty)
        const SageCard(child: Text('No saved dose records match this filter. '
          'Tap Record Taken / Missed / Skipped above to add your first record.')),
      for (final entry in days.entries) ...[
        Text(prettyDate(DateTime.parse(entry.key)),
          style: const TextStyle(fontWeight: FontWeight.w700,
            color: MT.forest, fontSize: 17)),
        const SizedBox(height: 11),
        for (final record in entry.value)
          Padding(padding: const EdgeInsets.only(bottom: 10),
            child: HistoryRecordTile(record: record,
              medication: s.med(record.medicationId),
              onTap: () =>
                openScreen(context, DoseLogPage(
                  medicationId: record.medicationId,
                  time: record.time,
                  date: DateTime.parse(record.date),
                )),
            )),
        const SizedBox(height: 10),
      ],
    ], bottom: Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      child: PageControls(page: safePage, totalItems: all.length,
        pageSize: pageSize,
        onChanged: (value) => setState(() => page = value))));
  }
}

/// Historical records remain visible even after the medication was removed.
class HistoryRecordTile extends StatelessWidget {
  const HistoryRecordTile({required this.record, this.medication, this.onTap});
  final DoseRecord record;
  final Medication? medication;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final name = record.medicationName.isNotEmpty ? record.medicationName : (medication?.name ?? 'Removed medication');
    final dose = record.medicationDosage.isNotEmpty ? record.medicationDosage : (medication?.dosage ?? '');
    return SageCard(onTap: onTap, child: Row(children: [
      const Icon(Icons.medication_outlined, color: MT.forest, size: 26),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: MT.forest,
              fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('${dose.isNotEmpty ? '$dose · ' : ''}${displayTime(record.time)}',
            style: const TextStyle(color: MT.muted, fontSize: 11)),
          if (onTap != null)
            const Text('Tap to edit status',
              style: TextStyle(color: MT.muted, fontSize: 10)),
        ])),
      const SizedBox(width: 7),
      StatusPill(text: record.status.name.toUpperCase(),
        taken: record.status == DoseStatus.taken,
        missed: record.status == DoseStatus.missed),
    ]));
  }
}

class PrintSelectionPage extends StatefulWidget {
  const PrintSelectionPage({super.key});
  @override State<PrintSelectionPage> createState() => _PrintSelectionState();
}
class _PrintSelectionState extends State<PrintSelectionPage> {
  String? pid;
  int period = 0;
  late DateTime from, to;
  bool initialized = false;
  @override void didChangeDependencies() {
    super.didChangeDependencies();
    if (initialized) return;
    initialized = true;
    pid = StoreScope.of(context).currentProfileId;
    to = DateTime.now();
    from = to.subtract(const Duration(days: 6));
  }
  Future<void> pick(bool starting) async {
    final date = await showDatePicker(context: context, initialDate: starting ? from : to,
      firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (date != null) setState(() {
      if (starting) { from = date; } else { to = date; }
      period = 3;
    });
  }
  void choosePeriod(int i) => setState(() {
    period = i;
    to = DateTime.now();
    from = switch (i) {
      0 => to.subtract(const Duration(days: 6)),
      1 => to.subtract(const Duration(days: 29)),
      2 => DateTime(1900),
      _ => from,
    };
  });
  @override Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final chosen = s.profile(pid ?? '') == null ? s.currentProfileId : pid!;
    return PageFrame(children: [
      const PageTitle('Their history. Clearly shared.'),
      const SizedBox(height: 22),
      const SectionHeader('01  Select a profile'),
      const SizedBox(height: 12),
      ProfileSelector(profileId: chosen, onSelected: (v) => setState(() => pid = v)),
      const SizedBox(height: 11),
      Text('${s.profiles.length} profiles available · Choose from the searchable list',
        style: const TextStyle(fontSize: 11, color: MT.muted)),
      const SizedBox(height: 23),
      const SectionHeader('02  Reporting period'),
      const SizedBox(height: 13),
      ToggleTabs(items: const ['7 days', '30 days', 'All time', 'Custom'],
        value: period, onChange: choosePeriod),
      const SizedBox(height: 20),
      Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const FormCaption('From'), _DateField(shortDate(from), () => pick(true))])),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const FormCaption('To'), _DateField(shortDate(to), () => pick(false))])),
      ]),
      const SizedBox(height: 35),
      GreenButton('Preview report', icon: Icons.description_outlined, onPressed: () {
        if (from.isAfter(to)) { message(context, 'Start date must be before end date.'); return; }
        openScreen(context, ReportPreviewPage(profileId: chosen, from: from, to: to));
      }),
      const SizedBox(height: 14),
      Text("Only ${s.profile(chosen)?.name ?? 'the selected profile'}'s records are included.",
        textAlign: TextAlign.center, style: const TextStyle(color: MT.muted, fontSize: 11)),
    ]);
  }
}

class _DateField extends StatelessWidget{const _DateField(this.text,this.onTap);final String text;final VoidCallback onTap;@override Widget build(BuildContext context)=>InkWell(onTap:onTap,child:Container(height:51,padding:const EdgeInsets.symmetric(horizontal:12),alignment:Alignment.centerLeft,decoration:BoxDecoration(border:Border.all(color:MT.border),borderRadius:BorderRadius.circular(11)),child:Text(text,style:const TextStyle(color:MT.muted,fontSize:12))));}

/// Flowing, multipage A4 report. Historical labels are immutable snapshots.
Future<Uint8List> buildHistoryPdf(MediStore store, String pid,
    DateTime from, DateTime to) async {
  final profile = store.profile(pid);
  final logs = store.logsFor(pid, start: from, end: to);
  final taken = logs.where((r) => r.status == DoseStatus.taken).length;
  final missed = logs.where((r) => r.status == DoseStatus.missed).length;
  final skipped = logs.where((r) => r.status == DoseStatus.skipped).length;
  String nameOf(DoseRecord r) => r.medicationName.isNotEmpty
    ? r.medicationName : (store.med(r.medicationId)?.name ?? 'Removed medication');
  String doseOf(DoseRecord r) => r.medicationDosage.isNotEmpty
    ? r.medicationDosage : (store.med(r.medicationId)?.dosage ?? '');
  String recordedTimeOf(DoseRecord r) {
    final time = DateTime.tryParse(r.recordedAt)?.toLocal();
    if (time == null) return '';
    final savedAt = storeTime(TimeOfDay(hour: time.hour, minute: time.minute));
    return 'Saved ${displayTime(savedAt)}';
  }
  final tally = <String, int>{};
  final details = <String, (String, String)>{};
  for (final r in logs.where((r) => r.status == DoseStatus.taken)) {
    final key = '${r.medicationId}|${nameOf(r)}|${doseOf(r)}';
    tally[key] = (tally[key] ?? 0) + 1;
    details[key] = (nameOf(r), doseOf(r));
  }
  final pdf = pw.Document(
    title: 'MediTime History - ${profile?.name ?? 'Profile'}', author: 'MediTime');
  final green = PdfColor.fromHex('#234F40');
  final light = PdfColor.fromHex('#E6EBE2');
  pw.Widget table(List<String> headers, List<List<String>> rows,
      Map<int, pw.TableColumnWidth> widths) => pw.TableHelper.fromTextArray(
    headers: headers, data: rows, columnWidths: widths,
    headerDecoration: pw.BoxDecoration(color: light),
    headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: green),
    cellStyle: const pw.TextStyle(fontSize: 9),
    cellPadding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 6),
    border: pw.TableBorder(horizontalInside: const pw.BorderSide(color: PdfColors.grey300)),
  );
  pdf.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 38),
    maxPages: 1000,
    header: (ctx) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text('MediTime', style: pw.TextStyle(color: green,
          fontWeight: pw.FontWeight.bold, fontSize: 22)),
        pw.Text('MEDICATION HISTORY', style: pw.TextStyle(color: green, fontSize: 9)),
      ]),
      pw.Divider(color: green),
      pw.Text('${profile?.name ?? 'Unknown'} - ${profile?.kind == ProfileKind.pet ? 'Pet' : 'Person'}',
        style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
      pw.Text('${shortDate(from)} - ${shortDate(to)} | Generated ${shortDate(DateTime.now())}',
        style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
      pw.SizedBox(height: 16),
    ]),
    footer: (ctx) => pw.Column(children: [
      pw.Divider(color: PdfColors.grey300),
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text('User-entered history - Not a prescription',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
        pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
      ]),
    ]),
    build: (_) => [
      pw.Container(color: light, padding: const pw.EdgeInsets.all(12),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly, children: [
          pw.Text('Taken: $taken'), pw.Text('Missed: $missed'),
          pw.Text('Skipped: $skipped'),
        ])),
      pw.SizedBox(height: 19),
      pw.Text('MEDICATION SUMMARY', style: pw.TextStyle(color: green,
        fontSize: 11, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 9),
      if (tally.isEmpty) pw.Text('No recorded Taken doses.')
      else table(['MEDICATION', 'RECORDED DOSAGE', 'TAKEN'], [
        for (final e in tally.entries)
          [details[e.key]!.$1, details[e.key]!.$2, '${e.value}'],
      ], {0: const pw.FlexColumnWidth(4), 1: const pw.FlexColumnWidth(4),
          2: const pw.FlexColumnWidth(1.3)}),
      pw.SizedBox(height: 20),
      pw.Text('DOSE RECORDS', style: pw.TextStyle(color: green,
        fontSize: 11, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 9),
      if (logs.isEmpty) pw.Text('No saved records for this period.')
      else table(['DATE', 'MEDICATION / DOSAGE', 'TIME', 'STATUS'], [
        for (final r in logs)
          [r.date, '${nameOf(r)}\n${doseOf(r)}',
            displayTime(r.time),
            '${r.status.name.toUpperCase()}${recordedTimeOf(r).isNotEmpty ? '\n${recordedTimeOf(r)}' : ''}'],
      ], {0: const pw.FlexColumnWidth(2.2), 1: const pw.FlexColumnWidth(5),
          2: const pw.FlexColumnWidth(2), 3: const pw.FlexColumnWidth(2)}),
    ],
  ));
  return pdf.save();
}

class ReportPreviewPage extends StatelessWidget{const ReportPreviewPage({super.key,required this.profileId,required this.from,required this.to});final String profileId;final DateTime from,to;
  @override Widget build(BuildContext context){final s=StoreScope.of(context);final profile=s.profile(profileId);final logs=s.logsFor(profileId,start:from,end:to);final taken=logs.where((r)=>r.status==DoseStatus.taken).length,missed=logs.where((r)=>r.status==DoseStatus.missed).length,skipped=logs.where((r)=>r.status==DoseStatus.skipped).length;return PageFrame(children:[const PageTitle('Ready to share.'),const SizedBox(height:16),Text('${profile?.name??'Profile'} · ${shortDate(from)} – ${shortDate(to)}',style:const TextStyle(color:MT.muted,fontSize:13)),const SizedBox(height:23),Container(padding:const EdgeInsets.all(19),decoration:BoxDecoration(color:const Color(0xFFFFFEFB),border:Border.all(color:MT.border)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('MediTime',style:TextStyle(color:MT.forest,fontSize:22,fontWeight:FontWeight.w800)),const SizedBox(height:7),const Text('MEDICATION HISTORY',style:TextStyle(color:MT.forest,fontWeight:FontWeight.w700,fontSize:11)),const Divider(color:MT.border,height:25),_PreviewLine('Profile name',profile?.name??'Profile'),_PreviewLine('Profile type',profile?.kind==ProfileKind.pet?'Pet':'Human'),_PreviewLine('Date range','${shortDate(from)} – ${shortDate(to)}'),_PreviewLine('Generated',shortDate(DateTime.now())),const SizedBox(height:17),SageCard(padding:const EdgeInsets.all(11),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('$taken Taken',style:const TextStyle(color:MT.forest,fontSize:11,fontWeight:FontWeight.w700)),Text('$missed Missed',style:const TextStyle(color:MT.forest,fontSize:11,fontWeight:FontWeight.w700)),Text('$skipped Skipped',style:const TextStyle(color:MT.forest,fontSize:11,fontWeight:FontWeight.w700))])),const SizedBox(height:20),const Row(children:[SizedBox(width:62,child:Text('DATE',style:TextStyle(fontSize:10,color:MT.muted,fontWeight:FontWeight.w700))),Expanded(child:Text('MEDICATION',style:TextStyle(fontSize:10,color:MT.muted,fontWeight:FontWeight.w700))),Text('STATUS',style:TextStyle(fontSize:10,color:MT.muted,fontWeight:FontWeight.w700))]),const Divider(color:MT.border),const Text('MEDICINES TAKEN',style:TextStyle(color:MT.forest,fontWeight:FontWeight.w700,fontSize:10)),const SizedBox(height:8),...logs.where((r)=>r.status==DoseStatus.taken).map((r)=>r.medicationId).toSet().take(5).map((id){final m=s.med(id);final count=logs.where((r)=>r.status==DoseStatus.taken&&r.medicationId==id).length;return Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Row(children:[Expanded(child:Text((logs.firstWhere((r)=>r.medicationId==id).medicationName.isNotEmpty?logs.firstWhere((r)=>r.medicationId==id).medicationName:(m?.name??'Removed medication')),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:MT.forest,fontSize:10))),const SizedBox(width:8),Flexible(child:Text('${(logs.firstWhere((r)=>r.medicationId==id).medicationDosage.isNotEmpty?logs.firstWhere((r)=>r.medicationId==id).medicationDosage:(m?.dosage??''))} · $count doses',maxLines:2,overflow:TextOverflow.ellipsis,textAlign:TextAlign.right,style:const TextStyle(color:MT.muted,fontSize:9)))]));}),const Divider(color:MT.border),const Text('DOSE RECORDS',style:TextStyle(color:MT.forest,fontWeight:FontWeight.w700,fontSize:10)),const SizedBox(height:7),...logs.take(5).map((r)=>Column(children:[Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Row(children:[SizedBox(width:62,child:Text('${monthShort(DateTime.parse(r.date).month)} ${DateTime.parse(r.date).day}',style:const TextStyle(color:MT.muted,fontSize:10))),Expanded(child:Text((r.medicationName.isNotEmpty?r.medicationName:(s.med(r.medicationId)?.name??'Removed medication')),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:MT.forest,fontSize:10))),Text(r.status.name,style:const TextStyle(color:MT.forest,fontSize:10))])),const Divider(color:MT.border,height:1)])),if(logs.isEmpty)const Padding(padding:EdgeInsets.all(12),child:Text('No dose records in the selected period.',style:TextStyle(color:MT.muted,fontSize:11))),if(logs.length>5)Text('${logs.length-5} additional records are included in the exported PDF.',style:const TextStyle(fontSize:10,color:MT.muted)),const SizedBox(height:16),const Text('Preview only · The PDF includes all matching records across pages.',style:TextStyle(fontSize:10,color:MT.muted)),const SizedBox(height:26),const Text('MediTime · Medication history',style:TextStyle(color:MT.muted,fontSize:10))])),const SizedBox(height:30),GreenButton('Download PDF',icon:Icons.description_outlined,onPressed:()async{final bytes=await buildHistoryPdf(s,profileId,from,to);if(!context.mounted)return;await Printing.sharePdf(bytes:bytes,filename:'MediTime_${profile?.name.replaceAll(' ','_')??'Report'}.pdf');}),const SizedBox(height:12),GreenButton('Print report',light:true,onPressed:()async{final bytes=await buildHistoryPdf(s,profileId,from,to);await Printing.layoutPdf(onLayout:(_)=>Future.value(bytes));}),const SizedBox(height:10),const Text('Use your device\'s PDF controls to print or save.',textAlign:TextAlign.center,style:TextStyle(color:MT.muted,fontSize:11))]);}
}
class _PreviewLine extends StatelessWidget{const _PreviewLine(this.name,this.value);final String name,value;@override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Row(children:[SizedBox(width:140,child:Text(name,style:const TextStyle(color:MT.muted,fontSize:11))),Expanded(child:Text(value,style:const TextStyle(color:MT.forest,fontSize:11,fontWeight:FontWeight.w600)))]));}
