import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

class MediStore extends ChangeNotifier {
  MediStore(this._preferences);
  final SharedPreferences _preferences;
  List<CareProfile> profiles=[];
  List<Medication> medications=[];
  List<DoseRecord> doses=[];
  bool signedIn=false;
  String email='';
  String currentProfileId='';
  bool allMedicationReminders=true;
  bool showProfileNames=true;
  bool showMedicationNames=true;
  bool playSound=true;

  // Each locally-created account has its own separate medication dataset.
  // This is on-device prototype authentication, NOT secure cloud login.
  static const _accountsKey = 'meditime_local_accounts_v2';
  static const _sessionKey = 'meditime_local_session_v2';
  static const _legacyKey = 'meditime_exact_v1';
  static const _demoEmail = 'demo@meditime.local';
  final Map<String, dynamic> _accounts = {};
  String displayName = '';
  bool get isDemo => signedIn && email == _demoEmail;

  static Future<MediStore> load() async {
    final prefs = await SharedPreferences.getInstance();
    final s = MediStore(prefs);
    final raw = prefs.getString(_accountsKey);
    if (raw != null) {
      try {
        final saved = jsonDecode(raw);
        if (saved is Map) {
          for (final entry in saved.entries) {
            if (entry.value is Map) {
              s._accounts[entry.key.toString()] =
                  Map<String, dynamic>.from(entry.value as Map);
            }
          }
        }
      } catch (_) {
        // Invalid account storage is never replaced by sample medication data.
      }
    }
    final active = prefs.getString(_sessionKey);
    if (active != null && s._accounts.containsKey(active)) {
      s._activate(active, persistSession: false);
    }
    return s;
  }

  String _normaliseEmail(String input) => input.trim().toLowerCase();

  String _randomSalt() {
    final r = Random.secure();
    return List<int>.generate(24, (_) => r.nextInt(256))
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
  }

  String _passwordHash(String salt, String password) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  Map<String, dynamic> _emptyData() => {
        'profiles': <dynamic>[],
        'medications': <dynamic>[],
        'doses': <dynamic>[],
        'currentProfileId': '',
        'allMedicationReminders': true,
        'showProfileNames': true,
        'showMedicationNames': true,
        'playSound': true,
      };

  Map<String, dynamic> _currentData() => {
        'profiles': profiles.map((p) => p.toJson()).toList(),
        'medications': medications.map((m) => m.toJson()).toList(),
        'doses': doses.map((d) => d.toJson()).toList(),
        'currentProfileId': currentProfileId,
        'allMedicationReminders': allMedicationReminders,
        'showProfileNames': showProfileNames,
        'showMedicationNames': showMedicationNames,
        'playSound': playSound,
      };

  void _readData(Map<String, dynamic> data) {
    profiles = (data['profiles'] as List? ?? [])
        .whereType<Map>()
        .map((v) => CareProfile.fromJson(Map<String, dynamic>.from(v)))
        .toList();
    medications = (data['medications'] as List? ?? [])
        .whereType<Map>()
        .map((v) => Medication.fromJson(Map<String, dynamic>.from(v)))
        .toList();
    doses = (data['doses'] as List? ?? [])
        .whereType<Map>()
        .map((v) => DoseRecord.fromJson(Map<String, dynamic>.from(v)))
        .toList();
    currentProfileId = '${data['currentProfileId'] ?? ''}';
    if (profiles.isEmpty) {
      currentProfileId = '';
    } else if (profile(currentProfileId) == null) {
      currentProfileId = profiles.first.id;
    }
    allMedicationReminders = data['allMedicationReminders'] != false;
    showProfileNames = data['showProfileNames'] != false;
    showMedicationNames = data['showMedicationNames'] != false;
    playSound = data['playSound'] != false;
  }

  void _activate(String id, {bool persistSession = true}) {
    final account = Map<String, dynamic>.from(_accounts[id] as Map);
    final data = account['data'];
    email = id;
    displayName = '${account['displayName'] ?? ''}';
    signedIn = true;
    _readData(data is Map ? Map<String, dynamic>.from(data) : _emptyData());
    if (persistSession) _preferences.setString(_sessionKey, id);
    notifyListeners();
  }

