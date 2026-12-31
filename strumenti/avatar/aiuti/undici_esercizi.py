"""Undici animazioni nate insieme: polpacci su una gamba, punte al muro, Nordic curl, Copenhagen plank, lat pulldown con elastico,
trazioni negative, hip thrust, pistol squat, discesa dal gradino, ginocchia alla sbarra, sospensione.
uso: python3 aiuti/undici_esercizi.py [nome ...]   riscrive i file in esercizi/
"""
from pose import *
L1=.44                                                      # coscia, piu' o meno come la gamba
S=lambda a,b,s:[x+(y-x)*s for x,y in zip(a,b)] if isinstance(a,(tuple,list)) else a+(b-a)*s
def chiavi(t,K):
    """valore al tempo t tra le chiavi (tempo, valore): passaggio morbido, fermo sulle chiavi"""
    for (a,x),(b,y) in zip(K,K[1:]):
        if a<=t<=b: return S(x,y,sm((t-a)/(b-a)))
    return K[-1][1] if t>K[-1][0] else K[0][1]
def curva(t,K):
    """come chiavi, ma passa dalle chiavi interne senza fermarsi (cubica monotona)"""
    from scipy.interpolate import PchipInterpolator
    return PchipInterpolator([a for a,_ in K],[b for _,b in K])(t)
def testo(d): return '\n'.join(f"{k} {V(v) if isinstance(v,(tuple,list,np.ndarray)) else f'{v:.4f}'}" for k,v in d.items())
PUNTA=[(0,.09,0),(.44,.0913,.0007),(2.9,.0985,.0048),(7.98,.1127,.0141),(20.23,.1432,.0416),(30.02,.163,.0678),(38,.1756,.0914)]
def su_punta(g): return [float(np.interp(g,[p[0] for p in PUNTA],[p[j] for p in PUNTA])) for j in(1,2)]   # caviglia quando ci si alza sulla punta di g gradi
SBARRA='''pezzo fermo tubo -0.7 2.3 0 0.7 2.3 0 0.016
pezzo fermo tubo -0.7 0 0 -0.7 2.3 0 0.03
pezzo fermo tubo -0.7 0.03 -0.4 -0.7 0.03 0.4 0.03
pezzo fermo tubo 0.7 0 0 0.7 2.3 0 0.03
pezzo fermo tubo 0.7 0.03 -0.4 0.7 0.03 0.4 0.03'''
PANCA=lambda z:f'''pezzo fermo scatola 0 0.360 {z:.3f} 0.50 0.04 0.15 imbottito
'''+'\n'.join(f'pezzo fermo tubo {x} 0.320 {z+d:.3f} {x} 0 {z+d:.3f} 0.02' for d in(.095,-.095) for x in(-.42,.42))
BASE='tre_d si\nelastico 0\nmorbido 0.05\n'

def polpacci_una_gamba():
    T=3.2; f=giusu(T,.85,.45,1.4,.15)                       # su in .85 s, giu' in 1.4
    def p(i):
        s=f(i*T/32); g=38*s; y,z=su_punta(g)
        return testo({'bacino':(.034,.960+.086*s,-.02+.030*s),'bacino_pitch':2-s,'schiena':1,'testa':0,'piedi_dx':(.075,y,-.075+z),'piedi_pitch_dx':g,
          'anca_sx':(6,1.15,72),'piedi_pitch_sx':30,'mani_sfera':(70,24+5*s,.55),'respiro':1-s})
    scrivi('polpacci_una_gamba',f'''# polpacci su una gamba: in equilibrio sul piede destro, ci si alza sulla punta e si scende piano
muscoli polpacci
durata {T}
{BASE}vivo 0.3
camera_yaw 66
camera_altezza 7
camera_centro 0 0.95 0
zoom 0.90
ginocchia_dx 0.1 0 1
piedi_yaw_dx 3
pugno 0.15''',32,T,p)

