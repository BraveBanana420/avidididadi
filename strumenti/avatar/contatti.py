#!/usr/bin/env python3
"""Controlla i contatti sulla figura vera, fotogramma per fotogramma, prima di fare i video.
uso: python3 contatti.py [nome ...]      senza nomi: tutti gli esercizi; esce con 1 se trova problemi
Per mani e piedi segnala: si staccano di poco da dove erano appoggiati (pavimento, panca, sbarra),
scivolano, restano sospesi a un soffio da qualcosa, entrano nel pavimento, nel corpo o in un attrezzo, e i gomiti troppo in fuori.
Serve scipy. Se un avviso e' voluto (per esempio braccia incrociate), nel file dell'esercizio si scrive
  # contatto voluto: mano_dx corpo
"""
import os, pathlib, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from scipy.spatial import cKDTree
QUI = pathlib.Path(__file__).resolve().parent
FPS = 12
ENTRA, SOSPESO, STACCA, SCIVOLA = .015, (.009, .035), .010, .008   # metri; SCIVOLA e' per fotogramma

GOMITO = 50   # gradi: il gomito piegato va in basso o indietro, in fuori al massimo di 45 (piu' un po' di margine)
BRACCIA, GAMBE = {}, {}   # spalla, gomito, polso; anca, ginocchio, caviglia
def leggi(nome):
    def fig(cosa, n=1):
        return subprocess.run([QUI/'figura', QUI/'esercizi'/f'{nome}.txt', '8', '8', '25', '-1', 'manichino'], check=True, stdout=subprocess.PIPE,
                              stderr=subprocess.DEVNULL, env={**os.environ, 'ESPORTA': cosa, 'ISTANTI': str(n)}).stdout
    durata = float(fig('dati').split()[0]); n = max(12, round(durata*FPS))
    b = fig('geometria', n); nt = int(np.frombuffer(b[4:8], np.int32)[0])
    P = np.frombuffer(b[8+nt*36:], np.float32).reshape(n, nt, 3, 3).astype(float)
    righe = [tuple(map(int, r.split())) for r in fig('parti').decode().split('\n') if r]
    tri = {}
    for (i, da), (_, a) in zip(righe, righe[1:]):
        if a > da: tri.setdefault(i, []).append(np.arange(da, a))
    a = np.array(fig('braccia', n).split(), float).reshape(n, 4, 3, 3); BRACCIA[nome], GAMBE[nome] = a[:, :2], a[:, 2:]
    return durata, P, {i: np.concatenate(v) for i, v in tri.items()}

def distanza(p, T):
    """distanza con segno (negativa = dentro) di ogni punto p (n,3) dai suoi triangoli T (n,k,3,3): conta il piu' vicino"""
    a, b, c = T[..., 0, :], T[..., 1, :], T[..., 2, :]
    n = np.cross(b-a, c-a); ln = np.linalg.norm(n, axis=-1); n = n/np.maximum(ln, 1e-12)[..., None]
    h = ((p[:, None]-a)*n).sum(-1); q = p[:, None]-h[..., None]*n
    dentro = ln > 1e-10; d2 = np.full(h.shape, np.inf)
    for u, w in ((a, b), (b, c), (c, a)):
        e = w-u; s = q-u; dentro = dentro & ((np.cross(e, s)*n).sum(-1) >= -1e-12)
        t = np.clip((s*e).sum(-1)/np.maximum((e*e).sum(-1), 1e-12), 0, 1)
        d2 = np.minimum(d2, ((p[:, None]-(u+t[..., None]*e))**2).sum(-1))
    d2 = np.where(dentro, h*h, d2); k = d2.argmin(1); r = np.arange(len(p)); d = np.sqrt(d2[r, k]); h = h[r, k]
    return np.where((h < 0) & (-h > .7*d) & (d < .11), -d, d)   # dentro solo se sta dietro la faccia, non oltre il suo bordo; piu' fondo di un arto e' il retro di un'estremita' aperta

LONTANO = .15   # oltre questa distanza non interessa quanto
def vicini(p, T, k=10):
    """distanza dai triangoli piu' vicini. Quelli lunghi (panche, muri, sbarre) si guardano tutti, ma solo per i punti li' intorno"""
    out = np.full(len(p), LONTANO); lo, hi = T.min(1), T.max(1); lunghi = (hi-lo).max(1) > .05; C = T[~lunghi]
    if len(C):
        k = min(k, len(C)); d, i = cKDTree(C.mean(1)).query(p, k=k, distance_upper_bound=LONTANO); q = np.isfinite(d.reshape(len(p), -1)).all(1)
        if q.any(): out[q] = distanza(p[q], C[i.reshape(len(p), -1)[q]])
    if lunghi.any():
        G, lo, hi = T[lunghi], lo[lunghi], hi[lunghi]
        ip, it = np.nonzero(((p[:, None] > lo-.06) & (p[:, None] < hi+.06)).all(-1))
        if len(ip):
            x = distanza(p[ip], G[it][:, None]); o = np.lexsort((np.abs(x), ip)); primi = o[np.r_[True, np.diff(ip[o]) > 0]]
            meglio = np.abs(x[primi]) < np.abs(out[ip[primi]]); out[ip[primi][meglio]] = x[primi][meglio]
    return out

