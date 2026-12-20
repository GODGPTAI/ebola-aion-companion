import 'package:flutter_test/flutter_test.dart';
import 'package:ebola_aion_companion/ebola_member_workspace.dart';

void main() {
  test('only temporary Android content URIs are accepted', () {
    const photo = 'content://com.android.providers.media.documents/document/image%3A14';
    const pdf = 'content://com.android.providers.downloads.documents/document/21';
    expect(validatedDocumentUris([photo,pdf], multiple:true), [photo,pdf]);
    expect(validatedDocumentUris([photo,photo], multiple:true), [photo]);
    expect(validatedDocumentUris([photo,pdf], multiple:false), isEmpty);
    for (final uri in ['file:///data/private', 'https://evil.test/a','content:///x','']) {
      expect(validatedDocumentUris([photo,uri], multiple:true), isEmpty);
    }
    expect(validatedDocumentUris(List.generate(11,(i)=>'content://provider/$i'),
      multiple:true), isEmpty);
  });
}
