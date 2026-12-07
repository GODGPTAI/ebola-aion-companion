import 'package:ebola_aion_companion/ebola_aion_home_v2.dart';
import 'package:ebola_aion_companion/ebola_health_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('front account routes use exact requested login and signup URLs', () {
    expect(ebolaAccountEntryUri(EbolaAccountEntry.login).toString(),
      'https://ebolascan.online/login.php');
    expect(ebolaAccountEntryUri(EbolaAccountEntry.signup).toString(),
      'https://ebolascan.online/signup.php?ref=EBOLA000001');
    expect(ebolaAccountEntryUri(EbolaAccountEntry.session).toString(),
      'https://ebolascan.online/ai/health/sdk_token.php?view=account');
  });
  testWidgets('front login, signup and existing session entry are independently actionable', (tester) async {
    final requests = <String>[];
    Widget card({bool verified = false, bool busy = false}) => MaterialApp(
      home: Scaffold(body: Center(child: SizedBox(width: 320,
        child: EbolaMemberEntryCard(verified: verified, busy: busy,
          status: 'Account status', onLogin: () => requests.add('login'),
          onSignup: () => requests.add('signup'), onEnter: () => requests.add('enter'))))));
    await tester.pumpWidget(card());
    for (final key in ['login', 'signup', 'enter']) {
      await tester.tap(find.byKey(Key('front-$key')));
      await tester.pump();
    }
    expect(requests, ['login','signup','enter']);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(card(busy: true));
    expect(tester.widget<FilledButton>(find.byKey(const Key('front-login'))).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(find.byKey(const Key('front-signup'))).onPressed, isNull);
    expect(tester.widget<FilledButton>(find.byKey(const Key('front-enter'))).onPressed, isNull);
    await tester.pumpWidget(card(verified: true));
    expect(find.text('OPEN MY DASHBOARD'), findsOneWidget);
    expect(find.byKey(const Key('front-login')), findsNothing);
    expect(find.byKey(const Key('front-signup')), findsNothing);
  });
  test('profile response requires exact authenticated member identity', () {
    expect(EbolaHealthSession.parse({'ok':true,'user_code':'EBOLA000001',
      'full_name':'Test Member','pan_status':'VERIFIED'},profileOnly:true)?.panStatus,'VERIFIED');
    expect(EbolaHealthSession.parse({'ok':true,'user_code':'other',
      'full_name':'Test Member'},profileOnly:true),isNull);
    expect(EbolaHealthSession.parse({'ok':false,'user_code':'EBOLA000001',
      'full_name':'Test Member'},profileOnly:true),isNull);
  });
  test('mobile token must be short lived, account bound and authenticated', () {
    final payload={'ok':true,'user_code':'EBOLA000001','full_name':'Test Member',
      'token':'sh_${List.filled(32,'a').join()}','binding':List.filled(64,'b').join(),
      'expires_at':DateTime.now().add(const Duration(minutes:5)).toIso8601String()};
    expect(EbolaHealthSession.parse(payload,profileOnly:false),isNotNull);
    expect(EbolaHealthSession.parse({...payload,'binding':'wrong'},profileOnly:false),isNull);
    expect(EbolaHealthSession.parse({...payload,'expires_at':'2000-01-01T00:00:00Z'},profileOnly:false),isNull);
  });
  testWidgets('home shows new branding and direct Face AI ahead of glass', (tester) async {
    final selected=<String>[];
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:EbolaAionHomeV2(
      onGlasses:(){},onMainchat:(){},onDashboard:(){},onService:selected.add,sessionDuration:'00:00:00'))));
    expect(find.text('AI EMPOWERS EVERYONE'),findsOneWidget);
    final home = find.byType(EbolaAionHomeV2);
    final wrapper = tester.widget<Container>(find.descendant(of: home, matching: find.byType(Container)).first);
    expect(wrapper.color, Colors.white);
    final brand = tester.widget<Text>(find.text('EBOLAVERSE'));
    expect(brand.style?.color, const Color(0xFFD00029));
    expect(find.text('GLASS COMMAND CENTRE'),findsNothing);
    final face=find.text('FACE AI • CHEHRA360');
    await tester.ensureVisible(face);await tester.tap(face);await tester.pump();
    expect(selected,contains('Face AI'));
  });
}
