"""Regression check for the Android SDK scan-duration unit contract.

MoYoung Android ScanDeviceHandler uses milliseconds, despite Dart doc text.
This static check is not a hardware or Flutter runtime test.
"""
import pathlib
import re
import unittest


class OemScanTimeoutTest(unittest.TestCase):
    def test_android_scan_requests_ten_thousand_milliseconds(self):
        source = (pathlib.Path(__file__).resolve().parents[1] / 'lib' / 'ebola_aion_camera_probe.dart').read_text()
        arguments = re.findall(r'await\s+_device\.startScan\((\d+)\)', source)
        self.assertEqual(arguments, ['10000'], 'Android SDK expects 10000 ms, not 10 ms')


if __name__ == '__main__':
    unittest.main()
