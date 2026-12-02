#!/usr/bin/env python3
"""Add microphone permission and Android 11+ recognition-service visibility; idempotent."""
from pathlib import Path
import sys
import xml.etree.ElementTree as ET
ANDROID = 'http://schemas.android.com/apk/res/android'
ET.register_namespace('android', ANDROID)
NAME = '{'+ANDROID+'}name'

def prepare(manifest: Path):
    tree = ET.parse(manifest)
    root = tree.getroot()
    for permission in ('android.permission.RECORD_AUDIO','android.permission.INTERNET'):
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
    print('PASS microphone permission and recognition-service visibility')
