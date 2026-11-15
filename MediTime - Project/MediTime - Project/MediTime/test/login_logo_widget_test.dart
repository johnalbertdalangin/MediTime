import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meditime/ui.dart';
import 'package:meditime/components.dart';
import 'package:meditime/theme.dart';

void main() {
  testWidgets('login displays branded MediTime wordmark without alert', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: MT.theme, home: const WelcomePage()));
    expect(find.byType(Wordmark), findsOneWidget);
    expect(find.byType(CapsuleMark), findsOneWidget);
    expect(find.byIcon(Icons.notifications_none_rounded), findsNothing);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
