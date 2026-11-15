import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:meditime/store.dart';
import 'package:meditime/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('newly registered account is completely blank', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    expect(store.signedIn, isFalse);
    expect(store.profiles, isEmpty);
    final error = store.signUp(
      name: 'New User', address: ' New@Example.com ', password: 'securepass123',
    );
    expect(error, isNull);
    expect(store.signedIn, isTrue);
    expect(store.email, 'new@example.com');
    expect(store.displayName, 'New User');
    expect(store.profiles, isEmpty);
    expect(store.medications, isEmpty);
    expect(store.doses, isEmpty);
    expect(store.currentProfileId, isEmpty);
  });

  test('credentials are checked, and users do not share records', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    expect(store.signUp(name:'User 1',address:'one@example.com',
        password:'strongpassword'), isNull);
    store.addProfile(CareProfile(id:'person1',name:'Person One',
        kind:ProfileKind.person));
    store.saveMedication(Medication(id:'med1',profileId:'person1',
        name:'Vitamin',dosage:'1 tablet',times:['08:00']));
    store.recordDose('med1','08:00',DateTime(2026,11,13),DoseStatus.taken);
    store.logout();

    expect(store.signUp(name:'User 2',address:'two@example.com',
        password:'anotherpassword'), isNull);
    expect(store.profiles, isEmpty);
    expect(store.medications, isEmpty);
    expect(store.doses, isEmpty);
    store.addProfile(CareProfile(id:'person2',name:'Person Two',
        kind:ProfileKind.person));
    store.logout();

    expect(store.signIn('one@example.com','wrongpassword'),
        'Incorrect password.');
    expect(store.signedIn, isFalse);
    expect(store.signIn('one@example.com','strongpassword'), isNull);
    expect(store.profiles.map((p)=>p.name),contains('Person One'));
    expect(store.profile('person2'), isNull);
    expect(store.medications.length, 1);
    expect(store.doses.length, 1);
    expect(store.signUp(name:'Duplicate',address:'ONE@example.com',
        password:'newpassword123'),'This email already has an account.');
    final restored=await MediStore.load();
    expect(restored.signedIn,isTrue);
    expect(restored.email,'one@example.com');
    expect(restored.medications.single.name,'Vitamin');
  });

  test('demo has sample schedules but no new account inherits them', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    store.continueAsDemo();
    expect(store.profiles.any((p)=>p.kind==ProfileKind.pet), isTrue);
    final monday=DateTime(2026,11,9);
    store.medications.clear();
    store.medications.addAll([
      Medication(id:'daily',profileId:'alex',name:'Daily',dosage:'1',
          times:['08:00'],frequency:'Daily',startDate:'2026-11-09'),
      Medication(id:'twice',profileId:'alex',name:'Twice',dosage:'1',
          times:['08:00','20:00'],frequency:'Twice daily',startDate:'2026-11-09'),
      Medication(id:'weekly',profileId:'alex',name:'Weekly',dosage:'1',
          times:['09:00'],frequency:'Weekly',startDate:'2026-11-09'),
      Medication(id:'prn',profileId:'alex',name:'As needed',dosage:'1',
          times:['12:00'],frequency:'As needed',startDate:'2026-11-09'),
    ]);
    expect(store.slotsFor('alex',monday).length,4);
    expect(store.slotsFor('alex',DateTime(2026,11,10)).length,3);
    store.logout();
    expect(store.signUp(name:'Fresh',address:'fresh@example.com',
        password:'abcdefgh1234'),isNull);
    expect(store.profiles,isEmpty);
    expect(store.medications,isEmpty);
    expect(store.doses,isEmpty);
  });
  test('sign out keeps records and clears the active session', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    expect(store.signUp(name: 'Care Owner', address: 'care@example.com',
        password: 'aStrongPassword123'), isNull);
    store.addProfile(CareProfile(id: 'owner', name: 'Care Owner',
        kind: ProfileKind.person));
    store.saveMedication(Medication(id: 'daily-care', profileId: 'owner',
        name: 'Vitamin D3', dosage: '1 capsule', times: ['08:00']));
    store.logout();
    expect(store.signedIn, isFalse);
    expect(store.profiles, isEmpty);
    expect(store.medications, isEmpty);

    final reloaded = await MediStore.load();
    expect(reloaded.signedIn, isFalse);
    expect(reloaded.signIn('care@example.com', 'aStrongPassword123'), isNull);
    expect(reloaded.profiles.single.name, 'Care Owner');
    expect(reloaded.medications.single.name, 'Vitamin D3');
  });
}
