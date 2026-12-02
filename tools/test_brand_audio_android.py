"""Exercise generated Android branding and native bridge installation."""
from pathlib import Path
import tempfile, unittest, subprocess, sys, shutil
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / 'scripts/prepare_brand_audio_android.py'
NS = '{http://schemas.android.com/apk/res/android}'
class BrandAudioTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.main = self.root / 'android/app/src/main'
        self.activity = self.main / 'kotlin/com/example/ebola_aion_companion/MainActivity.kt'
        self.activity.parent.mkdir(parents=True)
        self.activity.write_text('package com.example.ebola_aion_companion\n\nimport io.flutter.embedding.android.FlutterActivity\n\nclass MainActivity : FlutterActivity()\n')
        self.manifest = self.main / 'AndroidManifest.xml'
        self.manifest.write_text('<manifest xmlns:android="http://schemas.android.com/apk/res/android"><application android:label="ebola_aion_companion" android:icon="@mipmap/ic_launcher"><activity android:name=".MainActivity"/></application></manifest>')
        source = self.root / 'assets/images/EBOLA.png'
        source.parent.mkdir(parents=True)
        shutil.copyfile(ROOT / 'assets/images/EBOLA.png', source)
    def run_script(self):
        return subprocess.run([sys.executable, str(SCRIPT), str(self.root)], capture_output=True, text=True)
    def test_generated_host_is_branded_and_idempotent(self):
        result = self.run_script()
        self.assertEqual(result.returncode, 0, result.stderr)
        app = ET.parse(self.manifest).getroot().find('application')
        self.assertEqual(app.get(NS+'label'), 'EBOLAVERSE')
        self.assertEqual(app.get(NS+'icon'), '@drawable/ebola_launcher')
        self.assertEqual(app.get(NS+'roundIcon'), '@drawable/ebola_launcher')
        self.assertEqual((self.main/'res/drawable-nodpi/ebola_launcher.png').read_bytes(), (self.root/'assets/images/EBOLA.png').read_bytes())
        self.assertTrue(any(p.get(NS+'name') == 'android.permission.MODIFY_AUDIO_SETTINGS' for p in ET.parse(self.manifest).getroot().findall('uses-permission')))
        native = self.activity.read_text()
        self.assertIn('super.configureFlutterEngine(flutterEngine)', native)
        self.assertIn('AudioManager.STREAM_MUSIC', native)
        self.assertIn('ebola.aion/media_volume', native)
        self.assertEqual(self.run_script().returncode, 0)
        self.assertEqual(self.activity.read_text(), native)
    def test_camera_and_all_apk_workflows_wire_volume(self):
        for name in ('ebola-v03-final-apk.yml', 'ebola-aion-glass-apk.yml'):
            workflow = (ROOT/'.github/workflows'/name).read_text()
            self.assertIn('python3 scripts/prepare_brand_audio_android.py .', workflow)
        probe = (ROOT/'lib/ebola_aion_camera_probe.dart').read_text()
        self.assertIn('EbolaMediaVolume(active: widget.active)', probe)
    def test_custom_activity_not_overwritten(self):
        content = 'package com.example.ebola_aion_companion\nclass MainActivity : FlutterActivity() { fun existingCode() = 42 }\n'
        self.activity.write_text(content)
        self.assertNotEqual(self.run_script().returncode, 0)
        self.assertEqual(self.activity.read_text(), content)
if __name__ == '__main__': unittest.main()
