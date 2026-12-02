import unittest
from pathlib import Path
r=Path(__file__).resolve().parents[1]
class VoiceUi(unittest.TestCase):
 def test_voice_has_bounded_gate_and_foreground_shutdown(self):
  s=(r/'lib/ebola_aion_camera_probe.dart').read_text()
  self.assertIn('Duration(minutes: 5)',s)
  self.assertIn('_voiceSessionActive && _connected && _cameraConsent',s)
  self.assertIn('EbolaVoiceCommand.parse',s)
  self.assertIn('if (state != AppLifecycleState.resumed)',s)
  self.assertIn('await _speech.cancel()',s)
 def test_both_workflows_prepare_recognition_service(self):
  for f in ('ebola-v03-final-apk.yml','ebola-aion-glass-apk.yml'):
   self.assertIn('scripts/prepare_voice_android.py', (r/'.github/workflows'/f).read_text())
 def test_localized_voice_reply_is_gated_and_recognition_has_locale(self):
  s=(r/'lib/ebola_aion_camera_probe.dart').read_text()
  self.assertIn('HEY EBOLA • Hands-free',s)
  self.assertNotIn('Hey Bola',s)
  self.assertIn('localeId: _voiceLocale',s)
  self.assertIn('EbolaVoiceCommand.reply(action, locale)',s)
  self.assertIn('_tts.isLanguageAvailable(tag) != true',s)
  self.assertIn('await _tts.stop()',s)
  self.assertIn('android.intent.action.TTS_SERVICE',(r/'scripts/prepare_voice_android.py').read_text())
 def test_wake_reply_uses_nonnullable_enum(self):
  s=(r/'lib/ebola_aion_camera_probe.dart').read_text()
  self.assertRegex(s,r'if \(action == EbolaVoiceAction\.wake\) \{\s*await _speakVoice\(EbolaVoiceAction\.wake, epoch\);')
 def test_manifest_visibility(self):
  self.assertIn('android.speech.RecognitionService',(r/'scripts/prepare_voice_android.py').read_text() if (r/'scripts/prepare_voice_android.py').exists() else '')
if __name__=='__main__':unittest.main()
