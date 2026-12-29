#!/usr/bin/env python3
"""Genera i video MP4 degli esercizi.
uso: python3 genera.py [--stile STILE] [nome ...]     senza nomi: tutti gli esercizi
     python3 genera.py --prova nome [--stile STILE]    foglio PNG con 8 fotogrammi, per controllare in fretta
     python3 genera.py --verifica [nome ...]           controlla collisioni, pavimento e scatti, poi i contatti (contatti.py)
Prima dei video i contatti degli esercizi nominati si controllano da soli: se qualcosa non torna ci si ferma. --lo-stesso salta il controllo
stili: anatomico (pelle color carne, predefinito), manichino (pelle grigia), muscoli (mappa con i muscoli che lavorano in rosso), lowpoly, tutti
per ogni esercizio escono: video/nome_stile.mp4 (inquadratura fissa), video/nome_stile.webp (il primo fotogramma, fermo) e i dati per la vista 3D da girare a mano (3d/dati, 3d/pelle).
I video, tranne lowpoly, si disegnano con il visore 3D (3d/avatar3d.js) dentro Chromium: luci da studio, ombre morbide, riflesso sul pavimento.
--senza-3d salta i dati della vista 3D; --giro aggiunge webp/nome_stile_giro.webp, con la camera che gira da sola di 360 gradi
Serve ffmpeg con libx264 (oppure il percorso nella variabile FFMPEG)."""
import base64, gzip, io, json, os, queue, re, shutil, subprocess, sys, pathlib, tempfile, threading
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
QUI = pathlib.Path(__file__).resolve().parent
L, A, FPS, QUALITA = 1728, 864, 25, 20   # QUALITA: crf di H.264, piu' basso = piu' bello e piu' pesante
MISURA = (1440, 720)   # nitide a tutta larghezza anche sugli schermi Quad HD; si disegna piu' grande e si riduce: bordi piu' puliti
GIRO_SECONDI, GIRO_QUALITA = 8, 70   # durata indicativa del giro: si arrotonda a ripetizioni intere
STILI = ('anatomico', 'manichino', 'muscoli', 'lowpoly')
subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-w', '-o', QUI/'figura', QUI/'figura.c', '-lm'], check=True)
(QUI/'video').mkdir(exist_ok=True)
arg = sys.argv[1:]
giri = (False, True) if '--giro' in arg else (False,)
tre_d = '--senza-3d' not in arg
lo_stesso = '--lo-stesso' in arg
arg = [a for a in arg if a not in ('--giro', '--senza-3d', '--lo-stesso')]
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

def video(nome, st, fr):
    """H.264, che ogni Android sa leggere: pesa circa un terzo della WebP animata. Accanto, il primo fotogramma fermo."""
    f = QUI/'video'/f'{nome}_{st}.mp4'; tmp = f.with_suffix('.tmp.mp4')
    subprocess.run([os.environ.get('FFMPEG', 'ffmpeg'), '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', '%dx%d' % fr[0].size, '-r', str(FPS), '-i', '-',
                    '-vf', 'scale=out_color_matrix=bt709:out_range=tv', '-c:v', 'libx264', '-profile:v', 'high', '-crf', str(QUALITA), '-preset', 'slow', '-pix_fmt', 'yuv420p',
                    '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-color_range', 'tv', '-movflags', '+faststart', '-map_metadata', '-1', '-an', tmp],
                   input=b''.join(x.tobytes() for x in fr), check=True)
    fr[0].save(f.with_suffix('.webp'), quality=80, method=6)
    tmp.replace(f)   # alla fine: un video a meta' non resta mai
    return f'{f.name}: {len(fr)} fotogrammi, {f.stat().st_size//1024} KB'

def giro_webp(nome, st):
    fr = [f.resize(MISURA, Image.LANCZOS) for f in disegna(nome, st, giro=True)]
    (QUI/'webp').mkdir(exist_ok=True); f = QUI/'webp'/f'{nome}_{st}_giro.webp'
    fr[0].save(f, save_all=True, append_images=fr[1:], duration=round(1000/FPS), loop=0, quality=GIRO_QUALITA, method=4)
    return f'{f.name}: {len(fr)} fotogrammi, {f.stat().st_size//1024} KB'

# ---------- vista 3D: i file sono .js con i dati in base64, cosi' si aprono anche da file locale (WebView) senza server
ISTANTI_AL_SECONDO, LATO_PELLE, PRECISIONE = 12, 512, .0002
def esporta(nome, cosa, st='manichino', istanti=1, lato=8):
    return subprocess.run([QUI/'figura', QUI/'esercizi'/f'{nome}.txt', '8', str(lato), '25', '-1', st], check=True, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, env={**os.environ, 'ESPORTA': cosa, 'ISTANTI': str(istanti)}).stdout

