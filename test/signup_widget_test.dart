import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/main.dart';
import 'package:meditime/scope.dart';
import 'package:meditime/store.dart';
import 'package:meditime/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('registering shows an empty care circle', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    await tester.pumpWidget(StoreScope(
      store: store,
      child: MaterialApp(theme: MT.theme, home: const AppGate()),
    ));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Create a new account'));
    await tester.tap(find.text('Create a new account'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(4));
    await tester.enterText(fields.at(0), 'New Member');
    await tester.enterText(fields.at(1), 'member@example.com');
    await tester.enterText(fields.at(2), 'password1234');
    await tester.enterText(fields.at(3), 'password1234');
    await tester.ensureVisible(find.text('Create my account'));
    await tester.tap(find.text('Create my account'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(store.profiles, isEmpty);
    expect(find.text('No profiles yet'), findsOneWidget);
    expect(find.text('Add a person'), findsOneWidget);
    expect(find.text('Add a pet'), findsOneWidget);
  });
}
