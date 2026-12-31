"""Squat assistito, affondi assistiti e good morning: mani appoggiate alla maglia della coscia, passo alternato, busto che si piega.
uso: python3 aiuti/esempio_mani_sul_corpo.py [squat affondo morning]   riscrive i file in esercizi/
"""
from pose import *
NEU='mani_mondo_dx 0.24 0.93 0.05\nmani_mondo_sx -0.24 0.93 0.05'
def squat():
    n='squat_assistito'; T=3.6; N=36; f=giusu(T,1.5,.15,1.3,.25)
    TB=[(.957,.0,3),(.9267,-.045,10),(.851,-.125,22),(.709,-.19,31),(.5762,-.225,36),(.51,-.235,38)]
    def corpo(i):
        s=f(i*T/N); y=.957-.437*s; z,p=[np.interp(-y,[-a[0] for a in TB],[a[j] for a in TB]) for j in(1,2)]
        return f'bacino 0 {y:.4f} {z:.4f}\nbacino_pitch {p:.2f}\nschiena {1+5*s:.2f}\ntesta {-26*s:.2f}\nrespiro {s:.2f}\nscapole {.012*s:.4f} {.01*s:.4f}'
    testa=f'''# squat assistito: le mani sulle cosce aiutano a scendere e a risalire
muscoli quadricipiti
muscoli_secondari glutei femorali
durata {T}
tre_d si
elastico 0
gomiti_max 42
morbido 0.05
camera_yaw 42
camera_altezza 8
camera_centro 0 0.88 -0.05
zoom 0.95
piedi 0.18 0.09 0
piedi_yaw 18
ginocchia 0.48 0 1
# contatto voluto: mano_dx gamba_dx
# contatto voluto: mano_sx gamba_sx'''
    scrivi(n,testa,N,T,lambda i:corpo(i)+'\n'+NEU); P,tri,G=esporta(n,N); o=[]
    for i in range(N):
        s=f(i*T/N); r=corpo(i)
        for g,l in((0,'dx'),(1,'sx')):
            m=1-2*g; h,p,d=su_coscia(P[i],tri,G[i],g,.39,8,18); r+='\n'+mani(l,h,p,d,A([.55*m,-.05-.2*s,-1]),.12)
        o.append(r)
    scrivi(n,testa,N,T,lambda i:o[i])