def punte_al_muro():
    T=2.6; f=giusu(T,.7,.4,1.1,.15)
    def p(i):
        s=f(i*T/26); a=radians(27*s); y=.09*cos(a)+.055*sin(a); z=.36+.055*cos(a)-.055-.09*sin(a)
        return testo({'bacino':(0,y+sqrt(.868**2-z*z),0),'bacino_pitch':0,'schiena':0,'testa':2,'piedi':(.10,y,z),'piedi_pitch':-27*s,
          'mani_arco':(.27,4,.55),'respiro':1-s,'scapole':(.003*s,0)})
    scrivi('punte_al_muro',f'''# alzate delle punte: schiena al muro, talloni fermi, le punte salgono e scendono
muscoli tibiali
durata {T}
{BASE}camera_yaw 66
camera_altezza 7
camera_centro 0 0.93 0.08
zoom 0.92
pezzo fermo scatola 0 1.0 -0.20 0.75 1.0 0.03 0 ferro
piedi_yaw 4
ginocchia 0.05 0 1
pugno 0.15''',26,T,p)

def nordic_curl():
    T=6.0; N=60; KY=[.045]*N
    A1=[(0,0),(.3,0),(3.1,GN),(3.35,GN),(4.9,20),(5.7,0),(6,0)]
    def p(i):
        t=i*T/N; g=float(curva(t,A1)); r=radians(g); y=KY[i]+.441*cos(r); z=.441*sin(r)
        k1=sm((g-10)/30); k2=sm((g-30)/(GN-6-30))             # prima le mani si aprono davanti al petto, poi vanno a terra; al ritorno il contrario
        su=lambda x,u,f:A([x,y+u*cos(r)-f*sin(r),z+u*sin(r)+f*cos(r)])   # dal corpo al mondo: u verso la testa, f davanti
        vd=lambda a:A([a[0],a[1]*cos(r)-a[2]*sin(r),a[1]*sin(r)+a[2]*cos(r)])
        d={'bacino':(0,y,z),'bacino_pitch':g+1,'schiena':1,'testa':-20*g/GN,'pugno':.2*(1-k1),'respiro':min(1,g/60)}
        for l,m,((x,u,f),di,pa,go) in(('dx',1,DX),('sx',-1,SX)):
            fuori=(.02 if m>0 else .12)*sin(pi*k1)                             # si aprono staccandosi dal petto, senza strisciare
            h=su(m*x,u,f+fuori)*(1-k1)+su(m*.17,.40,.34)*k1; h=h*(1-k2)+A([m*.25,.023,.90])*k2
            d['mani_mondo_'+l]=h
            d['palmo_'+l]=S(vd(A([m*pa[0],*pa[1:]])),S(A([-m*.45,0,0]),A([0,-1,0]),k2),k1)
            if k1<1: d['dita_'+l]=vd(A([m*di[0],*di[1:]]))*(1-k1)
            d['gomiti_'+l]=S(vd(A([m*go[0],*go[1:]])),S(vd(A([m*.35,-1,0])),A([m*.7,.4,-1]),k2),k1)
        return testo(d)
    testa=f'''# nordic curl: in ginocchio con le caviglie bloccate, il corpo dritto scende piano; mani incrociate sul petto, a terra solo per frenare
muscoli femorali
muscoli_secondari glutei polpacci lombari
durata {T}
{BASE}camera_yaw 72
camera_altezza 8
camera_centro 0 0.55 0.25
zoom 1.10
piedi 0.10 0.178 -0.425
piedi_pitch 92
ginocchia 0 -1 0.4
pezzo fermo tubo -0.26 0.232 -0.335 0.26 0.232 -0.335 0.040 imbottito
pezzo fermo tubo -0.32 0.232 -0.335 0.32 0.232 -0.335 0.016
pezzo fermo tubo -0.32 0 -0.335 -0.32 0.232 -0.335 0.022
pezzo fermo tubo 0.32 0 -0.335 0.32 0.232 -0.335 0.022
pezzo fermo tubo -0.32 0.022 -0.55 -0.32 0.022 -0.12 0.022
pezzo fermo tubo 0.32 0.022 -0.55 0.32 0.022 -0.12 0.022'''
    for _ in range(4):                                      # le ginocchia poggiano davvero: il punto piu' basso della pelle sta a terra in ogni istante
        scrivi('nordic_curl',testa,N,T,p); P,tri,G=esporta('nordic_curl',N)
        for i in range(N):
            W=P[i][np.concatenate([tri[30],tri[31]])].reshape(-1,3); KY[i]-=W[abs(W[:,2])<.15][:,1].min()+.002
    scrivi('nordic_curl',testa,N,T,p); print('ginocchia, giunto (cm):',[round(k*100,1) for k in KY[::6]])
