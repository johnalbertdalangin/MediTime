import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/models.dart';
import 'package:meditime/store.dart';
import 'package:meditime/scope.dart';
import 'package:meditime/ui.dart';
import 'package:meditime/reports.dart';
import 'package:meditime/theme.dart';

Future<MediStore> newAccount() async {
  SharedPreferences.setMockInitialValues({});
  final store = await MediStore.load();
  expect(store.signUp(name: 'Tester', address: 'test17@example.com',
      password: 'samplePassword123'), isNull);
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('selection survives reload without rewriting medication state', () async {
    final s = await newAccount();
    for (var i = 0; i < 40; i++) {
      s.addProfile(CareProfile(id: 'p$i', name: 'User $i',
        kind: ProfileKind.person));
    }
    s.saveMedication(Medication(id: 'dose', profileId: 'p3',
      name: 'Scheduled med', dosage: '1 tablet', times: ['13:15']));
    final revision = s.reminderRevision;
    s.selectProfile('p25');
    expect(s.currentProfileId, 'p25');
    expect(s.reminderRevision, revision,
      reason: 'Selecting a profile must not cause alarm rescheduling.');
    final reloaded = await MediStore.load();
    expect(reloaded.currentProfileId, 'p25');
    expect(reloaded.medicationFor('p3').single.name, 'Scheduled med');
    expect(reloaded.slotsFor('p3', DateTime.now()).single.time, '13:15');
  });

  test('moving medication preserves original owner history', () async {
    final s = await newAccount();
    s.addProfile(CareProfile(id: 'a', name: 'Human A', kind: ProfileKind.person));
    s.addProfile(CareProfile(id: 'b', name: 'Human B', kind: ProfileKind.person));
    s.saveMedication(Medication(id: 'med', profileId: 'a',
      name: 'Pill', dosage: '1 tablet', times: ['09:00']));
    s.recordDose('med', '09:00', DateTime(2026, 11, 20), DoseStatus.taken);
    s.saveMedication(Medication(id: 'med', profileId: 'b',
      name: 'Pill', dosage: '1 tablet', times: ['09:00']));
    expect(s.logsFor('a').single.medicationId, 'med');
    expect(s.logsFor('b'), isEmpty);
    expect(s.med('med'), isNull);
    final moved = s.medicationFor('b').single;
    expect(moved.id, isNot('med'));
    s.recordDose(moved.id, '09:00', DateTime(2026, 11, 20), DoseStatus.taken);
    expect(s.logsFor('a').length, 1);
    expect(s.logsFor('b').length, 1);
  });

  test('pet owners persist and bulk owner deletion unlinks remaining pets', () async {
    final s = await newAccount();
    s.addProfile(CareProfile(id: 'p1', name: 'Person 1', kind: ProfileKind.person));
    s.addProfile(CareProfile(id: 'p2', name: 'Person 2', kind: ProfileKind.person));
    s.addProfile(CareProfile(id: 'pet1', name: 'Pet 1', kind: ProfileKind.pet,
      ownerProfileId: 'p1'));
    s.addProfile(CareProfile(id: 'pet2', name: 'Pet 2', kind: ProfileKind.pet,
      ownerProfileId: 'p2'));
    var loaded = await MediStore.load();
    expect(loaded.profile('pet1')?.ownerProfileId, 'p1');
    expect(loaded.profile('pet2')?.ownerProfileId, 'p2');
    loaded.deleteProfiles({'p1'});
    expect(loaded.profile('pet1')?.ownerProfileId, '');
    expect(loaded.profile('pet2')?.ownerProfileId, 'p2');
    expect(loaded.profile('pet1')?.name, 'Pet 1');
  });

  testWidgets('pagination has fixed six rows with accessible next page', (tester) async {
    final store = await newAccount();
    for (var i = 0; i < 31; i++) {
      store.addProfile(CareProfile(id: 'p$i', name: 'User $i',
        kind: ProfileKind.person));
    }
    await tester.pumpWidget(StoreScope(store: store, child: MaterialApp(
      theme: MT.theme, home: Scaffold(body: CareCirclePanel(onNavigate: (_) {})),
    )));
    await tester.pump();
    expect(find.text('User 0'), findsOneWidget);
    expect(find.text('User 30'), findsNothing);
    expect(find.text('Page 1 of 6 · 31 items'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byTooltip('Next page'));
      await tester.pump();
    }
    expect(find.text('User 30'), findsOneWidget);
    expect(find.byTooltip('Add a person or pet'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('alerts show only chosen human and associated pets', (tester) async {
    final s = await newAccount();
    s.addProfile(CareProfile(id: 'p1', name: 'Human One', kind: ProfileKind.person));
    s.addProfile(CareProfile(id: 'p2', name: 'Human Two', kind: ProfileKind.person));
    s.addProfile(CareProfile(id: 'pet1', name: 'Pet One', kind: ProfileKind.pet,
      ownerProfileId: 'p1'));
    s.addProfile(CareProfile(id: 'pet2', name: 'Pet Two', kind: ProfileKind.pet,
      ownerProfileId: 'p2'));
    for (final id in ['p1', 'p2', 'pet1', 'pet2']) {
      s.saveMedication(Medication(id: 'med-$id', profileId: id,
        name: 'Medicine for $id', dosage: '1 tablet', times: ['18:00']));
    }
    s.selectProfile('p1');
    await tester.pumpWidget(StoreScope(store: s, child: MaterialApp(
      theme: MT.theme, home: Scaffold(body: RemindersPanel(onNavigate: (_) {})),
    )));
    await tester.pump();
    expect(find.text('Medicine for p1'), findsOneWidget);
    expect(find.text('Medicine for pet1'), findsOneWidget);
    expect(find.text('Medicine for pet2'), findsNothing);
    s.selectProfile('p2');
    await tester.pump();
    expect(find.text('Medicine for p1'), findsNothing);
    expect(find.text('Medicine for pet2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('A4 export contains large medication histories', () async {
    final s = await newAccount();
    s.addProfile(CareProfile(id: 'p', name: 'Report Person', kind: ProfileKind.person));
    s.saveMedication(Medication(id: 'pill', profileId: 'p',
      name: 'Pill name', dosage: '500 mg', times: ['08:00']));
    final date = DateTime(2026, 1, 1);
    for (var i = 0; i < 150; i++) {
      s.recordDose('pill', '08:00', date.add(Duration(days: i)), DoseStatus.taken);
    }
    final bytes = await buildHistoryPdf(s, 'p',
      DateTime(2026, 1, 1), DateTime(2026, 10, 1));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    expect(bytes.length, greaterThan(5000));
  });
}
