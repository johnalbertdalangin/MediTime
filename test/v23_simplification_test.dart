import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meditime/models.dart';
import 'package:meditime/notification_dose_action.dart';
import 'package:meditime/scope.dart';
import 'package:meditime/store.dart';
import 'package:meditime/theme.dart';
import 'package:meditime/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MediStore> accountForV23() async {
  SharedPreferences.setMockInitialValues({});
  final store = await MediStore.load();
  expect(store.signUp(name: 'Tester', address: 'v23@example.com',
    password: 'strongPassword123'), isNull);
  store.addProfile(CareProfile(id: 'person', name: 'Alex',
    kind: ProfileKind.person));
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Add opens a four-action menu without changing the tab', (tester) async {
    final store = await accountForV23();
    await tester.pumpWidget(StoreScope(store: store, child:
      MaterialApp(theme: MT.theme, home: const MainShell())));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-Add')));
    await tester.pumpAndSettle();
    expect(find.text('Quick actions'), findsOneWidget);
    expect(find.text('Add medication'), findsOneWidget);
    expect(find.text('Record dose'), findsOneWidget);
    expect(find.text('Add person'), findsOneWidget);
    expect(find.text('Add pet'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Alerts have only one visible master reminder switch', (tester) async {
    final store = await accountForV23();
    await tester.pumpWidget(StoreScope(store: store, child:
      MaterialApp(theme: MT.theme,
        home: Scaffold(body: RemindersPanel(onNavigate: (_) {})))));
    await tester.pump();
    expect(find.text('Reminders enabled'), findsOneWidget);
    expect(find.byType(Switch), findsOneWidget);
    expect(find.text('Reminder and sound settings'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('background Taken corrects Missed in History, never duplicates', () async {
    final store = await accountForV23();
    store.saveMedication(Medication(id: 'dose', profileId: 'person',
      name: 'Vitamin D', dosage: '1 tablet', times: ['20:00']));
    final scheduled = DateTime(2026, 11, 20);
    store.recordDose('dose', '20:00', scheduled, DoseStatus.missed);
    await store.flushRecords();
    final payload = NotificationDoseAction.makePayload(
      email: 'v23@example.com', date: '2026-11-20',
      doses: [(medicationId: 'dose', profileId: 'person', time: '20:00')]);
    expect(await NotificationDoseAction.saveTaken(payload), 1);
    expect(await store.reloadNotificationHistory(), isTrue);
    expect(store.logsFor('person'), hasLength(1));
    expect(store.logsFor('person').single.status, DoseStatus.taken);
    expect(store.logsFor('person').single.medicationName, 'Vitamin D');
    expect(await NotificationDoseAction.saveTaken(payload), 0);
  });

  test('explicit Taken action updates an existing Missed record only once', () {
    final medication = Medication(id: 'm', profileId: 'person', name: 'Tablet',
      dosage: '1 tablet', times: ['20:00']);
    final accounts = <String, dynamic>{
      'v23@example.com': <String, dynamic>{'data': <String, dynamic>{
        'medications': [medication.toJson()],
        'doses': <dynamic>[{
          'medicationId': 'm', 'profileId': 'person', 'date': '2026-11-20',
          'time': '20:00', 'status': 'missed',
          'medicationName': 'Tablet', 'medicationDosage': '1 tablet',
        }],
      }},
    };
    final payload = NotificationDoseAction.makePayload(
      email: 'v23@example.com', date: '2026-11-20',
      doses: [(medicationId: 'm', profileId: 'person', time: '20:00')]);
    final first = NotificationDoseAction.updateAccounts(accounts: accounts,
      activeEmail: 'v23@example.com', payload: payload);
    expect(first.saved, 1);
    final records = ((first.accounts['v23@example.com'] as Map)['data'] as Map)['doses'] as List;
    expect(records, hasLength(1));
    expect((records.single as Map)['status'], 'taken');
    final repeat = NotificationDoseAction.updateAccounts(accounts: first.accounts,
      activeEmail: 'v23@example.com', payload: payload);
    expect(repeat.saved, 0);
  });
}
