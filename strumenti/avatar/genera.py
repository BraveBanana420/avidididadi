#!/usr/bin/env python3
"""Genera le animazioni WebP degli esercizi.
uso: python3 genera.py [--stile STILE] [nome ...]     senza nomi: tutti gli esercizi
     python3 genera.py --prova nome [--stile STILE]    foglio PNG con 8 fotogrammi, per controllare in fretta
     python3 genera.py --verifica [nome ...]           controlla collisioni, pavimento e scatti
stili: anatomico (pelle color carne, predefinito), manichino (pelle grigia), muscoli (mappa con i muscoli che lavorano in rosso), lowpoly, tutti
per ogni esercizio escono: webp/nome_stile.webp (inquadratura fissa) e i dati per la vista 3D da girare a mano (3d/dati, 3d/pelle).
--senza-3d li salta; --giro aggiunge nome_stile_giro.webp, con la camera che gira da sola di 360 gradi"""
import base64, gzip, io, json, os, re, subprocess, sys, pathlib
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
QUI = pathlib.Path(__file__).resolve().parent
L, A, FPS, QUALITA = 1728, 864, 25, 75
WEBP = (1440, 720)   # nitide a tutta larghezza anche sugli schermi Quad HD; si disegna piu' grande e si riduce: bordi piu' puliti
GIRO_SECONDI, GIRO_QUALITA = 8, 70   # durata indicativa del giro: si arrotonda a ripetizioni intere
STILI = ('anatomico', 'manichino', 'muscoli', 'lowpoly')
subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-w', '-o', QUI/'figura', QUI/'figura.c', '-lm'], check=True)
(QUI/'webp').mkdir(exist_ok=True)
arg = sys.argv[1:]
giri = (False, True) if '--giro' in arg else (False,)
tre_d = '--senza-3d' not in arg
arg = [a for a in arg if a not in ('--giro', '--senza-3d')]
stile = 'anatomico'
if '--stile' in arg:
    i = arg.index('--stile'); stile = arg[i+1]; del arg[i:i+2]
stili = STILI if stile == 'tutti' else (stile,)
if any(s not in STILI for s in stili): sys.exit(f'stile sconosciuto: {stile}. Scegli tra {", ".join(STILI)}, tutti')

def elenco(nomi): return nomi or sorted(p.stem for p in (QUI/'esercizi').glob('*.txt'))

def ripetizioni(nome):
    durata = float(re.search(r'^durata\s+([\d.]+)', (QUI/'esercizi'/f'{nome}.txt').read_text(), re.M)[1])
    return max(1, round(GIRO_SECONDI/durata))

def disegna(nome, st, l=L, a=A, fps=FPS, giro=False):
    b = subprocess.run([QUI/'figura', QUI/'esercizi'/f'{nome}.txt', str(l), str(a), str(fps), '-1', st] + ([str(ripetizioni(nome))] if giro else []),
                       check=True, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL).stdout
    k = l*a*3
    return [Image.frombytes('RGB', (l, a), b[i:i+k]) for i in range(0, len(b), k)]

def animazione(x):
    nome, st, giro = x
    fr = [f.resize(WEBP, Image.LANCZOS) for f in disegna(nome, st, giro=giro)]
    f = QUI/'webp'/f"{nome}_{st}{'_giro' if giro else ''}.webp"
    fr[0].save(f, save_all=True, append_images=fr[1:], duration=round(1000/FPS), loop=0, quality=GIRO_QUALITA if giro else QUALITA, method=4)
    return f'{f.name}: {len(fr)} fotogrammi, {f.stat().st_size//1024} KB'

# ---------- vista 3D: i file sono .js con i dati in base64, cosi' si aprono anche da file locale (WebView) senza server
ISTANTI_AL_SECONDO, LATO_PELLE, PRECISIONE = 12, 512, .0002
def esporta(nome, cosa, st='manichino', istanti=1, lato=8):
    return subprocess.run([QUI/'figura', QUI/'esercizi'/f'{nome}.txt', '8', str(lato), '25', '-1', st], check=True, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, env={**os.environ, 'ESPORTA': cosa, 'ISTANTI': str(istanti)}).stdout

def scrivi_js(f, chiave, dati, tipo):
    f.parent.mkdir(parents=True, exist_ok=True)
    f.write_text(f'(window.AVATAR3D=window.AVATAR3D||{{}})["{chiave}"]="{tipo}{base64.b64encode(dati).decode()}";\n')
    return f'{f.relative_to(QUI)}: {f.stat().st_size//1024} KB'

