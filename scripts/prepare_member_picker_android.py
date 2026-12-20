#!/usr/bin/env python3
"""Extend verified EBOLA media-volume host; never replace custom Android code."""
from pathlib import Path
import sys

MARK = '// EBOLA_MEMBER_DOCUMENT_PICKER_V1'
IMPORT_ANCHOR = 'import android.content.Context\n'
IMPORTS = '''import android.app.Activity
import android.content.Intent
import android.net.Uri
'''
CLASS_ANCHOR = 'class MainActivity : FlutterActivity() {\n'
STATE = '''    // EBOLA_MEMBER_DOCUMENT_PICKER_V1
    private val ebolaDocumentRequest = 29461
    private var ebolaDocumentResult: MethodChannel.Result? = null
    private var ebolaDocumentMultiple = false

'''
ENGINE_ANCHOR = '        super.configureFlutterEngine(flutterEngine)\n'
REGISTER = '''        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ebola.aion/member_file_picker")
            .setMethodCallHandler { call, result ->
                if (call.method != "pick") {
                    result.notImplemented()
                } else if (ebolaDocumentResult != null) {
                    result.error("PICKER_BUSY", "Complete the current selection first.", null)
                } else {
                    ebolaDocumentMultiple = call.argument<Boolean>("multiple") == true
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                        putExtra(Intent.EXTRA_ALLOW_MULTIPLE, ebolaDocumentMultiple)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    ebolaDocumentResult = result
                    try {
                        startActivityForResult(intent, ebolaDocumentRequest)
                    } catch (_: Exception) {
                        ebolaDocumentResult = null
                        result.error("PICKER_UNAVAILABLE", "Android document picker is unavailable.", null)
                    }
                }
            }
'''
CALLBACKS = '''
    @Deprecated("FlutterActivity activity-result callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != ebolaDocumentRequest) return
        val result = ebolaDocumentResult ?: return
        ebolaDocumentResult = null
        if (resultCode != Activity.RESULT_OK || data == null) {
            result.success(emptyList<String>())
            return
        }
        val uris = linkedSetOf<Uri>()
        val clips = data.clipData
        if (clips != null) {
            for (i in 0 until clips.itemCount) {
                val uri = clips.getItemAt(i).uri
                if (uri != null) uris.add(uri)
            }
        }
        data.data?.let { uris.add(it) }
        // Temporary URI grant; no file copies, broad storage permission,
        // persisted grant, raw filesystem path or network access here.
        val limit = if (ebolaDocumentMultiple) 10 else 1
        if (uris.size > limit || uris.any { it.scheme != "content" || it.authority.isNullOrEmpty() }) {
            result.error("PICKER_SELECTION", "Select at most $limit supported document(s).", null)
            return
        }
        result.success(uris.map { it.toString() })
    }

    override fun onDestroy() {
        val pending = ebolaDocumentResult
        ebolaDocumentResult = null
        try { pending?.success(emptyList<String>()) } catch (_: Exception) {}
        super.onDestroy()
    }
'''

def once(source, anchor, replacement):
    if source.count(anchor) != 1:
        raise RuntimeError('Unexpected Android host anchor; stop rather than overwrite')
    return source.replace(anchor, replacement, 1)

def patch(source):
    if '// EBOLA_MEDIA_VOLUME_V1' not in source:
        raise RuntimeError('Expected existing EBOLA media-volume host; run existing preparation first')
    if MARK in source:
        if source.count(MARK) != 1 or REGISTER not in source or CALLBACKS not in source:
            raise RuntimeError('Incomplete existing picker integration; inspect manually')
        return source
    if 'override fun onActivityResult(' in source or 'override fun onDestroy(' in source:
        raise RuntimeError('Custom activity lifecycle handlers require manual merge')
    source = once(source, IMPORT_ANCHOR, IMPORT_ANCHOR + IMPORTS)
    source = once(source, CLASS_ANCHOR, CLASS_ANCHOR + STATE)
    source = once(source, ENGINE_ANCHOR, ENGINE_ANCHOR + REGISTER)
    if not source.rstrip().endswith('}'):
        raise RuntimeError('Unexpected Android activity ending')
    end = source.rfind('}')
    return source[:end] + CALLBACKS + source[end:]

def prepare(base):
    activities = list((base / 'android/app/src/main/kotlin').rglob('MainActivity.kt'))
    if len(activities) != 1:
        raise RuntimeError('Expected exactly one EBOLA MainActivity.kt')
    path = activities[0]
    original = path.read_text(encoding='utf-8')
    updated = patch(original)
    if updated != original:
        path.write_text(updated, encoding='utf-8')
    print('PASS existing Android media-volume host preserved; document picker integrated')

if __name__ == '__main__':
    prepare(Path(sys.argv[1] if len(sys.argv) > 1 else '.'))
