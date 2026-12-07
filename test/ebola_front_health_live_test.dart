import 'package:ebola_aion_companion/ebola_aion_home_v2.dart';
import 'package:ebola_aion_companion/ebola_health_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
