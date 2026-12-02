import 'package:flutter_test/flutter_test.dart';
import 'package:ebola_aion_companion/ebola_voice_commands.dart';

void main() {
  test('HEY EBOLA wake phrase and localized camera commands', () {
    expect(EbolaVoiceCommand.parse('Hey Ebola, take photo!'), EbolaVoiceAction.photo);
    expect(EbolaVoiceCommand.parse('Hey Ebola start video'), EbolaVoiceAction.startVideo);
    expect(EbolaVoiceCommand.parse('Hey Ebola stop video'), EbolaVoiceAction.stopVideo);
    expect(EbolaVoiceCommand.parse('हे इबोला फोटो लो', locale: 'hi-IN'), EbolaVoiceAction.photo);
    expect(EbolaVoiceCommand.parse('হেই ইবোলা ছবি তোলো', locale: 'bn-IN'), EbolaVoiceAction.photo);
    expect(EbolaVoiceCommand.parse('Hey Ebola toma una foto', locale: 'es-ES'), EbolaVoiceAction.photo);
    expect(EbolaVoiceCommand.parse('Hey Ebola prends une photo', locale: 'fr-FR'), EbolaVoiceAction.photo);
  });
  test('reject old name, negation, partial wake and ambiguous conversation', () {
    for (final phrase in ['take photo', 'hey bola take photo', 'okay ebola take photo', 'hey ebola do not take photo', 'somebody said hey ebola take photo', 'hey ebola stop video and take photo']) {
      expect(EbolaVoiceCommand.parse(phrase), isNull);
    }
    expect(EbolaVoiceCommand.parse('Hey Ebola'), EbolaVoiceAction.wake);
    expect(EbolaVoiceCommand.parse('take photo', awake: true), EbolaVoiceAction.photo);
  });
  test('same-language replies and no unsupported-language English fallback', () {
    expect(EbolaVoiceCommand.reply(EbolaVoiceAction.photo, 'hi_IN'), 'फोटो लेने का अनुरोध किया गया।');
    expect(EbolaVoiceCommand.reply(EbolaVoiceAction.photo, 'bn-IN'), 'ছবি তোলার অনুরোধ করা হয়েছে।');
    expect(EbolaVoiceCommand.reply(EbolaVoiceAction.photo, 'ja-JP'), isNull);
    expect(EbolaVoiceCommand.languages.length, 12);
  });
}
