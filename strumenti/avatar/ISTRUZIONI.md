# avatar per le animazioni degli esercizi

Figura 3D con i colori dell'avatar di Avidididadi, disegnata in più stili. Ogni esercizio è un file di testo con poche pose chiave: il programma calcola i movimenti intermedi e produce i video MP4 in loop. Il fondo è sempre chiaro, in qualsiasi tema dell'app. Non servono Blender né servizi a pagamento.

## dove metterlo
Copia questa cartella in `strumenti/avatar/`. I video finiscono in `video/` (`NOME_stile.mp4` e, fermo, il primo fotogramma `NOME_stile.webp`) e la vista 3D in `3d/`: poi `python3 tool/pacchetti_animazioni.py` copia le immagini ferme nell'app e prepara i pacchetti da scaricare. `figura` (il programma compilato) e i file `prova_*.png` non vanno nel commit.

## cosa serve
Linux, macOS o WSL con `gcc`, Python 3, Pillow e numpy (`pip install pillow numpy`), `ffmpeg` con libx264, e Chromium o Chrome: i video li disegna il visore 3D (`3d/avatar3d.js`) aperto di nascosto nel browser. Se non lo trova, metti il percorso nella variabile `CHROMIUM`. Senza scheda grafica servono circa 2 secondi a fotogramma per processore; con una scheda grafica prova `CHROMIUM_OPZIONI=--use-angle=default`.

    python3 genera.py                  # tutti gli esercizi
    python3 genera.py squat            # solo uno
    python3 genera.py --stile manichino
    python3 genera.py --prova squat    # foglio PNG con 8 fotogrammi, veloce
    python3 genera.py --verifica       # controlla le collisioni di tutti gli esercizi

Formato: 1440x720 (2:1, quattro campioni per punto), 25 fotogrammi al secondo, H.264 senza audio (lo legge ogni Android e pesa circa un terzo della WebP animata). Dimensioni e qualità si cambiano in cima a `genera.py`.

## dall'idea all'app: il percorso completo (per Claude Code)
È il metodo chiesto dall'utente: vale per ogni esercizio nuovo, in ogni sessione.
1. **Proponi e aspetta l'ok**: id, `schema`, livello, muscoli, attrezzi, se è per lato e voto di difficoltà. Prima controlla che non ci sia già con un altro nome. Le schermate di altre app servono solo a capire il gesto: non si copiano né immagini né testi.
2. **Scheda** in `tool/genera_esercizi.py`: nome e istruzioni brevi in italiano, inglese e greco in `NUOVI`, voto da 1 a 10 in `DIFFICOLTA` (solo forza), `LATI` se si fa per lato. Rigenera `assets/esercizi.json` e controlla che gli altri esercizi non cambino. Le tenute vanno anche in `_aTenuta` (`lib/generatore_forza.dart`).
3. **Animazione** con questo kit, stile `muscoli`, seguendo il metodo qui sotto. Solo il kit 3D: niente servizi a pagamento.
4. **Video in chat, uno per uno**, dopo aver controllato tu contatti e misure. Si va avanti solo con l'ok dell'utente.
5. **Nell'app**: una riga in `lib/animazioni_esercizi.dart`, poi `python3 tool/pacchetti_animazioni.py`.
6. **Piano**: simula 26 settimane prima e dopo e confronta con `tool/confronta_simulazioni.py`. Di' anche quello che peggiora.
7. `dart format`, `flutter analyze`, `flutter test`, commit in italiano e PR verso `staging`: **non si unisce senza l'ok**. La versione non si alza e `main` non si tocca.
8. Riepilogo in parole semplici: che cosa è stato aggiunto, che cosa cambia nel piano, che cosa non è stato provato.

Per correggere un'animazione che c'è già bastano i passi 3, 4, 5, 7 e 8.

