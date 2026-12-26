#!/usr/bin/env python3
"""Optional JVM compatibility test against the original, read-only Android checkout."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import urllib.request

p=argparse.ArgumentParser()
p.add_argument('source',type=Path,help='root of sdkdsd/Subnook checkout')
p.add_argument('--cache',type=Path,default=Path('.tests/kotlin-jars'))
p.add_argument('--download',action='store_true',help='allow downloading pinned jars from Maven Central')
opts=p.parse_args()
root=Path(__file__).resolve().parents[1]
ref=root/'tests/reference'
src=opts.source.resolve()/'Subnook/app/src/main/java/com/subnook/app'
cache=opts.cache.resolve()
cache.mkdir(exist_ok=True,parents=True)
if not (root/'.tests/js/Backup.js').exists():
    raise SystemExit('Run bash scripts/test.sh before this check.')
jars=[]
for line in (ref/'maven.lock').read_text().splitlines():
    sha,url=line.split()
    assert url.startswith('https://repo.maven.apache.org/maven2/')
    path=cache/url.rsplit('/',1)[1]
    if not path.exists():
        if not opts.download:
            raise SystemExit('Cache missing '+path.name+'. Use --download to fetch the pinned dependencies.')
        with urllib.request.urlopen(url, timeout=120) as stream, path.open('wb') as target:
            shutil.copyfileobj(stream,target)
    if hashlib.sha256(path.read_bytes()).hexdigest()!=sha:
        raise SystemExit('Unexpected SHA-256 for '+str(path))
    jars.append(path)
def read(name):
    return (src/'data'/name).read_text(encoding='utf-8')
def between(text,start,end):
    return text[text.index(start):text.index(end)]
def one(prefix):
    return next(j for j in jars if j.name.startswith(prefix))
def cp(items):
    return os.pathsep.join(str(x) for x in items)
def run(cmd):
    subprocess.run(list(map(str,cmd)),check=True,cwd=root)
with tempfile.TemporaryDirectory(prefix='subnook-',dir=root/'.tests') as work:
    wd=Path(work)
    # Keep Kotlin constructors, field names, defaults and @Serializable as shipped.
    # Strip only Android Room annotations and imports for this separate JVM compilation.
    model=read('Model.kt')
    model=re.sub(r'(?m)^import androidx.room.*\n','',model)
    model=re.sub(r'(?s)@Entity\(.*?\)\s*(?=data class )','',model)
    model=model.replace('@PrimaryKey(autoGenerate = true) ','')
    model+='\n'+between(read('Settings.kt'),'enum class SummaryPeriod','private val Context.')
    model+='\n'+between(read('BackupManager.kt'),'@Serializable\ndata class BackupFile','data class ImportResult')
    model+='\n'+between(read('RatesRepository.kt'),'data class RateTable','class RatesRepository(')
    (wd/'Data.kt').write_text(model,encoding='utf-8')
    run(['node',ref/'compare.cjs','export',wd])
    plugin=one('kotlin-serialization-compiler-plugin')
    libs=[one('kotlin-stdlib'),one('kotlinx-serialization-core'),one('kotlinx-serialization-json')]
    run(['java','-cp',cp(jars),'org.jetbrains.kotlin.cli.jvm.K2JVMCompiler','-no-stdlib','-no-reflect',
         '-jvm-target','17','-Xplugin='+str(plugin),'-classpath',cp(libs),'-d',wd/'classes',
         wd/'Data.kt',src/'data/Currencies.kt',src/'domain/Billing.kt',ref/'KotlinBridge.kt'])
    run(['java','-Djava.awt.headless=true','-cp',cp([wd/'classes']+libs),'KotlinBridgeKt',wd])
    run(['node',ref/'compare.cjs','verify',wd])
