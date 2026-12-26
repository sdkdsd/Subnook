"""Rebuild ArkTS data tables from a clean Subnook Android checkout. No downloads."""
from pathlib import Path
import json
import re
import shutil
import sys

root = Path(__file__).resolve().parents[1]
source = Path(sys.argv[1]) / 'Subnook' / 'app' / 'src' / 'main'
app = source / 'java' / 'com' / 'subnook' / 'app'
art = source / 'res' / 'drawable-nodpi'
dest = root / 'entry' / 'src' / 'main' / 'resources' / 'rawfile' / 'presets'
dest.mkdir(parents=True, exist_ok=True)
output = root / 'entry' / 'src' / 'main' / 'ets' / 'model' / 'Catalog.ets'
q = lambda s: json.dumps(s, ensure_ascii=False)
currencies = (app / 'data' / 'Currencies.kt').read_text()
rates = dict(re.findall(r'"([A-Z]{3})" to (\d+\.\d+)', currencies))
units = re.findall(r'CurrencyInfo\("([A-Z]{3})", "([^"]+)", "([^"]+)"\)', currencies)
codes = (app / 'data' / 'Model.kt').read_text()
rows = (app / 'data' / 'PresetCatalog.kt').read_text()
design = (app / 'ui' / 'components' / 'DesignIcons.kt').read_text()
materials = re.findall(r'"([A-Za-z0-9]+)" to Icons\.', design)
assert len(rates) == len(units) == 30
out = ['// MIT © 2026 Subnook contributors. Generated with scripts/import_catalog.py.',
       "import { Choice, Currency, Preset } from './Types';", '']
for name, const in [('Category', 'CATEGORIES'), ('CycleUnit', 'CYCLES'), ('PayMethod', 'METHODS')]:
    section = codes.split('enum class ' + name + '(', 1)[1].split('}', 1)[0]
    out.append('export const ' + const + ': Choice[] = [')
    for key, label in re.findall(r'([A-Z_]+)\("([^"]+)"', section):
        out.append(f'  new Choice({q(key)}, {q(label)}),')
    out.extend(['];', ''])
out.append('export const CURRENCIES: Currency[] = [')
for code, name, symbol in units:
    out.append(f'  new Currency({q(code)}, {q(name)}, {q(symbol)}, {rates[code]}),')
out.extend(['];', '', 'export const DESIGNS: string[] = ['])
for i in range(0, len(materials), 6):
    out.append('  ' + ', '.join(map(q, materials[i:i+6])) + ',')
out.extend(['];', '', 'export const PRESETS: Preset[] = ['])
seen = set()
count = 0
pattern = r'Preset\("([a-z0-9_]+)", "([^"]+)", Category\.([A-Z_]+), (0x[0-9a-fA-F]+), (\d+\.?\d*), "([A-Z]+)", (\d+), CycleUnit\.([A-Z]+), PayMethod\.([A-Z_]+), "([^"]+)"\)'
for key, name, cat, color, price, code, every, cycle, method, icon in re.findall(pattern, rows):
    assert code in rates and key not in seen
    seen.add(key)
    files = list(art.glob('preset_' + key + '.*'))
    path = ''
    if files:
        assert len(files) == 1
        path = 'presets/' + files[0].name
        shutil.copyfile(files[0], dest / files[0].name)
        count += 1
    arg = [q(key), q(name), q(cat), str(int(color, 16) - 2**32), price, q(code), every,
           q(cycle), q(method), q(icon), q(path)]
    out.append('  new Preset(' + ', '.join(arg) + '),')
out += ['];', '']
assert len(seen) == rows.count('Preset(') == 246, len(seen)
output.write_text('\n'.join(out),encoding='utf-8')
print(f'{len(seen)} presets / {count} brand images / {len(materials)} design keys / {len(units)} currencies.')
