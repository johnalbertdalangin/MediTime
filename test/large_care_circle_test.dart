import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meditime/models.dart';
import 'package:meditime/reports.dart';
import 'package:meditime/scope.dart';
import 'package:meditime/store.dart';
import 'package:meditime/theme.dart';
import 'package:meditime/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MediStore> populatedStore() async {
  SharedPreferences.setMockInitialValues({});
  final store = await MediStore.load();
  expect(store.signUp(name: 'Test', address: 'big@example.com',
    password: 'strongPass123'), isNull);
  for (var i = 0; i < 35; i++) {
    store.addProfile(CareProfile(id: 'person$i', name: 'Person $i',
      kind: ProfileKind.person));
  }
  store.addProfile(CareProfile(id: 'pet', name: 'Rocket', kind: ProfileKind.pet));
  store.selectProfile('person0');
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('profile directory remains short and keeps Add accessible', (tester) async {
    final store = await populatedStore();
    await tester.pumpWidget(StoreScope(store: store, child: MaterialApp(
      theme: MT.theme, home: CareCirclePanel(onNavigate: (_) {}),
    )));
    await tester.pump();
    expect(find.text('Person 0'), findsOneWidget);
    expect(find.text('Person 30'), findsNothing);
    expect(find.byTooltip('Add a person or pet'), findsOneWidget);
    expect(find.byTooltip('Manage or delete profiles'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Person 30');
    await tester.pump();
    expect(find.text('Person 30'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('home shows pending doses for the currently selected profile only', (tester) async {
    final store = await populatedStore();
    final now = DateTime.now();
    final today = dateKey(now);
    store.saveMedication(Medication(id: 'taken', profileId: 'person0',
      name: 'Already taken', dosage: '1 pill', times: ['08:00'], startDate: today));
    store.recordDose('taken', '08:00', now, DoseStatus.taken);
    store.saveMedication(Medication(id: 'pending', profileId: 'person1',
      name: 'Still pending', dosage: '2 pills', times: ['19:00'], startDate: today));
    await tester.pumpWidget(StoreScope(store: store, child: MaterialApp(
      theme: MT.theme, home: TodayPanel(onNavigate: (_) {}),
    )));
    await tester.pump();
    expect(find.text('Already taken'), findsNothing);
    expect(find.text('Still pending'), findsNothing);
    store.selectProfile('person1');
    await tester.pump();
    expect(find.text('Still pending'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('PDF export produces a valid header for multiple pages of records', () async {
    final store = await populatedStore();
    store.saveMedication(Medication(id: 'med', profileId: 'person0',
      name: 'Multivitamin', dosage: '1 tablet', times: ['08:00']));
    for (var day = 1; day <= 90; day++) {
      store.recordDose('med', '08:00', DateTime(2026, 1, 1).add(Duration(days: day)),
        DoseStatus.taken);
    }
    final pdf = await buildHistoryPdf(store, 'person0',
      DateTime(2026, 1, 1), DateTime(2026, 6, 1));
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    expect(pdf.length, greaterThan(1000));
  });
}