def scrivi_js(f, chiave, dati, tipo, dove=QUI):
    f = dove/f
    f.parent.mkdir(parents=True, exist_ok=True)
    f.write_text(f'(window.AVATAR3D=window.AVATAR3D||{{}})["{chiave}"]="{tipo}{base64.b64encode(dati).decode()}";\n')
    return f'{f.relative_to(dove)}: {f.stat().st_size//1024} KB'

def dati3d(nome, dove=QUI, istanti=None):
    durata, zoom, yaw, alt, cx, cy, cz = map(float, esporta(nome, 'dati').split())
    veloce = re.search(r'^elastico 0\s*$', (QUI/'esercizi'/f'{nome}.txt').read_text(), re.M)   # salti e scambi: serve ogni fotogramma
    n = istanti or max(8, round(durata*(FPS if veloce else ISTANTI_AL_SECONDO))); b = esporta(nome, 'geometria', istanti=n)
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
    if istanti:   # per i video: tutti i fotogrammi cosi' come sono, senza comprimere
        m, passo, W = n, .0001, np.eye(n, dtype=np.float32); c = np.round(p/passo); err = passo/2
    else:
        U, S, W = np.linalg.svd(p, full_matrices=False); passo = PRECISIONE*np.sqrt(n)
        for m in range(4, n+1):
            c = np.round(U[:, :m]*S[:m]/passo); err = np.abs(c*passo @ W[:m] - p).max()
            if err < .0008: break
    d = np.diff(c.reshape(-1, 3, m), axis=0, prepend=0).transpose(2, 1, 0); assert np.abs(d).max() < 32768
    d = np.ascontiguousarray(d.astype('<i2')).view(np.uint8).reshape(-1, 2)
    corpo = [W[:m].astype('<f4').tobytes(), d[:, 0].tobytes(), d[:, 1].tobytes(), ver[:, 0].astype('<u2').tobytes(), ver[:, 1:3].astype('<u2').tobytes(), ver[:, 3:].astype(np.uint8).tobytes(), tr.astype('<u2').tobytes()]
    capo = json.dumps(dict(durata=durata, zoom=zoom, yaw=yaw, altezza=alt, centro=[cx, cy, cz], istanti=n, modi=m, passo=float(passo), errore_mm=round(float(err)*1000, 2), punti=len(pos), vertici=len(ver), triangoli=len(tr))).encode()
    return scrivi_js(pathlib.Path('3d')/'dati'/f'{nome}.js', nome, gzip.compress(len(capo:=capo + b' '*(-len(capo) % 4)).to_bytes(4, 'little') + capo + b''.join(corpo), 1 if istanti else 9, mtime=0), '', dove)

def pelle3d(nome, st, dove=QUI):
    k = LATO_PELLE*2; im = Image.frombytes('RGB', (k*4, k*2), esporta(nome, 'atlante', st, lato=k)).resize((k*2, k), Image.LANCZOS)
    f = io.BytesIO(); im.quantize(64, dither=0).save(f, 'PNG', optimize=True)
    n = f'{nome}_muscoli' if st == 'muscoli' else st
    return scrivi_js(pathlib.Path('3d')/'pelle'/f'{n}.js', 'pelle_'+n, f.getvalue(), 'data:image/png;base64,', dove)

# ---------- video: li disegna il visore 3D dentro Chromium, un fotogramma alla volta, con la qualita' "foto"
PAGINA = """<!DOCTYPE html><meta charset=utf-8><canvas id=c></canvas><script src="avatar3d.js"></script><script>
(async()=>{ const manda=(u,b)=>fetch(u,{method:'POST',body:b}); for(;;){ const l=await (await fetch('/lavoro')).json(); if(!l) break;
  try{ const c=document.createElement('canvas'); c.style.cssText=`display:block;width:${l.l}px;height:${l.a}px`; document.getElementById('c').replaceWith(c); c.id='c';
    const v=await apriAvatar3D(c,{nome:l.nome,stile:l.stile,base:l.base,foto:true}); for(const i of l.quali) await manda(`/f/${l.id}`,v.fotogramma(v.durata*i/l.n)); v.chiudi(); await manda(`/fine/${l.id}`,''); }
  catch(e){ await manda(`/errore/${l.id}`,String(e.stack||e)); } } })()</script>"""

def chromium():
    for c in (os.environ.get('CHROMIUM'), '/opt/pw-browsers/chromium', 'chromium', 'chromium-browser', 'google-chrome'):
        if c and shutil.which(c): return shutil.which(c)
    sys.exit('serve Chromium o Chrome: metti il percorso nella variabile CHROMIUM')

