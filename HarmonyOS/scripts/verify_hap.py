#!/usr/bin/env python3
"""Structural verification of these unsigned Subnook build products, with no keys or signing tool."""
from pathlib import Path
import argparse
import hashlib
import json
import struct
from zipfile import ZipFile

root=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser()
p.add_argument('files',nargs='*',type=Path)
files=p.parse_args().files or [root/'entry/build/default/outputs/default/entry-default-unsigned.hap']
def check(condition,detail):
    if not condition:
        raise ValueError(detail)
for file in files:
    with ZipFile(file) as z:
        names=z.namelist()
        check(z.testzip() is None,'ZIP integrity failed')
        check(len(set(names))==len(names),'duplicate member')
        check(not any('..' in Path(n).parts or n.startswith('/') for n in names),'unsafe member')
        check(not any(n.lower().endswith(('.dex','.apk','.html','.htm','.jks','.cer','.p7b','.p12','.pem','.key','.keystore','.map','.ts','.ets')) for n in names),'unexpected embedded code or signing material')
        check(not any(n.startswith('META-INF/') for n in names),'signature metadata present')
        # A signing block would occupy the space between the last local entry and
        # central directory. These official unsigned CLI builds have no ZIP data descriptor.
        last=max(z.infolist(),key=lambda part:part.header_offset)
        check(last.flag_bits&8==0,'unexpected ZIP descriptor')
        z.fp.seek(last.header_offset+26)
        name_len,extra_len=struct.unpack('<HH',z.fp.read(4))
        end=last.header_offset+30+name_len+extra_len+last.compress_size
        check(end==z.start_dir and not z.comment,'unexpected block before ZIP directory or archive comment')
        cfg=json.loads(z.read('module.json'))
        app=cfg['app']
        module=cfg['module']
        check(app['bundleName']=='com.sdkdsd.subnook' and app['versionName']=='1.1.0','bundle name/version')
        check(app['buildMode']=='release' and not app['debug'],'expected non-debug release')
        check(app['minAPIVersion']==50000012 and app['targetAPIVersion'] in (50100018,260001026),'SDK target')
        check(app['compileSdkType']=='HarmonyOS' and 'phone' in module['deviceTypes'],'phone support')
        check(module['type']=='entry' and module['mainElement']=='EntryAbility','entry module')
        check(module['compileMode']=='esmodule','ArkTS ESModule')
        check([p['name'] for p in module['requestPermissions']]==['ohos.permission.INTERNET'],'unexpected permissions')
        main=module['abilities'][0]
        check(main['srcEntry']=='./ets/entryability/EntryAbility.ets' and main['exported'] and
              'ohos.want.action.home' in main['skills'][0]['actions'] and 'entity.system.home' in main['skills'][0]['entities'],'home launcher')
        exts={e['name']:e for e in module['extensionAbilities']}
        check(exts['BillingWorker']['type']=='workScheduler' and not exts['BillingWorker']['exported'],'worker')
        check(exts['SubnookForm']['type']=='form' and exts['SubnookForm']['exported'],'form')
        check(json.loads(z.read('resources/base/profile/main_pages.json'))['src']==['pages/Index'],'production start page')
        form=json.loads(z.read('resources/base/profile/form_config.json'))['forms'][0]
        check(form['uiSyntax']=='arkts' and form['supportDimensions']==['2*4','4*4'],'card dimensions')
        check(form['updateEnabled'] and form['scheduledUpdateTime']=='00:10','scheduled card refresh')
        maincode=z.read('ets/modules.abc')
        cardcode=z.read('ets/widgets.abc')
        check(maincode.startswith(b'PANDA') and cardcode.startswith(b'PANDA'),'missing native bytecode')
        for tag in [b'EntryAbility',b'pages/Index',b'BillingWorker',b'SubnookForm',b'open.er-api.com',b'subnook.v1.json',b'SubnookCard',b'openFormManager']:
            check(tag in maincode,'missing module '+str(tag))
        for tag in [b'BillingCard',b'EntryAbility',b'subnookRoute',b'paymentRoutes']:
            check(tag in cardcode,'missing card target '+str(tag))
        for marker in (b'MockStorage',b'PreviewShim',b'__memory__',b'PREVIEW_ONLY',b'/workspace/',b'WebView',b'ohos.web',b'android-v1.synthetic'):
            check(marker not in maincode+cardcode,'unexpected marker '+str(marker))
        check(z.read('resources/rawfile/LICENSE.txt')==(root/'LICENSE').read_bytes(),'license')
        art=root/'entry/src/main/resources/rawfile/presets'
        assets=[n for n in names if n.startswith('resources/rawfile/presets/') and not n.endswith('/')]
        check(len(assets)==231,'preset image count')
        for item in assets:
            check((art/Path(item).name).read_bytes()==z.read(item),'preset content '+item)
        design=[n for n in names if n.startswith('resources/rawfile/design/') and n.endswith('.svg')]
        check(len(design)==66,'design icon count')
        for name in design+['resources/rawfile/NOTICE.txt','resources/rawfile/MaterialIcons-LICENSE.txt']:
            check(z.read(name)==(root/'entry/src/main'/name).read_bytes(),'license or design asset '+name)
        check('resources/base/media/app_icon.svg' in names,'app icon')
        print('PASS',file.name,'SDK',app['compileSdkVersion'],app['apiReleaseType'],
              'min',app['minAPIVersion'],'target',app['targetAPIVersion'])
        print('  launcher + worker + FormKit, 231 preset assets + 66 Material Icons, MIT + Apache-2.0, INTERNET only, unsigned ZIP layout')
        print('  modules.abc',len(maincode),'widgets.abc',len(cardcode),'HAP',file.stat().st_size,'bytes')
        print('  sha256',hashlib.sha256(file.read_bytes()).hexdigest())
