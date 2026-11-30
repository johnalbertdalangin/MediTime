import 'package:flutter/material.dart';
import 'package:meditime/ui.dart';
import 'package:meditime/scope.dart';
import 'package:meditime/login_alert_permissions.dart';
import 'package:meditime/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/models.dart';
import 'package:meditime/store.dart';

class GrantedDemoPermission implements LoginAlertPermissions {
  @override
  Future<LoginAlertPermissionStatus> status() async =>
    const LoginAlertPermissionStatus(
      notificationsAllowed: true, exactAlarmsAllowed: true);
  @override
  Future<LoginAlertPermissionStatus> enable() => status();
  @override
  Future<void> openSettings(LoginAlertPermissionStatus status) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login has an accessible Try sample account option', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    await tester.pumpWidget(StoreScope(store: store, child: MaterialApp(
      theme: MT.theme, home: WelcomePage(alertPermissions: GrantedDemoPermission()))));
    await tester.pump();
    final action = find.text('Try sample account');
    expect(action, findsOneWidget);
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pump();
    expect(store.isDemo, true);
    expect(store.profiles.length, 11);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('sample account opens with 11 profiles and representative history', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    expect(store.signedIn, false);
    store.continueAsDemo();
    expect(store.isDemo, true);
    expect(store.profiles.length, 11);
    expect(store.profiles.where((p) => p.kind == ProfileKind.person).length, 7);
    expect(store.profiles.where((p) => p.kind == ProfileKind.pet).length, 4);
    expect(store.profile('sample_buddy')?.ownerProfileId, 'sample_alex');
    expect(store.profile('sample_coco')?.ownerProfileId, '');
    expect(store.doses.length, greaterThan(50));
    expect(store.doses.map((e) => e.status).toSet(),
      containsAll([DoseStatus.taken, DoseStatus.missed, DoseStatus.skipped]));
    await store.flushRecords();
    final reopened = await MediStore.load();
    expect(reopened.isDemo, true);
    expect(reopened.profiles.length, 11);
    expect(reopened.doses.length, store.doses.length);
  });

  test('sample alarm groups two people and two pets at one time', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    store.continueAsDemo();
    final four = [
      store.med('sample_alarm_alex')!,
      store.med('sample_alarm_rose')!,
      store.med('sample_alarm_buddy')!,
      store.med('sample_alarm_luna')!,
    ];
    expect(four.map((m) => m.firstTime).toSet().length, 1);
    expect(four.map((m) => m.startDate).toSet().length, 1);
    final date = DateTime.parse(four.first.startDate);
    expect(store.slotsFor('sample_alex', date).any((s) => s.medication.id == four.first.id), true);
  });

  test('resetting sample data does not modify real accounts', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    expect(store.signUp(name: 'Real User', address: 'real@example.com',
      password: 'strongPassword123'), null);
    store.addProfile(CareProfile(id: 'real1', name: 'Real Profile',
      kind: ProfileKind.person));
    await store.flushRecords();
    store.logout();
    store.continueAsDemo();
    store.recordDose('sample_alarm_alex', store.med('sample_alarm_alex')!.firstTime,
      DateTime.parse(store.med('sample_alarm_alex')!.startDate), DoseStatus.skipped);
    store.resetDemoData();
    expect(store.statusOf('sample_alarm_alex',
      store.med('sample_alarm_alex')!.firstTime,
      DateTime.parse(store.med('sample_alarm_alex')!.startDate)), isNull);
    await store.flushRecords();
    store.logout();
    expect(store.signIn('real@example.com', 'strongPassword123'), null);
    expect(store.profiles.length, 1);
    expect(store.profiles.single.name, 'Real Profile');
    expect(store.isDemo, false);
  });
}
