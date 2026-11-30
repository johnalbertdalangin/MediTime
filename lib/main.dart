import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'reminder_notifications.dart';
import 'store.dart';
import 'scope.dart';
import 'theme.dart';
import 'ui.dart';
import 'onboarding.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor:Colors.transparent,statusBarIconBrightness:Brightness.dark,systemNavigationBarColor:MT.bg,systemNavigationBarIconBrightness:Brightness.dark));
  await ReminderNotifications.initialize();
  final store=await MediStore.load();
  runApp(StoreScope(store:store,child:const MediTimeApp()));
}

class MediTimeApp extends StatefulWidget {
  const MediTimeApp({super.key});
  @override State<MediTimeApp> createState()=>_MediTimeAppState();
}

class _MediTimeAppState extends State<MediTimeApp> with WidgetsBindingObserver {
  MediStore? _store;
  final _navigatorKey = GlobalKey<NavigatorState>();
  Timer? _missedTimer;
  // The Android sounding-alarm buttons run in a native BroadcastReceiver.
  // Opening the notification shade may leave Flutter in the resumed state, so
  // lifecycle callbacks alone do not guarantee History refreshes on a tap.
  Timer? _alarmActionTimer;
  bool _checkingAlarmActions = false;
  bool _isVisible = true;

  Future<void> _checkAlarmActions() async {
    final store = _store;
    if (!_isVisible || _checkingAlarmActions || store == null || !store.signedIn) return;
    _checkingAlarmActions = true;
    try {
      final changed = await store.reloadNotificationHistory();
      if (changed) await ReminderNotifications.sync(store, force: true);
    } catch (error) {
      debugPrint('Could not refresh alarm action status: $error');
    } finally {
      _checkingAlarmActions = false;
    }
  }

  @override void initState() {
    super.initState();
    _alarmActionTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _checkAlarmActions();
    });
    _missedTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      final store = _store;
      if (store != null && store.signedIn) {
        store.reloadNotificationHistory().then((_) =>
          store.reconcileMissedDoses());
      }
    });
  }

  @override void didChangeDependencies(){
    super.didChangeDependencies();
    final store=StoreScope.of(context);
    if(_store==store)return;
    _store?.removeListener(_syncNotifications);
    _store=store;
    store.addListener(_syncNotifications);
    ReminderNotifications.onTakenInForeground = () async {
      await store.reloadNotificationHistory();
      await ReminderNotifications.sync(store, force: true);
    };
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        // Login now explains missing permissions before invoking Android prompts.
        // Never display an unexplained OS prompt over the login dialog.
        if (mounted) await ReminderNotifications.sync(store, force: true);
      } catch (error) {
        debugPrint('Notification permission/scheduling setup: $error');
      }
    });
  }

  void _syncNotifications(){
    final store=_store;
    if (store != null) {
      ReminderNotifications.sync(store).catchError((Object error) {
        debugPrint('Could not synchronize medication reminders: $error');
      });
    }
  }

  @override void didChangeAppLifecycleState(AppLifecycleState state){
    _isVisible = state == AppLifecycleState.resumed;
    if(state==AppLifecycleState.resumed){
      final store=_store;
      if (store != null) {
        store.reloadNotificationHistory().then((_) =>
          store.reconcileMissedDoses(),
        ).then((_) => ReminderNotifications.sync(store, force: true)).catchError((Object error) {
          debugPrint('Could not refresh medication reminders/history: $error');
        });
      }
    }
  }

  @override void dispose(){
    _missedTimer?.cancel();
    _alarmActionTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _store?.removeListener(_syncNotifications);
    ReminderNotifications.onTakenInForeground = null;
    super.dispose();
  }

  @override Widget build(BuildContext context){
    return MaterialApp(title:'MediTime',navigatorKey:_navigatorKey,debugShowCheckedModeBanner:false,theme:MT.theme,
      home:const AppGate());
  }
}

// A stable root route that rebuilds on login/logout. Keeping the auth decision
// inside the route avoids Navigator retaining the old home screen.
class AppGate extends StatelessWidget {
  const AppGate({super.key});
  @override Widget build(BuildContext context) {
    final store=StoreScope.of(context);
    if (!store.signedIn) {
      return const WelcomePage(key: ValueKey('meditime-signed-out'));
    }
    if (store.profiles.isEmpty) {
      return const EmptyAccountPage(key: ValueKey('meditime-empty-account'));
    }
    return const MainShell(key: ValueKey('meditime-signed-in'));
  }
}
