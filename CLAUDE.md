# CLAUDE.md – Avidididadi

Guida permanente per lavorare su questo progetto. Rispondi all'utente in **italiano**, con parole semplici.

## 1. Panoramica

**Avidididadi** è un'app Android personale (Flutter) per pianificare e seguire gli allenamenti di forza, corsa, camminata, nuoto, bici, mobilità e arrampicata. Tutti i dati restano sul telefono: niente server, account o pubblicità.

Le funzioni sono elencate in `README.md`.

## 2. Stack tecnico

- **Flutter 3.47** (stable), **Dart 3.13**, solo **Android** (non c'è la cartella `ios/`).
- `applicationId`: `it.avidididadi.app`. `minSdk` 26 (per Health Connect).
- **Codice nativo Kotlin** ([android/app/src/main/kotlin/it/avidididadi/app/](android/app/src/main/kotlin/it/avidididadi/app/)):
  - `MainActivity.kt`: canale `avidididadi/avvio` per titoli e dettagli delle sessioni Health Connect, percorsi, condivisione, schermo acceso, bip, vibrazione e voce, contapassi, notifica dell'allenamento, cartella del backup automatico, permessi Bluetooth e notifiche, widget;
  - `WidgetOggi.kt`: widget per la schermata home.
- **Nessuna libreria di state management**: un solo `AppState` (`ChangeNotifier`). I dati sono CSV nella cartella privata dell'app.

## 3. Struttura

- `lib/screens/`: una schermata o un foglio per file (`*_screen.dart`, `*_sheet.dart`).
- Avvisi in basso: usare `avviso(...)` (`lib/avviso.dart`), non `SnackBar`.
- **Testi**: italiano, inglese e greco in `lib/l10n/app_it.arb` (modello), `app_en.arb` e `app_el.arb`; si usano con `l10n.chiave` (`lib/l10n/lingua.dart`). Lingua scelta al primo avvio e dal Profilo, salvata in `lingua.txt`. La voce dell'allenamento ha una lingua sua (Durante l'allenamento → Lingua della voce, in `avvisi.txt`): le frasi dette usano `l10nVoce`, non `l10n`. Configurazione in `lib/config.dart` (URL delle donazioni).
- `NOTE.md`: appunti e lavori in sospeso (pubblico). `CHANGELOG.md`: novità di ogni versione distribuita, tradotte punto per punto in `CHANGELOG.en.md` e `CHANGELOG.el.md` (la release le pubblica tutte e tre e l'avviso di aggiornamento nell'app mostra quelle della lingua scelta; il controllo è in `test/changelog_test.dart`).
- **Test delle soglie** in `lib/test_soglia.dart`: FTP della bici (rampa o 20 minuti), passo critico, stima dell'FTP dalle uscite (`potenze_migliori.csv`) e quando proporre un test.
- **Esercizi per lato**: `"lati": true` in `assets/esercizi.json` (elenco `LATI` in `tool/genera_esercizi.py`) per quelli da fare prima su un lato e poi sull'altro; in allenamento "30 s per lato" diventa due blocchi, "Lato destro" e "Lato sinistro" (`Blocco.lato`), con in mezzo 5 s di pausa "Cambia lato" (`Blocco.cambioLato`). In forza e mobilità, prima di un altro esercizio a tempo senza recupero ci sono 5 s di "Preparati" (`Blocco.preparazione`); dentro un circuito solo dopo un esercizio per lato. Le animazioni mostrano il lato **sinistro** della figura (nel kit 3D `_dx` è la destra di chi la guarda di fronte): per il lato destro l'app le specchia (`daSpecchiare` in `lib/esecuzione.dart`), video e 3D. Le animazioni si fanno con il kit 3D: **prima di aggiungere un esercizio o toccare un'animazione leggi tutto `strumenti/avatar/ISTRUZIONI.md`** (percorso completo, regole dell'utente e programmi di aiuto).
- **Animazioni fuori dall'app**: nell'APK ci sono solo le immagini ferme (`assets/avatar/*.webp`). Video e vista 3D si scaricano dalla release `animazioni` di GitHub (`lib/scarica_animazioni.dart`) e restano nella cartella privata `animazioni/` anche dopo gli aggiornamenti. Gli originali stanno in `strumenti/avatar`. Dopo aver aggiunto o cambiato un'animazione lancia `python3 tool/pacchetti_animazioni.py` (aggiorna `lib/animazioni_pacchetti.dart` e le immagini ferme): su `staging` e `main` i pacchetti nuovi li pubblica `animazioni.yml`. Mai cancellare la release `animazioni` né i suoi file: servono alle versioni vecchie dell'app.
- **Catalogo che si espande da solo** (`lib/catalogo_nuovo.dart`): una volta al giorno l'app cerca nella release `animazioni` un catalogo più nuovo del suo (`numeroCatalogo`, sale da solo con `pacchetti_animazioni.py`) e ne prende testi, video e immagini ferme, senza aggiornarsi. Lo pubblica `animazioni.yml` **solo da `main`**. Un esercizio che usa un attrezzo, uno schema o un muscolo che l'app non conosce viene saltato: quelli arrivano con una versione nuova. Gli esercizi aggiunti hanno l'etichetta "Nuovo" per 30 giorni o finché non si aprono (`lib/esercizi_nuovi.dart`, `esercizi_visti.csv`).
- **Brick** (più sport di fila) in `lib/brick.dart`, `brick_screen.dart` e `brick_in_corso_screen.dart`: ogni parte è una `EsecuzioneScreen` con `tappa` e si salva come sessione del suo sport (id che finisce in `-b<numero>`, percorso e serie in file suoi); `brick_fatti.csv` le tiene insieme con i tempi dei cambi. Un brick esiste solo se l'utente lo crea: mai collegare sedute separate dello stesso giorno.
- **Circuiti** (HIIT, cardio, corpo libero) in `lib/circuito.dart` e `circuito_screen.dart`: esercizi di forza vicini con lo stesso numero in `circuito` (colonna in fondo, 0 = esercizio normale), con `serie` = giri e `recuperoGiriS` tra un giro e l'altro. `blocchiDa` li alterna: un passo torna a ogni giro, quindi `Blocco.passo` non va sempre avanti (`statoPassi` per la barra in alto). Quelli creati dal "+" stanno in `circuiti.csv` e `circuiti_esercizi.csv`; si salvano come sessione di Forza di tipo `Circuito`, in più rispetto alla seduta del piano (`idCircuitoDi` riconosce i loro passi dall'id). Tre modi (`ModoCircuito`): a giri, AMRAP (un blocco solo di `minutiCircuito`, i giri si contano con il tasto grande e stanno in `fatte`) ed EMOM (un blocco da 60 s per esercizio, minuti = giri × esercizi). Da soli partono con riscaldamento e defaticamento come le sedute di forza (`passiCircuitoInteri`); in schede e brick no. L'assistente può scriverli lui con le chiavi `riscaldamento` e `defaticamento` (circuiti, giorni di una scheda, forza nei brick): nei circuiti stanno in `Circuito.riscaldamento`/`defaticamento` e quello che manca lo mette l'app; nelle schede sono esercizi con quella `fase`. Un circuito si apre in `SessioneCircuitoScreen` (tre sezioni con le figure, `sezioni_seduta.dart`) e si cambia da "Modifica"; `sezioniDi` divide la forza in riscaldamento, circuito o esercizi e defaticamento, anche nella seduta del piano e nella barra in alto dell'allenamento. Le figure delle griglie sono il primo fotogramma (`FiguraEsercizio`): mai tanti video insieme. Gli esercizi nuovi nascono a ripetizioni (secondi solo per le tenute) e per lato se hanno `lati` (`quantoIniziale`). Su Oggi un circuito si vede come una seduta di forza: in grande con `SchedaHero` (`hero_seduta.dart`, la stessa del piano) se è la prima cosa da fare, altrimenti in riga. In calendario con `circuiti_piano.csv` (`fatto` = `si` quando si finisce). L'assistente li propone con la chiave `circuiti` o, dentro schede e brick, con una voce `{"circuito": {...}}` tra gli esercizi (`lib/circuito_agente.dart`, `circuitoForzaDa`); le regole degli esercizi (`regoleEsercizi`) vanno in ogni messaggio. Le sigle sono spiegate nel glossario.
- **Come cresce il piano**: nella **forza** (`generatore_forza.dart`) ogni esercizio di forza ha una **difficoltà da 1 a 10** nel catalogo (`DIFFICOLTA` in `tool/genera_esercizi.py`, poi `difficolta` in `assets/esercizi.json`): va data a ogni esercizio nuovo, senza non si genera né si pubblica il catalogo, e così arriva già votato anche senza aggiornare l'app. A corpo libero si parte da 2, 4 o 6 secondo il livello e si sale di due a blocco solo se si arriva già al minimo delle ripetizioni, seguendo quelle fatte davvero (`risultatiEsercizi` in `registro_forza.dart`: sotto l'80% del minimo si passa a uno più facile, al massimo in tutte le serie a uno più difficile). Con gli attrezzi il voto è un tetto (`troppoDuro`: niente trazioni a chi comincia). Tra esercizi pari (un voto di differenza) si sceglie prima quello non usato di recente (né nello stesso giorno del blocco prima), poi chi allena i muscoli che hanno lavorato meno nell'ultima settimana (`_Scelte.migliore`). La scelta vale per tutto il blocco di quattro settimane e un esercizio arrivato a metà aspetta il blocco dopo (colonna `arrivato` in `esercizi_visti.csv`). Con i pesi si riparte da quello usato davvero, uno in più a inizio blocco se si era al massimo (`_pesoSuggerito`). Un esercizio a corpo libero è **ormai facile** (`ormaiFacile`) da 20 ripetizioni (25 per la resistenza) o 60 secondi: si passa a uno più duro, al massimo di tre voti, e se non c'è torna una volta a settimana (di più solo se la seduta resta corta). Dall'intermedio in su, se in una seduta ne restano almeno due, vanno in fondo come **circuito** (ripetizioni ferme, 15 s tra gli esercizi, 60 s tra i giri, un giro in più, fino a quattro, tranne nelle settimane leggere). A chi è avanzato, senza niente con cui aggiungere carico e con almeno quattro esercizi facili nell'ultimo mese, Oggi consiglia un attrezzo (`corpoLiberoFinito` in `consigli.dart`; chiuso, non torna per 30 giorni). Il livello sale al massimo una volta al mese (28 giorni, anche dall'inizio del piano: `partenzaLivello`), con tre voti "facile" di fila oppure se nelle ultime tre sedute tre quarti degli esercizi a corpo libero erano al massimo delle ripetizioni (`sempreAlMassimo`) e in un mese nessuna seduta è stata dura; mai nelle due settimane dopo un dolore o una seduta non finita. Sotto i 30 minuti recuperi da 45 s e due allungamenti, così ci stanno quattro esercizi. Sotto i 40 minuti chi è avanzato fa tre serie, ma due da cinque sedute a settimana: lì serve varietà. Da cinque sedute a settimana la stessa parte cambia esercizi a ogni ritorno (`ritorno` in `_scegli`). Gli attrezzi si chiedono al primo avvio a chi sceglie la forza (non con "Inizia oggi"). Un allenamento saltato tre volte di fila nello stesso giorno si propone di spostarlo in un giorno in cui ci si allena (`daSpostare` in `consigli.dart`): il calendario cambia solo se l'utente tocca "Sposta". La **corsa di chi parte da zero** va a tappe (`_tappeDaZero` in `generatore_endurance.dart`): una a settimana, una in più se è facile, una in meno se è dura, fa male o si salta la settimana; il tempo che avanza si cammina. Il volume cresce del 10% o di uno scatto da 5 minuti; il lungo di uno scatto alla volta e, senza una gara, fino a 1,5 volte il tempo a disposizione (2 per chi corre già). Un voto nella norma non accorcia mai il piano. Chi ha fatto almeno metà della settimana ritrova quella dopo tutto il tempo scelto. Ogni quarta settimana è leggera. Dopo **12 settimane allenate** (chi parte da zero a correre: finite le tappe) la durata è al massimo e cresce l'intensità: `maturo` conta i blocchi, ogni blocco ha un tema diverso (`_tema`, ne ruotano tre: corsa Fartlek, Tempo run e Ripetute; bici e nuoto cambiano tratti e distanze), a ogni giro i recuperi si accorciano (`_giro`) e il lungo finisce più svelto (`_finaleMaturo`); si torna alle sedute di prima se una è pesante o dopo tre settimane di stop. Nel **nuoto** i metri hanno un tetto che dipende solo da tempo e passo, mai dai metri già fatti (altrimenti sale da solo con i mesi), e sono vasche intere della piscina scritta dall'utente (`vascaM`, 25 se non si sa). Ogni seduta deve durare quanto c'è scritto: il tempo che avanza va nel riscaldamento (`test/piano_maturo_test.dart` prova fino a tre anni). I minuti da mostrare sono `state.minutiDi(riga)`: nel piano c'è solo il tempo a disposizione. Dopo una modifica prova le persone finte: `flutter test tool/simula_utenti_test.dart` (con `--dart-define=SETTIMANE=26` per sei mesi).
- **Schede da condividere** (`lib/scheda_condivisa.dart`): una scheda in un CSV solo, senza date né dati di chi la manda; si manda da `SchedaScreen` e si riceve con `ApriSchedaActivity.kt` (file aperto da un'altra app) o da "Importa una scheda". Mai salvarla da sola: si apre in `SchedaScreen` (`ricevuta`) e decide l'utente. Chi al primo avvio dice di avere un personal trainer (`Profilo.trainer`, `configuraConTrainer`) non riceve nessun piano dell'app: settimana tipo e calendario li scrivono le schede (`calendarioDaSchede` in `lib/scheda.dart`), finché non crea lui un piano. Una colonna nuova di `schedeEserciziHeader` entra da sola nel file.
- **Tutto il programma** (`lib/previsti.dart`): piano, circuiti e brick stanno in elenchi diversi. Chi mostra o conta gli allenamenti da fare usa `state.previstiIl(giorno)` e `state.avanzamento(lunedi, oggi)`, mai `state.piano` da solo.
- **Dati dell'app**: CSV nella cartella privata. I nuovi file devono rispettare `^[a-z0-9_]+\.csv$`, altrimenti non entrano nel backup. Le colonne nuove si aggiungono **in fondo**, e le righe vecchie devono restare leggibili.

## 4. Comandi

```sh
flutter pub get
dart format lib test                        # formattazione
flutter analyze                             # deve dare "No issues found!"
flutter test                                # tutti i test devono passare
flutter build apk --release --split-per-abi --dart-define=COMMIT=$(git rev-parse --short HEAD) # APK firmato, arm64 ~42 MB
adb -s <seriale> install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

- **Firma**: `android/key.properties` (fuori da git, modello in `key.properties.example`). Un APK di debug ha un'altra firma e non si installa sopra quello di rilascio.
- **Telefono** (numero di serie in `NOTE_PRIVATE.md`, qui `<seriale>`): installa **senza avviare** l'app; niente tocchi né screenshot se non li chiede l'utente. In Git Bash, per i percorsi dentro `adb shell` usa `MSYS_NO_PATHCONV=1`.
- **Senza cavo**: Debug wireless + Tailscale (telefono su un Wi-Fi qualsiasi). `adb connect <IP Tailscale del telefono>:<porta>`: l'IP è in `NOTE_PRIVATE.md`, la porta la comunica l'utente (cambia quando il Debug wireless si riaccende). Poi usa `adb -s <ip>:<porta>` al posto del numero di serie.
- **Versione** (`version:` in `pubspec.yaml`, `MAJOR.MINOR.PATCH+build`): la **1.0.0** (17/11/2026) è la prima versione pubblica.
  - **Resta ferma su `staging`**, anche a ogni installazione e negli APK dei tester: le prove si riconoscono dal **commit**, che l'APK mostra nel Profilo ("versione 1.0.0 (33) · prova a1b2c3d") grazie a `--dart-define=COMMIT=...` nel comando di build.
  - Si alza **solo quando l'utente decide di portare `staging` su `main`**: su `staging`, subito prima dell'unione, una volta sola per tutte le modifiche dall'ultima unione:
    - solo correzioni o piccoli ritocchi → PATCH (1.0.0 → 1.0.1);
    - funzioni nuove → MINOR (1.0.1 → 1.1.0);
    - cambi che rompono i dati o le abitudini di chi usa l'app → MAJOR (1.1.0 → 2.0.0), solo dopo averlo chiesto all'utente.
  - **Solo esercizi o animazioni** (niente cambiato nel codice dell'app): `staging` si porta su `main` **senza alzare la versione**. Non esce nessun APK e nessun avviso di aggiornamento; il catalogo arriva da solo a chi ha l'app.
  - Il numero di build (`+N`) sale di 1 insieme alla versione e **non scende mai**: Android rifiuta di installare un numero più basso sopra uno più alto (per questo dopo la 1.12.4+32 si è ripartiti da 0.1.0+32).
  - **Numeri già occupati** da etichette della vecchia numerazione: 1.7.0, 1.9.2, 1.11.1 e 1.12.3. Con questi `release.yml` non pubblica niente: prima di alzare la versione guarda `git ls-remote --tags origin` e, se il numero c'è già, usa il successivo.
  - Attuale: `1.9.5+51` (su `main` e `staging`).
- **Installazione a ogni aggiornamento di `staging`**: dopo il push prova sempre a installare sul telefono. Prima la stessa Wi-Fi (`adb mdns services`, poi `adb connect <ip>:<porta>`), poi Tailscale. Se non è raggiungibile, dillo e installa alla prima occasione.
- **APK per gli amici (tester)**: è lo **stesso APK di `staging` installato sul telefono**, con la stessa versione e lo stesso nome (`Avidididadi-<versione>.apk`, niente "staging" nel nome). Copialo in `Desktop\Avidididadi-<versione>.apk` (togliendo quello vecchio) **solo quando l'utente lo chiede**.
  - Insieme all'APK: aggiorna `CHANGELOG.md` (novità rispetto all'ultima versione distribuita, per chi usa l'app: estremamente sintetico, una riga per punto, nessun a capo dentro le righe) e la stessa sezione tradotta in `CHANGELOG.en.md` e `CHANGELOG.el.md` e copia quella sezione sul Desktop come `Avidididadi-<versione>-novita.txt`, togliendo quello vecchio.
- **Modifiche ai file con script**: scrivi gli script Python con lo strumento Write. Gli heredoc di bash rovinano `\'` e `\n`.

## 5. Linee guida grafiche (stile "Pulse")

- **Mai colori fissi nei widget**: usa `Theme.of(context).colorScheme`, `Pulse.di(context)` e `coloreSport(sport)`.
- **Ogni modifica grafica va controllata nelle 4 combinazioni** (fondo chiaro o scuro × accento rosso o neon).
- Il resto (colori, caratteri, componenti, forme, spaziature, UX) è in `.claude/rules/stile-pulse.md`: si carica da solo quando lavori sull'interfaccia; se serve altrove, leggilo.

### Marchio e materiale promozionale (immagini, reel, post, pagine)

- **Prima di preparare il materiale, chiedi all'utente** dove e come mettere il logo (quando è possibile chiederlo).
- **Il nome si scrive `#avidididadi`**, in Liberation Sans corsivo di peso normale, come `stileMarchio` (`lib/tema.dart`): mai in Space Grotesk o Manrope.
- **Il logo sta in una fascia nera orizzontale** che va da un bordo all'altro dello schermo, come lo sfondo di un adesivo allungato, con il nome chiaro al centro.
- Colori e caratteri di Pulse (`.claude/rules/stile-pulse.md`) valgono anche fuori dall'app. Le schermate si prendono da `tool/schermate`, senza gli inviti di Oggi che chiedono informazioni.

## 6. Convenzioni di codice

- **Nomi in italiano**: classi `PascalCase` (`PianoRiga`, `SuperficiePulse`), funzioni e variabili `camelCase` (`coloreSport`, `valutaSeduta`), privati con `_`. I file in `snake_case` italiano.
- **Commenti** brevi in italiano, con `///` sopra classi e funzioni pubbliche, che spiegano il *perché*. Testi dell'interfaccia in italiano semplice.
- **Logica pura** (generatori, calcoli, parsing) in file senza Flutter UI, testabile. Le schermate leggono `AppState` con `ListenableBuilder` e chiamano i suoi metodi `Future`, che salvano e poi chiamano `notifyListeners()`.
- **Modelli** immutabili con `toRow()` e `static X? da(Tabella, riga)` per i CSV, più `copyWith` se serve.
- **Native**: un solo `MethodChannel('avidididadi/avvio')`; le liste numeriche arrivano "piatte" (`DoubleArray`).
- **Test**: per ogni logica nuova un test in `test/<area>_test.dart`, con dati realistici (anche casi reali dell'utente).
- **Testi visibili**: mai stringhe fisse. Ogni testo nuovo va in **tutti e tre** gli ARB (`app_it.arb`, `app_en.arb` e `app_el.arb`), con gli stessi segnaposto `{p0}`… di tipo `Object`; poi `flutter gen-l10n` e commit anche dei file generati. Il controllo è in `test/lingua_test.dart`.
- **Dati in italiano**: i valori salvati nei CSV (sport `Corsa`, fasce `Mattina`, tipi `Lento`, intensità `zona 2`, `passo 5:00/km`) restano in italiano in ogni lingua, perché il codice li confronta e li rilegge. A schermo si traducono con `mostra()` / `mostraTesto()` (`lib/l10n/vocabolario.dart`); un nome nuovo salvato nei dati va aggiunto lì.
- **Prima di consegnare**: `dart format`, `flutter analyze` senza problemi, `flutter test` tutto verde.

### Sicurezza e privacy (non rompere)

- Health Connect **solo lettura**. GPS solo durante l'allenamento di corsa, camminata e bici, o di un'altra attività se l'utente lo sceglie all'inizio. Bluetooth (battito e sensori della bici) solo con la modalità allenamento o la pagina "I miei sensori" aperta. Contapassi del telefono (permesso "Attività fisica") solo durante l'allenamento di corsa e camminata.
- Chiavi API (assistente e intervals.icu) solo in `flutter_secure_storage`: mai in CSV, backup o log.
- Ollama in `http` solo verso la rete locale o Tailscale (`baseOllama` / `retePrivata`).
- Il pulsante ▶ del widget passa dall'alias non esportato `.AvviaDaWidget`. La ricezione dall'assistente esterno (`.RiceviDaAgente`) è attiva solo se l'assistente è collegato, e le risposte valgono solo con il codice giusto.
- `allowBackup=false`: il backup è quello dell'app.
- GPX: massimo 20 MB.
- All'assistente non vanno mai nome, foto o percorsi GPS.
- Se cambiano i dati raccolti, aggiorna l'informativa (`privacy_screen.dart`) e alza `versioneTermini`.

## 7. Regola Git (obbligatoria)

Repository: `https://github.com/BraveBanana420/avidididadi`, branch principale `main`. Identità dei commit: `BraveBanana420 <347462779+BraveBanana420@users.noreply.github.com>`.

- **Dove si lavora**:
  - **`staging`**: tutte le modifiche, piccole e grandi, si fanno qui e si installano sul telefono da qui. Commit e push su `staging`, che non si cancella mai;
  - **`main`**: la versione stabile, destinata a diventare pubblica. Resta ferma finché l'utente non decide di rilasciare l'aggiornamento: solo allora si unisce `staging` (`git merge --no-ff staging`, poi push). Mai modifiche dirette su `main`;
  - **rami `funzione/<nome-breve>`**: solo se una funzione grossa va provata a parte. Nascono da `staging` e tornano in `staging`; dopo l'unione si cancellano, anche su GitHub;
  - **APK per gli amici (tester)**: da `staging`, senza etichetta (si riconosce dal commit mostrato nell'app). Quando `main` riceve una versione nuova di `pubspec.yaml` (di solito unendo la PR da `staging`), la GitHub Action `release.yml` crea da sola l'etichetta `v<versione>`, compila l'APK firmato e lo pubblica nelle Releases; se la versione ha già l'etichetta non fa niente. Funziona anche caricando a mano l'etichetta (`git tag -a v<versione>`, poi `git push origin v<versione>`), che deve essere uguale alla versione di `pubspec.yaml`. Le sessioni nel cloud non possono caricare etichette: per portare `staging` su `main` aprono una PR da `staging` verso `main`. Mai spostare un'etichetta già caricata.
  - **CI**: `ci.yml` controlla ogni pull request (testi generati, formattazione, analisi, test, APK di debug). Le PR esterne vanno verso `staging`.
  - **Su `main` solo da `staging`**: ogni PR di lavoro (anche dai rami delle sessioni nel cloud, `ccr-…`) va **verso `staging`**, mai verso `main`. L'unica PR verso `main` è quella da `staging` per il rilascio. `solo-da-staging.yml` gira su ogni PR: è verde verso `staging` e fallisce verso `main` da altri rami. Il ruleset "protezione" su GitHub (tutti i rami tranne `funzione/*`, `ccr-*` e `claude/*`, con l'amministratore che può scavalcarlo) chiede che quel controllo sia verde e vieta cancellazioni e force push. Se `main` riceve qualcosa che `staging` non ha, si riporta subito in `staging` con una PR da `main` verso `staging`.
  - **APK di prova firmato**: `apk-staging.yml`, a ogni push su `staging` (o a mano da Actions), con gli stessi Secrets di `release.yml`. L'APK arm64 `Avidididadi-<versione>.apk` sta negli Artifacts del lavoro per 30 giorni. Così si installa anche senza PC (per esempio dalle sessioni nel cloud). Senza Secrets si ferma con un avviso.
- **Al termine di ogni modifica completata e funzionante esegui sempre**:
  1. `git add` dei file della modifica;
  2. `git commit` con un **messaggio chiaro in italiano** che descriva la modifica;
  3. `git push` sul branch corrente su GitHub.
- **Prima del push verifica che il progetto compili senza errori**: `flutter analyze` senza problemi, `flutter test` verde e, se hai toccato codice Android, `flutter build apk --release --split-per-abi`.
- **Non committare mai file sensibili**: chiavi, password, token, `.env`, `key.properties`, `*.jks`, `backup/`, `NOTE_PRIVATE.md`, APK. Verifica che siano nel `.gitignore`.
  - Il controllo `tool/git-hooks/pre-commit` (attivo con `git config core.hooksPath tool/git-hooks`) blocca segreti, email personali, percorsi della cartella utente di Windows e indirizzi Tailscale. Se blocca un commit, sposta il dato in `NOTE_PRIVATE.md`: **non aggirarlo**.
- **Se il push fallisce, spiega all'utente il motivo** invece di forzarlo: **mai** `git push --force`, né altre riscritture della storia già caricata.
