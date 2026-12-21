import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ebola_aion_companion/ebola_glass_capture_panel.dart';

void main() {
  testWidgets('capture controls remain visible before connect and consent', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final calls = <String>[];
    Future<void> show({bool connected = false, bool consent = false,
      bool busy = false, bool video = false}) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: ListView(children: const [SizedBox(height: 1800)]),
        bottomNavigationBar: EbolaGlassCapturePanel(
          connected: connected, consent: consent, busy: busy, videoRequested: video,
          voiceActive: false, onConsent: (_) => calls.add('consent'),
          onPhoto: () => calls.add('photo'), onAiPhoto: () => calls.add('ai'),
          onStartVideo: () => calls.add('start'), onStopVideo: () => calls.add('stop'),
          onSync: () => calls.add('sync'), onVoice: () => calls.add('voice'),
        ),
      )));
      await tester.pumpAndSettle();
    }
    Finder button(String key) => find.byKey(ValueKey('glass-$key'));
    bool enabled(String key) => tester.widget<OutlinedButton>(button(key)).onPressed != null;
    await show();
    for (final key in ['photo', 'ai-photo', 'start-video', 'stop-video', 'sync', 'voice']) {
      expect(button(key).hitTestable(), findsOneWidget);
      expect(enabled(key), isFalse);
    }
    await show(connected: true);
    expect(enabled('photo'), isFalse);
    await tester.tap(find.byKey(const ValueKey('glass-consent')));
    expect(calls, ['consent']);
    await show(connected: true, consent: true);
    for (final key in ['photo', 'ai-photo', 'start-video', 'sync', 'voice']) {
      expect(enabled(key), isTrue);
      await tester.tap(button(key));
    }
    expect(enabled('stop-video'), isFalse);
    await tester.drag(find.byType(ListView), const Offset(0, -800));
    await tester.pumpAndSettle();
    expect(button('photo').hitTestable(), findsOneWidget);
    await show(connected: true, consent: true, video: true);
    expect(enabled('start-video'), isFalse);
    expect(enabled('photo'), isFalse);
    expect(enabled('stop-video'), isTrue);
    await tester.tap(button('stop-video'));
    await show(connected: true, consent: true, busy: true);
    expect(enabled('photo'), isFalse);
    expect(calls, ['consent', 'photo', 'ai', 'start', 'sync', 'voice', 'stop']);
    expect(tester.takeException(), isNull);
  });
}
