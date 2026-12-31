"""Mountain climber: spinta, volo con la gravita' vera (parabola), arrivo ammortizzato, punta del piede ferma a terra.
uso: python3 aiuti/esempio_salto.py   riscrive esercizi/mountain_climber.txt
"""
from pose import *
T,N=1.4,70; H=T/2; G9=9.81; TF=.12; TA=.15; VY=G9*TF/2; Y1=.545; YL=Y1-VY*TA/2; TO=H-TF; ZB,PB,PT=-1.303,78,89; ZF,YF,PF=-.50,.215,122; X=.094
def by(t): # altezza del bacino: arrivo, sosta, spinta, volo
    t%=H
    if t<TA: return Y1-VY*t+VY/TA*t*t/2
    if t<TO-TA: return YL
    if t<TO: return YL+VY/TA*(t-TO+TA)**2/2
    x=t-TO; return Y1+VY*x-G9*x*x/2
PA=9
def bz(t): # si carica un po' indietro, poi spinge in avanti
    t%=H; a=1-sm(t/.26)+sm((t-.34)/.26); return -.507+.016*a
def cari(t): t%=H; return .004*sm((t-.26)/.16)*(1-sm((t-.40)/.16))
corP=np.zeros(N)
cor=np.zeros((N,2))
def gamba(t): # t=0: questo piede arriva a terra dietro
    t%=T; i=int(round(t*N/T))%N; dy=by(t)-.532
    if t<=TO+1e-9: p=PB+(PT-PB)*sm((t-TO+.20)/.20)+PA*(1-sm(t/.18)); y,z=.1935,ZB; return 0,y,z,p,True
    if t<TO+.38: u=sm((t-TO)/.38); y0,z0,p0=partenza; bump=.045*sin(pi*u)**2; return u,y0+(YF+.8*dy-y0)*u+bump,z0+(ZF-z0)*u,p0+(PF-p0)*sm((t-TO)/.26),False
    u=sm((t-T+.31)/.31); return 1-u,YF+.8*dy+(arrivo[0]-YF-.8*dy)*u+.06*sin(pi*u)**2+.02*sin(pi*u**3),ZF+(arrivo[1]-ZF)*u,PF+(PB+PA-PF)*sm((t-T+.26)/.24),False
partenza=(.17,-1.20,PT); arrivo=(.1935,ZB)
def posa(i):
    t=i*T/N; y=by(t)-cari(t); L=[gamba(t),gamba(t+H)]; r=f'bacino 0 {y:.4f} {bz(t):.4f}\nbacino_pitch {corP[i]+73.9+degrees(atan((y-.532)/.50)):.2f}\nbacino_roll {.5*(L[1][0]-L[0][0]):.2f}\nschiena 10\ntesta {-21-degrees(atan((y-.532)/.50)):.2f}\nscapole 0 {.012+.006*sm((y-.532)/.05):.4f}\nrespiro {.3+.3*cos(4*pi*t/T):.2f}'
    for (u,yy,z,p,terra),l,m,k in((L[0],'dx',1,i),(L[1],'sx',-1,(i+N//2)%N)):
        if terra: yy-=cor[k][0]; z-=cor[k][1]
        r+=f'\npiedi_{l} {X*m:.4f} {yy:.4f} {z:.4f}\npiedi_pitch_{l} {p:.2f}'
    return r
testa=f'''# mountain climber: la gamba stesa spinge, le gambe si scambiano in volo, il ginocchio sale dritto tra le braccia verso il pettorale dello stesso lato
# stessi muscoli della scheda (Mountain_Climbers)
muscoli quadricipiti
muscoli_secondari petto femorali spalle
durata {T}
elastico 0
morbido 0.015
camera_yaw 68
camera_altezza 9
camera_centro 0 0.42 -0.52
zoom 1.3
gomiti 0.75 0.2 -1
mani_mondo 0.24 0.023 0.0
palmo 0 -1 0
piedi_yaw 0
ginocchia 0 -0.6 1'''
os.chdir(K); n='mountain_climber'; rif=None
for giro in range(6):
    scrivi(n,testa,N,T,posa); P,t,G=esporta(n,N); nT=int(round(TO*N/T))
    for k in range(nT+1):
        F=P[k][t[40]].reshape(-1,3)
        if k==10 and rif is None: idx=np.argsort(F[:,1])[:30]; rif=ZB+.0-(ZB-F[idx,2].mean())
    for k in range(nT+1):
        F=P[k][t[40]].reshape(-1,3); cor[k]+=[F[:,1].min()-.001,F[idx,2].mean()-rif]
    corP-=np.array([degrees(((G[k][0][0][1]+G[k][1][0][1])/2-.581)/.52) for k in range(N)])*-1
    corP=(np.roll(corP,1)+2*corP+np.roll(corP,-1))/4
    yy,z=.1935-cor[nT][0],ZB-cor[nT][1]; partenza=(yy,z,PT); arrivo=(.1935-cor[0][0],ZB-cor[0][1])
print('stacco',partenza,'arrivo',arrivo)
an=lambda a,b,c:degrees(acos(np.clip(nr(a-b)@nr(c-b),-1,1)))
for k in range(0,N,2):
    f=[P[k][t[q]][...,1].min()*100 for q in(40,41)]; g=[P[k][t[q]][...,1].min()*100 for q in(30,31)]; C=G[k]
    print(f'{k*T/N:.2f} bacino {by(k*T/N)*100:.1f} piede {f[0]:.1f} {f[1]:.1f} gamba {g[0]:.1f} {g[1]:.1f} ginocchio {an(*C[2]):.0f} caviglia z {C[2][2][2]*100:.0f} dist {np.linalg.norm(C[2][0]-C[2][2]):.3f} gomito {an(*C[0]):.0f} spalla {C[0][0].round(3)}')