GN=68
# mani incrociate e stese sul petto: polso (di lato, verso la testa, davanti), dita, palmo, gomito. Trovate cercando la posa in cui il palmo tocca la pelle senza entrarci
DX=((-.050,.449,.167),(-.568,.725,-.349),(0,0,-.45),(1.059,-1,.867)); SX=((-.038,.471,.213),(-.636,.505,-.551),(-.044,0,-.45),(1.010,-1,1.033))

def copenhagen_plank():
    T=5.2; N=52; alza=[chiavi(i*T/N,[(0,0),(1.2,1),(3.8,1),(5,0),(5.2,0)]) for i in range(N)]
    ab={'dx':[-10+8*s for s in alza],'sx':[8-6*s for s in alza]}; X=[.02]*N
    def p(i):
        s=alza[i]
        return testo({'bacino':(X[i],.415+.095*s,0),'bacino_roll':-80-7*s,'anca_dx':(0,ab['dx'][i],2),'anca_sx':(0,ab['sx'][i],2),'laterale':9-9*s,'testa':(-2,0),
          'mani_mondo_sx':(-.02,.618+.090*s,.05),'respiro':.5+.5*sin(2*pi*i/N)})
    testa=f'''# copenhagen plank: di fianco sul lato destro, la gamba sopra e' appoggiata alla panca e regge il corpo; l'altra resta sotto
muscoli adduttori obliqui
muscoli_secondari addominali glutei
durata {T}
{BASE}assi_mondo 1
camera_yaw 14
camera_altezza 9
camera_centro -0.1 0.42 0
zoom 1.2
mani_mondo_dx 0.52 0.023 0.24
palmo_dx 0 -1 0
gomiti_dx 0 -1 -0.3
gomiti_sx 0.2 0.6 -1
pugno_sx 0.3
piedi_pitch 5
# contatto voluto: piede_sx attrezzo
pezzo fermo scatola -0.90 0.36 0 0.15 0.04 0.30 imbottito
pezzo fermo tubo -0.99 0.32 -0.24 -0.99 0 -0.24 0.02
pezzo fermo tubo -0.99 0.32 0.24 -0.99 0 0.24 0.02
pezzo fermo tubo -0.81 0.32 -0.24 -0.81 0 -0.24 0.02
pezzo fermo tubo -0.81 0.32 0.24 -0.81 0 0.24 0.02'''
    for _ in range(5):                                      # le caviglie stanno dove devono: quella sopra ferma sulla panca, quella sotto sale
        scrivi('copenhagen_plank',testa,N,T,p); G=esporta('copenhagen_plank',N)[2]
        for i in range(N):
            for g,l,y in((2,'dx',.17+.06*alza[i]),(3,'sx',PIEDE)):
                ab[l][i]+=degrees((y-G[i,g,2,1])/.877)*(-1 if l=='dx' else 1)
            X[i]+=-.87-G[i,3,2,0]
PIEDE=.447

def lat_elastico():
    GANCIO=A([.02,2.05,.50]); FINE=A([.27,1.0,.17]); T=3.2; N=32; f=giusu(T,.95,.25,1.5,.2)
    def p(i):
        s=f(i*T/N); h=FINE+(GANCIO-FINE)*.42*(1-s)      # la mano va e viene sulla retta che passa dal gancio: l'elastico tira sempre in quella direzione
        return testo({'bacino':(0,.506,-.02*s),'bacino_pitch':6-9*s,'schiena':2-5*s,'testa':-8+4*s,'mani_mondo':h,'scapole':(.03-.045*s,-.02*s),
          'gomiti':S((.6,-1,.1),(.75,-1,-.35),s),'respiro':1-s})
    scrivi('lat_elastico',f'''# lat pulldown con elastico: in ginocchio davanti a un gancio alto, le mani scendono ai lati del petto
muscoli dorsali
muscoli_secondari bicipiti spalle
durata {T}
{BASE}gomiti_max 44
pugno 1
camera_yaw 128
camera_altezza 7
camera_centro 0 1.07 0.10
zoom 0.82
piedi 0.10 0.178 -0.425
piedi_pitch 92
ginocchia 0 -1 0.6
palmo 0 0 0.5
pezzo fermo scatola 0 1.10 0.60 0.60 1.10 0.03 0 ferro
pezzo fermo tubo 0 2.05 0.57 0 2.05 0.50 0.014 nero
pezzo fermo tubo -0.035 2.05 0.50 0.035 2.05 0.50 0.014 nero
pezzo mano_dx cavo 0 0 0 0.02 2.05 0.50 0.007 rosso
pezzo mano_sx cavo 0 0 0 -0.02 2.05 0.50 0.007 rosso''',N,T,p)

