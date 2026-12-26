from pathlib import Path
import subprocess, os,signal, time
p=Path('logs/stage-build.log')
with p.open('wb') as fout:
    r=subprocess.Popen(['bash',str(Path(__file__).resolve().parent/'preview-build.sh')],stdout=fout,stderr=subprocess.STDOUT,start_new_session=True)
    try:
        for i in range(1200):
            text=p.read_text(errors='replace')
            if 'BUILD SUCCESSFUL' in text: 
                print('build ok')
                break
            if 'BUILD FAILED' in text or r.poll()!=None:
                print(text[-1200:])
                exit(1)
            time.sleep(.1)
        else:
            print('build timeout')
            exit(1)
    finally:
        if r.poll()==None:
            os.killpg(r.pid,signal.SIGTERM)
        r.wait()
