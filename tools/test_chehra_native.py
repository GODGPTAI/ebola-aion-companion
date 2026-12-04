import pathlib, tempfile, unittest, subprocess, sys, xml.etree.ElementTree as ET
ROOT = pathlib.Path(__file__).resolve().parents[1]
class NativePreparation(unittest.TestCase):
    def test_camera_and_min_sdk_idempotent(self):
        for name, source, expected in [('build.gradle.kts','minSdk = flutter.minSdkVersion','minSdk = 26'),('build.gradle','minSdkVersion 24','minSdkVersion 26'),('build.gradle.kts','minSdk = 28','minSdk = 28')]:
            with self.subTest(name=name,source=source), tempfile.TemporaryDirectory() as tmp:
                host=pathlib.Path(tmp)/'android/app'; main=host/'src/main'; main.mkdir(parents=True)
                manifest=main/'AndroidManifest.xml'
                manifest.write_text('<manifest xmlns:android="http://schemas.android.com/apk/res/android"><application/></manifest>')
                gradle=host/name; gradle.write_text('android {\n defaultConfig {\n  '+source+'\n }\n}\n')
                for _ in range(2):
                    subprocess.run([sys.executable,str(ROOT/'scripts/prepare_voice_android.py'),tmp],check=True,capture_output=True)
                ns='{http://schemas.android.com/apk/res/android}name'
                perms=[n.get(ns) for n in ET.parse(manifest).getroot().findall('uses-permission')]
                self.assertEqual(perms.count('android.permission.CAMERA'),1)
                self.assertIn('android.permission.RECORD_AUDIO',perms)
                self.assertIn(expected,gradle.read_text())
if __name__=='__main__': unittest.main()
