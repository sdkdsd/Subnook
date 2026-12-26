#!/usr/bin/env python3
"""Copy the 66 original Android design keys as licensed round vector icons."""
from pathlib import Path
import base64, hashlib, re, sys, tarfile
from xml.etree import ElementTree
ROOT = Path(__file__).resolve().parents[1]
MAIN = ROOT / 'entry/src/main'
RAW = MAIN / 'resources/rawfile'
# https://registry.npmjs.org/@material-design-icons/svg/-/svg-0.14.15.tgz
SHA512 = '6nbjwGwyJnphwQUscJAYqw1Tk6+W8KvsgOAeyVgzIFXVsHfgX5XyplTUcZ29wbcTUysMMyCUi1LYpmFKA/e61g=='
if len(sys.argv) != 2:
    sys.exit('Usage: python3 scripts/import_design.py /path/to/svg-0.14.15.tgz')
archive = Path(sys.argv[1])
if hashlib.sha512(archive.read_bytes()).digest() != base64.b64decode(SHA512):
    sys.exit('Unexpected icon archive. Require @material-design-icons/svg 0.14.15.')
catalog = (MAIN / 'ets/model/Catalog.ets').read_text(encoding='utf8')
designs = catalog.split('export const DESIGNS: string[] = [', 1)[1].split('];', 1)[0]
keys = re.findall(r'"([A-Za-z0-9]+)"', designs)
assert len(set(keys)) == len(keys) == 66
(RAW / 'design').mkdir(exist_ok=True)
with tarfile.open(archive) as package:
    for key in keys:
        name = 'RocketLaunch' if key == 'Rocket' else key
        filename = re.sub(r'(?<!^)([A-Z])', r'_\1', name).lower()
        data = package.extractfile(f'package/round/{filename}.svg').read()
        assert ElementTree.fromstring(data).attrib['viewBox'] == '0 0 24 24'
        (RAW / 'design' / (key + '.svg')).write_bytes(data)
    (RAW / 'MaterialIcons-LICENSE.txt').write_bytes(package.extractfile('package/LICENSE').read())
print('66 round Material Icons copied with their Apache-2.0 license.')
