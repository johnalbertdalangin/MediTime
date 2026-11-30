import 'dart:async';
import 'dart:io';
import 'profile_manager.dart';
import 'package:flutter/material.dart';
import 'reminder_notifications.dart';
import 'notification_dose_action.dart';
import 'login_alert_permissions.dart';
import 'models.dart';
import 'store.dart';
import 'scope.dart';
import 'theme.dart';
import 'components.dart';
import 'flows.dart';
import 'reports.dart';
import 'preferences.dart';
import 'onboarding.dart';
import 'quick_actions.dart';
import 'edition.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key, this.alertPermissions});

  /// Optional override for widget tests; production uses Android permissions.
  final LoginAlertPermissions? alertPermissions;

  @override
  State<WelcomePage> createState() => _WelcomeState();
}

class _WelcomeState extends State<WelcomePage> with WidgetsBindingObserver {
  final email = TextEditingController();
  final password = TextEditingController();
  final form = GlobalKey<FormState>();

  late final LoginAlertPermissions _permissions;
  Future<void>? _loginEntryCheck;
  BuildContext? _permissionDialogContext;
  StateSetter? _permissionDialogRebuild;
  LoginAlertPermissionStatus? _currentPermissionStatus;
  bool _requestingPermission = false;
  bool _permissionDialogClosing = false;

  void _dismissPermissionDialog(BuildContext dialogContext) {
    if (_permissionDialogClosing || !dialogContext.mounted) return;
    _permissionDialogClosing = true;
    Navigator.of(dialogContext).pop();
  }

