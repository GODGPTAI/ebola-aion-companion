import 'package:ebola_aion_companion/ebola_media_volume.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ebola.aion/media_volume');
  testWidgets('reads device volume and sends the new slider level', (tester) async {
    var actual = 5;
    final writes = <int>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'set') {
        actual = (call.arguments as Map)['level'] as int;
        writes.add(actual);
      }
      return {'level': actual, 'min': 0, 'max': 10, 'fixed': false};
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: EbolaMediaVolume(active: true))));
    await tester.pump();
    expect(find.text('50%'), findsOneWidget);
    final slider = tester.widget<Slider>(find.byType(Slider));
    slider.onChanged!(8);
    await tester.pump();
    expect(writes, [8]);
    expect(find.text('80%'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('fixed volume remains read-only', (tester) async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async =>
      {'level': 5, 'min': 0, 'max': 10, 'fixed': true});
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: EbolaMediaVolume(active: true))));
    await tester.pump();
    expect(find.text('Fixed'), findsOneWidget);
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