## metodo per un esercizio nuovo (per Claude Code)
1. Copia in `esercizi/` il file più simile e cambia nome.
2. Scrivi solo le pose chiave: inizio, punto più basso o più alto, ritorno. L'ultima posa deve portare di nuovo alla prima, così il loop non scatta.
3. Lancia `--prova` e **guarda il PNG**. Controlla: piedi e mani fermi quando sono appoggiati, niente arti che attraversano il corpo, ginocchia e gomiti piegati dal lato giusto, figura tutta dentro l'inquadratura.
4. Lancia `--verifica`: segnala attrezzo, mani o braccia dentro il corpo, piedi fuori posto e scatti, con il secondo in cui succede.
   Poi `python3 contatti.py NOME`: guarda la figura vera, fotogramma per fotogramma, e segnala mani e piedi che si staccano, scivolano, restano sospesi a un soffio da un appoggio o entrano nel pavimento, nel corpo o in un attrezzo. Lo lancia da solo anche `genera.py` prima dei video, e se trova qualcosa si ferma. Un contatto voluto si dichiara nel file dell'esercizio: `# contatto voluto: mano_dx busto`.
   **Regole che valgono per ogni esercizio** (chieste dall'utente):
   - il gomito piegato va in basso o indietro; in fuori al massimo di 45° rispetto al davanti. Fanno eccezione le mani dietro la nuca (mai comunque parallelo al torso) e i gesti che lo chiedono (`# contatto voluto: gomito_dx fuori`);
   - quando il braccio è "disteso" deve esserlo davvero: distanza tra spalla e mano circa 0.555;
   - braccia e gambe che lavorano insieme partono e arrivano nello stesso istante;
   - se le mani si appoggiano (ginocchia, terra, sbarra) toccano davvero, e non si staccano;
   - salendo di lato le braccia girano i palmi in avanti.
   - con le braccia tese in alto o in avanti il gomito resta un filo piegato verso il davanti del corpo, mai all'indietro (direzione di `gomiti` perpendicolare al braccio: con `mani_arco` ad angolo a, `0.25 -sen(a) -cos(a)`);
   - nei salti niente scatti: bacino con velocità continua tra spinta, volo e atterraggio, braccia che oscillano senza fermarsi;
   - **gambe tese quando devono esserlo**: in piedi, nei salti (volo e stacco), nei plank e negli allungamenti dei femorali il ginocchio sta sopra i 165° (distanza anca-caviglia circa 0.877; l'anca è a `bacino` ± 0.094 in x). Le mani arrivano a terra o al piede piegando di piu' il busto (`bacino_pitch` e `schiena`), mai le gambe;
   - **attrezzi sempre uguali**: si riusano gli stessi `pezzo` di un esercizio che c'è già, o i più simili possibile (per mani o piedi rialzati la panca di `piegamenti_mani_rialzate.txt` e `piegamenti_piedi_rialzati.txt`, non una sedia). Fanno eccezione le macchine. L'alternativa di casa, come una sedia stabile, si scrive nelle istruzioni;
   - i video da controllare si mandano all'utente in chat, uno per uno.
   - polsi dritti e mani naturali: il polso si piega solo quando la mano si appoggia; la caviglia resta in linea con la gamba;
   - schiena dritta o appena curva, salvo negli esercizi fatti per piegarla;
   - movimenti fluidi e non troppo veloci: si deve capire il gesto al primo giro;
   - anche ginocchia e schiena toccano davvero quello su cui si appoggiano: `contatti.py` guarda solo mani, piedi e gomiti, il resto si misura con `aiuti/misure.py`;
   - la figura resta tutta nell'inquadratura per tutto il ciclo, attrezzi compresi; un muro è grigio chiaro.
5. Correggi e ripeti. Genera il video solo quando il foglio è a posto e la verifica non segnala nulla.
6. Non cambiare `figura.c` per sistemare un singolo esercizio: quasi sempre basta il file di testo. Se lo modifichi, rigenera e ricontrolla tutti gli esercizi.
7. Mostra i video al proprietario del progetto prima di sostituire quelle dell'app.

## programmi di aiuto (`aiuti/`)
Si lanciano da questa cartella; servono anche `numpy` e `scipy`.
- `python3 aiuti/misure.py NOME [istanti]`: angoli di gomiti e ginocchia, altezza da terra di mani, gambe, piedi e busto, momenti in cui il movimento scatta, distanza tra mani, gambe e braccia.
- `python3 aiuti/primi_piani.py NOME "yaw,altezza x,y,z zoom t1 t2 t3 t4" ...`: primi piani veloci da qualunque lato, una riga per inquadratura, senza fare il video. Il foglio è `prova_NOME_piani.png`.
- `aiuti/pose.py`: funzioni per scrivere le pose con un programma, quando a mano non bastano: `scrivi`, `esporta` (la figura vera, da misurare per correggere le pose), `sm` e `giusu` (passaggi morbidi), `su_coscia` (mano appoggiata sulla coscia).
- `aiuti/undici_esercizi.py`: undici esercizi scritti da un programma (sbarra, panca, gradino, muro, elastico in alto); se ne cambi uno, cambialo qui e rilancialo.
- `aiuti/trazioni_verticali.py`: raddrizza le trazioni. Il corpo sale e scende su una linea verticale appena dietro la sbarra (mai indietro e poi avanti) e il pugno resta fermo; `trazioni_negative` prende le pose da `trazioni.txt`.
- `aiuti/esempio_salto.py` (Mountain climber: spinta, volo con la gravità, arrivo) e `aiuti/esempio_mani_sul_corpo.py` (squat e affondi assistiti, good morning): esempi completi da copiare. Rifanno gli stessi file di `esercizi/`: se cambi un esercizio nato da qui, cambia l'esempio e rilancialo.

## il file di un esercizio
**Attenzione a destra e sinistra**: `_dx` e `x` positivo sono la destra di chi guarda la figura di fronte, cioè il lato **sinistro** del suo corpo. Gli esercizi per lato si scrivono sempre con `_dx` come lato che lavora: l'app specchia l'animazione per il "Lato destro" (`daSpecchiare` in `lib/esecuzione.dart`).

Unità: metri e gradi. `x` = destra di chi guarda la figura di fronte, `y` = alto, `z` = davanti. Il pavimento è `y 0`. Un valore resta valido finché una posa successiva non lo cambia. Le righe che iniziano con `#` sono commenti.

Impostazioni generali, prima della prima posa:
- `durata 3.2` secondi del loop
- `attrezzo kettlebell` mette la kettlebell tra le mani (per ora è l'unico attrezzo)
- `presa lati`: le mani stringono la maniglia ai due lati, con i palmi che si guardano (russian twist, goblet squat). Senza, la impugnano da sopra (swing)
- `zoom 1.35`, `camera_yaw 42` (0 = di fronte, 90 = di lato), `camera_altezza 6` (gradi), `camera_centro x y z`
- `camera_giro 360` fa girare la camera durante il loop. Di norma non serve: la versione che gira la crea già `genera.py`
- `vivo 1` aggiunge le piccole oscillazioni di chi sta in equilibrio (0 = nessuna)
- `equilibrio 1` sposta il bacino in automatico per tenere il baricentro sopra i piedi. Utile in piedi, quando si muovono solo le braccia

- `elastico 1` quanto le parti del corpo arrivano in ritardo e oltrepassano leggermente la posa: 0 rigido, 1 normale, 1.5 molto morbido
- `gomiti_max 44` limita da solo quanto i gomiti vanno in fuori (gradi rispetto al davanti): il gomito gira verso il basso, le mani non si spostano
- `giro mani_arco 360` per i movimenti circolari: a ogni ciclo l'angolo aumenta di 360 e il loop non torna indietro. Scrivi gli angoli in ordine crescente (0, 90, 178, 222...). Vale anche `giro mani_arco_dx 360` o `giro bacino_yaw 360`; con -360 gira al contrario
- `morbido 0.10` quanto si smussano partenze e arresti, in secondi: 0 secco, 0.15 molto dolce (riduce un po' l'ampiezza dei gesti veloci)

- `pezzo LEGAME FORMA misure COLORE` costruisce attrezzi e macchine, un pezzo per riga (vedi `leg_press.txt`, `lat_machine_larga.txt`, `panca_piana.txt`):
  - legame: `fermo` (coordinate del mondo), oppure segue il corpo: `mani` (punto medio delle prese, assi del mondo), `mano_dx` `mano_sx` (x = asse della presa, z = dita), `stinchi` (origine tra le caviglie, y verso le ginocchia, z davanti), `piedi` (y verso l'alto dalla suola, z = punta), `ginocchio_dx` `ginocchio_sx` (y verso l'anca, z davanti), `caviglia_dx` (assi del mondo), `busto` (origine tra le spalle, y verso la testa, z davanti), `mobile` (un oggetto libero: la posizione si anima con `mobile x y z` e la rotazione con `mobile_giro avanti [verticale] [lato]`, in gradi)
  - `scatola` centro x y z, mezze misure x y z, inclinazione in gradi (positiva = la parte alta va indietro); `tubo` da x y z, a x y z, raggio (corto e largo = un disco); `cavo` da x y z nel legame, a x y z nel mondo, raggio; `palla` centro x y z, raggio; `kettlebell` senza misure (pende dalla mano, si appoggia sull'avambraccio quando sta in alto); `teso` x y z, raggio: un elastico tra le due mani (legame `mano_dx`); `fascia` quota, margine dalla pelle (0.006), altezza: una mini band attorno alle due gambe (legame `ginocchio_dx`; quota dal ginocchio, positiva verso l'anca, negativa verso la caviglia)
  - colori: `ferro` (se manca), `nero`, `rosso`, `imbottito`, `legno`, `blu`
  - `--verifica` controlla solo i pezzi che si muovono (legati alle mani e `mobile`) contro gambe, busto e testa: "pezzo dentro il corpo". Quelli fermi vanno guardati a occhio

- `assi_mondo 1`: gomiti e mani seguono gli assi del mondo e non il bacino che ruota (alzata turca, plank laterale)
- `piede_gamba si` (o `_dx`, `_sx`): il piede segue lo stinco ad angolo retto invece degli assi del mondo; serve a gamba accavallata
- legame `tra_mani`: attrezzo tenuto ai due lati (disco), x = linea tra le mani, z = davanti al busto: resta sempre in tutte e due le mani
- legame `presa` + `passaggio p x z`: attrezzo che passa di mano (0 = destra, 1 = sinistra); x e z inclinano il peso che pende. Durante il passaggio le due mani devono stare vicine
- `tre_d si`: prepara la vista 3D anche se ci sono dei `pezzo` o un `attrezzo`; va messo sempre, perché nell'app si girano tutti gli esercizi
- Al massimo 160 pose e 96 pezzi per esercizio
- Mani che si toccano o toccano il corpo: `dita x y z` (assi del mondo) orienta le dita e il polso si piega, invece di seguire l'avambraccio; la lunghezza da 0 a 1 dice quanto (0 = segue l'avambraccio). Palmi uniti: `dita 0 1 0`, `palmo -1 0 0`
- Mani su un muro: `mani_mondo` con `palmo 0 0 1` appoggia il palmo e gira le dita in su

Salti e movimenti esplosivi: le molle e lo smussamento falsano la gravita'. Usa `elastico 0`, `morbido 0.015` e una posa ogni 0,04 s, con il bacino in volo su una parabola (`y = y0 + v t - 4,9 t^2`) e i piedi che lo seguono (vedi `squat_jump.txt`).

Pose: `tempo 1.3` apre una posa. `tempo 0.85 scatto` rende esplosivo il movimento che parte da quella posa.

| parametro | valori | note |
|---|---|---|
| `bacino` | x y z | in piedi: `0 0.965 0` |
| `bacino_pitch` `bacino_yaw` `bacino_roll` | gradi | pitch positivo = busto in avanti |
| `schiena` | gradi | flessione del petto rispetto al bacino |
| `respiro` | 0-1 | 1 = torace pieno. Si inspira nella fase facile, si espira nello sforzo |
| `scapole` | su, avanti (metri) | spalle che salgono (0.02) o si chiudono in avanti; negativo = indietro; `_dx` e `_sx` per una spalla sola |
| `torsione` `laterale` | gradi | rotazione e inclinazione del busto |
| `testa` | avanti, di lato (gradi) | rispetto al petto. Primo numero: negativo = guarda in su. Il secondo si può omettere: positivo = orecchio verso la spalla destra |
| `testa_yaw` | gradi | la testa si gira di lato |
| `mani_arco` | x, angolo, distanza | 0 = braccia giù, 90 = avanti, 180 = in alto; distanza massima 0.56 |
| `mani_sfera` | piano, alzata, distanza | per alzate e rotazioni delle braccia. Piano: 0 davanti, 90 di lato. Alzata: 0 giù, 90 orizzontale, 175 in verticale. Gomiti e palmi si orientano da soli |
| `mani_mondo` | x y z | mani ferme nello spazio (piegamenti, plank) |
| `mani_tronco` | x y z | mani che seguono il petto (twist, goblet) |
| `palmo` | x y z | direzione del palmo; `0 -1 0` = mano appoggiata a terra |
| `pugno` | 0-1 | 0 aperta, 1 chiusa |
| `gomiti` `ginocchia` | x y z | direzione verso cui si piegano |
| `piedi` | x y z | posizione della caviglia; piede a terra: `y 0.09` |
| `anca_dx` `anca_sx` | flessione, abduzione, ginocchio | guida la gamba dall'anca invece che dal piede, per una gamba sollevata; 0 0 0 = gamba dritta in linea col busto. Con questo parametro `piedi` e `ginocchia` di quel lato sono ignorati e `piedi_pitch` positivo = punta tesa |
| `cerchio_dx` `cerchio_sx` | asse, fase, ampiezza | cerchi dell'anca a quattro zampe. Asse 45 = verso fuori e in basso. Fase: 0 ginocchio sotto l'anca, 90 dietro, 180 in alto di lato, 270 davanti. Ampiezza 40 = cerchio pieno, 25 = piccolo |
| `apri_dx` `apri_sx` | gradi | con `anca`: il ginocchio ruota in fuori e la caviglia resta ferma (conchiglia, piccione) |
| `piedi_pitch` `piedi_yaw` | gradi | pitch positivo = punta in basso |

- I valori sono per il lato destro e il sinistro viene specchiato. Per un lato solo aggiungi `_dx` o `_sx`: `piedi_dx`, `mani_mondo_sx`. Con `_sx` le `x` vanno scritte negative.
- In un esercizio usa un solo tipo di `mani_...`: non si possono mescolare.
- Il movimento passa in modo continuo dalle pose intermedie e si ferma solo dove la direzione si inverte. Per un gesto naturale fai partire prima il bacino e aggiungi una posa a metà strada; le braccia arrivano dopo da sole.
- La kettlebell e le mani vengono spinte fuori da gambe e busto in automatico, ma è solo una rete di sicurezza: la spinta deforma la traiettoria e crea un'onda. `--verifica` dice di quanti cm interviene: deve restare a 0. Se è più alta, cambia le pose (mani più in alto, piedi più larghi o più bassi) finché l'arco è libero.
- `--verifica` conta anche le cime della traiettoria dell'attrezzo in un ciclo: 2 per lo swing (davanti e dietro), 2 per il russian twist (una per passaggio). Se sono di più, il movimento ondeggia.
- La kettlebell non è incollata alle mani: è un pendolo con gravità e inerzia, calcolato da solo a partire dal movimento delle mani. Non va animata. Per darle più slancio, fai muovere più in fretta le mani.
- Rotazioni delle braccia: usa `mani_sfera` (vedi `rotazioni_braccia.txt`). Le braccia salgono sul piano davanti, si fermano in verticale a 175 mentre cambia il piano, poi scendono di lato. Non superare 178, altrimenti vanno dietro la testa.
- Rotazione dell'anca (vedi `rotazione_anca.txt`): si usa solo `cerchio_dx` con `giro cerchio_dx 360`. Il ginocchio disegna un cerchio attorno all'anca, a velocità costante e senza soste; tibia e piede si orientano da soli. Le altre pose muovono appena bacino e busto, a ogni quarto di giro. Per girare al contrario: fasi 0, -90, -180, -270 e `giro cerchio_dx -360`.
- Esercizi a quattro zampe: parti da `rotazione_anca.txt`. La gamba d'appoggio usa `piedi_sx` con `piedi_pitch_sx 92` (piede a 90 gradi, appoggiato sulla punta), quella che lavora `piedi_pitch_dx 0`.
- La distanza massima tra bacino e caviglia è 0.88: oltre, il piede si stacca da dove dovrebbe stare.

## gli stili, stesso scheletro
- Video e vista 3D hanno le stesse luci da studio, scritte in `3d/avatar3d.js`: ombre che si allargano lontano dal corpo, zone scure dove le parti si toccano, riflesso sul pavimento, solchi tra i muscoli. I video usano la qualità `foto`; dal vivo i campioni sono meno e, se il telefono rallenta, la qualità scende da sola (`LIVELLI`). Una modifica alle luci vale per tutti e due: poi vanno rigenerati i video.
- `figura.c` dà le forme e i movimenti. Il suo disegno serve ormai solo per `lowpoly` e `--giro`: ogni punto del corpo è sfumato secondo la sua inclinazione, come una superficie liscia, con ombre proprie e un leggero riflesso. I rilievi di petto, addominali e schiena sono nella funzione del busto (`gau(...)`), la luce è dove si calcola `O3[o]`.
- `anatomico`: corpo liscio con i muscoli separati da linee sottili, vestito di nero e rosso, pelle color carne e capelli.
- `manichino`: come sopra, ma con la pelle grigia e la testa senza capelli.
- `muscoli`: mappa muscolare grigia. In rosso i muscoli principali dell'esercizio, in rosso scuro quelli secondari.
- `lowpoly`: la prima versione, a triangoli.

      python3 genera.py --stile manichino squat
      python3 genera.py --stile tutti

I muscoli si dichiarano in cima al file dell'esercizio:

    muscoli quadricipiti glutei
    muscoli_secondari femorali adduttori lombari

Nomi validi: spalle, bicipiti, tricipiti, avambracci, petto, addominali, obliqui, dorsali, trapezi, lombari, glutei, quadricipiti, femorali, adduttori, polpacci, tibiali, collo. Se l'app ha gia' un elenco dei muscoli per esercizio, usa quello come fonte invece di inventarli.

I confini dei muscoli sono nella funzione `regione` di `figura.c`, i colori nella funzione `tinta`.

## aspetto
I colori sono nella funzione `colori` di `figura.c`. Le proporzioni sono nelle tabelle `ABS_` (braccia), `AGS` (gambe), `TOS` (busto) per gli stili lisci e `ABR`, `AGA`, `TOR` per il low poly, e nella funzione `testa`. I muscoli sono in `MBR` (braccia) e `MGA` (gambe): posizione lungo l'arto, angolo, lunghezza, larghezza, rilievo e quanto si gonfiano quando l'articolazione si piega. Braccia e gambe sono una maglia unica dalla spalla al polso e dall'anca alla caviglia: non aggiungere pezzi sovrapposti alle articolazioni. Il volto resta senza lineamenti.

## limiti noti
La pelle non si schiaccia dove due parti si toccano. La verifica usa forme semplificate (capsule): il controllo a occhio del foglio di prova resta necessario. Panca, sbarra, manubri e bilanciere sono da aggiungere come attrezzi in `figura.c`, insieme alle loro collisioni.

## Proporzioni

Altezza della figura 1,84 m. Riferimento: mediane maschili ANSUR II, in frazione dell'altezza.

| misura | riferimento | figura |
|---|---|---|
| altezza spalle (acromion) | 0,820 | 0,82 |
| altezza polso, braccia lungo i fianchi | 0,483 | 0,48 |
| altezza anca | 0,512 | 0,53 |
| altezza ginocchio | 0,277 | 0,29 |

Se si toccano `SPA`, `SPB` (posizione della spalla), `BR1`, `BR2`, `GA` (lunghezze di omero, avambraccio, coscia e gamba) o la tabella `TOS` (busto), ricontrollare con `MISURE=1 ./figura esercizi/squat.txt 960 480 25 0 manichino > /dev/null`: stampa le altezze delle articolazioni. Una spalla troppo bassa fa sembrare lunghe le braccia.

## Movimento naturale

Nessuna parte del corpo resta ferma, nemmeno quella che "non lavora". Riferimento: `swing.txt`. Per ogni esercizio nuovo:
1. Il corpo e gli arti partono, si invertono e arrivano insieme. Se le braccia accompagnano le gambe (squat), metti un valore di `mani_...` in ogni posa in cui si muove il bacino, anche in quelle intermedie.
2. Il busto accompagna: `bacino`, `schiena`, `testa`, `respiro` e `scapole` cambiano in ogni posa, anche di poco.
3. Il peso si sposta: prima di staccare un arto il bacino va verso l'appoggio, e le parti libere bilanciano dal lato opposto.
4. Salita e discesa non durano uguale: la discesa e' controllata, la spinta piu' veloce, con una breve pausa.
5. Mani e piedi appoggiati restano fermi: se strisciano, il busto si sta muovendo troppo.

Per misurare: `TRACCIA=1 ./figura esercizi/NOME.txt verifica` stampa a ogni fotogramma tempo e posizione (x y z) di bacino, petto, testa, spalla, gomito, mano, ginocchio destro, piede, baricentro, ginocchio sinistro.

## Vista 3D da girare col dito

Per tutti gli esercizi. Con attrezzi e macchine (`pezzo`, `attrezzo`) `genera.py` prepara il 3D solo se nel file c'e' `tre_d si`: l'app lo vuole per ogni esercizio, quindi va sempre messo. La freccia circolare sull'animazione apre la stessa figura in 3D vero (WebGL2, nessuna libreria): l'esercizio continua, il dito la gira, e resta ferma dove la lasci. Orizzontale = giro completo, verticale = altezza della camera. Un muro (scatola alta almeno 1,5 m, larga 0,8 m e sottile) sfuma da solo quando finisce davanti al corpo, e torna quando non lo copre piu'; nei video resta sempre.

`genera.py` prepara tutto insieme ai video. In `3d/`:
- `avatar3d.js` il visore, `avatar3d.html` la pagina per la WebView dell'app
- `dati/NOME.js` movimento e forma dell'esercizio (circa 250 KB), uguale per tutti gli stili
- `pelle/STILE.js` colori (circa 40 KB): `manichino`, `anatomico`, e `NOME_muscoli` per la mappa dei muscoli di ogni esercizio

I dati sono `.js` e non `.json` apposta: una WebView che apre file locali blocca `fetch`, ma carica gli script. Non convertirli.

Nell'app Flutter:
1. I video restano l'immagine normale (elenchi, widget Home, inquadratura fissa). Il 3D si crea **solo al tocco della freccia** e si distrugge quando si chiude.
2. Dipendenza: `webview_flutter`. In `pubspec.yaml` c'è solo `assets/avatar/3d/`: `dati/` e `pelle/` si scaricano con il video (`lib/scarica_animazioni.dart`) e la pagina si copia accanto a loro.
3. Traccia, da adattare e provare su un telefono vero:

       final c = WebViewController()
         ..setJavaScriptMode(JavaScriptMode.unrestricted)
         ..setBackgroundColor(const Color(0xFFDBDCDF))
         ..addJavaScriptChannel('Avatar', onMessageReceived: (m) {
           if (m.message == 'pronto') setState(() => pronto = true);   // ora copri il video
           if (m.message.startsWith('errore')) chiudi();               // resta il video
         })
         ..loadFile('CARTELLA/animazioni/avatar3d.html');
       // a pagina caricata (NavigationDelegate.onPageFinished):
       c.runJavaScript("apri('squat','manichino')");

4. Dentro una pagina che scorre, passa a `WebViewWidget` `gestureRecognizers: {Factory(() => EagerGestureRecognizer())}`, altrimenti lo scorrimento ruba il trascinamento.
5. Tieni il video sotto finche' non arriva `pronto`. Se arriva `errore` (WebGL2 assente, telefoni molto vecchi) resta il video e la freccia si nasconde.
6. Al primo uso mostra "Trascina per girare", che sparisce al primo tocco. Freccia almeno 44x44, etichetta "Vista 3D: gira la figura". Secondo tocco = torna all'inquadratura fissa.
7. App in secondo piano o animazione fuori schermo: `pausa(true)`.

Se si modifica la figura (`figura.c`) o un esercizio, rilancia `genera.py`: video e 3D escono dalla stessa fonte e restano uguali. La luce del visore e' la copia di quella in `figura.c` (dove si calcola `O3[o]`): se cambi una, cambia anche l'altra.

`--senza-3d` salta questa parte. `--giro` crea in piu' una WebP (in `webp/`) con la camera che gira da sola, utile per video e social.
