import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/models.dart';
import 'package:meditime/store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bulk deletion removes only selected profiles and their dependent data', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    expect(store.signUp(name: 'Owner', address: 'bulk@example.com',
        password: 'strongPassword123'), isNull);
    for (var i = 0; i < 24; i++) {
      store.addProfile(CareProfile(
        id: 'p$i', name: 'Person $i', kind: ProfileKind.person));
      store.saveMedication(Medication(id: 'm$i', profileId: 'p$i',
        name: 'Medicine $i', dosage: '1 tablet', times: ['10:00']));
      store.recordDose('m$i', '10:00', DateTime(2026, 11, 20), DoseStatus.taken);
    }
    store.selectProfile('p12');
    store.deleteProfiles({'p0', 'p12', 'p23'});
    expect(store.profiles.length, 21);
    expect(store.medications.length, 21);
    expect(store.doses.length, 21);
    expect(store.profile('p0'), isNull);
    expect(store.profile('p12'), isNull);
    expect(store.med('m23'), isNull);
    expect(store.currentProfileId, isNot('p12'));
    expect(store.profile('p15')?.name, 'Person 15');
    final restored = await MediStore.load();
    expect(restored.profiles.length, 21);
    expect(restored.medications.length, 21);
    expect(restored.doses.length, 21);
  });

  test('alarm, notification and sound preferences persist separately', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    expect(store.signUp(name: 'Owner', address: 'prefs@example.com',
        password: 'strongPassword123'), isNull);
    store.updateReminders(alarms: true, notifications: false,
        alarmSoundEnabled: true, sound: false, names: false);
    final restored = await MediStore.load();
    expect(restored.alarmEnabled, isTrue);
    expect(restored.notificationEnabled, isFalse);
    expect(restored.alarmSound, isTrue);
    expect(restored.playSound, isFalse);
    expect(restored.showProfileNames, isFalse);
  });
}
