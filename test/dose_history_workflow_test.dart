import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/models.dart';
import 'package:meditime/store.dart';
import 'package:meditime/scope.dart';
import 'package:meditime/reports.dart';
import 'package:meditime/flows.dart';
import 'package:meditime/components.dart';
import 'package:meditime/theme.dart';

Future<MediStore> createDoseTestStore() async {
  SharedPreferences.setMockInitialValues({});
  final store = await MediStore.load();
  expect(store.signUp(
    name: 'Caregiver', address: 'dose-workflow@example.com',
    password: 'strongPassword123'), isNull);
  store.addProfile(CareProfile(
    id: 'person-a', name: 'Person A', kind: ProfileKind.person));
  store.addProfile(CareProfile(
    id: 'person-b', name: 'Person B', kind: ProfileKind.person));
  store.saveMedication(Medication(
    id: 'morning-pill', profileId: 'person-a',
    name: 'Morning pill', dosage: '1 tablet', times: ['09:00']));
  return store;
}

/// Advances transitions for a bounded period, so periodic dose-card refresh
/// timers cannot hold a widget test inside pumpAndSettle for ten minutes.
Future<void> pumpRouteTransition(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Taken, Missed and Skipped persist per profile/date/slot', () async {
    final store = await createDoseTestStore();
    final today = DateTime(2026, 11, 20);
    store.recordDose('morning-pill', '09:00', today, DoseStatus.taken);
    expect(store.statusOf('morning-pill', '09:00', today)?.status,
      DoseStatus.taken);
    // Correcting a record replaces it, rather than creating a duplicate.
    store.recordDose('morning-pill', '09:00', today, DoseStatus.missed);
    expect(store.logsFor('person-a').length, 1);
    expect(store.logsFor('person-a').single.status, DoseStatus.missed);
    store.recordDose('morning-pill', '09:00',
      today.subtract(const Duration(days: 1)), DoseStatus.skipped);
    expect(store.logsFor('person-a').length, 2);
    expect(store.logsFor('person-b'), isEmpty);
    final restored = await MediStore.load();
    expect(restored.logsFor('person-a').map((r) => r.status),
      containsAll([DoseStatus.missed, DoseStatus.skipped]));
    expect(restored.logsFor('person-a').every(
      (r) => r.medicationName == 'Morning pill'), isTrue);
  });

  test('removing a medication keeps historic dose entries and their name', () async {
    final store = await createDoseTestStore();
    store.recordDose('morning-pill', '09:00',
      DateTime(2026, 11, 20), DoseStatus.taken);
    store.deleteMedication('morning-pill');
    expect(store.med('morning-pill'), isNull);
    expect(store.logsFor('person-a').single.medicationName, 'Morning pill');
    expect(store.logsFor('person-a').single.medicationDosage, '1 tablet');
    final restored = await MediStore.load();
    expect(restored.med('morning-pill'), isNull);
    expect(restored.logsFor('person-a').length, 1);
    expect(restored.logsFor('person-a').single.status, DoseStatus.taken);
  });

  testWidgets('History displays a persisted Skipped dose record', (tester) async {
    // The old combined UI navigation test intermittently stalled on Windows.
    // This widget test verifies the actual History screen displays the record,
    // while alarm_decisions_test.dart and v239_reliability_test.dart verify
    // saving Skipped, duplicate prevention, and persistence separately.
    final store = await createDoseTestStore();
    store.selectProfile('person-a');
    store.recordDose('morning-pill', '09:00',
      DateTime(2026, 11, 20), DoseStatus.skipped);
    await store.flushRecords();
    expect(store.logsFor('person-a').single.status, DoseStatus.skipped);
    await tester.pumpWidget(StoreScope(store: store,
      child: MaterialApp(theme: MT.theme,
        home: const HistoryLogPage())));
    await tester.pump();
    expect(find.text('SKIPPED'), findsOneWidget);
    expect(find.text('Morning pill'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('History recording shortcut opens the dose chooser', (tester) async {
    final store = await createDoseTestStore();
    store.selectProfile('person-a');
    await tester.pumpWidget(StoreScope(store: store,
      child: MaterialApp(theme: MT.theme,
        home: const HistoryLogPage())));
    await tester.pump();
    await tester.tap(find.text('Record Taken / Missed / Skipped'));
    await pumpRouteTransition(tester);
    expect(find.text('Record a\ndose.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Medication details offer dose recording for daily medicines',
      (tester) async {
    final store = await createDoseTestStore();
    await tester.pumpWidget(StoreScope(store: store,
      child: MaterialApp(theme: MT.theme,
        home: const MedicationDetailPage(medicationId: 'morning-pill'))));
    await tester.pump();
    expect(find.text('Record Taken / Missed / Skipped'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