def tratti(m):
    """tratti consecutivi di True, come (inizio, fine)"""
    i = np.flatnonzero(np.diff(np.r_[0, m.astype(int), 0])); return list(zip(i[::2], i[1::2]))

def controlla(nome):
    testo = (QUI/'esercizi'/f'{nome}.txt').read_text(); durata, P, tri = leggi(nome); n = len(P); s = durata/n
    voluti = {tuple(r.split()) for r in re.findall(r'^# contatto voluto: (.+)$', testo, re.M)}
    pezzi = [r.split() for r in re.findall(r'^pezzo .+$', testo, re.M)]; out = []
    fermi = [100+i for i, z in enumerate(pezzi) if z[1] == 'fermo' and 100+i in tri]
    in_mano = [i for i in tri if i >= 99 and i not in fermi]
    corpo = {0: 'busto', 30: 'gamba_dx', 31: 'gamba_sx'}
    def nota(chi, cosa, testo, quando):
        if (chi, cosa) not in voluti: out.append(f'{chi} {testo} a {quando*s:.2f} s')
    parti = [(20, 'mano_dx'), (21, 'mano_sx'), (40, 'piede_dx'), (41, 'piede_sx')]
    for i, chi in parti:
        V = P[:, tri[i]].reshape(n, -1, 3); V = V[:, ::3]
        moto = np.r_[np.linalg.norm(np.diff(V, axis=0), axis=2).mean(1), 0]; moto[-1] = np.linalg.norm(V[0]-V[-1], axis=1).mean()
        # superfici: distanza minima e quanto entra, a ogni istante
        sup = {'pavimento': (V[:, :, 1].min(1), V[:, :, 1].min(1), np.sort(V[:, :, 1], 1)[:, V.shape[1]//8] if i < 40 else V[:, :, 1].min(1))}   # il piede puo' stare sulla punta, la mano no
        gruppi = {}
        if fermi: gruppi['attrezzo'] = np.concatenate([tri[f] for f in fermi])
        lato = i % 10
        for j, nn in corpo.items():
            if i >= 40 and j == 30+lato: continue     # la sua gamba
            gruppi[nn] = tri[j]
        if i < 40:
            k = tri[11-lato]; gruppi['altro_braccio'] = k[:len(k)*11//20]; gruppi['altra_mano'] = tri[21-lato]   # il braccio fino al gomito
            gruppi['piedi'] = np.concatenate([tri[40], tri[41]])
        for g, idx in gruppi.items():
            dd = [vicini(V[f, ::2], P[f, idx]) for f in range(n)]
            sup[g] = (np.array([d.min() for d in dd]), np.array([np.sort(d)[len(d)//25] for d in dd]), np.array([np.sort(d)[len(d)//8 if i < 40 else 0] for d in dd]))   # 4% dei punti: non basta uno solo
        tocca_altro = np.zeros(n, bool)
        for g, (_, _, d) in sup.items(): tocca_altro |= d < SOSPESO[0]
        impugna = i < 40 and any(z[1] in ('mani', 'mano_dx', 'mano_sx', 'tra_mani', 'presa') for z in pezzi)
        for g, (d, fondo, area) in sup.items():
            f = int(fondo.argmin())
            lim = .008 if g == 'pavimento' else .030 if g == 'attrezzo' else .012 if g in ('altra_mano', 'altro_braccio') else ENTRA
            if fondo[f] < -lim and not (g == 'altra_mano' and impugna): nota(chi, g, f'entra di {-fondo[f]*100:.1f} cm: {g}', f)
            su = d < .008
            if su.mean() > .5 and not su.all() and g in ('pavimento', 'attrezzo'):
                for a, b in tratti(~su):
                    m = a+int(d[a:b].argmax())
                    if STACCA < d[m] < .06: nota(chi, g, f'si stacca di {d[m]*100:.1f} cm: {g}', m)
            sosp = (area > SOSPESO[0]) & (area < SOSPESO[1]) & (moto < .004) & ~tocca_altro & (g != 'altra_mano')
            for a, b in tratti(sosp):
                if (b-a)*s >= .6: nota(chi, g, f'resta sospesa a {area[a:b].mean()*100:.1f} cm: {g}', a); break
        W = P[:, tri[i]].reshape(n, -1, 3); peggio = (0, 0)
        for f in range(n):
            g = (f+1) % n; m = (W[f, :, 1] < .006) & (W[g, :, 1] < .006)
            if m.sum() > 5:
                v = np.median(np.linalg.norm(W[g][m][:, [0, 2]]-W[f][m][:, [0, 2]], axis=1)); peggio = max(peggio, (v, f))
        if peggio[0] > SCIVOLA: nota(chi, 'scivola', f'scivola di {peggio[0]*100:.1f} cm per fotogramma sul pavimento', peggio[1])
    giu = P[:, tri[0]][..., 1].min((1, 2)); f = int(giu.argmin())
    if giu[f] < -.010: nota('busto', 'pavimento', f'entra di {-giu[f]*100:.1f} cm: pavimento', f)
    # gomiti: quanto va in fuori il gomito rispetto alla linea tra spalla e polso
    B = BRACCIA[nome]; lato = B[:, 0, 0]-B[:, 1, 0]; lato /= np.linalg.norm(lato, axis=1)[:, None]
    for i, chi in ((0, 'gomito_dx'), (1, 'gomito_sx')):
        sp, go, po = B[:, i, 0], B[:, i, 1], B[:, i, 2]; u = (po-sp)/np.linalg.norm(po-sp, axis=1)[:, None]
        fuori = (go-sp)-((go-sp)*u).sum(1)[:, None]*u; largo = np.linalg.norm(fuori, axis=1)
        x = (fuori*lato).sum(1)*(1-2*i)/np.maximum(largo, 1e-6); ang = np.degrees(np.arcsin(np.clip(x, -1, 1)))*(largo > .05)
        f = int(ang.argmax())
        if ang[f] > GOMITO: nota(chi, 'fuori', f'troppo in fuori ({ang[f]:.0f} gradi, massimo 45)', f)
    # avambracci e stinchi contro il resto, corpo dentro panche e muri
    for i, chi in ((10, 'avambraccio_dx'), (11, 'avambraccio_sx'), (30, 'stinco_dx'), (31, 'stinco_sx')):
        T = P[:, tri[i][len(tri[i])*11//20:]].reshape(n, -1, 3)[:, ::3]   # la maglia va dalla spalla (o dall'anca) in giu'
        tutta = np.sort(P[:, tri[i]].reshape(n, -1, 3)[:, :, 1], 1)[:, 5]; f = int(tutta.argmin())   # braccio o gamba interi
        if tutta[f] < -.012: nota(chi.replace('avambraccio', 'braccio').replace('stinco', 'gamba'), 'pavimento', f'entra di {-tutta[f]*100:.1f} cm: pavimento', f)
        for j, g in corpo.items():
            if j == i: continue
            k = [np.sort(vicini(T[f, ::2], P[f, tri[j]]))[2] for f in range(0, n, 2)]
            f = int(np.argmin(k))
            if k[f] < -.025: nota(chi, g, f'entra di {-k[f]*100:.1f} cm: {g}', 2*f)
    if fermi:
        idx = np.concatenate([tri[f] for f in fermi]); co = np.concatenate([tri[j] for j in tri if j < 40])
        k = []
        for f in range(0, n, 3):
            B = P[f, co].reshape(-1, 3)[::3]; d, _ = cKDTree(P[f, idx].reshape(-1, 3)).query(B); q = P[f, idx]
            lo, hi = q.min((0, 1))-.02, q.max((0, 1))+.02; B = B[((B > lo) & (B < hi)).all(1)]
            k.append(np.sort(vicini(B, q))[:4][-1] if len(B) > 4 else 1)
        f = int(np.argmin(k))
        if k[f] < -.045: nota('corpo', 'attrezzo', f'entra di {-k[f]*100:.1f} cm: attrezzo', 3*f)
    return out

if __name__ == '__main__':
    subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-w', '-o', QUI/'figura', QUI/'figura.c', '-lm'], check=True)
    nomi = sys.argv[1:] or sorted(f.stem for f in (QUI/'esercizi').glob('*.txt')); male = 0
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(max(1, (os.cpu_count() or 2)-1)) as p:
        for nome, o in zip(nomi, p.map(controlla, nomi)):
            male += bool(o); print(f'{nome}: ' + ('ok' if not o else '; '.join(o)), flush=True)
    sys.exit(bool(male))
