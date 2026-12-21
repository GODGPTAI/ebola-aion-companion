"""Regression against the source recovered from user's working debug APK.
The SHA-256 values cover eight unchanged original OEM method bodies.
No physical device or provider is simulated.
"""
from pathlib import Path
import hashlib
import re
import unittest

root = Path(__file__).resolve().parents[1]
probe = (root / 'lib/ebola_aion_camera_probe.dart').read_text()
panel = (root / 'lib/ebola_glass_capture_panel.dart').read_text()
home = (root / 'lib/ebola_aion_home_v2.dart').read_text()

ORIGINAL = {'_connect': '0071489b997be2080c0dd70b70daeb0fbcee7757debdea1d8250af3f1df644a8', '_photo': 'bf8492c0860f7eda6ee85586471ff7722ad206a260c47dd35a7def949129d6d6', '_photoAi': '2055290535e815a68d0284d62bddc7b0dfdf8f36ded55ea384e4e7455e9a12d6', '_startGlassVideo': '4e36493b583756cdc0742966f845078e9ec630664a2c5e22362d185310e1d5cd', '_stopGlassVideo': '3f9b2476c2b9b9c34d5e28a241570ca23818c1cbc7955c29cce758116b0a7ca6', '_importMedia': '4338df748d0d626154c9b93afafe0e2bf03f6c4e203b2bef031823e955f508f8', '_refreshGlassBattery': 'e1352946f6994194b98b5b8e0e4565701f75a51a4c972df707a1e76321cc4a9b', '_setCameraConsent': 'e2f1872dff01ba80ad29874ea71e7eea32b0175df9694891dc2a424e37beafe8'}

class GlassCaptureTest(unittest.TestCase):
    def test_preserve_original_apk_commands(self):
        for name, expected in ORIGINAL.items():
            with self.subTest(method=name):
                method = re.search(rf'^  (?:Future<void>|void) {name}\([^\n]*\).*?^  \}}\n', probe, re.M | re.S)
                self.assertIsNotNone(method)
                self.assertEqual(hashlib.sha256(method.group().encode()).hexdigest(), expected)

    def test_fixed_panel_calls_actual_oem_methods(self):
        self.assertIn('bottomNavigationBar: controls', probe)
        for binding in ('onPhoto: _photo', 'onAiPhoto: _photoAi',
                        'onStartVideo: _startGlassVideo', 'onStopVideo: _stopGlassVideo',
                        'onSync: _importMedia', 'onVoice: _voiceCommand'):
            self.assertIn(binding, probe)
        self.assertIn('connected && consent && !busy', panel)

    def test_visible_before_store_and_distinct_g2_diagnostics(self):
        self.assertLess(home.index('_quickActions(),'), home.index('if (memberCard'))
        self.assertEqual(home.count('_quickActions(),'), 1)
        self.assertIn('OPEN GLASS CAMERA CONTROLS', probe)
        self.assertIn('G2 test: BLE, battery and hardware report; direct media capture pending verification.', probe)
        self.assertIn('Only the V03 Pro camera is supported in this test', probe)

if __name__ == '__main__':
    unittest.main()