  @override
  void initState() {
    super.initState();
    _permissions = widget.alertPermissions ?? const AndroidLoginAlertPermissions();
    WidgetsBinding.instance.addObserver(this);
    // Show the explanation before login, not an unexplained system popup.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loginEntryCheck ??= _checkBeforeLogin();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed && _permissionDialogContext != null) {
      _refreshPermissionAfterSettings();
    }
  }

  Future<void> _refreshPermissionAfterSettings() async {
    try {
      final latest = await _permissions.status();
      final dialogContext = _permissionDialogContext;
      if (!mounted || dialogContext == null || !dialogContext.mounted) return;
      if (latest.fullyEnabled) {
        _dismissPermissionDialog(dialogContext);
      } else {
        _permissionDialogRebuild?.call(() => _currentPermissionStatus = latest);
      }
    } catch (error) {
      debugPrint('Could not refresh login alert permissions: $error');
    }
  }

  Future<void> _checkBeforeLogin() async {
    try {
      final current = await _permissions.status();
      if (!mounted || current.fullyEnabled) return;
      await _showAlertPermissionDialog(current);
    } catch (error) {
      debugPrint('Could not check login alert permissions: $error');
      // Permission checks must never lock users out of their medication data.
    }
  }

  Future<void> _showAlertPermissionDialog(
      LoginAlertPermissionStatus initial) async {
    _currentPermissionStatus = initial;
    var showSettings = false;
    String? actionMessage;

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, updateDialog) {
            _permissionDialogContext = dialogContext;
            _permissionDialogRebuild = updateDialog;
            final permission = _currentPermissionStatus ?? initial;
            return AlertDialog(
              title: const Row(children: [
                Icon(Icons.notifications_active_outlined, color: MT.forest),
                SizedBox(width: 10),
                Expanded(child: Text('Turn on medication alerts')),
              ]),
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(permission.explanation),
                    const SizedBox(height: 12),
                    const Text(
                      'MediTime will check again the next time you reach '
                      'the login screen. You can choose Not now and still sign in.',
                      style: TextStyle(fontSize: 12, color: MT.muted),
                    ),
                    if (actionMessage != null) ...[
                      const SizedBox(height: 13),
                      Text(actionMessage!,
                          style: const TextStyle(fontSize: 12, color: MT.forest)),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _requestingPermission
                      ? null
                      : () => _dismissPermissionDialog(dialogContext),
                  child: const Text('Not now'),
                ),
                if (showSettings)
                  TextButton(
                    onPressed: _requestingPermission ? null : () async {
                      try {
                        await _permissions.openSettings(permission);
                      } catch (error) {
                        if (!dialogContext.mounted) return;
                        updateDialog(() => actionMessage =
                          'Could not open phone settings automatically. '
                          'Open Android Settings > Apps > MediTime > Notifications '
                          'or Alarms & reminders.');
                      }
                    },
                    child: const Text('Open settings'),
                  ),
                FilledButton(
                  onPressed: _requestingPermission ? null : () async {
                    updateDialog(() => _requestingPermission = true);
                    try {
                      final latest = await _permissions.enable();
                      if (!mounted || !dialogContext.mounted) return;
                      if (latest.fullyEnabled) {
                        _dismissPermissionDialog(dialogContext);
                      } else {
                        updateDialog(() {
                          _currentPermissionStatus = latest;
                          showSettings = true;
                          actionMessage =
                            'Alerts are still blocked. Choose Open settings '
                            'to enable them manually.';
                        });
                      }
                    } catch (error) {
                      if (!mounted || !dialogContext.mounted) return;
                      updateDialog(() {
                        showSettings = true;
                        actionMessage =
                          'Android could not grant alert access. '
                          'Please enable it in phone settings.';
                      });
                    } finally {
                      if (mounted && dialogContext.mounted) {
                        updateDialog(() => _requestingPermission = false);
                      }
                    }
                  },
                  child: Text(_requestingPermission ? 'Checking...' : 'Enable alerts'),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      _permissionDialogContext = null;
      _permissionDialogRebuild = null;
      _currentPermissionStatus = null;
      _requestingPermission = false;
      _permissionDialogClosing = false;
    }
  }

  Future<void> _signIn() async {
    if (!form.currentState!.validate()) return;
    // A rapid tap on Sign in cannot bypass the initial permissions check.
    _loginEntryCheck ??= _checkBeforeLogin();
    await _loginEntryCheck;
    if (!mounted) return;
    final error = StoreScope.of(context).signIn(email.text, password.text);
    if (error != null) message(context, error);
  }

  Future<void> _openSampleAccount() async {
    // Keep the same first-visit alert-permission check as ordinary sign in.
    _loginEntryCheck ??= _checkBeforeLogin();
    await _loginEntryCheck;
    if (!mounted) return;
    StoreScope.of(context).continueAsDemo();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: MT.bg,
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 40, 24, 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 8),
          const Align(alignment: Alignment.center, child: Wordmark(full: true)),
          const SizedBox(height: 30),
          SageCard(
            color: MT.sage,
            radius: 24,
            shadow: true,
            padding: const EdgeInsets.symmetric(horizontal: 27, vertical: 51),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PageTitle('A little reminder.\nA lot of care.'),
                SizedBox(height: 23),
                Text('For your people. For your pets.',
                  style: TextStyle(color: MT.muted, fontSize: 14)),
              ]),
          ),
          const SizedBox(height: 44),
          const Text('Welcome back', style: TextStyle(
            color: MT.forest, fontSize: 21, fontWeight: FontWeight.w700)),
          const SizedBox(height: 22),
          Form(key: form, child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email address', hintText: 'you@example.com'),
                validator: (v) => v == null || !v.contains('@')
                    ? 'Enter a valid email address' : null),
              const SizedBox(height: 17),
              TextFormField(
                controller: password,
                obscureText: true,
                onFieldSubmitted: (_) => _signIn(),
                decoration: const InputDecoration(
                  labelText: 'Password', hintText: '••••••••••'),
                validator: (v) => v == null || v.isEmpty
                    ? 'Enter your password' : null),
            ],
          )),
          const SizedBox(height: 51),
          GreenButton('Sign in', onPressed: _signIn),
          const SizedBox(height: 14),
          GreenButton('Create a new account', light: true,
            onPressed: () => openScreen(context, const SignUpPage())),
          const SizedBox(height: 16),
          if (kMediTimeDemoEdition) ...[
            GreenButton('Try sample account', icon: Icons.science_outlined,
              light: true, onPressed: _openSampleAccount),
            const SizedBox(height: 9),
            const Text('No password needed. Fictional people, pets, medications, and History. Sample reminders can still notify this phone.',
              textAlign: TextAlign.center,
              style: TextStyle(color: MT.muted, fontSize: 11, height: 1.4)),
          ],
          const SizedBox(height: 16),
        ]),
      ),
    ),
  );
}

/// A single source of navigation: Add opens four quick actions, not an
/// additional medication editor. IndexedStack preserves filter/search state
/// when users switch tabs instead of recreating each screen.
/// Offers a visible Stop sound control anywhere in MediTime while the
/// Android alarm is ringing. Medication status is never changed by silence.
class _ActiveAlarmSoundBanner extends StatefulWidget {
  const _ActiveAlarmSoundBanner();
  @override
  State<_ActiveAlarmSoundBanner> createState() => _ActiveAlarmSoundBannerState();
}

