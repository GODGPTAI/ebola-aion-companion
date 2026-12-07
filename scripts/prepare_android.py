#!/usr/bin/env python3
"""Prepare generated Android test app, preserving unrelated source files."""
import pathlib,sys,xml.etree.ElementTree as ET,re
app=pathlib.Path(sys.argv[1]).resolve() if len(sys.argv)>1 else pathlib.Path('.').resolve()
manifest=app/'android/app/src/main/AndroidManifest.xml'
if not manifest.exists():
    sys.exit('ERROR: Android manifest missing: run flutter create first')
content=manifest.read_text(encoding='utf-8')
permissions=['android.permission.BLUETOOTH_SCAN','android.permission.BLUETOOTH_CONNECT','android.permission.ACCESS_FINE_LOCATION','android.permission.ACCESS_WIFI_STATE','android.permission.CHANGE_WIFI_STATE','android.permission.INTERNET','android.permission.CAMERA']
# Android namespace exists in generated Flutter manifest.
for p in permissions:
    if f'android:name="{p}"' not in content:
        content=content.replace('<application',f'    <uses-permission android:name="{p}" />\n    <application',1)
manifest.write_text(content,encoding='utf-8')
try: ET.parse(manifest)
except Exception as exc: sys.exit(f'ERROR: invalid AndroidManifest.xml: {exc}')
# Enforce plugin minSDK without guessing Gradle structure.
gradles=[app/'android/app/build.gradle.kts',app/'android/app/build.gradle']
found=[]
for path in gradles:
    if not path.exists(): continue
    c=path.read_text(encoding='utf-8')
    before=c
    c,n=re.subn(r'(?m)^(\s*minSdk\s*=\s*)flutter\.minSdkVersion\b',r'\g<1>24',c)
    if not n: c,n=re.subn(r'(?m)^(\s*minSdkVersion\s+)flutter\.minSdkVersion\b',r'\g<1>24',c)
    if not n:
        c,n=re.subn(r'(?m)^(\s*minSdk\s*=\s*)\d+',r'\g<1>24',c)
    if not n:
        c,n=re.subn(r'(?m)^(\s*minSdkVersion\s+)\d+',r'\g<1>24',c)
    if not n: sys.exit(f'ERROR: could not locate minSdk setting in {path}; do not guess')
    path.write_text(c,encoding='utf-8')
    found.append(str(path))
if not found: sys.exit('ERROR: Android Gradle build file missing')
print('PASS Android manifest well-formed')
print('PASS required BLE/WiFi/Internet/Camera permissions present')
print('PASS minSdkVersion 24 set:', ', '.join(found))
print('NOTE: Android 12+ Bluetooth permissions still require runtime consent in app.')

# EBOLA_V03_VOICE_AUDIO_PERMISSION_V1 â€” Android speech recognizer consent.
from pathlib import Path as _EbolaPath
_ebola_android_manifest = _EbolaPath('android/app/src/main/AndroidManifest.xml')
if _ebola_android_manifest.exists():
    _ebola_manifest_text = _ebola_android_manifest.read_text(encoding='utf-8')
    if 'android.permission.RECORD_AUDIO' not in _ebola_manifest_text:
        _ebola_manifest_text = _ebola_manifest_text.replace(
            '<manifest', '<manifest', 1
        ).replace(
            '<application', '<uses-permission android:name="android.permission.RECORD_AUDIO" />\n    <application', 1
        )
        _ebola_android_manifest.write_text(_ebola_manifest_text, encoding='utf-8')
# NEON_FULL_APK_V1: brand the generated Android scaffold without touching user accounts.
import shutil as _ebola_shutil
for _density in ('mdpi','hdpi','xhdpi','xxhdpi','xxxhdpi'):
    _source = app/'assets/android_launcher'/('ic_launcher_'+_density+'.png')
    _dest = app/'android/app/src/main/res'/('mipmap-'+_density)/'ic_launcher.png'
    if _source.exists():
        _dest.parent.mkdir(parents=True,exist_ok=True)
        _ebola_shutil.copyfile(_source,_dest)
    else:
        print('WARNING: launcher icon missing', _source)
_content = manifest.read_text(encoding='utf-8')
_content = re.sub(r'android:label="[^"]*"', 'android:label="EBOLAVERSE"', _content, count=1)
manifest.write_text(_content,encoding='utf-8')
ET.parse(manifest)
print('PASS EBOLAVERSE launcher label and original-logo icon preparation')


# EBOLA_V03_ANDROID_POSTPREP_V1: reassert BLE manifest/minSdk requirements
# Runs after this repository's existing Android preparation logic.
def _ebola_v03_postprepare():
    from pathlib import Path
    import re
    base = Path(__file__).resolve().parent.parent
    manifest = base / 'android/app/src/main/AndroidManifest.xml'
    if not manifest.is_file():
        raise RuntimeError('V03: AndroidManifest.xml missing after prepare_android.py')
    xml = manifest.read_text(encoding='utf-8')
    if '<manifest' not in xml or '<application' not in xml:
        raise RuntimeError('V03: Unexpected manifest structure, refusing rewrite')
    required = [
        'android.permission.BLUETOOTH',
        'android.permission.BLUETOOTH_ADMIN',
        'android.permission.BLUETOOTH_SCAN',
        'android.permission.BLUETOOTH_CONNECT',
        'android.permission.ACCESS_FINE_LOCATION',
        'android.permission.ACCESS_COARSE_LOCATION',
    ]
    adds = []
    for name in required:
        if not re.search(r'<uses-permission\b[^>]*android:name=[\"\']' + re.escape(name) + r'[\"\']', xml):
            adds.append('    <uses-permission android:name="' + name + '" />')
    if adds:
        xml = re.sub(r'(<application\b)', lambda m: '\n'.join(adds) + '\n    ' + m.group(1), xml, count=1)
        manifest.write_text(xml, encoding='utf-8')
    gradle_files = [base / 'android/app/build.gradle.kts', base / 'android/app/build.gradle']
    gradle = next((p for p in gradle_files if p.exists()), None)
    if gradle is None:
        raise RuntimeError('V03: Android Gradle build script missing')
    content = gradle.read_text(encoding='utf-8')
    # Handle standard flutter create scaffold or an explicit minSdk below 24.
    updated = re.sub(r'(minSdk(?:Version)?\s*(?:=\s*)?)(?:flutter\.minSdkVersion|(?:2[0-3]|1\d))\b',
                     lambda m: m.group(1) + '24', content)
    if updated == content and not re.search(r'minSdk(?:Version)?\s*(?:=\s*)?(?:24|2[5-9]|[3-9]\d)\b', content):
        raise RuntimeError('V03: Cannot prove minSdk >= 24; inspect ' + str(gradle))
    if updated != content:
        gradle.write_text(updated, encoding='utf-8')
    print('EBOLA V03: BLE manifest and minSdk >=24 prepared')

_ebola_v03_postprepare()
