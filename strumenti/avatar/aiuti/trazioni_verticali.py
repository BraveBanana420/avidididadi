"""Raddrizza le trazioni alla sbarra: il corpo sale e scende su una linea verticale, senza andare indietro e tornare verso la sbarra,
e il pugno resta fermo sulla sbarra. Riscrive le pose di esercizi/NOME.txt tenendo tempi e altezze.
uso: python3 aiuti/trazioni_verticali.py trazioni trazioni_supine ...
"""
from pose import *
BASSO,ALTO=(.24,-.25,.70),(.32,-1,-.10)                     # gomiti: in basso in fuori e avanti, in alto verso i fianchi, in modo continuo
Z,INCL=-.082,-4                                             # il corpo sta dietro la sbarra quanto basta perche' passi la testa
def raddrizza(n,basso=BASSO,alto=ALTO,z=Z,giri=5):
    f=K/'esercizi'/f'{n}.txt'; R=f.read_text().rstrip('\n').split('\n'); i0=next(i for i,l in enumerate(R) if l.startswith('tempo ')); testa=[l for l in R[:i0] if not l.startswith('gomiti_max')]
    pose=[]
    for l in R[i0:]:
        k,*v=l.split(); v=[float(x) for x in v]
        if k=='tempo': pose.append({})
        pose[-1][k]=v
    ys=[p['bacino'][1] for p in pose]; lo,hi=min(ys),max(ys)
    for p in pose:
        s=(p['bacino'][1]-lo)/(hi-lo); q=sm(s*1.25)
        p['bacino'][1]=lo+.022+s*(hi-lo-.022); p['bacino'][2]=z; p['bacino_pitch']=[INCL]; p['schiena']=[-2]; p['testa']=[-5]
        p['scapole']=[p['scapole'][0],-.008]; p['gomiti']=[a+(b-a)*q for a,b in zip(basso,alto)]
    def salva(): f.write_text('\n'.join(testa)+'\n'+''.join('\n'.join(f"{k} {f'{v[0]:.3f}' if k=='tempo' else V(v)}" for k,v in p.items())+'\n' for p in pose))
    durata=float(next(l for l in testa if l.startswith('durata ')).split()[1]); N=round(durata/.1)
    C=None
    for _ in range(giri):                                   # il centro del pugno sta sempre nello stesso punto della sbarra
        salva(); P,tri,G=esporta(n,N); H=np.array([P[i][tri[20]].reshape(-1,3).mean(0) for i in range(N)]); W=G[:,0,2]
        if C is None: C=A([H[:,0].mean(),H[0][1],H[0][2]]); C=A([C[0],np.mean(H[:,1]),np.mean(H[:,2])])
        for p in pose:
            i=round(p['tempo'][0]/.1)%N; p['mani_mondo']=list(A(p['mani_mondo'])+(C-H[i]))
    salva(); P,tri,G=esporta(n,N); H=np.array([P[i][tri[20]].reshape(-1,3).mean(0) for i in range(N)])
    s=G[:,0,0,2]*100; print(n,'spalle avanti/indietro (cm)',s.min().round(1),s.max().round(1),'| pugno si sposta (cm)',(np.ptp(H,axis=0)*100).round(1))
if __name__=='__main__':
    for n in sys.argv[1:]: raddrizza(n,*([(.25,-1,.5)]*2 if n=='trazioni_supine' else (BASSO,ALTO)))   # palmi verso di se': gomiti sempre davanti
