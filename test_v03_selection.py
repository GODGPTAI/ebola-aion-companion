"""Static integration regression checks for the V03-only camera probe."""
from pathlib import Path
import unittest
s=(Path(__file__).resolve().parents[1]/'lib/ebola_aion_camera_probe.dart').read_text()
class V03SelectionTest(unittest.TestCase):
    def test_scan_filters_unrelated_devices(self):
        scan=s.split('_device.bleScanEveStm.listen',1)[1].split('_device.connStateEveStm.listen',1)[0]
        self.assertIn('if (!_isV03Name(name))', scan)
    def test_manual_connect_requires_v03_name(self):
        connect=s.split('Future<void> _connect() async {',1)[1].split('Future<void> _sdkDiscoveryFallback()',1)[0]
        self.assertIn('if (!_isV03Name(model))',connect)
    def test_cached_link_not_used_without_requested_v03(self):
        conn=s.split('_device.connStateEveStm.listen',1)[1].split('_device.batteryEveStm.listen',1)[0]
        self.assertIn('if (success && !_requestedV03)',conn)
    def test_reset_link_available(self):
        self.assertIn('RESET SDK LINK',s)
        self.assertIn('await _device.disconnect()',s)
if __name__=='__main__': unittest.main()