def affondo():
    n='affondi_assistiti'; M=30; T=6.0; N=60; h=T/2   # meta' ciclo a destra, meta' specchiato
    def mezzo(t):
        a=sm((t-.10)/.85); b=sm((t-1.85)/.85); passo=a-b; giu=sm((t-.65)/.80)-sm((t-1.70)/.80)
        su=lambda x:sin(pi*x)**2 if 0<x<1 else 0
        alza=.095*(su((t-.10)/.85)+su((t-1.85)/.85))
        zf=.80*passo; y=.957-.012*passo-.491*giu; z=.40*passo; pitch=1+6*passo-2*giu
        sp=.60*giu; tal=min(1,max(0,passo*1.0))
        return dict(y=y,z=z,p=pitch,giu=giu,passo=passo,alza=alza,zf=zf,x=-.02*sin(pi*passo)**2,t=t)
    giu_piede=np.zeros(M); av=np.zeros(M)
    def corpo(i,spec):
        q=mezzo((i%M)*T/N); m=-1 if spec else 1; d,s=('sx','dx') if spec else ('dx','sx')
        TT=[(0,.09,0),(1.92,.0943,.0031),(11.33,.1138,.0202),(27,.1471,.055),(42.67,.187,.0954),(54,.2087,.1264)]
        pie=lambda g:[np.interp(g,[x[0] for x in TT],[x[j] for x in TT]) for j in(1,2)]
        q['y']=min(q['y'],.09+q['alza']+sqrt(.868**2-(q['zf']-q['z'])**2))
        g=0
        while g<54 and hypot(q['y']-pie(g)[0],q['z']-pie(g)[1])>.868: g+=.1
        g=max(g,54*sm(q['giu']*1.3)); ay,az=pie(g); ay-=giu_piede[i%M]; az-=av[i%M]; ak=A([.11,ay,az]); th=radians(g)
        return q,m,d,s,f"bacino {q['x']*m:.4f} {q['y']:.4f} {q['z']:.4f}\nbacino_pitch {q['p']:.2f}\nschiena {1+3*q['giu']:.2f}\ntesta {-6*q['giu']:.2f}\nrespiro {q['giu']:.2f}\npiedi_{d} {.11*m:.4f} {.09+q['alza']:.4f} {q['zf']:.4f}\npiedi_pitch_{d} {-100*q['alza']:.2f}\npiedi_{s} {-.11*m:.4f} {ak[1]:.4f} {ak[2]:.4f}\npiedi_pitch_{s} {degrees(th):.2f}"
    testa=f'''# affondi assistiti: passo avanti, le mani sulla coscia davanti aiutano a scendere e a risalire
muscoli quadricipiti
muscoli_secondari glutei femorali polpacci
durata {T}
tre_d si
elastico 0
gomiti_max 42
morbido 0.05
camera_yaw 50
camera_altezza 8
camera_centro 0 0.90 0.22
zoom 0.92
piedi_yaw 5
ginocchia 0.05 -0.15 1
'''+'\n'.join(f'# contatto voluto: mano_{a} {b}' for a in('dx','sx') for b in('gamba_dx','gamba_sx','altra_mano'))+'\n# contatto voluto: gomito_dx fuori\n# contatto voluto: gomito_sx fuori'
    scrivi(n,testa,N,T,lambda i:corpo(i,i>=M)[4]+'\n'+NEU); P,tri,G=esporta(n,N)
    for i in range(M): giu_piede[i]=P[i][tri[41]][...,1].min()   # la punta dietro resta a terra
    PT=[P[i][tri[41]].reshape(-1,3) for i in range(M)]; b=np.argsort(PT[16][:,1])[:40]; av[:]=[PT[i][b,2].mean()-PT[0][b,2].mean() for i in range(M)]
    print('correzione punta (cm)',(giu_piede*100).round(1),(av*100).round(1)); scrivi(n,testa,N,T,lambda i:corpo(i,i>=M)[4]+'\n'+NEU); P,tri,G=esporta(n,N); o=[]
    for i in range(N):
        q,m,d,s,r=corpo(i,i>=M); g=0 if m>0 else 1; t=q['t']; k=sm((t-.50)/.90)-sm((t-1.72)/.85)
        # la mano dalla parte della gamba davanti resta sulla sua coscia; l'altra passa accanto
        h,p,dd=su_coscia(P[i],tri,G[i],g,.31+.21*k,8+12*k,18+4*k); r+='\n'+mani(d,h,p,dd,A([.55*m,-.1,-1]),.12)
        h0,p0,d0=su_coscia(P[i],tri,G[i],1-g,.31,8,18); h1,p1,d1=su_coscia(P[i],tri,G[i],g,.55,-32,-20)
        ke=sm(k*2); arco=sin(pi*k)**2 if 0<k<1 else 0; h=h0*(1-k)+h1*k+A([0,.02,.045])*arco; r+='\n'+mani(s,h,nr(p0*(1-k)+p1*k),nr(d0*(1-k)+d1*k),A([-.55*m*(1-ke)-.1*m*ke,-.1-.3*ke,-1]),.12)
        o.append(r)
    scrivi(n,testa,N,T,lambda i:o[i])
def morning():
    n='good_morning_libero'; T=4.0; N=40; f=giusu(T,1.7,.15,1.5,.25)
    def r(i):
        s=f(i*T/N); p=1+84*s; sch=1+7*s; z=-.235*sin(radians(90*s))*1.0; L=.874-.010*s; y=.09+sqrt(L*L-(.42-.094)**2-z*z); a=176
        return f'bacino 0 {y:.4f} {z:.4f}\nbacino_pitch {p:.2f}\nschiena {sch:.2f}\ntesta {-2-6*s:.2f}\nrespiro {s:.2f}\nscapole {.02-.006*s:.4f} 0\nmani_arco 0.20 {a-p-sch:.2f} 0.566\ngomiti 0.25 {-sin(radians(a-p-sch)):.4f} {-cos(radians(a-p-sch)):.4f}'
    scrivi(n,f'''# good morning a corpo libero: gambe larghe, braccia in alto, il busto si piega in avanti dalle anche
muscoli femorali
muscoli_secondari glutei lombari adduttori
durata {T}
tre_d si
elastico 0
morbido 0.05
camera_yaw 58
camera_altezza 7
camera_centro 0 0.98 0.12
zoom 0.80
piedi 0.42 0.09 0
piedi_yaw 20
ginocchia 0.35 0 1
palmo -1 0 0
pugno 0''',N,T,r)
if __name__=='__main__':
    os.chdir(K)
    for x in sys.argv[1:] or('squat','affondo','morning'): globals()[x]()
