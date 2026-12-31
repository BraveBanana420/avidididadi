"""Primi piani veloci senza fare il video: una riga per inquadratura, un riquadro per istante.
uso: python3 aiuti/primi_piani.py NOME "yaw,altezza x,y,z zoom t1 t2 t3 t4" ["altra riga" ...]
esempio: python3 aiuti/primi_piani.py mountain_climber "90,3 0,0.42,-0.6 1.15 0 0.3 0.6 0.7" "0,3 0,0.35,-0.2 1.8 0 0.3 0.6 0.7"
yaw 0 = di fronte, 90 = di lato, 180 = da dietro; x,y,z = centro; tempi in secondi. Scrive prova_NOME_piani.png
"""
import pathlib, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
from pose import K, compila
L=420
def riga(testo,r,f):
    ya,c,z,*T=r.split(); ya=ya.split(',')
    for k,v in(('camera_yaw',ya[0]),('camera_altezza',ya[1]),('camera_centro',c.replace(',',' ')),('zoom',z)):
        testo=re.sub(rf'(?m)^{k} .*\n','',testo); testo=testo.replace('\ntempo ',f'\n{k} {v}\ntempo ',1)
    f.write_text(testo)
    d=lambda t:subprocess.run([K/'figura',f,str(L),str(L),'25',str(round(float(t)*25)),'muscoli'],check=True,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL).stdout[:L*L*3]
    with ThreadPoolExecutor(4) as p: return [Image.frombytes('RGB',(L,L),b) for b in p.map(d,T)]
if __name__=='__main__':
    if len(sys.argv)<3: sys.exit(__doc__)
    compila(); n,*R=sys.argv[1:]; testo=(K/'esercizi'/f'{n}.txt').read_text()
    with tempfile.TemporaryDirectory() as d: I=[riga(testo,r,pathlib.Path(d)/f'{i}.txt') for i,r in enumerate(R)]
    W=Image.new('RGB',(L*max(map(len,I)),L*len(I)))
    for y,r in enumerate(I):
        for x,m in enumerate(r): W.paste(m,(x*L,y*L))
    o=K/f'prova_{n}_piani.png'; W.save(o); print(o)
