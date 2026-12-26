#!/usr/bin/env python3
"""Generate a separate in-memory preview. Never use this copy for a release."""
from pathlib import Path
import json, shutil, argparse
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('destination',type=Path,help='new folder outside the source tree')
parser.add_argument('--demo',action='store_true',help='show a synthetic ledger')
parser.add_argument('--fixture',action='store_true',help='return the bundled synthetic JSON from the in-memory document picker')
parser.add_argument('--card',choices=['small','large'],help='render the FormKit view as a local preview page')
parser.add_argument('--linux-alias',action='store_true',help='add entry/ets/pages/Index for Linux SDK 5.1 command line Previewer')
args=parser.parse_args()
src=Path(__file__).resolve().parents[1]
out=args.destination.resolve()
if out==src or src in out.parents or out.exists():
    parser.error('Destination must be a new folder outside the source tree.')
shutil.copytree(src,out,ignore=shutil.ignore_patterns('.git','.hvigor','.tests','build','oh_modules','.preview','.idea','local.properties','*.hap','*.p12','*.cer','*.p7b','.DS_Store','__pycache__'))
main=out/'entry/src/main'
index=main/'ets/pages/Index.ets'
mock=(src/'tests/preview/MockStorage.ets').read_text(encoding='utf8')
if args.demo:
    mock=mock.replace('const DEMO = false','const DEMO = true')
s=main/'ets/services'
(s/'Storage.ets').write_text(mock,encoding='utf8')
transfer="""import { common } from '@kit.AbilityKit';
import { Backup, Subscription, Settings } from '../model/Types';
export async function saveDocument(ctx: common.UIAbilityContext, data: Backup): Promise<boolean> { return false; }
export async function loadDocument(ctx: common.UIAbilityContext): Promise<Backup|undefined> { return undefined; }
export async function selectPhoto(): Promise<string> { return ''; }
export async function addCalendarEvent(ctx: common.UIAbilityContext, sub: Subscription, settings: Settings): Promise<number> { return -1; }
"""
if args.fixture:
    fixture=(src/'tests/fixtures/android-v1.synthetic.json').read_text(encoding='utf8')
    transfer="import { decodeBackup, exportBackup } from '../model/Backup';\n"+transfer
    transfer=transfer.replace('export async function saveDocument', 'let document: string = '+json.dumps(fixture,ensure_ascii=False)+';\nexport async function saveDocument')
    transfer=transfer.replace('{ return undefined; }','{ return decodeBackup(document); }').replace(
        '{ return false; }','{ document = exportBackup(data); return true; }')
    transfer=transfer.replace('ctx: common.UIAbilityContext','ctx: common.UIAbilityContext | undefined')
(s/'Transfer.ets').write_text(transfer,encoding='utf8')
(s/'Notifications.ets').write_text("""import { common } from '@kit.AbilityKit';
import { Storage } from './Storage';
import { Ledger } from '../model/Types';
export async function granted(): Promise<boolean> { return false; }
export async function enableNotifications(ctx: common.UIAbilityContext): Promise<boolean> { return false; }
export async function cancelNotification(id: number): Promise<void> {}
export async function ensureJob(enabled: boolean): Promise<boolean> { return false; }
export async function checkBills(store: Storage): Promise<Ledger> { return await store.update(); }
""",encoding='utf8')
(s/'Rates.ets').write_text("""import { Exchange } from '../model/Types';
export async function fetchRates(): Promise<Exchange> { throw new Error('预览环境不联网'); }
""",encoding='utf8')
w=s/'Widgets.ets'
widgets=w.read_text(encoding='utf8')
w.write_text(widgets.split('// Ask the system')[0]+
             "export function openCardManager(large: boolean): boolean { return false; }\n"+
             "export async function updateCards(dir: string, state: Ledger, day: number = localDay()): Promise<void> {}\n"+
             "const PREFIX = "+widgets.split('const PREFIX = ',1)[1].split('export async function updateCards',1)[0],
             encoding='utf8')
page=index.read_text(encoding='utf8')
needle='this.directory = this.contextOf().filesDir;'
assert needle in page
page=page.replace(needle,"this.directory = '__memory__';")
if args.fixture:
    page=page.replace('loadDocument(this.contextOf())','loadDocument(undefined)').replace(
        'saveDocument(this.contextOf(),','saveDocument(undefined,')
if args.card:
    page=(main/'ets/form/pages/BillingCard.ets').read_text(encoding='utf8')
    page="""import { widgetData } from '../../model/Widget';
import { localDay } from '../../model/Dates';
import { Storage } from '../../services/Storage';
"""+page
    page=page.replace("from '../../","from '../").replace('new LocalStorage();',
        "new LocalStorage(widgetData(new Storage('__memory__').read(),localDay(),"+('true' if args.card=='large' else 'false')+"));")
if args.linux_alias:
    alias='entry/ets/pages/Index'
    dest=main/('ets/'+alias+'.ets')
    dest.parent.mkdir(parents=True,exist_ok=True)
    dest.write_text(page.replace("from '../","from '../../../"),encoding='utf8')
    index.write_text("import '../entry/ets/pages/Index';\n@Entry({ routeName: 'PreviewShim' }) @Component struct PreviewEntry { build() { Column() {} } }\n",encoding='utf8')
    (main/'resources/base/profile/main_pages.json').write_text(json.dumps(dict(src=["pages/Index",alias])),encoding='utf8')
else:
    index.write_text(page,encoding='utf8')
(out/'preview-height.txt').write_text(str({'small':160,'large':335}.get(args.card,780)),encoding='utf8')
(out/'PREVIEW_ONLY').write_text('Synthetic in-memory preview. Do not sign or distribute.\n',encoding='utf8')
print('Preview only:',out)