class _ActiveAlarmSoundBannerState extends State<_ActiveAlarmSoundBanner> {
  Timer? _timer;
  bool _playing = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      _check();
      _timer = Timer.periodic(const Duration(seconds: 2), (_) => _check());
    }
  }

  Future<void> _check() async {
    final playing = await ReminderNotifications.isAlarmSoundPlaying();
    // Reevaluate recently due, unresolved doses even after the 30-second
    // sound ends. Stop sound must not remove Taken/Skip choices.
    if (mounted) setState(() => _playing = playing);
  }

  /// Match the same due-time grouping used by Android notifications. This
  /// includes EVERY person and pet, not just the selected Home profile.
  /// After the sound ends the decision remains available for 15 minutes.
  List<DoseSlot> _unresolvedAlarmGroup(MediStore store) {
    if (!store.signedIn || !store.allMedicationReminders ||
        !store.alarmEnabled) return const [];
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final byTime = <String, List<DoseSlot>>{};
    for (final profile in store.profiles) {
      for (final slot in store.slotsFor(profile.id, day)) {
        final due = scheduledDateTime(day, slot.time);
        if (due.isAfter(now.add(const Duration(minutes: 1))) ||
            now.isAfter(due.add(const Duration(minutes: 15))) ||
            store.statusOf(slot.medication.id, slot.time, day) != null) continue;
        byTime.putIfAbsent(slot.time, () => []).add(slot);
      }
    }
    if (byTime.isEmpty) return const [];
    final times = byTime.keys.toList()..sort();
    // Prefer the most recently due unresolved group.
    return byTime[times.last]!;
  }

  Future<void> _recordGroup(MediStore store, List<DoseSlot> slots,
      DoseStatus status) async {
    if (_saving || slots.isEmpty) return;
    setState(() => _saving = true);
    try {
      final payload = NotificationDoseAction.makePayload(
        email: store.email,
        date: dateKey(slots.first.date),
        doses: [for (final slot in slots)
          (medicationId: slot.medication.id,
           profileId: slot.medication.profileId, time: slot.time)],
      );
      final saved = await ReminderNotifications.recordVisibleDecision(
        store: store, payload: payload, status: status);
      if (!mounted) return;
      if (saved) {
        setState(() => _playing = false);
        message(context, status == DoseStatus.taken
            ? 'Saved as Taken in History.' : 'Saved as Skipped in History.');
      } else {
        message(context, store.lastSaveError ??
            'Dose was not confirmed in History. Please retry or check History.');
      }
    } catch (error) {
      if (mounted) message(context, 'Dose was not confirmed. Please retry.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final dueGroup = _unresolvedAlarmGroup(store);
    if (!_playing && dueGroup.isEmpty) return const SizedBox.shrink();
    return Material(
      color: MT.forest,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            const Icon(Icons.notifications_active_outlined,
                color: MT.white, size: 19),
            const SizedBox(width: 9),
            Expanded(child: Text(
              _playing ? 'Medication alarm' : 'Dose reminder',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: MT.white, fontSize: 13.5,
                fontWeight: FontWeight.w700, height: 1.35),
            )),
            if (_playing) TextButton.icon(
              onPressed: _saving ? null : () async {
                await ReminderNotifications.stopAlarmSound();
                if (mounted) setState(() => _playing = false);
              },
              style: TextButton.styleFrom(
                foregroundColor: MT.white,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                textStyle: const TextStyle(fontSize: 12.5,
                  fontWeight: FontWeight.w600),
              ),
              icon: const Icon(Icons.volume_off_outlined, size: 18),
              label: const Text('Stop sound'),
            ),
          ]),
          if (dueGroup.isNotEmpty) Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(dueGroup.length == 1
                      ? dueGroup.first.medication.name
                      : '${dueGroup.length} medications due',
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: MT.white,
                      fontSize: 14, fontWeight: FontWeight.w600, height: 1.35)),
                  const SizedBox(height: 1),
                  Text('Due at ${displayTime(dueGroup.first.time)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: MT.mint,
                      fontSize: 11.5, fontWeight: FontWeight.w400)),
                ],
              )),
              const SizedBox(width: 5),
              TextButton(
                onPressed: _saving ? null : () =>
                    _recordGroup(store, dueGroup, DoseStatus.taken),
                style: TextButton.styleFrom(
                  foregroundColor: MT.white,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  textStyle: const TextStyle(fontSize: 12.5,
                    fontWeight: FontWeight.w700),
                ),
                child: Text(dueGroup.length == 1 ? 'Mark taken' : 'Mark all taken'),
              ),
              TextButton(
                onPressed: _saving ? null : () =>
                    _recordGroup(store, dueGroup, DoseStatus.skipped),
                style: TextButton.styleFrom(
                  foregroundColor: MT.white,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  textStyle: const TextStyle(fontSize: 12.5,
                    fontWeight: FontWeight.w600),
                ),
                child: Text(dueGroup.length == 1 ? 'Skip' : 'Skip all'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int tab = 0;

  void setTab(int index) {
    if (index == 2) {
      showMediQuickActions(context);
      return;
    }
    if (index < 0 || index > 4) return;
    setState(() => tab = index);
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MT.bg,
      body: SafeArea(
        child: Column(children: [
          const _ActiveAlarmSoundBanner(),
          Expanded(child: IndexedStack(
          index: tab == 2 ? 0 : (tab > 2 ? tab - 1 : tab),
          children: [
            TodayPanel(onNavigate: setTab),
            CareCirclePanel(onNavigate: setTab),
            HistoryOverviewPanel(onNavigate: setTab),
            RemindersPanel(onNavigate: setTab),
          ],
        )),
        ]),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(
            color: MT.bg,
            border: Border(top: BorderSide(color: MT.border, width: .9)),
          ),
          padding: const EdgeInsets.fromLTRB(6, 7, 6, 9),
          child: Row(children: [
            _nav(0, Icons.home_outlined, 'Home'),
            _nav(1, Icons.people_outline, 'Profiles'),
            _nav(2, Icons.add, 'Add'),
            _nav(3, Icons.history_rounded, 'History'),
            _nav(4, Icons.notifications_none_outlined, 'Alerts'),
          ]),
        ),
      ),
    );
  }

  Widget _nav(int id, IconData icon, String label) {
    final selected = tab == id;
    return Expanded(
      child: Semantics(
        button: true, selected: selected,
        label: id == 2 ? 'Quick actions' : '$label tab',
        child: InkWell(
          key: ValueKey('nav-$label'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => setTab(id),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(height: 46, child: Center(child: id == 2
              ? const CircleAvatar(radius: 23, backgroundColor: MT.forest,
                  child: Icon(Icons.add_rounded, size: 29, color: MT.white))
              : AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                  decoration: BoxDecoration(
                    color: selected ? MT.mint : Colors.transparent,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(icon, size: 24, color: MT.forest),
                ))),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(color: MT.forest,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              fontSize: 11.5)),
          ]),
        ),
      ),
    );
  }
}

