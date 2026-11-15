import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/main.dart';
import 'package:meditime/models.dart';
import 'package:meditime/scope.dart';
import 'package:meditime/store.dart';
import 'package:meditime/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('sign out returns to sign-in and preserves the account',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    expect(store.signUp(
      name: 'Alex Morgan',
      address: 'alex@example.com',
      password: 'password12345',
    ), isNull);
    store.addProfile(CareProfile(
      id: 'alex', name: 'Alex Morgan', kind: ProfileKind.person,
    ));

    await tester.pumpWidget(StoreScope(
      store: store,
      child: MaterialApp(theme: MT.theme, home: const AppGate()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Care starts\nwith a routine.'), findsOneWidget);

    await tester.tap(find.byTooltip('Account & settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sign out').first);
    await tester.tap(find.text('Sign out').first);
    await tester.pumpAndSettle();
    expect(find.text('Sign out of MediTime?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();
    expect(store.signedIn, isFalse);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Explore with demo data'), findsNothing);
    expect(store.profiles, isEmpty);
    expect(store.signIn('alex@example.com', 'password12345'), isNull);
    await tester.pumpAndSettle();
    expect(store.profiles.single.name, 'Alex Morgan');
  });
}
