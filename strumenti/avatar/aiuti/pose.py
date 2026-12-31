"""Funzioni per scrivere un esercizio con un programma, quando le pose a mano non bastano (salti, mani sul corpo).
Il programma scrive esercizi/NOME.txt una posa dopo l'altra. Esempi completi: esempio_salto.py, esempio_mani_sul_corpo.py.
"""
import os, pathlib, subprocess, sys
import numpy as np
from math import *
K=pathlib.Path(__file__).resolve().parent.parent; sys.path.insert(0,str(K)); import contatti as CC
def compila():
    """compila figura.c se manca o e' vecchio"""
    if not (K/'figura').exists() or (K/'figura').stat().st_mtime<(K/'figura.c').stat().st_mtime:
        subprocess.run(COMPILA,cwd=K,check=True)
COMPILA=['gcc','-O3','-march=native','-ffast-math','-w','-o','figura','figura.c','-lm']
A=np.array
V=lambda p:' '.join(f'{x:.4f}' for x in p)      # vettore -> testo del file
nr=lambda v:v/np.linalg.norm(v)                 # lunghezza 1
sm=lambda x:(lambda x:x*x*x*(10-15*x+6*x*x))(min(1,max(0,x)))   # passaggio morbido da 0 a 1
an=lambda a,b,c:degrees(acos(np.clip(nr(a-b)@nr(c-b),-1,1)))    # angolo in b, in gradi: 180 = arto disteso
def giusu(T,g,ti,s,i):
    """0 -> 1 -> 0 in un ciclo di T secondi: fermo i, giu' in g, tenuta ti, su in s"""
    return lambda t:0 if t<i else sm((t-i)/g) if t<i+g else 1 if t<i+g+ti else 1-sm((t-i-g-ti)/s)
def scrivi(n,testa,N,T,f):
    """scrive l'esercizio n: impostazioni in testa, poi N pose in T secondi, f(i) = testo della posa i"""
    (K/'esercizi'/f'{n}.txt').write_text(testa.strip()+'\n'+''.join(f'tempo {i*T/N:.3f}\n{f(i)}\n' for i in range(N)))
# Parti della maglia: 0 busto, 10/11 braccio, 20/21 mano, 30/31 gamba, 40/41 piede (destra/sinistra).
# G[i] = [braccio dx, braccio sx, gamba dx, gamba sx], ognuno con tre punti: spalla-gomito-polso, anca-ginocchio-caviglia.
def esporta(n,N):
    """la figura vera in N istanti: triangoli P[i], indici dei triangoli di ogni parte, articolazioni G[i] (metri)"""
    compila()
    F=lambda c:subprocess.run([K/'figura',K/'esercizi'/f'{n}.txt','8','8','25','-1','manichino'],check=True,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,env={**os.environ,'ESPORTA':c,'ISTANTI':str(N)}).stdout
    b=F('geometria'); nt=int(np.frombuffer(b[4:8],np.int32)[0]); P=np.frombuffer(b[8+nt*36:],np.float32).reshape(N,nt,3,3).astype(float)
    r=[tuple(map(int,x.split())) for x in F('parti').decode().split('\n') if x]; tri={}
    for (i,da),(_,a) in zip(r,r[1:]):
        if a>da: tri.setdefault(i,[]).append(np.arange(da,a))
    return P,{i:np.concatenate(v) for i,v in tri.items()},A(F('braccia').split(),float).reshape(N,4,3,3)
def raggio(T,o,d): # punto piu' lontano della maglia lungo il raggio o+s*d
    a,e,f=T[:,0],T[:,1]-T[:,0],T[:,2]-T[:,0]; p=np.cross(d,f); de=(e*p).sum(1); de=np.where(abs(de)<1e-12,1e-12,de); s=o-a; u=(s*p).sum(1)/de; q=np.cross(s,e); v=(q*d).sum(1)/de; t=(f*q).sum(1)/de
    k=(u>=-1e-6)&(v>=-1e-6)&(u+v<=1+1e-6)&(t>0)&(t<.2); return o+d*t[k].max() if k.any() else o+d*.08
def su_coscia(P,tri,G,gamba,u,ang,dent,alto=.030,fronte=None):
    """polso, palmo e dita per una mano appoggiata sulla coscia: u = quanto verso il ginocchio, ang = gradi in fuori, dent = dita verso l'interno"""
    H,Kn,An=G[2+gamba]; m=-1 if gamba else 1; T=P[tri[30+gamba]]; a=nr(Kn-H); w=Kn-(H+An)/2; w=w-a*w@a
    lato=A([m,0,0])-a*(a[0]*m); lato=nr(lato); fr=np.cross(a,lato); fr=nr(fr); fr=fr if fr@(fronte if fronte is not None else A([0,.35,1]))>0 else -fr
    r=lambda g:fr*cos(radians(g))+lato*sin(radians(g)); L=np.linalg.norm(Kn-H); Q=lambda uu,g:raggio(T,H+a*L*uu,r(g))
    c=Q(u,ang); t1=nr(Q(u+.09,ang)-Q(u-.09,ang)); t2=nr(Q(u,ang+18)-Q(u,ang-18)); n=nr(np.cross(t1,t2)); n=n if n@r(ang)>0 else -n
    d=nr(t1*cos(radians(dent))-t2*sin(radians(dent))); return c+n*alto-d*.085,-n,d
def mani(l,h,p,d,g,pu): return f'mani_mondo_{l} {V(h)}\npalmo_{l} {V(p*.45)}\ndita_{l} {V(d)}\ngomiti_{l} {V(g)}\npugno_{l} {pu:.2f}'