class TodayPanel extends StatefulWidget {const TodayPanel({super.key,required this.onNavigate});final ValueChanged<int> onNavigate;@override State<TodayPanel> createState()=>_TodayState();}
class _TodayState extends State<TodayPanel> {
  DateTime date=DateTime.now();
  late DateTime lastCurrentDay=DateTime.now();
  Timer? _dayTimer;
  @override void initState() {
    super.initState();
    _dayTimer=Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      final current=DateTime.now();
      final wasToday=dateKey(date)==dateKey(lastCurrentDay);
      if (dateKey(current)!=dateKey(lastCurrentDay)) {
        setState(() { if (wasToday) date=current; lastCurrentDay=current; });
      }
    });
  }
  @override void dispose() { _dayTimer?.cancel(); super.dispose(); }

  @override Widget build(BuildContext context){final s=StoreScope.of(context);final slots=s.slotsFor(s.currentProfileId,date);final done=slots.where((o)=>s.statusOf(o.medication.id,o.time,date)?.status==DoseStatus.taken).length;final remaining=slots.where((o)=>s.statusOf(o.medication.id,o.time,date)==null).toList();return Column(children:[PageHeader(logo:true,avatar:s.selectedProfile,onAvatar:()=>openScreen(context,const SettingsPage())),Expanded(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(24,4,24,20),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    if (kMediTimeDemoEdition && s.isDemo) const Padding(padding: EdgeInsets.only(bottom: 14),
      child: SageCard(color: MT.sage, child: Row(children: [
        Icon(Icons.science_outlined, color: MT.forest), SizedBox(width: 12),
        Expanded(child: Text('SAMPLE ACCOUNT · Fictional records for testing only',
          style: TextStyle(color: MT.forest, fontSize: 12, fontWeight: FontWeight.w700))),
      ]))),
    const PageTitle('Care starts\nwith a routine.'),const SizedBox(height:28),const ProfileSelector(),const SizedBox(height:18),
    SageCard(color:MT.forest,shadow:true,padding:const EdgeInsets.fromLTRB(20,14,20,18),child:Column(children:[Row(children:[Text('$done / ${slots.length}',style:const TextStyle(color:MT.white,fontSize:39,fontWeight:FontWeight.w800)),const SizedBox(width:20),Container(width:1,height:34,color:MT.mint),const SizedBox(width:20),const Expanded(child:Text('doses taken today',style:TextStyle(color:MT.white,fontSize:13)))]),const SizedBox(height:14),ClipRRect(borderRadius:BorderRadius.circular(40),child:LinearProgressIndicator(value:slots.isEmpty?0:done/slots.length,minHeight:9,color:MT.orange,backgroundColor:const Color(0xFF789F88)))])),
    const SizedBox(height:18),_WeekStrip(selected:date,onSelected:(value)=>setState(()=>date=value)),
    const SizedBox(height:17),GreenButton('Record a dose',icon:Icons.check_circle_outline,onPressed:()=>openScreen(context,DoseEntryPage(initialProfileId:s.currentProfileId,initialDate:date))),const SizedBox(height:17),SectionHeader('Pending doses',action:'View all',onAction:()=>openScreen(context,DailySchedulePage(initialDate:date))),const SizedBox(height:12),if(remaining.isEmpty)const SageCard(child:Text('All scheduled doses have been recorded, or there are no doses today.')), 
    ...remaining.take(3).map((o)=>Padding(padding:const EdgeInsets.only(bottom:12),child:MedicationTile(medication:o.medication,time:o.time,date:date,record:s.statusOf(o.medication.id,o.time,date),onTap:()=>openScreen(context,DoseLogPage(medicationId:o.medication.id,time:o.time,date:date)),onRecord:()=>openScreen(context,DoseLogPage(medicationId:o.medication.id,time:o.time,date:date))))),
    if(remaining.length>3)Text('${remaining.length-3} more pending dose${remaining.length-3==1?'':'s'} · View all to see them',style:const TextStyle(color:MT.muted,fontSize:12)),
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
  int page = 0;
  @override void initState(){super.initState();selectedDate=widget.initialDate;}
  @override Widget build(BuildContext context){
    final s=StoreScope.of(context);
    final slots=s.slotsFor(s.currentProfileId,selectedDate);
    final taken=slots.where((o)=>s.statusOf(o.medication.id,o.time,selectedDate)?.status==DoseStatus.taken).length;
    const pageSize = 8;
    final safePage = page.clamp(0, slots.isEmpty ? 0 : (slots.length - 1) ~/ pageSize).toInt();
    final pageSlots = slots.skip(safePage * pageSize).take(pageSize);
    return PageFrame(children:[
      const PageTitle('Your daily\nschedule.'),
      const SizedBox(height:20),const ProfileSelector(),const SizedBox(height:18),
      _WeekStrip(selected:selectedDate,onSelected:(day)=>setState(() {selectedDate=day;page=0;})),
      const SizedBox(height:22),
      SectionHeader('Scheduled doses',count:'$taken / ${slots.length} taken'),
      const SizedBox(height:13),
      if(slots.isEmpty)const SageCard(child:Text('No scheduled doses today. Weekly medicines only appear on their scheduled day. As-needed medicines are recorded from their details.')),
      for(final dose in pageSlots)Padding(padding:const EdgeInsets.only(bottom:12),
        child:MedicationTile(
          medication:dose.medication,time:dose.time,date:selectedDate,
          record:s.statusOf(dose.medication.id,dose.time,selectedDate),
          onTap:()=>openScreen(context,DoseLogPage(medicationId:dose.medication.id,time:dose.time,date:selectedDate)),
          onRecord:()=>openScreen(context,DoseLogPage(medicationId:dose.medication.id,time:dose.time,date:selectedDate)),
        )),
      const SizedBox(height: 12),
      PageControls(page: safePage, totalItems: slots.length, pageSize: pageSize,
        onChanged: (v) => setState(() => page = v)),
      const SizedBox(height:16),
      GreenButton('Manage medications',light:true,onPressed:()=>openScreen(context,const MedicationListPage())),
    ]);
  }
}

class CareCirclePanel extends StatefulWidget {
  const CareCirclePanel({super.key, required this.onNavigate});
  final ValueChanged<int> onNavigate;
  @override State<CareCirclePanel> createState() => _CareCircleState();
}

class _CareCircleState extends State<CareCirclePanel> {
  int selected = 0;
  int page = 0;
  static const pageSize = 6;
  final searchController = TextEditingController();
  String searchQuery = '';
  @override void dispose() { searchController.dispose(); super.dispose(); }

  void _addProfile() {
    showModalBottomSheet<void>(
      context: context, showDragHandle: true, backgroundColor: MT.bg,
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 25),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SectionHeader('Who are you caring for?'),
          const SizedBox(height: 18),
          GreenButton('Add a person', onPressed: () {
            Navigator.pop(sheetContext); openScreen(context, const PersonFormPage());
          }),
          const SizedBox(height: 10),
          GreenButton('Add a pet', light: true, onPressed: () {
            Navigator.pop(sheetContext); openScreen(context, const PetFormPage());
          }),
        ]),
      )),
    );
  }

  @override Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final query = searchQuery.trim().toLowerCase();
    final filtered = s.profiles.where((p) =>
      (selected == 0 ? p.kind == ProfileKind.person : p.kind == ProfileKind.pet) &&
      (query.isEmpty || '${p.name} ${p.relationship} ${p.species} ${p.breed}'
        .toLowerCase().contains(query))).toList();
    final maxPage = filtered.isEmpty ? 0 : (filtered.length - 1) ~/ pageSize;
    final safePage = page.clamp(0, maxPage).toInt();
    final shown = filtered.skip(safePage * pageSize).take(pageSize).toList();
    return Column(children: [
      const PageHeader(logo: true),
      Padding(padding: const EdgeInsets.fromLTRB(24, 2, 24, 10),
        child: Row(children: [
          Expanded(child: Text('${s.profiles.length} profiles in your care circle',
            style: const TextStyle(color: MT.forest, fontWeight: FontWeight.w700))),
          IconButton(tooltip: 'Manage or delete profiles', onPressed: () =>
            openScreen(context, const ProfileManagerPage()),
            icon: const Icon(Icons.manage_accounts_outlined, color: MT.forest)),
          IconButton(tooltip: 'Add a person or pet', onPressed: _addProfile,
            icon: const Icon(Icons.person_add_alt_1_rounded, color: MT.forest)),
        ])),
      Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 12), child: Column(children: [
        ToggleTabs(items: const ['People', 'Pets'], value: selected,
          onChange: (i) => setState(() { selected = i; page = 0; })),
        const SizedBox(height: 10),
        TextField(controller: searchController,
          onChanged: (v) => setState(() { searchQuery = v; page = 0; }),
          decoration: InputDecoration(hintText: 'Search people and pets',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: searchQuery.isEmpty ? null : IconButton(
              onPressed: () { searchController.clear(); setState(() { searchQuery = ''; page = 0; }); },
              icon: const Icon(Icons.close))),
        ),
      ])),
      Expanded(child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
        itemCount: shown.isEmpty ? 1 : shown.length,
        itemBuilder: (context, index) {
          if (shown.isEmpty) return const SageCard(child: Text('No profiles match this filter.'));
          final p = shown[index];
          return Padding(padding: const EdgeInsets.only(bottom: 10),
            child: ProfileTile(profile: p,
              subtitle: '${p.subtitle} · ${s.medicationFor(p.id).length} medicines',
              onTap: () => openScreen(context, ProfileDetailPage(profileId: p.id))));
        },
      )),
      Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 10), child: Column(children: [
        PageControls(page: safePage, totalItems: filtered.length, pageSize: pageSize,
          onChanged: (v) => setState(() => page = v)),
        const SizedBox(height: 2),
      ])),
    ]);
  }
}

