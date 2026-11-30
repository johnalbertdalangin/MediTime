import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/scope.dart';
import 'package:meditime/store.dart';
import 'package:meditime/login_alert_permissions.dart';
import 'package:meditime/theme.dart';
import 'package:meditime/ui.dart';

class FakeLoginAlertPermissions implements LoginAlertPermissions {
  FakeLoginAlertPermissions(this.current);

  LoginAlertPermissionStatus current;
  int checks = 0;
  int requests = 0;
  int settingsOpened = 0;
  bool grantOnRequest = false;

  @override
  Future<LoginAlertPermissionStatus> status() async {
    checks++;
    return current;
  }

  @override
  Future<LoginAlertPermissionStatus> enable() async {
    requests++;
    if (grantOnRequest) {
      current = const LoginAlertPermissionStatus(
        notificationsAllowed: true,
        exactAlarmsAllowed: true,
      );
    }
    return current;
  }

  @override
  Future<void> openSettings(LoginAlertPermissionStatus status) async {
    settingsOpened++;
  }
}

const denied = LoginAlertPermissionStatus(
  notificationsAllowed: false,
  exactAlarmsAllowed: false,
);
const granted = LoginAlertPermissionStatus(
  notificationsAllowed: true,
  exactAlarmsAllowed: true,
);

Widget loginWith(FakeLoginAlertPermissions service, {Key? key}) {
  return MaterialApp(
    theme: MT.theme,
    home: WelcomePage(key: key, alertPermissions: service),
  );
}

void main() {
  testWidgets('alerts already enabled: no repeat prompt', (tester) async {
    final service = FakeLoginAlertPermissions(granted);
    await tester.pumpWidget(loginWith(service));
    await tester.pumpAndSettle();
    expect(service.checks, 1);
    expect(service.requests, 0);
    expect(find.text('Turn on medication alerts'), findsNothing);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('alerts off: prompt before sign-in; Not now permits login',
      (tester) async {
    final service = FakeLoginAlertPermissions(denied);
    await tester.pumpWidget(loginWith(service));
    await tester.pumpAndSettle();
    expect(find.text('Turn on medication alerts'), findsOneWidget);
    expect(find.text('Enable alerts'), findsOneWidget);
    expect(find.text('Not now'), findsOneWidget);

    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('Turn on medication alerts'), findsNothing);
    expect(find.text('Sign in'), findsOneWidget);
    expect(service.requests, 0);
  });

  testWidgets('Not now does not block a valid existing account',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    expect(store.signUp(
      name: 'Example Caregiver',
      address: 'care@example.com',
      password: 'password12345',
    ), isNull);
    store.logout();
    final service = FakeLoginAlertPermissions(denied);
    await tester.pumpWidget(StoreScope(
      store: store,
      child: MaterialApp(
        theme: MT.theme,
        home: WelcomePage(alertPermissions: service),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Turn on medication alerts'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'care@example.com',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'password12345',
    );
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(store.signedIn, isTrue);
    expect(service.requests, 0);
  });

  testWidgets('Enable alerts requests access and closes on success',
      (tester) async {
    final service = FakeLoginAlertPermissions(denied)..grantOnRequest = true;
    await tester.pumpWidget(loginWith(service));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enable alerts'));
    await tester.pumpAndSettle();
    expect(service.requests, 1);
    expect(find.text('Turn on medication alerts'), findsNothing);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('denied request offers system Settings without blocking login',
      (tester) async {
    final service = FakeLoginAlertPermissions(denied);
    await tester.pumpWidget(loginWith(service));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enable alerts'));
    await tester.pumpAndSettle();
    expect(service.requests, 1);
    expect(find.text('Open settings'), findsOneWidget);
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(service.settingsOpened, 1);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('re-entering login after leaving checks again', (tester) async {
    final service = FakeLoginAlertPermissions(denied);
    await tester.pumpWidget(loginWith(service, key: const ValueKey('first')));
    await tester.pumpAndSettle();
    expect(find.text('Turn on medication alerts'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(loginWith(service, key: const ValueKey('second')));
    await tester.pumpAndSettle();
    expect(find.text('Turn on medication alerts'), findsOneWidget);
    expect(service.checks, 2);
  });

  testWidgets('if only exact alarms are missing, explain exact alarm access',
      (tester) async {
    final service = FakeLoginAlertPermissions(const LoginAlertPermissionStatus(
      notificationsAllowed: true,
      exactAlarmsAllowed: false,
    ));
    await tester.pumpWidget(loginWith(service));
    await tester.pumpAndSettle();
    expect(find.textContaining('Precise medication alarms'), findsOneWidget);
  });
}
