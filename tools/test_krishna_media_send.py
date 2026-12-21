import unittest
from pathlib import Path
r=Path(__file__).resolve().parents[1]
class TestKrishnaMediaSend(unittest.TestCase):
 def test_explicit_same_origin_review(self):
  s=(r/'lib/ebola_krishna_media_send.dart').read_text()
  for v in ('maxBytes = 32 * 1024 * 1024','AIONGlassMediaTransfer','runJavaScriptReturningResult','/mainchatbar.php','location.pathname','/relay/secure/camera_vault.php','SAVE SELECTED MEDIA ENCRYPTED','VERIFIED ENCRYPTED SAVE','file.openRead()'):
   self.assertIn(v,s)
  self.assertNotIn('sendToAI()',s)
 def test_gallery_opens_real_file(self):
  s=(r/'lib/ebola_media_preview.dart').read_text()
  self.assertIn('EbolaKrishnaMediaSend(file: widget.file, isVideo: widget.isVideo)',s)
if __name__=='__main__':unittest.main()
