import 'package:ebola_aion_companion/ebola_health_auth.dart';
import 'package:ebola_aion_companion/ebola_simple_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('simple front exposes only login and signup; actions work', (tester) async {
    final actions = <String>[];
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: EbolaSimpleEntry(
      onLogin: () => actions.add('login'), onSignup: () => actions.add('signup'),
    )));
    await tester.pump();
    expect(find.text('EBOLA AI'), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.byType(OutlinedButton), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Sign Up'), findsOneWidget);
    expect(find.text('ENTER EBOLAVERSE'), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
    for (final name in ['login', 'signup']) {
      final finder = find.byKey(Key('simple-front-$name'));
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pump();
    }
    expect(actions, ['login', 'signup']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('restored front shows direct Glass and EBOLAPE actions on small phones', (tester) async {
    final actions = <String>[];
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: EbolaSimpleEntry(
      onLogin: () => actions.add('login'), onSignup: () => actions.add('signup'),
      onGlass: () => actions.add('glass'), onEbolape: () => actions.add('ebolape'),
    )));
    for (final entry in ['simple-front-login', 'simple-front-signup',
        'companion-glass-connect', 'companion-ebolape']) {
      final finder = find.byKey(Key(entry));
      expect(finder, findsOneWidget);
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pump();
    }
    expect(actions, ['login', 'signup', 'glass', 'ebolape']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('member verification disables companion shortcuts while busy', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: EbolaCompanionAccess(
      onGlass: () => calls++, onEbolape: () => calls++, busy: true,
    ))));
    await tester.tap(find.byKey(const Key('companion-glass-connect')));
    await tester.tap(find.byKey(const Key('companion-ebolape')));
    expect(calls, 0);
  });

  test('trusted website URL and dashboard path checks reject lookalikes', () {
    for (final u in [
      'https://ebolascan.online/dashboard.php',
      'https://www.ebolascan.online/dashboard.php?welcome=1',
    ]) {
      expect(ebolaMemberWebUrl(u), isTrue);
      expect(ebolaMemberDashboardUrl(u), isTrue);
    }
    for (final u in [
      'http://ebolascan.online/dashboard.php',
      'https://ebolascan.online.evil.example/dashboard.php',
      'https://ebolascan.online:444/dashboard.php',
      'https://evil.example@ebolascan.online/dashboard.php',
      'https://evil.example/dashboard.php',
    ]) {
      expect(ebolaMemberWebUrl(u), isFalse);
      expect(ebolaMemberDashboardUrl(u), isFalse);
    }
    expect(ebolaMemberDashboardUrl('https://ebolascan.online/login.php'), isFalse);
    expect(ebolaMemberDashboardUrl('https://ebolascan.online/signup.php'), isFalse);
  });

  test('login and signup retain the existing server routes', () {
    expect(ebolaAccountEntryUri(EbolaAccountEntry.login).toString(),
      'https://ebolascan.online/login.php');
    expect(ebolaAccountEntryUri(EbolaAccountEntry.signup).toString(),
      'https://ebolascan.online/signup.php?ref=EBOLA000001');
    expect(ebolaAccountEntryUri(EbolaAccountEntry.session).toString(),
      'https://ebolascan.online/relay/wearables/member_profile.php?view=account');
  });

  test('dashboard navigation never replaces profile identity validation', () {
    expect(EbolaHealthSession.parse({'ok':false,'user_code':'EBOLA000001',
      'full_name':'Test'},profileOnly:true), isNull);
    expect(EbolaHealthSession.parse({'ok':true,'user_code':'fake',
      'full_name':'Test'},profileOnly:true), isNull);
    expect(EbolaHealthSession.parse({'ok':true,'user_code':'EBOLA000001',
      'full_name':'Test'},profileOnly:true)?.userCode, 'EBOLA000001');
  });
}
