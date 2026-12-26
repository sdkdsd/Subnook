"""Prepare an independent tree for SDK 26.0.1 Beta1, keeping the API 18 build profile intact."""
from pathlib import Path
import sys, json, shutil
if len(sys.argv)!=2:
    raise SystemExit('Usage: python3 scripts/api26.py /path/to/new-folder')
p=Path(__file__).resolve().parents[1]
dest=Path(sys.argv[1]).resolve()
if dest == p or p in dest.parents or dest.exists():
    raise SystemExit('Use a new folder outside the source tree.')
shutil.copytree(p,dest,ignore=shutil.ignore_patterns('.git','.hvigor','.tests','build','oh_modules','.preview','.idea','local.properties','*.hap','*.p12','*.cer','*.p7b','.DS_Store','__pycache__'))
profile=dest/'build-profile.json5'
data=json.loads(profile.read_text(encoding='utf-8'))
prod=data['app']['products'][0]
prod['targetSdkVersion']='26.0.1'
prod.pop('compileSdkVersion',None)
profile.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print(dest)
