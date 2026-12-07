import 'package:ebola_aion_companion/ebola_health_auth.dart';
import 'package:ebola_aion_companion/ebola_referral_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const member = EbolaHealthSession(userCode: 'EBOLA000123',
    fullName: 'Private Name', sponsorCode: 'EBOLA000777',
    panStatus: 'VERIFIED', binding: 'private-binding');
  const link = 'https://ebolascan.online/signup.php?ref=EBOLA000123';

  test('uses the member code and existing signup referral format', () {
    expect(ebolaReferralUri(member).toString(), link);
    final shared = ebolaReferralShareText(ebolaReferralUri(member)!);
    expect(shared, contains(link));
    final whatsapp = ebolaReferralWhatsAppUri(Uri.parse(link));
    expect(whatsapp.scheme, 'https');
    expect(whatsapp.host, 'wa.me');
    expect(whatsapp.queryParameters['text'], shared);
    for (final privateValue in ['Private Name', 'EBOLA000777', 'VERIFIED', 'private-binding']) {
      expect(shared, isNot(contains(privateValue)));
    }
  });

  test('no referral URI for missing or malformed member identity', () {
    expect(ebolaReferralUri(null), isNull);
    for (final code in ['', 'EBOLA123&ref=EBOLA777', 'wrong']) {
      expect(ebolaReferralUri(EbolaHealthSession(userCode:code, fullName:'Member')), isNull);
    }
  });

  testWidgets('signed-out sharing and copying are disabled', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: EbolaReferralCard(member: null))));
    expect(tester.widget<FilledButton>(find.byKey(const Key('referral-share'))).onPressed, isNull);
    expect(tester.widget<FilledButton>(find.byKey(const Key('referral-whatsapp'))).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(find.byKey(const Key('referral-copy'))).onPressed, isNull);
    expect(find.byKey(const Key('referral-open')), findsNothing);
  });

  testWidgets('verified member can share, copy and open own link', (tester) async {
    final shared = <String>[], copied = <String>[], opened = <Uri>[], whatsApp = <Uri>[];
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:EbolaReferralCard(
      member:member, onShare:(s) async { shared.add(s); },
      onCopy:(s) async { copied.add(s); },
      onOpen:(u) async { opened.add(u); return true; },
      onWhatsApp:(u) async { whatsApp.add(u); return true; },
    ))));
    expect(find.text('EBOLA000123'), findsOneWidget);
    expect(find.text(link), findsOneWidget);
    final button = find.byKey(const Key('referral-whatsapp'));
    expect(tester.getCenter(button).dx, closeTo(tester.getCenter(find.byType(EbolaReferralCard)).dx, 1));
    await tester.tap(button);
    await tester.pump();
    expect(whatsApp.single.queryParameters['text'], ebolaReferralShareText(Uri.parse(link)));
    await tester.tap(find.byKey(const Key('referral-share')));
    await tester.pump();
    expect(shared.single, ebolaReferralShareText(Uri.parse(link)));
    await tester.tap(find.byKey(const Key('referral-copy')));
    await tester.pump();
    expect(copied.single, link);
    await tester.tap(find.byKey(const Key('referral-open')));
    await tester.pump();
    expect(opened.single.toString(), link);
  });

  testWidgets('WhatsApp launch failure falls back to normal sharing', (tester) async {
    final shared = <String>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: EbolaReferralCard(
      member: member, onWhatsApp: (_) async => false,
      onShare: (s) async { shared.add(s); },
    ))));
    await tester.tap(find.byKey(const Key('referral-whatsapp')));
    await tester.pump();
    expect(shared.single, ebolaReferralShareText(Uri.parse(link)));
  });

  testWidgets('removing member disables all referral actions', (tester) async {
    await tester.pumpWidget(const MaterialApp(home:Scaffold(body:EbolaReferralCard(member:member))));
    await tester.pumpWidget(const MaterialApp(home:Scaffold(body:EbolaReferralCard(member:null))));
    expect(find.text(link), findsNothing);
    expect(tester.widget<FilledButton>(find.byKey(const Key('referral-share'))).onPressed, isNull);
    expect(tester.widget<FilledButton>(find.byKey(const Key('referral-whatsapp'))).onPressed, isNull);
  });
}
