import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meditime/components.dart';
import 'package:meditime/models.dart';
import 'package:meditime/theme.dart';

void main() {
  testWidgets('Upcoming medication cards lay out and their button is tappable',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var recorded = false;
    final med = Medication(
      id: 'vitamin',
      profileId: 'alex',
      name: 'Vitamin D3',
      dosage: '1 capsule',
      times: ['08:00'],
    );

    await tester.pumpWidget(MaterialApp(
      theme: MT.theme,
      home: Scaffold(
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: MedicationTile(
              medication: med,
              time: '08:00',
              onRecord: () { recorded = true; },
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Record dose'), findsOneWidget);
    await tester.tap(find.text('Record dose'));
    await tester.pump();
    expect(recorded, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Completed medication cards lay out without action buttons',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final med = Medication(
      id: 'med', profileId: 'alex', name: 'Amlodipine',
      dosage: '5 mg', times: ['08:00'],
    );
    final dose = DoseRecord(
      medicationId: 'med', profileId: 'alex',
      date: '2026-11-13', time: '08:00', status: DoseStatus.taken,
    );
    await tester.pumpWidget(MaterialApp(
      theme: MT.theme,
      home: Scaffold(body: Padding(
        padding: const EdgeInsets.all(24),
        child: MedicationTile(medication: med, time: '08:00', record: dose),
      )),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Taken'), findsOneWidget);
    expect(find.text('Record dose'), findsNothing);
  });
}
