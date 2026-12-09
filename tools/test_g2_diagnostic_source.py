"""Source checks only; do not imply a compiled app or physical glass test."""
import unittest
from pathlib import Path
root=Path(__file__).resolve().parents[1]
probe=(root/'lib/ebola_aion_camera_probe.dart').read_text()
gatt=(root/'lib/ebola_gatt_inspector.dart').read_text()
class G2DiagnosticSource(unittest.TestCase):
    def test_separate_route_and_no_oem_capture(self):
        self.assertIn('_openGatt(g2Only: true)',probe)
        self.assertIn('Only the V03 Pro camera is supported in this test',probe)
        self.assertIn("if (widget.g2Only) return _isG2Name",gatt)
    def test_observed_g2_name_and_isolation(self):
        import re
        pattern=re.search(r"r'([^']+)'",gatt.split('bool _isG2Name',1)[1]).group(1)
        def match(name): return bool(re.fullmatch(pattern,re.sub(r'[ _-]','',name.lower())))
        for name in ['AIMB-G2pro_7DFA','AIMB G2 PRO','aimbg2']:
            self.assertTrue(match(name),name)
        for name in ['V03 Pro','OnePlus Nord Buds 4','AIMB-G2pro-other','']:
            self.assertFalse(match(name),name)
        self.assertIn('!_isV03Candidate(previous) || _isV03Candidate(result)',gatt)
        self.assertIn('G2 PRO •',probe)
    def test_no_gatt_write(self):
        self.assertNotIn('.write(',gatt)
        self.assertNotIn('.setNotifyValue(',gatt)
        self.assertIn("_isStandardUuid(characteristic.uuid.str, '2a19')",gatt)
    def test_manual_import_and_report(self):
        self.assertIn('Camera protocol: NOT VERIFIED',gatt)
        self.assertIn('Clipboard.setData',gatt)
        self.assertIn("_openManualImport('photo')",gatt)
        self.assertIn("_openManualImport('video')",gatt)
        report=gatt.split('final report = StringBuffer',1)[1].split('if (mounted) setState',1)[0]
        self.assertNotIn('remoteId',report)
    def test_block_parallel_scan(self):
        self.assertIn('!widget.active || _gattPageOpen || _busy',probe)
        self.assertIn('if (_closed || !mounted) { await device.disconnect(); return; }',gatt)
if __name__=='__main__': unittest.main()