class HistoryOverviewPanel extends StatefulWidget {const HistoryOverviewPanel({super.key,required this.onNavigate});final ValueChanged<int> onNavigate;@override State<HistoryOverviewPanel> createState()=>_HistoryOverviewState();}
class _HistoryOverviewState extends State<HistoryOverviewPanel>{
  DateTime weekEnd=DateTime.now();
  bool showWeeklyChart=false;
  @override Widget build(BuildContext context){final s=StoreScope.of(context);final start=weekEnd.subtract(const Duration(days:6));final logs=s.logsFor(s.currentProfileId,start:start,end:weekEnd);final taken=logs.where((e)=>e.status==DoseStatus.taken).length,missed=logs.where((e)=>e.status==DoseStatus.missed).length,skipped=logs.where((e)=>e.status==DoseStatus.skipped).length;
    return Column(children:[const PageHeader(logo:true),Expanded(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(24,2,24,20),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const PageTitle('Small steps.\nSteady care.'),const SizedBox(height:19),const ProfileSelector(),const SizedBox(height:13),SageCard(padding:const EdgeInsets.symmetric(vertical:10,horizontal:16),child:Row(children:[IconButton(onPressed:()=>setState(()=>weekEnd=weekEnd.subtract(const Duration(days:7))),icon:const Icon(Icons.chevron_left_rounded,size:20,color:MT.forest)),Expanded(child:Text('${monthShort(start.month)} ${start.day} – ${monthShort(weekEnd.month)} ${weekEnd.day}, ${weekEnd.year}',textAlign:TextAlign.center,style:const TextStyle(fontWeight:FontWeight.w700,color:MT.forest,fontSize:13))),IconButton(onPressed:()=>setState(()=>weekEnd=weekEnd.add(const Duration(days:7))),icon:const Icon(Icons.chevron_right_rounded,size:20,color:MT.forest))])),
      const SizedBox(height:12),SageCard(child:Row(mainAxisAlignment:MainAxisAlignment.spaceAround,children:[_Metric('$taken','Taken'),_Metric('$missed','Missed'),_Metric('$skipped','Skipped')])),const SizedBox(height:13),Text('Total ${logs.length} doses',style:const TextStyle(color:MT.muted,fontSize:12)),const SizedBox(height:12),TextButton.icon(onPressed:()=>setState(()=>showWeeklyChart=!showWeeklyChart),icon:Icon(showWeeklyChart?Icons.expand_less_rounded:Icons.bar_chart_rounded),label:Text(showWeeklyChart?'Hide weekly chart':'Show weekly chart')),if(showWeeklyChart)SageCard(padding:const EdgeInsets.fromLTRB(14,22,14,10),child:SizedBox(height:115,child:Row(crossAxisAlignment:CrossAxisAlignment.end,children:[for(int i=0;i<7;i++)Expanded(child:Builder(builder:(context){final d=start.add(Duration(days:i));final count=s.logsFor(s.currentProfileId,start:d,end:d).where((r)=>r.status==DoseStatus.taken).length;return Column(mainAxisAlignment:MainAxisAlignment.end,children:[Text('$count',style:const TextStyle(color:MT.muted,fontSize:10)),const SizedBox(height:4),Container(width:24,height:20.0+(count*12.0).clamp(0.0,62.0).toDouble(),color:MT.sage,child:Align(alignment:Alignment.bottomCenter,child:Container(height:(count*12.0).clamp(0.0,62.0).toDouble(),width:24,decoration:BoxDecoration(color:MT.forest.withValues(alpha:.75),borderRadius:BorderRadius.circular(5))))),const SizedBox(height:7),Text(weekdayShort(d.weekday)[0],style:const TextStyle(color:MT.muted,fontSize:10))]);} ))]))),
      const SizedBox(height:17),SectionHeader('Recent records',action:'View all',onAction:()=>openScreen(context,const HistoryLogPage())),const SizedBox(height:9),...logs.take(3).map((r){final m=s.med(r.medicationId);return Padding(padding:const EdgeInsets.only(bottom:10),child:HistoryRecordTile(record:r,medication:m,onTap:()=>openScreen(context,DoseLogPage(medicationId:r.medicationId,time:r.time,date:DateTime.parse(r.date)))));}),if(logs.isEmpty)const SageCard(child:Text('No dose records this week. Use Record a dose to save Taken, Missed or Skipped.')),
      const SizedBox(height:12),GreenButton('Create PDF report',icon:Icons.description_outlined,onPressed:()=>openScreen(context,const PrintSelectionPage())),
    ])))]);
  }
}
class _Metric extends StatelessWidget {const _Metric(this.value,this.label);final String value,label;@override Widget build(BuildContext context)=>Column(children:[Text(value,style:const TextStyle(color:MT.forest,fontSize:28,fontWeight:FontWeight.w800)),Text(label,style:const TextStyle(color:MT.muted,fontSize:11))]);}

