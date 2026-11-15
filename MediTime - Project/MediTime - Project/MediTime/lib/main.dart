import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'store.dart';
import 'scope.dart';
import 'theme.dart';
import 'ui.dart';
import 'onboarding.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor:Colors.transparent,statusBarIconBrightness:Brightness.dark,systemNavigationBarColor:MT.bg,systemNavigationBarIconBrightness:Brightness.dark));
  final store=await MediStore.load();
  runApp(StoreScope(store:store,child:const MediTimeApp()));
}

class MediTimeApp extends StatelessWidget {
  const MediTimeApp({super.key});
  @override
  Widget build(BuildContext context){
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