  /// Returns an error message, or null when account creation succeeded.
  /// A registered account starts with ZERO profiles, medications and records.
  String? signUp({required String name, required String address,
      required String password}) {
    final id = _normaliseEmail(address);
    if (name.trim().isEmpty) return 'Enter your name.';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(id)) {
      return 'Enter a valid email address.';
    }
    if (password.length < 8) return 'Use at least 8 characters for the password.';
    if (_accounts.containsKey(id)) return 'This email already has an account.';
    final salt = _randomSalt();
    _accounts[id] = {
      'displayName': name.trim(),
      'salt': salt,
      'passwordHash': _passwordHash(salt, password),
      'data': _emptyData(),
    };
    _preferences.setString(_accountsKey, jsonEncode(_accounts));
    _activate(id);
    return null;
  }

  /// Sign in to an existing *local* account; returns null on success.
  String? signIn(String address, String password) {
    final id = _normaliseEmail(address);
    final user = _accounts[id];
    if (user is! Map || id == _demoEmail) {
      return 'Account not found. Create an account first.';
    }
    final salt = '${user['salt'] ?? ''}';
    final expected = '${user['passwordHash'] ?? ''}';
    if (salt.isEmpty || expected != _passwordHash(salt, password)) {
      return 'Incorrect password.';
    }
    _activate(id);
    return null;
  }

  /// Optional sample mode. Prior v1 data remains available here without being
  /// mixed into newly registered accounts.
  void continueAsDemo() {
    if (!_accounts.containsKey(_demoEmail)) {
      Map<String, dynamic>? legacy;
      final raw = _preferences.getString(_legacyKey);
      if (raw != null) {
        try {
          final parsed = jsonDecode(raw);
          if (parsed is Map) legacy = Map<String, dynamic>.from(parsed);
        } catch (_) {}
      }
      _accounts[_demoEmail] = {
        'displayName': 'Demo',
        'data': legacy ?? _emptyData(),
      };
      _preferences.setString(_accountsKey, jsonEncode(_accounts));
      _activate(_demoEmail);
      if (legacy == null) seed();
    } else {
      _activate(_demoEmail);
    }
  }

  void seed(){
    currentProfileId='alex';
    profiles=[CareProfile(id:'alex',name:'Alex Morgan',kind:ProfileKind.person,relationship:'You'),CareProfile(id:'grandma',name:'Grandma Rose',kind:ProfileKind.person,relationship:'Family'),CareProfile(id:'buddy',name:'Buddy',kind:ProfileKind.pet,species:'Dog',age:'4 years',breed:'Mixed')];
    medications=[
      Medication(id:'vitD',profileId:'alex',name:'Vitamin D3',dosage:'1 capsule',times:['08:00'],instructions:'After breakfast',reason:'Daily supplement',frequency:'Daily'),
      Medication(id:'amox',profileId:'alex',name:'Amoxicillin',dosage:'500 mg',times:['14:00','21:00'],instructions:'Take with water',reason:'As prescribed',frequency:'Daily'),
      Medication(id:'b12',profileId:'grandma',name:'Vitamin B12',dosage:'1 tablet',times:['09:00'],instructions:'With breakfast',frequency:'Daily'),
      Medication(id:'vet',profileId:'buddy',name:'Vet-prescribed tablet',dosage:'1 tablet',times:['08:00'],instructions:'Give with food',frequency:'Daily'),
      Medication(id:'petSupp',profileId:'buddy',name:'Daily supplement',dosage:'1 chew',times:['20:00'],instructions:'Mix with food',frequency:'Daily'),
    ];
    final today=DateTime.now();
    doses=[DoseRecord(medicationId:'vitD',profileId:'alex',date:dateKey(today),time:'08:00',status:DoseStatus.taken)];
    for(int i=1;i<=6;i++){
      final date=dateKey(today.subtract(Duration(days:i)));
      doses.add(DoseRecord(medicationId:'vitD',profileId:'alex',date:date,time:'08:00',status:DoseStatus.taken));
      doses.add(DoseRecord(medicationId:'amox',profileId:'alex',date:date,time:'14:00',status:i%3==0?DoseStatus.missed:DoseStatus.taken));
      if(i%2==0)doses.add(DoseRecord(medicationId:'amox',profileId:'alex',date:date,time:'21:00',status:DoseStatus.taken));
    }
    _save();
  }
  void _save() {
    if (!signedIn || !_accounts.containsKey(email)) {
      notifyListeners();
      return;
    }
    final account = Map<String, dynamic>.from(_accounts[email] as Map);
    account['data'] = _currentData();
    _accounts[email] = account;
    _preferences.setString(_accountsKey, jsonEncode(_accounts));
    notifyListeners();
  }
  CareProfile get selectedProfile => profiles.firstWhere((p)=>p.id==currentProfileId,orElse:()=>profiles.first);
  CareProfile? profile(String id){for(final p in profiles){if(p.id==id)return p;}return null;}
  Medication? med(String id){for(final m in medications){if(m.id==id)return m;}return null;}
  List<Medication> medicationFor(String profileId,{bool includeArchived=false})=>medications.where((m)=>m.profileId==profileId&&(includeArchived||!m.archived)).toList();
  List<DoseSlot> slotsFor(String profileId,DateTime date){
    final result=<DoseSlot>[];
    final dayStart=DateTime(date.year,date.month,date.day);
    final dayEnd=dayStart.add(const Duration(days:1));
    for(final m in medicationFor(profileId)){
      final start=DateTime.tryParse(m.startDate);final end=DateTime.tryParse(m.endDate);
      if(start!=null&&dayStart.isBefore(DateTime(start.year,start.month,start.day)))continue;
      if(end!=null&&dayStart.isAfter(DateTime(end.year,end.month,end.day)))continue;
      // "As needed" doses are entered manually rather than displayed as daily reminders.
      if (m.frequency == 'As needed') continue;
      if (m.frequency == 'Weekly') {
        final days=m.weekdays.isNotEmpty?m.weekdays:(start==null?[dayStart.weekday]:[start.weekday]);
        if(!days.contains(dayStart.weekday))continue;
        result.add(DoseSlot(m,m.firstTime,date));
        continue;
      }
      if(m.frequency=='Several times daily'){
        final baseDate=start??DateTime(2000,1,1);
        final time=parseTime(m.firstTime);
        final anchor=DateTime(baseDate.year,baseDate.month,baseDate.day,time.hour,time.minute);
        final count=m.dosesPerDay.clamp(1,12).toInt();
        const cycleMinutes=24*60;
        final elapsed=dayStart.difference(anchor).inMinutes;
        final currentCycle=elapsed<=0?0:elapsed~/cycleMinutes;
        final firstCycle=(currentCycle-1).clamp(0,1<<30).toInt();
        for(var cycle=firstCycle;cycle<=currentCycle+1;cycle++){
          final cycleStart=anchor.add(Duration(minutes:cycle*cycleMinutes));
          for(var doseIndex=0;doseIndex<count;doseIndex++){
            final doseTime=cycleStart.add(Duration(hours:doseIndex*m.intervalHours.clamp(1,12).toInt()));
            if(!doseTime.isBefore(dayStart)&&doseTime.isBefore(dayEnd)){
              result.add(DoseSlot(m,storeTime(TimeOfDay(hour:doseTime.hour,minute:doseTime.minute)),date));
            }
          }
        }
      }else{
        for(final time in m.times){result.add(DoseSlot(m,time,date));}
      }
    }
    result.sort((a,b)=>a.time.compareTo(b.time));return result;
  }
  DoseRecord? statusOf(String medId,String time,DateTime date){for(final r in doses){if(r.medicationId==medId&&r.time==time&&r.date==dateKey(date))return r;}return null;}
  List<DoseRecord> logsFor(String profileId,{DateTime? start,DateTime? end})=>doses.where((r){if(r.profileId!=profileId)return false;final d=DateTime.tryParse(r.date);if(d==null)return false;return (start==null||!d.isBefore(DateTime(start.year,start.month,start.day)))&&(end==null||!d.isAfter(DateTime(end.year,end.month,end.day)));}).toList()..sort((a,b){final d=b.date.compareTo(a.date);return d!=0?d:b.time.compareTo(a.time);});
  void recordDose(String medId,String time,DateTime date,DoseStatus status){final m=med(medId);if(m==null)return;doses.removeWhere((d)=>d.medicationId==medId&&d.time==time&&d.date==dateKey(date));doses.add(DoseRecord(medicationId:medId,profileId:m.profileId,date:dateKey(date),time:time,status:status));_save();}
  void logout() {
    signedIn = false;
    email = '';
    displayName = '';
    profiles = [];
    medications = [];
    doses = [];
    currentProfileId = '';
    _preferences.remove(_sessionKey);
    notifyListeners();
  }
  void selectProfile(String id){if(profile(id)==null)return;currentProfileId=id;_save();}
  void addProfile(CareProfile profile){profiles.add(profile);currentProfileId=profile.id;_save();}
  void updateProfile(CareProfile p){_save();}
  void deleteProfile(String id){
    profiles.removeWhere((p)=>p.id==id);
    final removedMedicationIds=medications.where((m)=>m.profileId==id).map((m)=>m.id).toSet();
    medications.removeWhere((m)=>m.profileId==id);
    doses.removeWhere((d)=>d.profileId==id || removedMedicationIds.contains(d.medicationId));
    if(currentProfileId==id) currentProfileId=profiles.isEmpty?'':profiles.first.id;
    _save();
  }
  void saveMedication(Medication m){final idx=medications.indexWhere((e)=>e.id==m.id);if(idx<0){medications.add(m);}else{medications[idx]=m;}_save();}
  void deleteMedication(String id){medications.removeWhere((m)=>m.id==id);doses.removeWhere((d)=>d.medicationId==id);_save();}
  void updateReminders({bool? all,bool? names,bool? medicationNames,bool? sound}){if(all!=null)allMedicationReminders=all;if(names!=null)showProfileNames=names;if(medicationNames!=null)showMedicationNames=medicationNames;if(sound!=null)playSound=sound;_save();}
}