/// Return dose slots for the selected profile and its explicitly linked pets.
/// This does not change which profiles receive background notifications.
List<DoseSlot> visibleAlertSlots(MediStore store, DateTime day) {
  final selected = store.selectedProfile;
  final visible = <String>{selected.id};
  if (selected.kind == ProfileKind.person) {
    visible.addAll(store.profiles.where((p) =>
      p.kind == ProfileKind.pet && p.ownerProfileId == selected.id).map((p) => p.id));
  }
  final slots = <DoseSlot>[
    for (final id in visible) ...store.slotsFor(id, day),
  ];
  slots.sort((a, b) => a.time.compareTo(b.time));
  return slots;
}

class RemindersPanel extends StatelessWidget {
  const RemindersPanel({super.key, required this.onNavigate});
  final ValueChanged<int> onNavigate;

  @override Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final now = DateTime.now();
    final slots = visibleAlertSlots(s, now);
    final unresolved = slots.where((slot) =>
      s.statusOf(slot.medication.id, slot.time, now) == null).toList();
    final pendingLater = unresolved.where((slot) =>
      !scheduledDateTime(now, slot.time).isBefore(now)).toList();
    final linkedPets = s.selectedProfile.kind == ProfileKind.person
      ? s.profiles.where((p) => p.kind == ProfileKind.pet &&
          p.ownerProfileId == s.currentProfileId).length
      : 0;
    final next = pendingLater.isEmpty ? null : pendingLater.first;
    return Column(children: [
      const PageHeader(logo: true),
      Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(24, 4, 24, 24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const PageTitle('Stay on schedule.',
          subtitle: 'Your next alerts and phone reminder status in one place.'),
        const SizedBox(height: 18),
        SageCard(color: MT.forest, child: Row(children: [
          const Icon(Icons.notifications_active_outlined, color: MT.white, size: 29),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.allMedicationReminders ? 'Reminders enabled' : 'Reminders paused',
              style: const TextStyle(color: MT.white, fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(s.allMedicationReminders
              ? 'Scheduled for all saved people and pets'
              : 'Medication alarms and updates are turned off',
              style: const TextStyle(color: MT.white, fontSize: 12)),
          ])),
          Switch.adaptive(
            value: s.allMedicationReminders,
            activeTrackColor: MT.orange,
            onChanged: (enabled) async {
              if (enabled) {
                final allowed = await ReminderNotifications.requestPermissions(force: true);
                if (!context.mounted) return;
                if (!allowed) {
                  message(context, 'Allow notifications in Android settings to enable reminders.');
                  return;
                }
              }
              s.updateReminders(all: enabled);
              await ReminderNotifications.sync(s, force: true);
            },
          ),
        ])),
        const SizedBox(height: 17),
        const SectionHeader('Whose reminders?'),
        const SizedBox(height: 10),
        const ProfileSelector(),
        if (linkedPets > 0) ...[
          const SizedBox(height: 8),
          Text('Also showing $linkedPets linked pet${linkedPets == 1 ? '' : 's'}.',
            style: const TextStyle(color: MT.muted, fontSize: 12)),
        ],
        const SizedBox(height: 17),
        SageCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Next scheduled dose', style: TextStyle(
            color: MT.muted, fontWeight: FontWeight.w600, fontSize: 12)),
          const SizedBox(height: 8),
          if (next == null) const Text('No more upcoming doses for these profiles today.',
            style: TextStyle(color: MT.forest, fontWeight: FontWeight.w700))
          else ...[
            Text('${displayTime(next.time)}  ·  ${next.medication.name}',
              style: const TextStyle(color: MT.forest,
                fontWeight: FontWeight.w700, fontSize: 17)),
            const SizedBox(height: 4),
            Text(s.profile(next.medication.profileId)?.name ?? 'Profile',
              style: const TextStyle(color: MT.muted, fontSize: 12)),
          ],
          const SizedBox(height: 7),
          Text('${unresolved.length} unrecorded · ${slots.length} scheduled today',
            style: const TextStyle(color: MT.muted, fontSize: 12)),
        ])),
        const SizedBox(height: 20),
        // Home owns the medication cards. Alerts only shows timing and health
        // so identical medicine lists are not repeated on both tabs.
        const SectionHeader('Reminder overview'),
        const SizedBox(height: 10),
        SageCard(child: Text('${slots.length} doses scheduled today for the selected care group. '
            'Use the full schedule to review or record an individual dose.')),
        const SizedBox(height: 10),
        GreenButton('Open full schedule', light: true,
          icon: Icons.calendar_month_outlined,
          onPressed: () => openScreen(context, const AlertDosesPage())),
        const SizedBox(height: 12),
        GreenButton('Reminder and sound settings', light: true,
          icon: Icons.tune_rounded,
          onPressed: () => openScreen(context, const ReminderSettingsPage())),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async {
            await ReminderNotifications.stopAlarmSound();
            if (context.mounted) message(context, 'Alarm sound stopped. Your dose is not marked as Taken or Skipped.');
          },
          icon: const Icon(Icons.volume_off_outlined),
          label: const Text('Stop alarm sound'),
        ),
      ]))),
    ]);
  }
}

