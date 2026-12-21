"""Source regression checks for the shell/probe integration (not hardware tests)."""
from pathlib import Path
import unittest
ROOT = Path(__file__).resolve().parents[1] / 'lib'
SHELL = (ROOT / 'ebola_aion_red_white_app.dart').read_text()
PROBE = (ROOT / 'ebola_aion_camera_probe.dart').read_text()

class CameraReentryTest(unittest.TestCase):
    def test_reopen_does_not_create_a_new_sdk_owner(self):
        method = SHELL.split('Future<void> _openCamera() async {',1)[1].split('void _web(',1)[0]
        self.assertNotIn('Navigator.of(context).push',method)
        self.assertIn('await _syncMember()',method)
        self.assertIn('if (!mounted || _member == null) return;',method)
        self.assertIn('_cameraOwner != _member!.userCode',method)
        self.assertIn('_cameraOwner = _member!.userCode',method)
        self.assertIn('IndexedStack(',SHELL)
        self.assertIn('EbolaAionCameraProbe(active: _cameraVisible',SHELL)
    def test_hidden_screen_cannot_listen_or_start_voice(self):
        self.assertIn('mounted && widget.active && _foreground && _voiceSessionActive',PROBE)
        self.assertIn('oldWidget.active && !widget.active',PROBE)
        self.assertIn("_stopVoiceSession('Voice paused when camera closed.')",PROBE)
    def test_connected_progress_matches_sdk_event(self):
        self.assertIn('discoveryPercent: _connected ? 100 : 0',PROBE)
    def test_old_gallery_not_discarded_on_next_sync(self):
        method = PROBE.split('Future<void> _importMedia()',1)[1].split('void dispose()',1)[0]
        self.assertNotIn('_importedPhotos\n              ..clear()',method)
        self.assertNotIn('_importedVideos\n              ..clear()',method)

if __name__ == '__main__': unittest.main()
