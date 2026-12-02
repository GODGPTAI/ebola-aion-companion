#!/usr/bin/env python3
"""Install exact EBOLA launcher branding and bounded Android media-volume bridge."""
import re
import shutil
import sys
from pathlib import Path
import xml.etree.ElementTree as ET

ANDROID = 'http://schemas.android.com/apk/res/android'
ET.register_namespace('android', ANDROID)
A = '{' + ANDROID + '}'
MARKER = '// EBOLA_MEDIA_VOLUME_V1'
NATIVE = '''import android.content.Context
import android.media.AudioManager
import android.media.audiofx.AcousticEchoCanceler
import android.media.audiofx.NoiseSuppressor
import android.media.audiofx.AutomaticGainControl
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// EBOLA_MEDIA_VOLUME_V1
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val stream = AudioManager.STREAM_MUSIC
        volumeControlStream = stream
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ebola.aion/media_volume")
            .setMethodCallHandler { call, result ->
                try {
                    val minimum = if (Build.VERSION.SDK_INT >= 28) audio.getStreamMinVolume(stream) else 0
                    val maximum = audio.getStreamMaxVolume(stream)
                    fun state() = mapOf(
                        "level" to audio.getStreamVolume(stream),
                        "min" to minimum,
                        "max" to maximum,
                        "fixed" to audio.isVolumeFixed
                    )
                    when (call.method) {
                        "get" -> result.success(state())
                        "micCapabilities" -> result.success(mapOf(
                            "echoCancellationAvailable" to AcousticEchoCanceler.isAvailable(),
                            "noiseSuppressionAvailable" to NoiseSuppressor.isAvailable(),
                            "automaticGainAvailable" to AutomaticGainControl.isAvailable(),
                            "inputDevices" to audio.getDevices(AudioManager.GET_DEVICES_INPUTS)
                                .map { it.productName.toString() }.distinct()
                        ))
                        "set" -> {
                            val level = call.argument<Int>("level")
                            if (level == null || audio.isVolumeFixed) {
                                result.error("VOLUME_UNAVAILABLE", "Media volume is fixed or invalid", null)
                            } else {
                                audio.setStreamVolume(stream, level.coerceIn(minimum, maximum), 0)
                                result.success(state())
                            }
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("VOLUME_ERROR", error.javaClass.simpleName, null)
                }
            }
    }
}
'''

def prepare(base: Path):
    main = base / 'android/app/src/main'
    manifest = main / 'AndroidManifest.xml'
    logo = base / 'assets/images/EBOLA.png'
    if not logo.is_file():
        raise RuntimeError('Original EBOLA.png missing')
    tree = ET.parse(manifest)
    root = tree.getroot()
    application = root.find('application')
    if application is None:
        raise RuntimeError('Android application element missing')
    activities = list((main / 'kotlin').rglob('MainActivity.kt'))
    if len(activities) != 1:
        raise RuntimeError('Expected exactly one generated Kotlin MainActivity')
    activity = activities[0]
    source = activity.read_text(encoding='utf-8')
    if MARKER not in source:
        # Only replace Flutter's empty generated activity, never arbitrary custom code.
        match = re.fullmatch(r'\s*(package\s+[\w.]+)\s*\n\s*import\s+io\.flutter\.embedding\.android\.FlutterActivity\s*\n\s*class\s+MainActivity\s*:\s*FlutterActivity\(\)\s*(?:\{\s*\})?\s*', source)
        if not match:
            raise RuntimeError('Custom MainActivity detected; merge bridge manually')
        activity.write_text(match.group(1) + '\n\n' + NATIVE, encoding='utf-8')
    for key, value in [('label', 'EBOLAVERSE'), ('icon', '@drawable/ebola_launcher'), ('roundIcon', '@drawable/ebola_launcher')]:
        application.set(A + key, value)
    permission = 'android.permission.MODIFY_AUDIO_SETTINGS'
    if not any(p.get(A+'name') == permission for p in root.findall('uses-permission')):
        root.insert(0, ET.Element('uses-permission', {A+'name': permission}))
    target = main / 'res/drawable-nodpi/ebola_launcher.png'
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(logo, target)
    ET.indent(tree, space='    ')
    tree.write(manifest, encoding='utf-8', xml_declaration=True)
    ET.parse(manifest)
    print('PASS EBOLAVERSE launcher and Android media-volume bridge')

if __name__ == '__main__':
    prepare(Path(sys.argv[1] if len(sys.argv) > 1 else '.'))
