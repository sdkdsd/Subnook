import os, socket, subprocess, sys, pathlib, threading, re, time, json
from websockets.sync.client import connect
# This test-only client drives the local Previewer command pipe and screenshot stream.
# It has no device connection and never attaches to an existing UI session.
root=pathlib.Path.cwd()
case=pathlib.Path(sys.argv[1]).resolve()
assert case.suffix == '.json' and case.parent == pathlib.Path(__file__).resolve().parent
assert (root/'preview-build/PREVIEW_ONLY').is_file()
tag=f'subnook_{os.getpid()}'
server=socket.socket(socket.AF_UNIX,socket.SOCK_STREAM)
path='/tmp/'+tag+'_commandPipe'
server.bind(path)
server.settimeout(12)
server.listen(1)
script=case.parent/'preview-process.sh'
height=int((root/'preview-build/preview-height.txt').read_text())
assert height in [160,335,780]

log=(root/'logs'/(case.stem+'.engine.log')).open('wb')
proc=subprocess.Popen(['bash',script,tag,str(height*2)],stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
def drain():
    for i,line in enumerate(proc.stdout):
        if i<15000:
            log.write(line)
            log.flush()
        if b'JsEngine Crash' in line:
            proc.terminate()
            break
threading.Thread(target=drain,daemon=True).start()
try:
    cmd,_=server.accept()
    cmd.settimeout(10)
    b=b''
    while True:
        chunk=cmd.recv(65536)
        if not chunk:
            raise RuntimeError('no data')
        b+=chunk

        port=re.search(br'"port"\s*:\s*"?(\d+)', b)
        if port:
            break
    trees=['']
    def read_replies():
        buf=b''
        cmd.settimeout(30)
        while True:
            try:
                block=cmd.recv(65536)
            except: break
            if not block:break
            buf+=block
            while bytes([0]) in buf:
                packet,buf=buf.split(bytes([0]),1)
                try:
                    result=json.loads(packet)
                    if result.get('command')=='inspector':
                        trees[0]=result['result']
                except: pass
    threading.Thread(target=read_replies,daemon=True).start()
    with connect('ws://127.0.0.1:'+port[1].decode()+'/',subprotocols=['ws'],open_timeout=2,proxy=None,max_size=16777216) as viewer:
        out=root/'logs'
        frame=[viewer.recv(timeout=6),time.monotonic()]
        def pump():
            try:
                for item in viewer:
                    if isinstance(item,bytes) and b'\xff\xd8\xff' in item:
                        frame[:]=[item,time.monotonic()]
            except: pass
        threading.Thread(target=pump,daemon=True).start()
        def send(command,args,kind='action'):
            cmd.sendall(json.dumps(dict(version='1.0.1',command=command,type=kind,args=args)).encode()+bytes([0]))
        def capture(name):
            assert re.fullmatch('[a-zA-Z0-9_-]+',name)
            deadline=time.monotonic()+1.5
            time.sleep(.35)
            while time.monotonic()-frame[1]<.18 and time.monotonic()<deadline:
                time.sleep(.05)
            data=frame[0]
            i=data.find(b'\xff\xd8\xff')
            print(name,len(data),len(trees[0]),flush=True)
            if trees[0]:(out/(name+'.tree.json')).write_text(trees[0])
            (out/(name+'.jpg')).write_bytes(data[i:] if i>=0 else data)
        def touch(event,x,y):
            send('Mouse'+event,dict(x=round(x*2),y=round(y*2)))
        def tap(x,y):
            touch('Press',x,y)
            time.sleep(.075)
            touch('Release',x,y)
            time.sleep(.18)
        def swipe(x,y,x2,y2):
            touch('Press',x,y)
            for n in range(1,14):
                time.sleep(.026)
                touch('Move',x+(x2-x)*n/13,y+(y2-y)*n/13)
            time.sleep(.15)
            touch('Release',x2,y2)
            time.sleep(.2)
        def write(value):
            for c in value:
                send('KeyPress',dict(isInputMethod=True,codePoint=ord(c)))
                time.sleep(.06)
        def keys(value,down=0):
            for c in value:
                if c.isdigit(): key=2000+int(c)
                elif c=='.': key=2044
                elif c=='-': key=2055
                else: key=2017+ord(c.lower())-ord('a')
                for ac in [down,1-down]:
                    send('KeyPress',dict(isInputMethod=False,keyCode=key,keyAction=ac,pressedCodes=[key],keyString=c))
                    time.sleep(.06)
        def nodes(el):
            yield el
            for ch in el.get('$children',[]):
                yield from nodes(ch)
        def match(target):
            if not trees[0]:return None
            for el in nodes(json.loads(trees[0])):
                attrs=el.get('$attrs',{})
                if (target.startswith('#') and attrs.get('id')==target[1:]) or (not target.startswith('#') and target in (attrs.get('content'),attrs.get('label'))):
                    return el
        def expect(target):
            deadline=time.monotonic()+5
            while time.monotonic()<deadline:
                el=match(target)
                if el is not None:
                    print('PASS',target,flush=True)
                    return el
                time.sleep(.1)
            capture('unexpected-'+case.stem)
            raise AssertionError('UI could not locate '+target)
        def activate(target):
            el=expect(target)
            x,y,w,h=map(float,el['$rect'].split(','))
            assert 0<x+w/2<720 and 0<y+h/2<height*2,(target,el['$rect'])
            tap((x+w/2)/2,(y+h/2)/2)
        capture('start-'+case.stem)
        steps=case
        for item in json.loads(steps.read_text(encoding='utf8')):
            {'tap':tap,'swipe':swipe,'type':write,'keys':keys,'expect':expect,'activate':activate,'capture':capture,'settle':time.sleep}[item[0]](*item[1:])

finally:
    if proc.poll() is None: proc.terminate()
    try:
        proc.wait(timeout=5)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait()
    server.close()
    os.unlink(path)
    log.close()
