#!/usr/bin/env python3
"""CI-only Android compile SDK floor for resolved Shen AI Flutter plugin and app.
Preserve targetSdk, minSdk, native SDK binaries, Flutter dependencies and source.
"""
import json
from pathlib import Path
import re
import sys
from urllib.parse import urljoin, urlsplit
from urllib.request import url2pathname

FLOOR = 36
NUMERIC = re.compile(r"(?m)^([ \t]*compileSdk(?:Version)?[ \t]*(?:=[ \t]*|\([ \t]*|[ \t]+))([0-9]+)(?=[ \t]*(?:\)|;|//|$))")
FLUTTER = re.compile(r"(?m)^([ \t]*compileSdk(?:Version)?[ \t]*(?:=[ \t]*|\([ \t]*|[ \t]+))(flutter\.compileSdkVersion)(?=[ \t]*(?:\)|;|//|$))")
FLOORED = re.compile(r"(?m)^\s*compileSdk(?:Version)?\s*(?:=\s*|\(\s*|\s+)(?:maxOf|Math\.max)\(flutter\.compileSdkVersion,\s*36\)")

def gradle_file(root: Path) -> Path:
    candidates = [root / 'build.gradle', root / 'build.gradle.kts']
    found = [p for p in candidates if p.is_file()]
    if len(found) != 1:
        raise RuntimeError(f'Expected one Android Gradle file in {root}, found {found}')
    return found[0]

def update_compile_sdk(text: str, kotlin: bool, is_app: bool) -> str:
    numeric = list(NUMERIC.finditer(text))
    flutter = list(FLUTTER.finditer(text)) if is_app else []
    floored = list(FLOORED.finditer(text)) if is_app else []
    if len(numeric) + len(flutter) + len(floored) != 1:
        raise RuntimeError('Expected one recognized compileSdk declaration; refusing ambiguous rewrite')
    if numeric:
        m = numeric[0]
        return text[:m.start(2)] + str(max(FLOOR, int(m.group(2)))) + text[m.end(2):]
    if flutter:
        m = flutter[0]
        value = ('maxOf' if kotlin else 'Math.max') + '(flutter.compileSdkVersion, 36)'
        return text[:m.start(2)] + value + text[m.end(2):]
    return text

def shen_root(project: Path) -> Path:
    config = project / '.dart_tool/package_config.json'
    packages = json.loads(config.read_text(encoding='utf-8'))['packages']
    matches = [p for p in packages if p.get('name') == 'shenai_sdk']
    if len(matches) != 1:
        raise RuntimeError('Expected exactly one resolved shenai_sdk package; run flutter pub get first')
    uri = urlsplit(urljoin(config.resolve().as_uri(), matches[0]['rootUri']))
    if uri.scheme != 'file' or uri.netloc not in ('', 'localhost'):
        raise RuntimeError('shenai_sdk is not a local resolved Flutter package')
    return Path(url2pathname(uri.path)).resolve()

def prepare(project: Path) -> None:
    paths = [(gradle_file(shen_root(project) / 'android'), False),
             (gradle_file(project / 'android/app'), True)]
    updates = []
    for path, app in paths:
        original = path.read_text(encoding='utf-8')
        new = update_compile_sdk(original, path.suffix == '.kts', app)
        updates.append((path, original, new))
    for path, original, new in updates:
        if new != original:
            path.write_text(new, encoding='utf-8')
        print(f'PASS compileSdk >= 36: {path} ({ "updated" if new != original else "unchanged"})')

if __name__ == '__main__':
    prepare(Path(sys.argv[1] if len(sys.argv) > 1 else '.').resolve())
