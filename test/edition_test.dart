import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/edition.dart';
import 'package:meditime/store.dart';
import 'package:meditime/scope.dart';
import 'package:meditime/ui.dart';
import 'package:meditime/login_alert_permissions.dart';

class Granted implements LoginAlertPermissions {
  const Granted();
  @override
  Future<LoginAlertPermissionStatus> status() async =>
      const LoginAlertPermissionStatus(notificationsAllowed: true,
        exactAlarmsAllowed: true);
  @override
  Future<LoginAlertPermissionStatus> enable() => status();
  @override
  Future<void> openSettings(LoginAlertPermissionStatus status) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('sample login is displayed only in the demo edition', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    await tester.pumpWidget(StoreScope(store: store,
      child: const MaterialApp(home: WelcomePage(alertPermissions: Granted()))));
    await tester.pump();
    expect(find.text('Try sample account'),
      kMediTimeDemoEdition ? findsOneWidget : findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