def leggi_trazioni():
    """le pose della salita di trazioni.txt, ordinate per altezza del bacino: le negative fanno la stessa strada, piu' piano"""
    P=[];d={}
    for r in (K/'esercizi/trazioni.txt').read_text().split('\n'):
        k,*v=r.split() or ['']
        if k=='tempo': d={'tempo':float(v[0])}; P.append(d)
        elif P and v: d[k]=[float(x) for x in v]
    P=[q for q in P if q['tempo']<=1.25]; b=[q['bacino'][1] for q in P]; o=[0]
    for i,y in enumerate(b):
        if y>b[o[-1]]+1e-4: o.append(i)
    return [P[i] for i in o]
def trazioni_negative():
    T=6.0; N=100; P=leggi_trazioni(); B=[q['bacino'][1] for q in P]
    giu,su=B[0],B[-1]
    def p(i):
        t=i*T/N
        if t<.35: y=su
        elif t<4.35: u=(t-.35)/4.0; y=su+(giu-su)*(u*u*(3-2*u)*.45+u*.55 if 0<u<1 else u)
        elif t<4.75: y=giu
        else: y=giu+(su-giu)*sm((t-4.75)/1.0)
        q={k:[float(np.interp(y,B,[a[k][j] for a in P])) for j in range(len(P[0][k]))] for k in('bacino','bacino_pitch','schiena','testa','mani_mondo','scapole','gomiti')}
        # i piedi: in volo sotto il corpo, poi sullo sgabello che fa da spinta
        z=q['bacino'][2]
        app=sm((t-3.75)/.6)*(1-sm((t-4.98)/.75)); su_=.09*sin(pi*app)*(t<4.7)
        lib=A([.10,y-.70,z-.36]); st=A([.10,PIANO+.09,-.02]); c=lib*(1-app)+st*app+A([0,su_,0])
        h=A([.094,y,z]); w=c-h; d=np.linalg.norm(w); c=h+w/d*(d-.02*log(1+exp((d-.80)/.02)))   # la gamba non si tende mai di colpo
        q['gomiti']=S((.24,-.25,.70),(.32,-1,-.10),sm((y-giu)/(su-giu)*1.25))   # in basso in fuori e avanti, in alto verso i fianchi: mai uno scatto
        d={**q,'piedi':c,'piedi_pitch':55*(1-app),'respiro':chiavi(t,[(0,1),(4.4,0),(5.6,1)])}
        return testo(d)
    PIANO=.30
    scrivi('trazioni_negative',f'''# trazioni negative: si parte in alto e si scende piano; lo sgabello serve solo per tornare su
muscoli dorsali
muscoli_secondari bicipiti avambracci
durata {T}
{BASE}pugno 1
camera_yaw 152
camera_altezza 7
camera_centro 0 1.27 0
zoom 0.67
{SBARRA}
pezzo fermo scatola 0 {PIANO/2} 0.02 0.24 {PIANO/2} 0.17 0 legno
ginocchia 0.1 0 1
# contatto voluto: piede_dx attrezzo
# contatto voluto: piede_sx attrezzo
palmo 0 0 0.5''',N,T,p)

