"""Prepara i pacchetti delle animazioni che l'app scarica da GitHub.

Uso:  python3 tool/pacchetti_animazioni.py               aggiorna l'app
      python3 tool/pacchetti_animazioni.py --in CARTELLA  scrive anche i pacchetti
      python3 tool/pacchetti_animazioni.py --controlla    errore se l'app è indietro

Gli esercizi sono quelli di lib/animazioni_esercizi.dart, i file quelli del kit
in strumenti/avatar. Nell'app restano solo le immagini ferme (assets/avatar) e
l'elenco dei pacchetti con le impronte (lib/animazioni_pacchetti.dart).

Un pacchetto è un gzip con una riga di JSON (le lunghezze delle parti) e poi
video, dati 3D e colori 3D uno dopo l'altro. L'impronta è quella del contenuto,
non del gzip, così non dipende dalla versione di zlib. Sta anche nel nome: un
pacchetto pubblicato non cambia mai e le versioni vecchie dell'app continuano a
trovare i loro. Li pubblica .github/workflows/animazioni.yml.

Con --in scrive anche il catalogo (testi degli esercizi e animazioni), così gli
esercizi nuovi arrivano senza aggiornare l'app (lib/catalogo_nuovo.dart):
  catalogo-1.txt            numero e impronta dell'ultimo, l'unico che cambia
  catalogo-1-IMPRONTA.bin   il catalogo, un gzip di JSON
  CHIAVE-IMPRONTA.webp      le immagini ferme
Il numero sale da solo ogni volta che il contenuto cambia.
"""
import gzip
import hashlib
import json
import pathlib
import re
import sys

RADICE = pathlib.Path(__file__).resolve().parent.parent
KIT = RADICE / 'strumenti/avatar'
FERMI = RADICE / 'assets/avatar'
ELENCO = RADICE / 'lib/animazioni_pacchetti.dart'
TESTA = '''// Generato da tool/pacchetti_animazioni.py: non modificarlo a mano.
// dart format off

/// I pacchetti delle animazioni pubblicati su GitHub: impronta SHA-256 del
/// contenuto e peso del download in KB.
const pacchettiNellApp = <String, (String, int)>{
'''


def esercizi():
    testo = (RADICE / 'lib/animazioni_esercizi.dart').read_text('utf-8')
    trovati = re.findall(r"AvatarEsercizio\(\s*'(\w+)',\s*'(\w+)',?\s*\)", testo)
    return sorted(set(trovati))


def catalogo(righe, fermi):
    """Il catalogo senza il numero, sempre scritto allo stesso modo."""
    dart = (RADICE / 'lib/animazioni_esercizi.dart').read_text('utf-8')
    forza = (RADICE / 'lib/generatore_forza.dart').read_text('utf-8')
    tenute = re.search(r'const _aTenuta = \{(.*?)\};', forza, re.S)[1]
    esercizi = json.loads((RADICE / 'assets/esercizi.json').read_text('utf-8'))
    # Senza il voto il piano non saprebbe a chi proporlo: non si pubblica.
    senza = [e['id'] for e in esercizi
             if e['tipo'] == 'forza' and e.get('difficolta') not in range(1, 11)]
    if senza:
        sys.exit('Manca la difficoltà da 1 a 10 di: ' + ', '.join(senza))
    return {
        'esercizi': esercizi,
        'avatar': {i: [n, s] for i, n, s in re.findall(
            r"'([^']+)':\s*AvatarEsercizio\(\s*'(\w+)',\s*'(\w+)',?\s*\)", dart)},
        'animazioni': {c: [i, k, hashlib.sha256(fermi[f'{c}.webp']).hexdigest()]
                       for c, i, k in righe},
        'tenute': re.findall(r"'([^']+)'", tenute),
    }


def compatto(dati):
    return json.dumps(dati, ensure_ascii=False, separators=(',', ':')).encode()


def contenuto(nome, stile):
    pelle = f'{nome}_muscoli' if stile == 'muscoli' else stile
    parti = [(KIT / p).read_bytes() for p in (
        f'video/{nome}_{stile}.mp4', f'3d/dati/{nome}.js', f'3d/pelle/{pelle}.js')]
    return json.dumps([len(p) for p in parti]).encode() + b'\n' + b''.join(parti)


def main():
    args = sys.argv[1:]
    uscita = pathlib.Path(args[args.index('--in') + 1]) if '--in' in args else None
    if uscita:
        uscita.mkdir(parents=True, exist_ok=True)
    righe = []
    fermi = {}
    for nome, stile in esercizi():
        chiave = f'{nome}_{stile}'
        dati = contenuto(nome, stile)
        impronta = hashlib.sha256(dati).hexdigest()
        pacchetto = gzip.compress(dati, 9, mtime=0)
        righe.append((chiave, impronta, round(len(pacchetto) / 1024)))
        fermi[f'{chiave}.webp'] = (KIT / f'video/{chiave}.webp').read_bytes()
        if uscita:
            (uscita / f'{chiave}-{impronta[:12]}.bin').write_bytes(pacchetto)
    vecchio = ELENCO.read_text('utf-8')
    dati = catalogo(righe, fermi)
    # Il peso in KB dipende dalla versione di zlib: non conta come un cambio.
    improntacat = hashlib.sha256(compatto({**dati, 'animazioni': {
        c: [i, f] for c, (i, _, f) in dati['animazioni'].items()}})).hexdigest()
    n = re.search(r'const numeroCatalogo = (\d+);', vecchio)
    i = re.search(r"const _improntaCatalogo =\s*'(\w+)';", vecchio)
    numero = int(n[1]) if n else 0
    stesso = bool(i) and i[1] == improntacat
    if '--controlla' not in args and not stesso:
        numero += 1
    if uscita:
        testo = compatto({'formato': 1, 'numero': numero, **dati})
        impronta = hashlib.sha256(testo).hexdigest()
        (uscita / f'catalogo-1-{impronta[:12]}.bin').write_bytes(gzip.compress(testo, 9, mtime=0))
        (uscita / 'catalogo-1.txt').write_text(f'{numero} {impronta}\n')
        for c, (_, _, f) in dati['animazioni'].items():
            (uscita / f'{c}-{f[:12]}.webp').write_bytes(fermi[f'{c}.webp'])
    if '--controlla' in args:
        testo = vecchio
        scritti = re.findall(r"'(\w+)': \('(\w+)'", testo)
        presenti = {f.name: f.read_bytes() for f in FERMI.glob('*.*')}
        if scritti != [(c, i) for c, i, _ in righe] or presenti != fermi or not stesso:
            sys.exit('Animazioni cambiate: lancia python3 tool/pacchetti_animazioni.py')
        return
    ELENCO.write_text(TESTA + ''.join(
        f"  '{c}': ('{i}', {k}),\n" for c, i, k in righe) + '};\n' + f'''
/// Il numero del catalogo (esercizi e animazioni) compreso nell'app: ne vale
/// uno scaricato solo se è più alto. Sale quando cambia l'impronta.
const numeroCatalogo = {numero};
// ignore: unused_element
const _improntaCatalogo =
    '{improntacat}';
''', 'utf-8')
    for f in FERMI.glob('*.*'):
        f.unlink()
    for nome, dati in fermi.items():
        (FERMI / nome).write_bytes(dati)
    print(len(righe), 'animazioni,', round(sum(r[2] for r in righe) / 1024), 'MB')


if __name__ == '__main__':
    main()
