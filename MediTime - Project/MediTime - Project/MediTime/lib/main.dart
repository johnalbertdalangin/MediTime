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
  // Request notification and exact-alarm access on first launch so setup is
  // handled before the app's normal screens are shown.
  await ReminderNotifications.requestPermissions();
  await ReminderNotifications.sync(store,force:true);
  runApp(StoreScope(store:store,child:const MediTimeApp()));
}

class MediTimeApp extends StatefulWidget {
  const MediTimeApp({super.key});
  @override State<MediTimeApp> createState()=>_MediTimeAppState();
}

class _MediTimeAppState extends State<MediTimeApp> with WidgetsBindingObserver {
  MediStore? _store;

  @override void didChangeDependencies(){
    super.didChangeDependencies();
    final store=StoreScope.of(context);
    if(_store==store)return;
    _store?.removeListener(_syncNotifications);
    _store=store;
    store.addListener(_syncNotifications);
    WidgetsBinding.instance.addObserver(this);
    _syncNotifications();
  }

  void _syncNotifications(){
    final store=_store;
    if(store!=null)ReminderNotifications.sync(store);
  }

  @override void didChangeAppLifecycleState(AppLifecycleState state){
    if(state==AppLifecycleState.resumed){
      final store=_store;
      if(store!=null)ReminderNotifications.sync(store,force:true);
    }
  }

  @override void dispose(){
    WidgetsBinding.instance.removeObserver(this);
    _store?.removeListener(_syncNotifications);
    super.dispose();
  }

  @override Widget build(BuildContext context){
    return MaterialApp(title:'MediTime',debugShowCheckedModeBanner:false,theme:MT.theme,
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
