from pathlib import Path
import unittest
root=Path(__file__).resolve().parents[1]/'lib'
class NeonUiTest(unittest.TestCase):
 def test_glass_default_ui_is_gallery_not_diagnostics(self):
  s=(root/'ebola_aion_camera_probe.dart').read_text()
  self.assertIn('Widget _neonGallery(',s)
  self.assertIn('Image.file(',s)
  self.assertIn('CircularProgressIndicator(value:',s)
  self.assertIn('if (_showDiagnostics) return _diagnosticScreen(context);',s)
 def test_home_health_and_marketplace_routes(self):
  s=(root/'ebola_aion_red_white_app.dart').read_text()
  self.assertIn('https://www.ebolascan.online/arvrmarketplace.php',s)
  self.assertIn('Widget _healthPage()',s)
  self.assertIn('Not measured',s)
  self.assertIn('Heart rate',s)
 def test_preview_rotate(self):
  s=(root/'ebola_media_preview.dart').read_text()
  self.assertIn('RotatedBox(',s)
  self.assertIn('Rotate photo',s)
if __name__=='__main__': unittest.main()
