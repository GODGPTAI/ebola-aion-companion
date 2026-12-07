import 'package:ebola_aion_companion/ebola_chehra360_scan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('native face scan requires consent without public credentials',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: EbolaChehra360Scan()));
    final start = find.widgetWithText(FilledButton, 'START HEALTH SCAN');
    await tester.ensureVisible(start);
    expect(tester.widget<FilledButton>(start).onPressed, isNull);

    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.ensureVisible(start);
    expect(tester.widget<FilledButton>(start).onPressed, isNotNull);
    expect(find.byType(TextField), findsNothing);
  });
  testWidgets('driver requires parked confirmation and fresh consent', (tester) async {
    // Keep controls in the initial viewport; ensureVisible can scroll earlier
    // lazy ListView children out of the widget tree.
    await tester.binding.setSurfaceSize(const Size(800, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: EbolaChehra360Scan()));
    final driver = find.widgetWithText(ChoiceChip, 'Drive360');
    expect(driver.hitTestable(), findsOneWidget);
    await tester.tap(driver);
    await tester.pump();
    expect(tester.widget<ChoiceChip>(driver).selected, isTrue);
    final consent = find.widgetWithText(CheckboxListTile, 'I consent to camera processing for this scan.');
    expect(tester.widget<CheckboxListTile>(consent).value, isFalse);
    expect(consent.hitTestable(), findsOneWidget);
    await tester.tap(consent);
    await tester.pump();
    final start = find.widgetWithText(FilledButton, 'START HEALTH SCAN');
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
    final parked = find.widgetWithText(CheckboxListTile, 'Vehicle is parked and switched off');
    expect(tester.widget<CheckboxListTile>(parked).value, isFalse);
    expect(parked.hitTestable(), findsOneWidget);
    await tester.tap(parked);
    await tester.pump();
    expect(tester.widget<FilledButton>(start).onPressed, isNotNull);
    final mirror = find.widgetWithText(ChoiceChip, 'Mirror360');
    expect(mirror.hitTestable(), findsOneWidget);
    await tester.tap(mirror);
    await tester.pump();
    expect(tester.widget<ChoiceChip>(mirror).selected, isTrue);
    expect(parked, findsNothing);
    expect(tester.widget<CheckboxListTile>(consent).value, isFalse);
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
    expect(driver.hitTestable(), findsOneWidget);
    await tester.tap(driver);
    await tester.pump();
    expect(tester.widget<CheckboxListTile>(parked).value, isFalse);
    expect(parked.hitTestable(), findsOneWidget);
    await tester.tap(parked);
    await tester.pump();
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
    expect(consent.hitTestable(), findsOneWidget);
    await tester.tap(consent);
    await tester.pump();
    expect(tester.widget<FilledButton>(start).onPressed, isNotNull);
  });
}
