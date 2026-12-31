"""Misura la figura vera, istante per istante: quello che contatti.py non controlla (arti distesi, ginocchia e schiena a terra, scatti).
uso: python3 aiuti/misure.py NOME [istanti]
"""
import re, sys
from pose import *
if len(sys.argv)<2: sys.exit(__doc__)
n=sys.argv[1]; N=int(sys.argv[2]) if len(sys.argv)>2 else 24
T=float(re.search(r'(?m)^durata (\S+)',(K/'esercizi'/f'{n}.txt').read_text())[1]); P,t,G=esporta(n,N)
print('angoli in gradi (180 = disteso), altezza da terra del punto piu\' basso in cm; destra e sinistra')
print('tempo |  gomiti  | ginocchia |   mani    |   gambe   |   piedi   | busto')
for i in range(N):
    h=lambda q:P[i][t[q]][...,1].min()*100
    print(f'{i*T/N:5.2f} | {an(*G[i][0]):3.0f}  {an(*G[i][1]):3.0f} | {an(*G[i][2]):3.0f}   {an(*G[i][3]):3.0f} | '+' | '.join(f'{h(a):4.1f} {h(a+1):4.1f}' for a in(20,30,40))+f' | {h(0):4.1f}')
M=max(24,round(T*50)); P,t,G=esporta(n,M); C=G.reshape(M,12,3)*100
a=np.linalg.norm(np.roll(C,-1,0)-2*C+np.roll(C,1,0),axis=2)*(M/T/50)**2
print('\ncambio di velocita\' piu\' brusco (cm, a 50 istanti al secondo). Fluido: spalle e gomiti sotto 0.3; oltre, guarda quel momento')
for j,x in enumerate(f'{p} {l}' for l1 in(('spalla','gomito','polso'),('anca','ginocchio','caviglia')) for l in('dx','sx') for p in l1): print(f'  {x:13} {a[:,j].max():.2f} a {a[:,j].argmax()*T/M:.2f} s')
print('\ndistanza minima tra le parti (cm, negativa = dentro; 15 = lontane)')
for x,q,r in(('mano dx - gamba dx',20,30),('mano sx - gamba sx',21,31),('gamba dx - braccio dx',30,10),('gamba sx - braccio sx',31,11),('mano dx - mano sx',20,21)):
    d=[float(np.sort(CC.vicini(P[i][t[q]].reshape(-1,3)[::4],P[i][t[r]]))[3])*100 for i in range(0,M,max(1,M//16))]; print(f'  {x:22} {min(d):.1f}')