/// Full list remains available, but only on demand and in fixed-size pages.
class AlertDosesPage extends StatefulWidget {
  const AlertDosesPage({super.key});
  @override State<AlertDosesPage> createState() => _AlertDosesPageState();
}
class _AlertDosesPageState extends State<AlertDosesPage> {
  int page = 0;
  String? previousProfileId;
  @override Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final now = DateTime.now();
    if (previousProfileId != store.currentProfileId) {
      previousProfileId = store.currentProfileId;
      page = 0;
    }
    final slots = visibleAlertSlots(store, now);
    const pageSize = 6;
    final current = page.clamp(0,
      slots.isEmpty ? 0 : (slots.length - 1) ~/ pageSize).toInt();
    return PageFrame(children: [
      const PageTitle('Today’s alert doses.',
        subtitle: 'Selected person and linked pets only. Phone alarms cover all profiles.'),
      const SizedBox(height: 18),
      ProfileSelector(onSelected: (id) {
        store.selectProfile(id);
        setState(() => page = 0);
      }),
      const SizedBox(height: 18),
      SectionHeader('Scheduled doses', count: '${slots.length}'),
      const SizedBox(height: 10),
      if (slots.isEmpty) const SageCard(child: Text('No doses today.')),
      for (final slot in slots.skip(current * pageSize).take(pageSize))
        Padding(padding: const EdgeInsets.only(bottom: 10), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(store.profile(slot.medication.profileId)?.name ?? 'Profile',
              style: const TextStyle(color: MT.muted, fontSize: 12)),
            const SizedBox(height: 4),
            MedicationTile(medication: slot.medication, time: slot.time,
              date: now, record: store.statusOf(slot.medication.id, slot.time, now),
              onTap: () => openScreen(context, DoseLogPage(
                medicationId: slot.medication.id, time: slot.time, date: now)),
              onRecord: () => openScreen(context, DoseLogPage(
                medicationId: slot.medication.id, time: slot.time, date: now))),
          ])),
      PageControls(page: current, totalItems: slots.length,
        pageSize: pageSize, onChanged: (v) => setState(() => page = v)),
    ]);
  }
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
