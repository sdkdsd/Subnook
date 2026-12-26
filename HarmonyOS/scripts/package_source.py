#!/usr/bin/env python3
"""Create the same clean, ordered Subnook source ZIP without SDK caches or builds."""
import sys
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
import json

source = Path(__file__).resolve().parents[1]
if len(sys.argv) != 2:
    raise SystemExit('Usage: python3 scripts/package_source.py ../Subnook-HarmonyOS-1.1.0-source.zip')
output = Path(sys.argv[1]).resolve()
if output.exists() or source in output.parents or output.suffix != '.zip':
    raise SystemExit('Choose a new .zip file outside the source directory.')
if (source / 'PREVIEW_ONLY').exists():
    raise SystemExit('Do not package a preview copy.')
if json.loads((source/'build-profile.json5').read_text(encoding='utf8'))['app']['signingConfigs']:
    raise SystemExit('This script only packages the unsigned source profile.')
files = [source / name for name in ['README.md','LICENSE','.gitignore','build-profile.json5','hvigorfile.ts',
         'oh-package.json5','entry/build-profile.json5','entry/hvigorfile.ts','entry/oh-package.json5']]
types = {'.svg','.webp','.png','.jpg','.json','.json5','.ets','.ts','.py','.sh','.cjs','.kt','.lock','.md','.txt'}
for folder in ['AppScope','entry/src/main','docs','hvigor','scripts','tests']:
    for item in (source/folder).rglob('*'):
        if item.is_symlink():
            raise SystemExit('Remove symlinks from source folders.')
        if item.is_file() and item.suffix in types and not item.name.startswith('.'):
            files.append(item)
if not all(item.is_file() and not item.is_symlink() for item in files):
    raise SystemExit('Missing project files or unsupported symbolic link.')
art = source/'entry/src/main/resources/rawfile'
if (art/'LICENSE.txt').read_bytes() != (source/'LICENSE').read_bytes():
    raise SystemExit('Unexpected license mismatch.')
output.parent.mkdir(exist_ok=True,parents=True)
with ZipFile(output, 'x') as archive:
    for item in sorted(files):
        info = ZipInfo('Subnook-HarmonyOS-1.1.0-source/'+item.relative_to(source).as_posix(),(2026,12,26,0,0,0))
        info.create_system = 3
        info.external_attr = (0o100755 if item.suffix=='.sh' else 0o100644) << 16
        archive.writestr(info, item.read_bytes(), compress_type=ZIP_DEFLATED, compresslevel=9)
with ZipFile(output) as archive:
    if archive.testzip() is not None:
        raise SystemExit('Integrity check failed.')
print('Source ZIP',output.name,len(files),'files')
