import 'package:ebola_aion_companion/ebola_chehra360_scan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('native face scan requires consent and valid credential',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: EbolaChehra360Scan()));
    final start = find.widgetWithText(FilledButton, 'START EASY SCAN');
    await tester.ensureVisible(start);
    expect(tester.widget<FilledButton>(start).onPressed, isNull);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.ensureVisible(start);
    expect(tester.widget<FilledButton>(start).onPressed, isNotNull);
    await tester.tap(start);
    await tester.pump();
    expect(find.textContaining('not an Admin API key'), findsOneWidget);
  });
}
