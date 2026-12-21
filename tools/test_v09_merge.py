"""Structural checks for the V04 + V08 merge. No hardware simulation."""
from pathlib import Path
import unittest

root = Path(__file__).resolve().parents[1] / "lib"
shell = (root / "ebola_aion_red_white_app.dart").read_text()
home = (root / "ebola_aion_home_v2.dart").read_text()
entry = (root / "ebola_simple_entry.dart").read_text()
probe = (root / "ebola_aion_camera_probe.dart").read_text()

class NativeMergeTest(unittest.TestCase):
    def test_native_entry_requires_server_verified_member(self):
        self.assertIn("EbolaHealthAuth(profileOnly: true, profileHost: host)", entry)
        self.assertIn("Navigator.of(context).pop(member)", entry)
        self.assertIn("if (!mounted || member == null) return;", shell)
        self.assertIn("_Shell(initialMember: member, initialGlass: openGlass)", shell)

    def test_old_native_probe_is_single_owner(self):
        self.assertEqual(shell.count("EbolaAionCameraProbe(active: _cameraVisible"), 1)
        self.assertIn("IndexedStack", shell)
        for marker in ("startScan(", "bleScanEveStm", "connect(ConnectBean",
                       "takePhoto(", "startVideo(", "stopVideo(",
                       "downloadMediaFilesToDir", "Widget _neonGallery("):
            self.assertIn(marker, probe)

    def test_old_and_new_gallery_are_distinct(self):
        self.assertIn("title == 'Gallery') { _openCamera(); return;", shell)
        self.assertIn("title == 'Secure Gallery') { _workspace(EbolaWorkspaceStart.gallery); return;", shell)
        self.assertIn("SECURE GALLERY · ALL FILES", home)
        self.assertIn("KRISHNA AI · FLOATING CHAT & ATTACH", home)

    def test_front_and_original_tabs(self):
        self.assertIn("'AI Glass Connect'", entry)
        for label in ("Home", "EBOLAPE", "Verse", "Health", "Vault"):
            self.assertIn("label:'" + label + "'", shell)
        self.assertIn("https://www.ebolape.com", shell)
        self.assertIn("https://ebolascan.online/xreducation.php", shell)

if __name__ == "__main__":
    unittest.main()
