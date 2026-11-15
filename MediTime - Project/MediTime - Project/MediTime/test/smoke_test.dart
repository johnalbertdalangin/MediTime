import 'package:flutter_test/flutter_test.dart';
import 'package:meditime/models.dart';

void main(){
  test('Daily dose times display correctly',(){
    expect(displayTime('08:00'),'8:00 AM');
    expect(displayTime('14:00'),'2:00 PM');
    expect(displayTime('21:00'),'9:00 PM');
  });
  test('Profile initials',(){
    final p=CareProfile(id:'test',name:'Alex Morgan',kind:ProfileKind.person);
    expect(p.initials,'AM');
  });
}