def fotografa(lavori, finito, misura=MISURA):
    """lavori: [(nome, stile)] oppure [(nome, stile, quanti fotogrammi)]. Chiama finito(nome, stile, immagini) in un altro filo."""
    errori, coda, aperti, posto = [], queue.Queue(), {}, threading.Semaphore((os.cpu_count() or 2) + 3)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp, ThreadPoolExecutor(2) as pool:
        tmp = pathlib.Path(tmp); fatti = []; fermi = []
        def prepara():
            for i, (nome, st, *quanti) in enumerate(lavori):
                posto.acquire()   # pochi esercizi alla volta in memoria
                try:
                    n = round(float(esporta(nome, 'dati').split()[0])*FPS); dove = tmp/str(i)
                    dati3d(nome, dove, n); pelle3d(nome, st, dove)
                    q = [k*n//quanti[0] for k in range(quanti[0])] if quanti else list(range(n))
                    aperti[str(i)] = (nome, st, [], dove); coda.put(dict(id=str(i), nome=nome, stile=st, base=f'/{i}/3d/', n=n, quali=q, l=misura[0], a=misura[1]))
                except Exception as e: errori.append(f'{nome}: {e}'); posto.release()
            coda.put(None)
        def chiudi(i):
            nome, st, fr, dove = aperti.pop(i)
            try: finito(nome, st, [Image.frombuffer('RGBA', misura, b).transpose(Image.FLIP_TOP_BOTTOM).convert('RGB') for b in fr])
            except Exception as e: errori.append(f'{nome}: {e}')
            finally: shutil.rmtree(dove); posto.release()
        class Risposte(SimpleHTTPRequestHandler):
            def log_message(self, *a): pass
            def rispondi(self, b=b'', tipo='text/html'):
                self.send_response(200); self.send_header('Content-Type', tipo); self.send_header('Content-Length', str(len(b))); self.end_headers(); self.wfile.write(b)
            def do_GET(self):
                if self.path == '/': return self.rispondi(PAGINA.encode())
                if self.path == '/lavoro':
                    l = coda.get(); self.rispondi(json.dumps(l).encode(), 'application/json')
                    if l is None:   # finito: lo devono sapere anche gli altri
                        coda.put(None); fermi.append(1)
                        if len(fermi) == len(browser): threading.Thread(target=server.shutdown).start()
                    return
                if self.path == '/avatar3d.js': return self.rispondi((QUI/'3d'/'avatar3d.js').read_bytes(), 'text/javascript')
                return super().do_GET()
            def do_POST(self):
                b = self.rfile.read(int(self.headers['Content-Length'])); _, cosa, i = self.path.split('/')
                if cosa == 'f': aperti[i][2].append(b)
                elif cosa == 'fine': fatti.append(pool.submit(chiudi, i))
                else: errori.append(f'{aperti.pop(i)[0]}: {b.decode()}'); posto.release()
                self.rispondi()
        server = ThreadingHTTPServer(('127.0.0.1', 0), partial(Risposte, directory=str(tmp)))
        threading.Thread(target=prepara, daemon=True).start()
        # senza scheda grafica ogni Chromium usa un solo processore: se ne apre uno per ciascuno
        browser = [None]*min(len(lavori), os.cpu_count() or 2)
        for i in range(len(browser)):
            browser[i] = subprocess.Popen([chromium(), '--headless', '--no-sandbox', '--no-proxy-server', '--ignore-gpu-blocklist', '--enable-unsafe-swiftshader', *os.environ.get('CHROMIUM_OPZIONI', '--use-angle=swiftshader').split(),
                                           '--remote-debugging-port=0', f'--user-data-dir={tmp}/profilo{i}', f'http://127.0.0.1:{server.server_port}/'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try: server.serve_forever()
        finally:
            for b in browser: b.terminate()
            for b in browser: b.wait()
        for f in fatti: f.result()
    if errori: sys.exit('ERRORI:\n' + '\n'.join(errori))

if arg[:1] == ['--prova']:
    nome = arg[1]
    def foglio(nome, st, fr):
        im = Image.new('RGB', (1920, 480))
        for i in range(8): im.paste(fr[i*len(fr)//8], (480*(i % 4), 240*(i//4)))
        im.save(QUI/f'prova_{nome}.png'); print(f'prova_{nome}.png')
    if stili[0] == 'lowpoly': foglio(nome, stili[0], disegna(nome, stili[0], 480, 240))
    else: fotografa([(nome, stili[0], 8)], foglio, (480, 240))
elif arg[:1] == ['--verifica']:
    for n in elenco(arg[1:]):
        print(n, flush=True); subprocess.run([QUI/'figura', QUI/'esercizi'/f'{n}.txt', 'verifica'])
    subprocess.run([sys.executable, QUI/'contatti.py', *arg[1:]])
else:
    if arg and not lo_stesso and subprocess.run([sys.executable, QUI/'contatti.py', *arg]).returncode:
        sys.exit('contatti da sistemare: correggi le pose, oppure --lo-stesso se sono voluti')
    fotografa([(n, s) for n in elenco(arg) for s in stili if s != 'lowpoly'], lambda n, s, fr: print(video(n, s, fr), flush=True))
    for n in elenco(arg):   # il giro della camera e lo stile lowpoly restano al disegno classico
        for st in stili:
            if st == 'lowpoly': print(video(n, st, [f.resize(MISURA, Image.LANCZOS) for f in disegna(n, st)]), flush=True)
            if len(giri) == 2: print(giro_webp(n, st), flush=True)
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
