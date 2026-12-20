import 'package:flutter_test/flutter_test.dart';
import 'package:ebola_aion_companion/ebola_voice_commands.dart';

void main() {
  test('only explicit wake can relay arbitrary text; original text preserved', () {
    expect(EbolaVoiceCommand.relayText('somebody said Hey Ebola hello'), isNull);
    expect(EbolaVoiceCommand.relayText('Hey Ebola, What is this?'), 'What is this?');
    expect(EbolaVoiceCommand.relayText('Hey Ebola'), isNull);
    expect(EbolaVoiceCommand.relayText('What is this?'), isNull);
    expect(EbolaVoiceCommand.relayText('What is this?', awake: true), 'What is this?');
    expect(EbolaVoiceCommand.relayText('Hello Ebola, Explain this'), 'Explain this');
  });
  test('photo analysis only for explicit affirmative combined command', () {
    expect(EbolaVoiceCommand.photoQuestion('photo lo aur batao yeh kya hai'), true);
    expect(EbolaVoiceCommand.photoQuestion('फोटो लो और बताओ यह क्या है'), true);
    expect(EbolaVoiceCommand.photoQuestion('take a photo and tell me what this is'), true);
    expect(EbolaVoiceCommand.photoQuestion('do not take a photo and tell me'), false);
    expect(EbolaVoiceCommand.photoQuestion('I said take photo and tell me'), false);
  });
}
