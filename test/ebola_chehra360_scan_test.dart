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

    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.ensureVisible(start);
    expect(tester.widget<FilledButton>(start).onPressed, isNotNull);
    await tester.tap(start);
    await tester.pump();
    expect(find.textContaining('not an Admin API key'), findsOneWidget);
  });
  testWidgets('driver requires parked confirmation and fresh consent', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: EbolaChehra360Scan()));
    final driver = find.widgetWithText(ChoiceChip, 'Drive360');
    await tester.ensureVisible(driver);
    await tester.tap(driver);
    await tester.pump();
    final consent = find.widgetWithText(CheckboxListTile, 'I consent to camera processing for this scan.');
    await tester.ensureVisible(consent);
    await tester.tap(consent);
    await tester.pump();
    final start = find.widgetWithText(FilledButton, 'START EASY SCAN');
    await tester.ensureVisible(start);
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
    final parked = find.widgetWithText(CheckboxListTile, 'Vehicle is parked and switched off');
    await tester.ensureVisible(parked);
    await tester.tap(parked);
    await tester.pump();
    await tester.ensureVisible(start);
    expect(tester.widget<FilledButton>(start).onPressed, isNotNull);
    final mirror = find.widgetWithText(ChoiceChip, 'Mirror360');
    await tester.ensureVisible(mirror);
    await tester.tap(mirror);
    await tester.pump();
    await tester.ensureVisible(start);
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
  });
}
