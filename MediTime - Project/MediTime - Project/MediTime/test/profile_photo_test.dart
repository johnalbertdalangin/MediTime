import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meditime/components.dart';
import 'package:meditime/models.dart';
import 'package:meditime/profile_photo.dart';
import 'package:meditime/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('person and pet photos round-trip through saved profile JSON', () {
    final data = base64Encode([137, 80, 78, 71]);
    for (final kind in ProfileKind.values) {
      final original = CareProfile(
        id: kind.name, name: 'Test', kind: kind, photoBase64: data,
      );
      final restored = CareProfile.fromJson(original.toJson());
      expect(restored.photoBase64, data);
      expect(restored.kind, kind);
    }
    expect(CareProfile.fromJson({'id': 'old', 'name': 'Old', 'kind': 'person'}).photoBase64,
        isNull);
  });

  test('profile photo survives account sign out and sign in', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await MediStore.load();
    expect(store.signUp(
      name: 'Photo Test', address: 'photo@example.com', password: 'strongpass123',
    ), isNull);
    const photo = 'aGVsbG8='; // Stored picture string is preserved verbatim.
    store.addProfile(CareProfile(
      id: 'photo-profile', name: 'Photo Test', kind: ProfileKind.person,
      photoBase64: photo,
    ));
    store.logout();
    expect(store.signIn('photo@example.com', 'strongpass123'), isNull);
    expect(store.profile('photo-profile')?.photoBase64, photo);
    final reopened = await MediStore.load();
    expect(reopened.profile('photo-profile')?.photoBase64, photo);
  });

  testWidgets('profile photo field is interactive and supports removal', (tester) async {
    String? lastChanged;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ProfilePhotoField(
        kind: ProfileKind.person,
        photoBase64: 'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR4nGPUiHBiYGBgYmBgYGBgAAAJKADGU2LOOQAAAABJRU5ErkJggg==',
        onChanged: (value) => lastChanged = value,
      )),
    ));
    expect(find.text('Change photo'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove photo'));
    expect(lastChanged, isNull);
    expect(find.byKey(const Key('profile_photo_picker')), findsOneWidget);
  });

  testWidgets('header only shows account icon, not notification icon', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: PageHeader(logo: true, onSettings: () {})),
    ));
    expect(find.byTooltip('Account & settings'), findsOneWidget);
    expect(find.byIcon(Icons.notifications_none_rounded), findsNothing);
  });
}
