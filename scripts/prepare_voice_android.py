#!/usr/bin/env python3
"""Prepare voice/camera permissions, service visibility and minimum Android SDK; idempotent."""
from pathlib import Path
import sys
import re
import xml.etree.ElementTree as ET
ANDROID = 'http://schemas.android.com/apk/res/android'
ET.register_namespace('android', ANDROID)
NAME = '{'+ANDROID+'}name'

def prepare(manifest: Path):
    tree = ET.parse(manifest)
    root = tree.getroot()
    for permission in ('android.permission.RECORD_AUDIO','android.permission.INTERNET','android.permission.CAMERA'):
        if not any(n.get(NAME)==permission for n in root.findall('uses-permission')):
            root.insert(0, ET.Element('uses-permission', {NAME:permission}))
    queries = root.find('queries')
    if queries is None:
        queries = ET.SubElement(root, 'queries')
    for action in ('android.speech.RecognitionService', 'android.intent.action.TTS_SERVICE'):
        if not any(a.get(NAME)==action for a in queries.findall('intent/action')):
            ET.SubElement(ET.SubElement(queries,'intent'),'action',{NAME:action})
    ET.indent(tree, space='    ')
    tree.write(manifest,encoding='utf-8',xml_declaration=True)
    ET.parse(manifest)

if __name__ == '__main__':
    base=Path(sys.argv[1] if len(sys.argv)>1 else '.')
    prepare(base/'android/app/src/main/AndroidManifest.xml')
    gradle = next((p for p in (base/'android/app/build.gradle.kts', base/'android/app/build.gradle') if p.is_file()), None)
    if gradle is None:
        raise SystemExit('Missing generated Android Gradle file')
    source = gradle.read_text(encoding='utf-8')
    def min_floor(match):
        value = match.group(2)
        return match.group(1) + str(max(26, int(value))) if value.isdigit() else match.group(1)+'26'
    source, count = re.subn(r'(?m)^(\s*minSdk(?:Version)?\s*(?:=\s*)?)(flutter\.minSdkVersion|\d+)\b', min_floor, source)
    if count != 1:
        raise SystemExit('Could not verify Android minSdk; inspect generated Gradle file')
    gradle.write_text(source, encoding='utf-8')
    print('PASS voice and camera permissions; minSdk >= 26')
