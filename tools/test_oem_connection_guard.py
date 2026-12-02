"""Static regression check: do not reconnect or rescan a verified SDK link."""
from pathlib import Path
import unittest

SOURCE = (Path(__file__).resolve().parents[1] / 'lib' / 'ebola_aion_camera_probe.dart').read_text()

class ConnectionGuardTest(unittest.TestCase):
    def test_connect_does_not_reset_verified_connection(self):
        method = SOURCE.split('Future<void> _connect() async {', 1)[1]
        before_run = method.split("await _run('Connect'", 1)[0]
        self.assertIn('if (_connected ||', before_run)
        self.assertIn('return;', before_run)

    def test_discovery_does_not_clear_selected_connected_device(self):
        method = SOURCE.split('Future<void> _discoverAndConnect() async {', 1)[1]
        self.assertIn('|| _connected', method.split('setState', 1)[0])

    def test_connect_button_disabled_when_connected(self):
        button = SOURCE.split("child: const Text('3. Connect Glass')", 1)[0].rsplit('FilledButton(', 1)[1]
        self.assertIn('_connected', button)

if __name__ == '__main__':
    unittest.main()
