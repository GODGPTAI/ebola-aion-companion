#!/usr/bin/env python3
"""Offline contract fixture. Does not compile the Android application."""
import importlib.util, pathlib, sys
sys.dont_write_bytecode = True
ROOT=pathlib.Path(__file__).resolve().parents[1]
def load(path):
    spec=importlib.util.spec_from_file_location(path.stem,path)
    module=importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module
brand=load(ROOT/'scripts/prepare_brand_audio_android.py')
picker=load(ROOT/'scripts/prepare_member_picker_android.py')
original='package com.example.ebola\n\n'+brand.NATIVE
output=picker.patch(original)
assert picker.patch(output)==output
assert output.count(picker.MARK)==1
assert 'ebola.aion/media_volume' in output
assert 'ebola.aion/member_file_picker' in output
assert 'Intent.ACTION_OPEN_DOCUMENT' in output
assert 'EXTRA_ALLOW_MULTIPLE' in output
assert 'FLAG_GRANT_READ_URI_PERMISSION' in output
assert 'takePersistableUriPermission' not in output
assert 'contentResolver.openInputStream' not in output
for invalid in (original.replace(brand.MARKER,''), original.replace(picker.ENGINE_ANCHOR,''),
                original+'\n override fun onActivityResult(x: Int) {}'):
    try: picker.patch(invalid)
    except RuntimeError: pass
    else: raise AssertionError('unverified native host accepted')
print('PASS native picker source merge, idempotence, existing media-volume and rejection safeguards')
