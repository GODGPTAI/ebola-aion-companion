import 'package:ebola_aion_companion/ebola_voice_screen.dart';
import 'package:ebola_aion_companion/ebola_aion_home_v2.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> showVoice(WidgetTester tester, {VoidCallback? onGlass, VoidCallback? onWallet}) async {
  await tester.pumpWidget(MaterialApp(home: EbolaVoiceScreen(
    onGlass: onGlass ?? () {}, onKrishna: () {}, onAccount: () {},
    onWallet: onWallet ?? () {}, onMarketplace: () {},
  )));
  await tester.pumpAndSettle();
}

Future<void> reveal(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(target, 140, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

Finder menu(String id) => find.byKey(Key('voice-menu-$id'));

void main() {
  testWidgets('18 menu entries, real glass and wallet shortcuts, no private price formula', (tester) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var glass = 0, wallet = 0;
    await showVoice(tester, onGlass: () { glass++; }, onWallet: () { wallet++; });
    expect(find.text('EBOLA VOICE'), findsOneWidget);
    expect(find.text('PREVIEW • CALLING NOT ACTIVE'), findsOneWidget);
    for (final id in ['dialer','number','agents','contacts','campaigns','whatsapp',
      'sms','records','bookings','sales','care','followup','subaccounts','reports','wallet',
      'glass','numberstore','settings']) {
      await reveal(tester, menu(id));
      expect(menu(id), findsOneWidget);
    }
    await tester.ensureVisible(menu('glass'));
    await tester.tap(menu('glass'));
    await tester.ensureVisible(menu('wallet'));
    await tester.tap(menu('wallet'));
    expect(glass, 1);
    expect(wallet, 1);
    expect(find.textContaining('3×'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dialer does not place calls and number stays unassigned', (tester) async {
    await showVoice(tester);
    await reveal(tester, menu('dialer'));
    await tester.tap(menu('dialer'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('voice-dialer-number')), findsOneWidget);
    final button = find.byKey(const Key('voice-call-inactive'));
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    Navigator.of(tester.element(find.byKey(const Key('voice-dialer-number')))).pop();
    await tester.pumpAndSettle();
    await reveal(tester, menu('number'));
    await tester.tap(menu('number'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No voice number has been assigned'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AI Agents contains business force and consent-based follow-up', (tester) async {
    await showVoice(tester);
    await reveal(tester, menu('agents'));
    await tester.tap(menu('agents'));
    await tester.pumpAndSettle();
    expect(find.text('EBOLA AI BUSINESS FORCE'), findsOneWidget);
    await reveal(tester, menu('followup'));
    await tester.tap(menu('followup'));
    await tester.pumpAndSettle();
    expect(find.textContaining('agreed to receive calls'), findsOneWidget);
    expect(find.text('COPY EXAMPLE COMMAND'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home links to EBOLA VOICE', (tester) async {
    String? service;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: EbolaAionHomeV2(
      onGlasses: () {}, onMainchat: () {}, onDashboard: () {},
      onService: (value) { service = value; }, sessionDuration: '00:00',
    ))));
    final entry = find.text('OPEN EBOLA VOICE');
    await reveal(tester, entry);
    await tester.tap(entry);
    expect(service, 'EBOLA VOICE');
    expect(tester.takeException(), isNull);
  });
}