def dati3d(nome):
    durata, zoom, yaw, alt, cx, cy, cz = map(float, esporta(nome, 'dati').split())
    veloce = re.search(r'^elastico 0\s*$', (QUI/'esercizi'/f'{nome}.txt').read_text(), re.M)   # salti e scambi: serve ogni fotogramma
    n = max(8, round(durata*(FPS if veloce else ISTANTI_AL_SECONDO))); b = esporta(nome, 'geometria', istanti=n)
    nt = int(np.frombuffer(b[4:8], np.int32)[0]); o = 8 + nt*36
    testa = np.frombuffer(b[8:o], np.float32).reshape(nt, 9)
    uv = testa[:, :6].reshape(-1, 2); col = np.repeat(np.clip(testa[:, 6:], 0, 1)**(1/2.2), 3, 0)
    q = np.round(np.frombuffer(b[o:], np.float32).reshape(n, nt*3, 3)*8000).astype(np.int16).transpose(1, 0, 2)
    pos, primo, ip = np.unique(q.reshape(nt*3, -1), axis=0, return_index=True, return_inverse=True); ip = ip.reshape(-1)      # punti, uguali in ogni istante
    ordine = np.argsort(primo); pos = pos[ordine]; ip = np.argsort(ordine)[ip]      # vicini nella figura = vicini nel file: si comprime meglio
    chiave = np.column_stack([ip, np.round(uv*32767).astype(np.int64), np.round(col*255).astype(np.int64)])
    ver, iv = np.unique(chiave, axis=0, return_inverse=True); iv = iv.reshape(-1).astype(np.uint16)  # vertici, con colore e coordinate
    assert len(ver) < 65536
    tr = iv.reshape(-1, 3); tp = ip.reshape(-1, 3); buoni = (tp[:, 0] != tp[:, 1]) & (tp[:, 1] != tp[:, 2]) & (tp[:, 0] != tp[:, 2]); tr = tr[buoni]
    # movimento = somma di poche deformazioni (SVD), abbastanza da restare sotto il millimetro
    p = pos.reshape(-1, n, 3).transpose(0, 2, 1).reshape(-1, n)/8000.0
    U, S, W = np.linalg.svd(p, full_matrices=False); passo = PRECISIONE*np.sqrt(n)
    for m in range(4, n+1):
        c = np.round(U[:, :m]*S[:m]/passo); err = np.abs(c*passo @ W[:m] - p).max()
        if err < .0008: break
    d = np.diff(c.reshape(-1, 3, m), axis=0, prepend=0).transpose(2, 1, 0); assert np.abs(d).max() < 32768
    d = np.ascontiguousarray(d.astype('<i2')).view(np.uint8).reshape(-1, 2)
    corpo = [W[:m].astype('<f4').tobytes(), d[:, 0].tobytes(), d[:, 1].tobytes(), ver[:, 0].astype('<u2').tobytes(), ver[:, 1:3].astype('<u2').tobytes(), ver[:, 3:].astype(np.uint8).tobytes(), tr.astype('<u2').tobytes()]
    capo = json.dumps(dict(durata=durata, zoom=zoom, yaw=yaw, altezza=alt, centro=[cx, cy, cz], istanti=n, modi=m, passo=float(passo), errore_mm=round(float(err)*1000, 2), punti=len(pos), vertici=len(ver), triangoli=len(tr))).encode()
    return scrivi_js(QUI/'3d'/'dati'/f'{nome}.js', nome, gzip.compress(len(capo:=capo + b' '*(-len(capo) % 4)).to_bytes(4, 'little') + capo + b''.join(corpo), 9, mtime=0), '')

def pelle3d(nome, st):
    k = LATO_PELLE*2; im = Image.frombytes('RGB', (k*4, k*2), esporta(nome, 'atlante', st, lato=k)).resize((k*2, k), Image.LANCZOS)
    f = io.BytesIO(); im.quantize(64, dither=0).save(f, 'PNG', optimize=True)
    n = f'{nome}_muscoli' if st == 'muscoli' else st
    return scrivi_js(QUI/'3d'/'pelle'/f'{n}.js', 'pelle_'+n, f.getvalue(), 'data:image/png;base64,')

if arg[:1] == ['--prova']:
    nome = arg[1]
    fr = disegna(nome, stili[0], 480, 240)
    foglio = Image.new('RGB', (1920, 480))
    for i in range(8): foglio.paste(fr[i*len(fr)//8], (480*(i % 4), 240*(i//4)))
    foglio.save(QUI/f'prova_{nome}.png'); print(f'prova_{nome}.png')
elif arg[:1] == ['--verifica']:
    for n in elenco(arg[1:]):
        print(n, flush=True); subprocess.run([QUI/'figura', QUI/'esercizi'/f'{n}.txt', 'verifica'])
else:
    with ThreadPoolExecutor(os.cpu_count() or 2) as ex:
        for r in ex.map(animazione, [(n, s, g) for n in elenco(arg) for s in stili for g in giri]): print(r, flush=True)
    if tre_d:
        # niente 3D con attrezzi e macchine: li' la posizione e' obbligata e girarla non serve
        testo = {n: (QUI/'esercizi'/f'{n}.txt').read_text() for n in elenco(arg)}
        # 'tre_d si' lo rimette dove l'attrezzo e' solo un appoggio (sedia, rialzo, muro)
        nomi = [n for n, t in testo.items() if re.search(r'^tre_d si', t, re.M) or not re.search(r'^(pezzo|attrezzo)\s', t, re.M)]
        for n in nomi:
            print(dati3d(n), flush=True)
            if 'muscoli' in stili: print(pelle3d(n, 'muscoli'), flush=True)
        for s in stili:
            if nomi and s in ('anatomico', 'manichino'): print(pelle3d(nomi[0], s), flush=True)
