// V06: reuse the authenticated dashboard / mainchatbar / Krishna gallery.
import 'package:flutter/services.dart';

enum EbolaWorkspaceStart { dashboard, chat, gallery }

const _picker = MethodChannel('ebola.aion/member_file_picker');

/// Android's system document picker returns temporary content URI grants.
/// No file contents, vault key, cookies or user identifier cross this channel.
/// Server storage policy remains authoritative.
Future<List<String>> pickEbolaDocuments({required bool multiple}) async {
  final result = await _picker.invokeListMethod<String>(
    'pick', {'multiple': multiple},
  );
  return validatedDocumentUris(result ?? const [], multiple: multiple);
}

List<String> validatedDocumentUris(List<String> values, {required bool multiple}) {
  // Reject unexpected counts and schemes; don't silently upload partial sets.
  if (values.length > (multiple ? 10 : 1)) return const [];
  final valid = <String>{};
  for (final value in values) {
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'content' || uri.host.isEmpty ||
        uri.userInfo.isNotEmpty || value.length > 8192) return const [];
    valid.add(value);
  }
  return List.unmodifiable(valid);
}

/// Exact same-page navigation; never fetch, copy or expose vault file contents.
/// The URL guard runs in the actual page, not just in Dart.
const ebolaOpenChatScript = r'''
(() => {
  if (location.protocol !== 'https:' ||
      !['ebolascan.online','www.ebolascan.online'].includes(location.hostname) ||
      location.port || location.pathname !== '/dashboard.php') return false;
  if (!document.getElementById('mainChatbar') ||
      typeof window.openTV !== 'function') return false;
  return window.openTV('/krishna.php') === true;
})()
''';

/// Wait until the existing protected Krishna frame actually contains its
/// Secure Gallery control. If a login redirect or missing asset occurs, fail.
const ebolaOpenGalleryScript = r'''
(() => {
  if (location.protocol !== 'https:' ||
      !['ebolascan.online','www.ebolascan.online'].includes(location.hostname) ||
      location.port || location.pathname !== '/dashboard.php') return false;
  const f = document.getElementById('tvframe');
  try {
    if (!f || f.contentWindow.location.origin !== location.origin ||
        f.contentWindow.location.pathname !== '/krishna.php') return false;
    const d = f.contentDocument;
    const dialog = d.getElementById('ebVaultDialog');
    const button = d.getElementById('ebVaultOpen');
    if (!dialog || !button || typeof button.onclick !== 'function') return false;
    if (!dialog.open) button.click();
    return dialog.open === true;
  } catch (_) { return false; }
})()
''';
