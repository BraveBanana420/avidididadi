"""Confronta due simulazioni del piano, prima e dopo una modifica.
  flutter test tool/simula_utenti_test.dart --dart-define=SETTIMANE=26 > prima.txt   (poi lo stesso dopo la modifica, in dopo.txt)
  python3 tool/confronta_simulazioni.py prima.txt dopo.txt
Per ogni persona: esercizi diversi, % troppo difficili, % troppo facili, quante volte torna la stessa seduta.
"""
import re,sys
def L(f):
    d={};n=None
    for r in open(f):
        if r.startswith('## '): n=r[3:60].strip()
        m=re.search(r'esercizi diversi (\d+).*difficili (\d+)%.*facili (\d+)%.*massimo (\d+)',r)
        if m and n: d[n]=list(map(int,m.groups()))
    return d
a,b=L(sys.argv[1]),L(sys.argv[2]); print('diversi, difficili, facili, stessa seduta')
for n in b: print(n[:40].ljust(42),a.get(n),b[n],'' if a.get(n)!=b[n] else '=')
