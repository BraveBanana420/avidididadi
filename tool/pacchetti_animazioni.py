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
const pacchettiAnimazioni = <String, (String, int)>{
'''


def esercizi():
    testo = (RADICE / 'lib/animazioni_esercizi.dart').read_text('utf-8')
    trovati = re.findall(r"AvatarEsercizio\(\s*'(\w+)',\s*'(\w+)',?\s*\)", testo)
    return sorted(set(trovati))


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
    if '--controlla' in args:
        testo = ELENCO.read_text('utf-8')
        scritti = re.findall(r"'(\w+)': \('(\w+)'", testo)
        presenti = {f.name: f.read_bytes() for f in FERMI.glob('*.*')}
        if scritti != [(c, i) for c, i, _ in righe] or presenti != fermi:
            sys.exit('Animazioni cambiate: lancia python3 tool/pacchetti_animazioni.py')
        return
    ELENCO.write_text(TESTA + ''.join(
        f"  '{c}': ('{i}', {k}),\n" for c, i, k in righe) + '};\n', 'utf-8')
    for f in FERMI.glob('*.*'):
        f.unlink()
    for nome, dati in fermi.items():
        (FERMI / nome).write_bytes(dati)
    print(len(righe), 'animazioni,', round(sum(r[2] for r in righe) / 1024), 'MB')


if __name__ == '__main__':
    main()