def hip_thrust():
    T=3.4; N=34; f=giusu(T,.9,.45,1.3,.25); B=[A([0,.5,.1])]*N
    def p(i):
        s=f(i*T/N); g=-GH-(90-GH)*s; r=radians(-g)               # inclinazione del busto: -90 = orizzontale
        l=.40; y=.520-l*cos(r); z=-.36+l*sin(r)+.062*(1-s)*(90-GH)/48
        b=B[i]
        return testo({'bacino':(0,y,z),'bacino_pitch':g,'schiena':4-4*s,'testa':20-2*s,'mani_mondo':(.36,b[1],b[2]),'respiro':1-s})
    testa=f'''# hip thrust: schiena sulla panca, bilanciere sul bacino, i glutei lo spingono in alto
muscoli glutei
muscoli_secondari femorali quadricipiti
durata {T}
{BASE}gomiti_max 44
pugno 1
camera_yaw 60
camera_altezza 12
camera_centro 0 0.42 0.02
zoom 1.12
piedi 0.16 0.09 0.50
piedi_yaw 8
ginocchia 0.12 1 0.3
gomiti 0.7 -0.3 -1
palmo 0 -0.5 0
{PANCA(-.47)}
pezzo mani tubo -0.98 0 0 0.98 0 0 0.014
pezzo mani tubo -0.20 0 0 0.20 0 0 0.042 imbottito
pezzo mani tubo -0.78 0 0 -0.73 0 0 0.21 nero
pezzo mani tubo 0.73 0 0 0.78 0 0 0.21 nero
pezzo mani tubo -0.80 0 0 -0.78 0 0 0.130 rosso
pezzo mani tubo 0.78 0 0 0.80 0 0 0.130 rosso'''
    scrivi('hip_thrust',testa,N,T,p); P,tri,G=esporta('hip_thrust',N); D=[]
    XS=(.004,.04,.08,.11,.14)
    def taglio(V,x):                                        # punti della pelle nel piano a distanza x dalla mezzeria
        s=V[...,0]-x; q=[]
        for a,b in((0,1),(1,2),(2,0)):
            k=s[:,a]*s[:,b]<0; u,v=V[k,a],V[k,b]; q.append((u+(v-u)*(s[k,a]/(s[k,a]-s[k,b]))[:,None])[:,1:])
        return np.concatenate(q)
    for i in range(N):                                      # il cuscino poggia all'attaccatura delle anche: nel punto dove tocca insieme pancia e cosce
        Q=[taglio(P[i][np.concatenate([tri[0],tri[30],tri[31]])],x) for x in XS]; H=G[i,2,0][1:]; s=f(i*T/N); D.append((Q,H,s))
    def poggia(Q,H,a):
        d=A([sin(radians(a)),cos(radians(a))]); m=.32
        while min(np.linalg.norm(q-(H+d*m),axis=1).min() for q in Q)>CUSCINO-.003 and m>.08: m-=.0005
        return H+d*m,[round(float(np.linalg.norm(q-(H+d*m),axis=1).min()-CUSCINO)*100,1) for q in Q]
    AN=[]
    for Q,H,s in D[:14]:
        r_=[(sum(max(0,x) for x in poggia(Q,H,a)[1]),a) for a in range(62,100,1)]; AN.append((s,min(r_)[1]))
    c1=np.polyfit([a for a,_ in AN],[b for _,b in AN],1); print('angolo',c1.round(1))
    for i,(Q,H,s) in enumerate(D):
        c,g=poggia(Q,H,float(np.polyval(c1,s))); B[i]=A([0,*c])
        if i%3==0: print(i,'spazio tra cuscino e pelle (cm) dal centro in fuori',g)
    scrivi('hip_thrust',testa,N,T,p)
CUSCINO=.042; GH=50

def pistol_squat():
    T=4.6; N=66; f=giusu(T,1.9,.2,1.6,.3)
    TB=[(.960,-.02,2),(.837,-.062,14),(.635,-.198,29),(.46,-.255,39),(.385,-.258,42)]
    def p(i):
        s=f(i*T/N); y=.960-.575*s; z,g=[float(np.interp(-y,[-a[0] for a in TB],[a[j] for a in TB])) for j in(1,2)]
        a=4+86*s*(2-s); r=radians(a)
        alza=degrees(acos((y-.165)/.875))+14*s                                  # gamba sinistra rispetto alla verticale
        return testo({'bacino':(.034,y,z),'bacino_pitch':g,'schiena':2+9*s,'testa':-.45*g,'piedi_dx':(.075,.09,0),'piedi_pitch_dx':0,
          'anca_sx':(alza+g,2,6),'piedi_pitch_sx':10,'mani_arco':(.25-.05*s,a,.553),'gomiti':(.25,-sin(r),-cos(r)),'respiro':s,'scapole':(0,.012*s)})
    scrivi('pistol_squat',f'''# pistol squat: si scende sulla gamba destra fino in fondo, l'altra resta tesa davanti
muscoli quadricipiti glutei
muscoli_secondari femorali adduttori polpacci
durata {T}
{BASE}vivo 0.3
camera_yaw 62
camera_altezza 7
camera_centro 0 0.84 0.10
zoom 0.94
ginocchia_dx 0.10 0 1
piedi_yaw_dx 4
pugno 0.12''',N,T,p)

