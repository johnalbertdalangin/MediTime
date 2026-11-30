import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meditime/components.dart';
import 'package:meditime/theme.dart';

void main() {
  test('Original MediTime color palette is unchanged', () {
    expect(MT.forest, const Color(0xFF234F40));
    expect(MT.bg, const Color(0xFFF6F4ED));
    expect(MT.theme.textTheme.bodyMedium!.fontSize, 14);
    expect(MT.theme.textTheme.titleMedium!.fontWeight, FontWeight.w600);
  });

  testWidgets('Page headings and buttons remain legible on a small screen',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: MT.theme,
      home: Scaffold(body: SingleChildScrollView(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageTitle('Today’s care', subtitle: 'Your medication schedule'),
          const SectionHeader('Upcoming doses'),
          GreenButton('Record a dose', onPressed: () {}),
        ],
      )))));
    await tester.pump();
    expect(find.text('Today’s care'), findsOneWidget);
    expect(find.text('Upcoming doses'), findsOneWidget);
    expect(find.text('Record a dose'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