def discesa_gradino():
    T=4.2; N=60; H=.20; f=giusu(T,2.0,.15,1.4,.3)
    def p(i):
        s=f(i*T/N); y=H+.955-.275*s; z=-.02+.02*s
        a=4+40*s; r=radians(a)
        return testo({'bacino':(.030*(1-.3*s),y,z),'bacino_pitch':3+13*s,'schiena':1+3*s,'testa':-7*s,'piedi_dx':(.075,H+.09,0),'piedi_pitch_dx':0,
          'piedi_sx':S((-.11,H+.125,.345),(-.11,.098,.355),s),'piedi_pitch_sx':-6-10*s,'mani_arco':(.24,a,.553),'gomiti':(.25,-sin(r),-cos(r)),'respiro':s})
    scrivi('discesa_gradino',f'''# discesa lenta dal gradino: la gamba destra frena, il tallone sinistro sfiora terra e si risale
muscoli quadricipiti
muscoli_secondari glutei femorali polpacci
durata {T}
{BASE}vivo 0.3
camera_yaw 62
camera_altezza 7
camera_centro 0 1.03 0.08
zoom 0.82
ginocchia 0.08 0 1
piedi_yaw 3
pugno 0.15
# contatto voluto: piede_dx attrezzo
pezzo fermo scatola 0 {H/2} 0.03 0.32 {H/2} 0.19 0 legno''',N,T,p)

def ginocchia_sbarra():
    T=4.0; N=40; f=giusu(T,1.25,.25,1.8,.2); B=[A([0,1.115,-.02+.05*f(i*T/N)]) for i in range(N)]
    def p(i):
        s=f(i*T/N)
        return testo({'bacino':B[i],'bacino_pitch':-28*s,'schiena':22*s,'testa':-4+10*s,'mani_mondo':(.3069,2.2215,-.0244),'scapole':(.026-.012*s,0),
          'anca_dx':(4+116*s,2,14+92*s),'anca_sx':(4+116*s,2,14+92*s),'respiro':1-s})
    testa=f'''# ginocchia al petto alla sbarra: appesi a braccia tese, le ginocchia salgono e il bacino si arrotola
muscoli addominali
muscoli_secondari obliqui quadricipiti avambracci
durata {T}
gomiti_max 44
{BASE}pugno 1
camera_yaw 62
camera_altezza 5
camera_centro 0 1.27 0
zoom 0.67
{SBARRA}
piedi_pitch 30
gomiti 1 -0.8 0.1
palmo 0 0 0.5'''
    for _ in range(4):                                      # la spalla non si allontana mai dalle mani: braccia tese per tutto il gesto
        scrivi('ginocchia_sbarra',testa,N,T,p); G=esporta('ginocchia_sbarra',N)[2][:,0,0]
        for i in range(N): B[i][1:]+=(G[0]+A([0,0,-.02])*f(i*T/N)-G[i])[1:]

def sospensione_sbarra():
    T=5.0; N=50
    def p(i):
        b=.5-.5*cos(2*pi*i/N)                                 # il respiro muove spalle, torace e bacino di poco
        return testo({'bacino':(0,1.108+.010*b,-.02+.004*b),'bacino_pitch':1-b,'schiena':-b,'testa':-2-2*b,'mani_mondo':(.3055,2.2217,-.0245),'scapole':(.043-.010*b,0),
          'anca_dx':(3+b,2,10+2*b),'anca_sx':(1+2*b,2,8+2*b),'respiro':b})
    scrivi('sospensione_sbarra',f'''# sospensione alla sbarra: appesi a braccia tese, spalle attive, si respira e si tiene
muscoli avambracci
muscoli_secondari dorsali spalle trapezi
durata {T}
gomiti_max 44
{BASE}pugno 1
camera_yaw 160
camera_altezza 7
camera_centro 0 1.24 0
zoom 0.7
{SBARRA}
piedi_pitch 40
gomiti 1 -0.8 0.1
palmo 0 0 0.5''',N,T,p)

TUTTI=[polpacci_una_gamba,punte_al_muro,nordic_curl,copenhagen_plank,lat_elastico,trazioni_negative,hip_thrust,pistol_squat,discesa_gradino,ginocchia_sbarra,sospensione_sbarra]
if __name__=='__main__':
    for g in TUTTI:
        if len(sys.argv)<2 or g.__name__ in sys.argv[1:]: g()
