import 'dart:math' as math;

import 'catalogo_nuovo.dart';
import 'esercizi.dart';
import 'generatore_mobilita.dart';
import 'models.dart';
import 'registro_forza.dart';
import 'l10n/lingua.dart';

/// Obiettivi del piano di forza, con una spiegazione breve per la scelta.
Map<String, (String, String)> get obiettivi => {
  'forza': ('Forza', l10n.pocheRipetizioniCarichiAlti),
  'ipertrofia': (l10n.massaMuscolare, l10n.ripetizioniMediePiuVolume),
  'resistenza': (l10n.resistenzaMuscolare, l10n.tanteRipetizioniRecuperiBrevi),
  'generale': (l10n.formaGenerale, l10n.equilibrioTraForzaMuscoli),
};

Map<String, (String, String)> get livelli => {
  'principiante': (l10n.principiante, l10n.tiAlleniPesiPoco),
  'intermedio': (l10n.intermedio, l10n.tiAlleniCostanzaAlmeno),
  'avanzato': (l10n.avanzato, l10n.tiAlleniAnniConosci),
};

/// Serie, ripetizioni, recupero e fatica per ogni obiettivo.
class _Parametri {
  final int serie;
  final (int, int) rip; // con sovraccarico
  final (int, int) ripCorpoLibero;
  final int secondi; // esercizi a tenuta (plank)
  final int recupero; // secondi tra le serie
  final int rpe;
  const _Parametri(
    this.serie,
    this.rip,
    this.ripCorpoLibero,
    this.secondi,
    this.recupero,
    this.rpe,
  );
}

const _parametri = {
  'forza': _Parametri(4, (5, 6), (6, 10), 30, 120, 8),
  'ipertrofia': _Parametri(3, (8, 12), (10, 15), 40, 75, 8),
  'resistenza': _Parametri(3, (15, 20), (15, 25), 50, 45, 7),
  'generale': _Parametri(3, (10, 12), (10, 15), 40, 60, 7),
};

/// Esercizi a tenuta: si misurano in secondi. Dopo quelli di forza ci sono gli
/// allungamenti e i rulli, che vanno a fine allenamento e non nel riscaldamento.
const _aTenuta = {
  'Plank',
  'Side_Bridge',
  'Knee_Side_Plank',
  'Copenhagen_Plank',
  'Dead_Hang',
  'Dolphin_Hold',
  'High_Plank',
  'Hollow_Hold',
  'Wall_Sit',
  'Weighted_Wall_Sit',
  'Wall_Handstand_Hold',
  'Worlds_Greatest_Stretch',
  'Cat_Stretch',
  'Childs_Pose',
  'Kneeling_Hip_Flexor',
  'Seated_Floor_Hamstring_Stretch',
  'Calf_Stretch_Hands_Against_Wall',
  'Standing_Soleus_And_Achilles_Stretch',
  'Runners_Stretch',
  'Upper_Back_Stretch',
  'Shoulder_Stretch',
  'Triceps_Stretch',
  'Quadriceps-SMR',
  'Calves-SMR',
  'Iliotibial_Tract-SMR',
  'Hamstring-SMR',
  'Piriformis-SMR',
  'Rhomboids-SMR',
  'Cobra_Pose',
  'Downward_Dog',
  'Chair_Pose',
  'Warrior_2',
  'Deep_Squat_Hold',
  'Forward_Fold',
  'Tree_Pose',
  'Butterfly_Hold',
  'Warrior_1',
  'Warrior_3',
  'On_Your_Side_Quad_Stretch',
  'Camel_Pose',
  'Triangle_Pose',
  'Extended_Side_Angle_Pose',
  'Happy_Baby_Pose',
  'Seated_Forward_Bend',
  'Relaxation_Pose',
  'Pigeon_Pose',
  'Advanced_Quad_Stretch',
  'Half_Moon_Pose',
  'Cow_Face_Arms',
  'Forearm_Stretch',
  'Lying_Glute_Stretch',
  'Pancake_Stretch',
  'Lying_Side_Stretch',
  'Standing_Side_Stretch',
};

const _gambe = {'squat', 'affondo', 'cerniera', 'polpacci', 'pliometria'};

/// Sequenza di schemi di movimento per tipo di sessione, in ordine di priorità.
const _sessioni = {
  'Corpo intero A': [
    'squat',
    'cerniera',
    'spinta_orizzontale',
    'trazione_orizzontale',
    'core',
    'spalle',
    'braccia',
    'affondo',
    'polpacci',
  ],
  // Schiena e addome qui vengono prima: in 20 minuti ci stanno tre esercizi, e
  // nella A sono gambe e spinta.
  'Corpo intero B': [
    'affondo',
    'trazione_verticale',
    'core',
    'spinta_verticale',
    'cerniera',
    'braccia',
    'spalle',
    'squat',
    'polpacci',
  ],
  'Corpo intero C': [
    'squat',
    'cerniera',
    'spinta_orizzontale',
    'trazione_verticale',
    'core',
    'total_body',
    'spalle',
    'affondo',
    'braccia',
  ],
  'Parte alta': [
    'spinta_orizzontale',
    'trazione_orizzontale',
    'spinta_verticale',
    'trazione_verticale',
    'spalle',
    'braccia',
    'core',
  ],
  'Parte bassa': [
    'squat',
    'cerniera',
    'affondo',
    'polpacci',
    'core',
    'pliometria',
  ],
};

/// Se per uno schema non c'è nessun esercizio fattibile, si prova il suo simile.
const _alternative = {
  'trazione_verticale': 'trazione_orizzontale',
  'trazione_orizzontale': 'trazione_verticale',
  'spinta_verticale': 'spinta_orizzontale',
  'squat': 'affondo',
  'affondo': 'squat',
};

/// Corse impegnative: il giorno prima la forza tiene leggere le gambe.
const _corseImpegnative = {'lungo', 'fartlek', 'tempo run'};

/// I riscaldamenti, a rotazione. Il primo è anche quello dei circuiti; ha lo
/// squat, quindi non apre le sedute che cominciano proprio con lo squat.
const _riscaldamenti = [
  ['Arm_Circles', 'Hip_Circles_prone', 'Lunge_And_Reach', 'Bodyweight_Squat'],
  [
    'Dynamic_Chest_Stretch',
    'Standing_Hip_Circles',
    'Standing_Knee_Hug',
    'Bird_Dog',
  ],
  [
    'Arm_Circles',
    'Spinal_Stretch',
    'Lunge_And_Reach',
    'Pelvic_Tilt_Into_Bridge',
  ],
];

/// Nel riscaldamento questi si fanno con tutti e due i lati insieme.
const _senzaLato = {'Dynamic_Chest_Stretch', 'Pelvic_Tilt_Into_Bridge'};

/// La schiena a corpo libero, quando manca l'attrezzatura per le trazioni.
const _schienaLibera = ['Superman_Pull', 'Superman'];

/// Movimenti da imparare con qualcuno: tre serie da dieci non hanno senso, e
/// nel piano automatico non si mettono.
const _daImparare = {'Kettlebell_Turkish_Get-Up_Squat_style'};

/// Pose da fermi che però affaticano le gambe o chiedono equilibrio: a fine
/// seduta servono allungamenti veri.
const _nonDefaticano = {
  'Chair_Pose',
  'Warrior_1',
  'Warrior_2',
  'Warrior_3',
  'Half_Moon_Pose',
  'Tree_Pose',
  'Extended_Side_Angle_Pose',
  'Advanced_Quad_Stretch',
};

const _livelliAmmessi = {
  'principiante': {'principiante'},
  'intermedio': {'principiante', 'intermedio'},
  'avanzato': {'principiante', 'intermedio', 'avanzato'},
};

const _conPeso = [
  'manubri',
  'kettlebell',
  'dischi',
  'palla_medica',
  'bilanciere',
];

class PianoForza {
  final List<WorkoutStep> passi;
  final List<ProgrammaRiga> programma;
  const PianoForza(this.passi, this.programma);
}

DateTime _lunedi(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// Prefisso degli id dei workout generati, per riconoscerli e sostituirli.
const prefissoForza = 'forza_';

/// Da quante ripetizioni (o secondi, per le tenute) un esercizio a corpo libero
/// è ormai facile: di più non fa diventare più forti. Per la resistenza venti
/// ripetizioni sono normali.
int sogliaFacile(String esercizio, String obiettivo) => aTenuta(esercizio)
    ? _secondiFacili
    : math.max(
        _ripetizioniFacili,
        (_parametri[obiettivo] ?? _parametri['generale']!).ripCorpoLibero.$2,
      );

/// Crea i workout di forza per le sessioni Forza del [piano] dal giorno [da] in poi.
/// I blocchi di 4 settimane si contano da [inizio].
PianoForza generaPianoForza({
  required List<PianoRiga> piano,
  required List<Esercizio> esercizi,
  required Attrezzatura attrezzatura,
  required String obiettivo,
  required String livello,
  required DateTime inizio,
  required DateTime da,
  int regolazione =
      0, // passi di carico decisi dai feedback (vedi feedback.dart)
  // Com'è andato ogni esercizio, dalle serie segnate (vedi registro_forza.dart).
  List<RisultatoEsercizio> risultati = const [],
  // Quando sono arrivati gli esercizi aggiunti dopo (vedi esercizi_nuovi.dart).
  Map<String, DateTime> arrivi = const {},
  // Le sedute già in calendario: da quelle passate si vede cosa si è usato,
  // anche se le serie non sono state segnate.
  List<WorkoutStep> precedenti = const [],
}) {
  final par = _parametri[obiettivo] ?? _parametri['generale']!;
  final ammessi = _livelliAmmessi[livello] ?? _livelliAmmessi['intermedio']!;
  final perId = {for (final e in esercizi) e.id: e};
  bool usabile(Esercizio e) =>
      e.fattibile(attrezzatura) &&
      ammessi.contains(e.livello) &&
      !_daImparare.contains(e.id);

  int settimanaDi(DateTime d) => math.max(
    0,
    // Arrotondato: con l'ora legale una settimana può avere un'ora in meno.
    (_lunedi(d).difference(_lunedi(inizio)).inHours / (24 * 7)).round(),
  );
  final fatti = [
    for (final x in risultati)
      if (perId[x.esercizio] case final e? when e.corpoLibero) (e, x),
  ]..sort((a, b) => a.$2.data.compareTo(b.$2.data));

  /// Se a corpo libero, tra quelli alla portata di chi è a [d], ce n'è uno
  /// chiaramente più duro di [e]: allora non è [e] a dire se si è pronti.
  bool cePiuDuro(Esercizio e, int d) => esercizi.any(
    (x) =>
        x.tipo == 'forza' &&
        x.corpoLibero &&
        x.schema == e.schema &&
        x.difficolta > e.difficolta + 1 &&
        x.difficolta <= d &&
        usabile(x),
  );

  /// La difficoltà giusta per uno schema nel [blocco]: parte dal livello, sale
  /// di due (su dieci) a ogni blocco e segue le ripetizioni riuscite davvero.
  int difficoltaPer(String schema, int blocco) {
    var d = switch (livello) {
      'principiante' => 2,
      'avanzato' => 6,
      _ => 4,
    };
    var ultimo = 0;
    var pronto = true; // riesce già in quelli del blocco che finisce
    for (final (e, x) in fatti.where((f) => f.$1.schema == schema)) {
      final b = settimanaDi(x.data) ~/ 4;
      final eraA = d;
      if (pronto) d += _passoDifficolta * (b - ultimo);
      ultimo = b;
      // I voti alzano le ripetizioni richieste: mancare un numero gonfiato non
      // vuol dire che l'esercizio sia troppo difficile.
      final riesce =
          !aTenuta(e.id) &&
          x.media >= par.ripCorpoLibero.$1 * quotaInsufficiente;
      d = switch (x.esito) {
        EsitoEsercizio.insufficiente when !riesce => math.min(
          d,
          e.difficolta - 1,
        ),
        EsitoEsercizio.giusto ||
        EsitoEsercizio.insufficiente => math.max(d, e.difficolta),
        EsitoEsercizio.superato => math.max(d, e.difficolta + _passoDifficolta),
      };
      d = d.clamp(1, difficoltaMax);
      if (d > eraA) pronto = false; // da provare
      // Una variante più facile, messa per cambiare, non dice niente su quella
      // dura.
      if (!cePiuDuro(e, d)) {
        pronto = aTenuta(e.id)
            ? x.esito != EsitoEsercizio.insufficiente
            : x.media >= par.ripCorpoLibero.$1;
      }
    }
    // Chi non è pronto resta lì ancora un blocco.
    final avanti = blocco - ultimo - (pronto ? 0 : 1);
    return (d + _passoDifficolta * math.max(0, avanti))
        .clamp(1, difficoltaMax)
        .toInt();
  }

  RisultatoEsercizio? ultimoDi(String id) =>
      fatti.where((f) => f.$1.id == id).lastOrNull?.$2;

  bool ormaiFacile(Esercizio e) {
    final x = e.corpoLibero ? ultimoDi(e.id) : null;
    return x != null && x.media >= sogliaFacile(e.id, obiettivo);
  }

  final primoLunedi = _lunedi(inizio);
  DateTime inizioBlocco(int blocco) => DateTime(
    primoLunedi.year,
    primoLunedi.month,
    primoLunedi.day + 28 * blocco,
  );
  // Si riparte sempre dall'inizio del blocco, anche se poi si tengono solo i
  // giorni da [da]: così le scelte di una settimana non dipendono dal giorno in
  // cui si rifà il piano, e per quattro settimane gli esercizi non cambiano.
  final bloccoOra = settimanaDi(da) ~/ 4;
  final lunediBlocco = inizioBlocco(bloccoOra);
  final daQui = lunediBlocco.isBefore(da) ? lunediBlocco : da;
  final scelte = _Scelte();
  final fattiDavvero = <(DateTime, String)>[];
  for (final x in precedenti) {
    if (x.fase != 'principale' || !x.id.startsWith(prefissoForza)) continue;
    final d = DateTime.tryParse(x.id.substring(prefissoForza.length));
    if (perId[x.esercizio] case final e?
        when d != null && d.isBefore(daQui) && !d.isBefore(primoLunedi)) {
      scelte.fatto(e, d, settimanaDi(d) ~/ 4);
    }
    if (d != null && d.isBefore(da)) fattiDavvero.add((d, x.esercizio));
  }

  /// Se [e] c'è già nei sei giorni prima di [data]. Nei giorni passati conta la
  /// seduta di allora, non quella ricalcolata adesso.
  bool inSettimana(Esercizio e, DateTime data) {
    final settePrima = DateTime(data.year, data.month, data.day - 7);
    bool vicino(DateTime d) => d.isAfter(settePrima) && d.isBefore(data);
    return fattiDavvero.any((f) => f.$2 == e.id && vicino(f.$1)) ||
        scelte.giorniDi(e).any((d) => !d.isBefore(da) && vicino(d));
  }

  /// Con gli attrezzi la difficoltà è la tecnica, o quanta forza ci vuole prima
  /// ancora di aggiungere peso (le trazioni alla sbarra).
  bool troppoDuro(Esercizio e, int blocco) {
    if (e.corpoLibero) return false;
    final tetto =
        switch (livello) {
          'principiante' => 4,
          'avanzato' => difficoltaMax,
          _ => 6,
        } +
        math.min(blocco, 2);
    if (e.difficolta > tetto) return true;
    if (!e.attrezzi.any((g) => g.any(_controIlCorpo.contains))) return false;
    // Qui non si può togliere peso: se non riesce, per due mesi altro.
    final x = risultati.where((x) => x.esercizio == e.id).lastOrNull;
    return x != null &&
        x.esito == EsitoEsercizio.insufficiente &&
        blocco - settimanaDi(x.data) ~/ 4 < 2;
  }

  // Una sessione di forza per giorno (la prima, se ce n'è più di una).
  final giorni = <DateTime, PianoRiga>{};
  for (final r in piano) {
    if (stessoSport(r.sport, 'Forza') && !r.data.isBefore(daQui)) {
      giorni.putIfAbsent(r.data, () => r);
    }
  }
  final date = giorni.keys.toList()..sort();
  final corsePerData = <DateTime, String>{
    for (final r in piano)
      if (stessoSport(r.sport, 'Corsa')) r.data: r.tipo.toLowerCase(),
  };
  // Quante sessioni di forza ci sono in ogni settimana del piano (per scegliere lo schema).
  final contaSettimana = <DateTime, List<DateTime>>{};
  for (final d in {
    for (final r in piano)
      if (stessoSport(r.sport, 'Forza')) r.data,
  }.toList()..sort()) {
    (contaSettimana[_lunedi(d)] ??= []).add(d);
  }

  final passi = <WorkoutStep>[];
  final programma = <ProgrammaRiga>[];
  for (final data in date) {
    final primaDi = passi.length;
    final riga = giorni[data]!;
    final durata = riga.durataMin > 0 ? riga.durataMin : 45;
    final settimana = contaSettimana[_lunedi(data)]!;
    final k = settimana.indexOf(data);
    final nomeSessione = settimana.length >= 4
        ? (k.isEven ? 'Parte alta' : 'Parte bassa')
        : [
            'Corpo intero A',
            'Corpo intero B',
            'Corpo intero C',
            // Con una sola seduta a settimana si alternano A e B, altrimenti
            // sarebbe la stessa per un mese intero.
          ][settimana.length == 1 ? settimanaDi(data) % 2 : k % 3];
    final settimane = settimanaDi(data);
    final int blocco = settimane ~/ 4;
    final int sb = settimane % 4; // 0-2 progressione, 3 scarico
    final domani = corsePerData[DateTime(data.year, data.month, data.day + 1)];
    final gambeLeggere = domani != null && _corseImpegnative.contains(domani);

    final id = '$prefissoForza${isoData(data)}';
    final nome = l10n.settimana4(nomeSessione, sb + 1);
    var ordine = 0;
    WorkoutStep passo(
      String fase,
      Esercizio e, {
      String serie = '',
      String rip = '',
      String intensita = '',
      String recupero = '',
      String note = '',
      int circuito = 0,
    }) => WorkoutStep(
      id: id,
      sport: 'Forza',
      nome: nome,
      durataTot: durata,
      ordine: ++ordine,
      fase: fase,
      descrizione: e.nome,
      serie: serie,
      ripetizioni: rip,
      distanzaM: '',
      durataMin: '',
      intensita: intensita,
      recuperoS: recupero,
      note: note,
      esercizio: e.id,
      circuito: circuito,
      recuperoGiriS: circuito > 0 ? _recuperoGiri : 0,
    );

    // Riscaldamento: qualche minuto di movimenti leggeri, ogni volta diversi.
    final conSquat = _sessioni[nomeSessione]!.first == 'squat';
    final riscaldamento = <Esercizio>[];
    for (final (e, rip) in riscaldamentoForza(
      perId,
      variante: conSquat
          ? 1 + (settimane + k ~/ 2) % 2
          : const [2, 0, 0, 1][settimane % 4],
    )) {
      riscaldamento.add(e);
      passi.add(passo('riscaldamento', e, rip: rip));
    }

    // Parte principale: esercizi in ordine di priorità finché c'è tempo.
    // In venti minuti gli allungamenti sono due: il tempo serve agli esercizi.
    final minMobilita = (durata * 0.2)
        .round()
        .clamp(durata < _sedutaMinima ? 4 : 6, 12)
        .toInt();
    final budget = (durata - _minutiRiscaldamento - minMobilita) * 60;
    // Con poco tempo si recupera un po' meno e ci sta un esercizio in più; la
    // forza pura e la massa no, lì il recupero serve.
    final svelta =
        durata < _sedutaMinima && par.serie <= 3 && obiettivo != 'ipertrofia';
    final int recupero = svelta
        ? math.min(par.recupero, _recuperoBreve)
        : par.recupero;
    // Quanti esercizi ci sono comunque, anche se il conto del tempo (largo per
    // quelli da un lato e poi dall'altro) direbbe di fermarsi.
    final almeno = svelta && durata >= 20 ? 4 : 3;
    var usato = 0;
    final scelti = <Esercizio>[];
    // Da cinque sedute in su la stessa parte torna tre volte a settimana: a
    // ogni ritorno cambiano gli esercizi.
    final ritorno = settimana.length >= 5 ? k ~/ 2 : null;
    final schemi = [
      for (final s in _sessioni[nomeSessione]!)
        if (!(gambeLeggere && s == 'pliometria')) s,
      if (!gambeLeggere &&
          (obiettivo == 'resistenza' || obiettivo == 'generale') &&
          !_sessioni[nomeSessione]!.contains('pliometria'))
        'pliometria',
    ];
    // Quelli ormai facili e già fatti in settimana vanno in fondo: tornano solo
    // se senza di loro la seduta resta corta.
    final coda = [for (final s in schemi) (s, false)];
    // Gli esercizi facili rimasti, con quante serie: vedi il circuito in fondo.
    final facili = <(Esercizio, int)>[];
    final passiPrincipali = passi.length;
    for (var i = 0; i < coda.length; i++) {
      final (schema, rimandato) = coda[i];
      if (rimandato && scelti.length >= almeno && usato >= budget * 0.75) {
        break;
      }
      final fatte = [...riscaldamento, ...scelti];
      // La scelta vale per tutto il blocco: è ripetendo lo stesso esercizio che
      // si vede il miglioramento.
      final posto = (blocco, nomeSessione, ritorno, schema);
      var scelto = scelte.perPosto[posto];
      if (scelto == null || fatte.contains(scelto)) {
        final arrivoMassimo = inizioBlocco(blocco);
        scelto = _scegli(
          esercizi,
          schema,
          (e) => usabile(e) && !troppoDuro(e, blocco),
          fatte,
          obiettivo,
          blocco: blocco,
          sessione: _sessioni.keys.toList().indexOf(nomeSessione),
          ritorno: ritorno,
          difficoltaPer: difficoltaPer,
          superato: (e) => ultimoDi(e.id)?.esito == EsitoEsercizio.superato,
          ormaiFacile: ormaiFacile,
          appenaArrivato: (e) => arrivi[e.id]?.isAfter(arrivoMassimo) ?? false,
          scelte: scelte,
          data: data,
        );
        if (scelto != null) scelte.perPosto[posto] = scelto;
      }
      final e = scelto;
      if (e == null) continue;
      if (!rimandato && ormaiFacile(e) && inSettimana(e, data)) {
        coda.add((schema, true));
        continue;
      }
      var serie =
          par.serie +
          // Chi comincia fa una serie in meno solo nel primo mese.
          (livello == 'principiante'
              ? (blocco == 0 ? -1 : 0)
              : livello == 'avanzato'
              ? 1
              : 0);
      // Con poco tempo meglio più esercizi e una serie in meno: con tre serie
      // in 30 minuti resterebbero fuori la schiena o l'addome. Chi è avanzato
      // ne tiene tre, ma non da cinque sedute in su: lì le serie ci sono già e
      // manca la varietà.
      if (durata < _sedutaBreve &&
          par.serie <= 3 &&
          obiettivo != 'ipertrofia') {
        serie = math.min(
          serie,
          livello == 'avanzato' && settimana.length < 5 ? 3 : 2,
        );
      }
      final serieIntere = serie;
      if (sb == 3) serie--; // settimana di scarico
      if (gambeLeggere && _gambe.contains(schema)) serie--;
      serie = math.max(2, serie);
      final tenuta = aTenuta(e.id);
      // I feedback spostano il peso se ce n'è più d'uno, altrimenti ripetizioni e secondi.
      final pesiEs = _pesiDisponibili(e, attrezzatura);
      final suPeso = pesiEs.length > 1;
      final extra = sb == 3 ? 0 : sb; // +1 ripetizione a settimana nel blocco
      // Quello che è riuscito l'ultima volta conta più della tabella.
      final prima = ultimoDi(e.id);
      // Nuovo per chi si allena già in questo movimento: si parte dal basso,
      // senza le ripetizioni guadagnate con quello più facile.
      final maiProvato =
          e.corpoLibero &&
          prima == null &&
          fatti.any((f) => f.$1.schema == e.schema);
      final passate = prima == null
          ? 1
          // Se era troppo, prima di aggiungere bisogna riuscirci.
          : prima.esito == EsitoEsercizio.insufficiente || regolazione < 0
          ? 0
          : math.max(1, settimane - settimanaDi(prima.data));
      int secondi = math.max(
        15,
        par.secondi +
            (maiProvato
                ? 5 * math.min(0, regolazione)
                : 10 * extra + 5 * regolazione),
      );
      if (tenuta && prima != null && prima.media < secondi) {
        secondi = math.max(
          10,
          math.min(secondi, (prima.media ~/ 5 + passate) * 5),
        );
      }
      // Su un lato solo la serie si fa due volte: destra e sinistra.
      // Si conta la seduta intera: in quella di scarico non devono entrare più
      // esercizi, o non sarebbe più leggera.
      final int lavoro = (tenuta ? par.secondi : 45) * (e.lati ? 2 : 1);
      final int tempo = serieIntere * (lavoro + recupero) + _cambioEsercizio;
      // Se questo è troppo lungo, uno più breve dopo può starci ancora.
      if (scelti.length >= almeno && usato + tempo > budget + durata * 6) {
        continue;
      }
      usato += tempo;
      scelti.add(e);
      scelte.fatto(e, data, blocco);

      if (ormaiFacile(e)) facili.add((e, serie));

      final (lo, hi) = e.corpoLibero ? par.ripCorpoLibero : par.rip;
      final daFeedback = suPeso ? 0 : 2 * regolazione;
      int minimo = math.max(
        3,
        lo + (maiProvato ? math.min(0, daFeedback) : extra + daFeedback),
      );
      if (e.corpoLibero && !tenuta && prima != null) {
        final media = prima.media.floor();
        if (media < minimo) {
          minimo = math.max(3, math.min(minimo, media + passate));
        } else if (prima.esito == EsitoEsercizio.superato && sb != 3) {
          minimo = math.max(minimo, math.min(media, _ripetizioniMax));
        }
      }
      final massimo = minimo + math.max(2, hi - lo);
      final rip = switch ((tenuta, e.lati)) {
        (true, true) => l10n.secondiPerLato(secondi),
        (true, false) => '$secondi s',
        (false, true) => l10n.ripetizioniPerLato('$minimo-$massimo'),
        (false, false) => '$minimo-$massimo',
      };
      final peso = _pesoSuggerito(
        e,
        attrezzatura,
        livello,
        suPeso ? regolazione : 0,
        ultimo: risultati.where((x) => x.esercizio == e.id).lastOrNull,
        nuovoBlocco: sb == 0,
      );
      final note = [
        if (peso.isNotEmpty) peso,
        // Chi ne fa due resta a due: si recupera con meno ripetizioni.
        if (sb == 3)
          serieIntere > 2
              ? l10n.settimanaScaricoSerieMeno
              : l10n.settimanaScaricoPiuLeggera,
        // Solo se è vero: i feedback e le serie fatte possono cambiare i numeri.
        if (!tenuta && regolazione == 0 && minimo == lo + extra) ...[
          if (sb == 1) l10n.settimana2RipetizionePiu,
          if (sb == 2) l10n.settimana3DueRipetizioni,
        ],
        if (gambeLeggere && _gambe.contains(schema))
          l10n.gambeLeggereDomaniHai(_nomeCorsa(domani)),
      ].join(' ');
      passi.add(
        passo(
          'principale',
          e,
          serie: '$serie',
          rip: rip,
          intensita: l10n.n10Fatica(par.rpe),
          recupero: '$recupero',
          note: note,
        ),
      );
    }

    // Quelli facili senza uno più duro: aggiungere ripetizioni non serve, di
    // fila e con poco recupero invece si fatica. Le ripetizioni restano ferme e,
    // nello stesso tempo, ci sta un giro in più.
    if (livello != 'principiante' && facili.length >= 2) {
      final ids = {for (final (e, _) in facili) e.id};
      final altri = [
        for (final x in passi.skip(passiPrincipali))
          if (!ids.contains(x.esercizio)) x,
      ];
      passi.removeRange(passiPrincipali, passi.length);
      ordine = riscaldamento.length;
      for (final x in altri) {
        passi.add(x.conId(id, ordine: ++ordine));
      }
      final leggera = sb == 3 || gambeLeggere;
      final serie = facili.map((f) => f.$2).reduce(math.min);
      final giri = leggera ? serie : math.min(serie + 1, _giriMassimi);
      for (final (i, (e, _)) in facili.indexed) {
        final n = sogliaFacile(e.id, obiettivo);
        passi.add(
          passo(
            'principale',
            e,
            serie: '$giri',
            rip: switch ((aTenuta(e.id), e.lati)) {
              (true, true) => l10n.secondiPerLato(n),
              (true, false) => '$n s',
              (false, true) => l10n.ripetizioniPerLato('$n-${n + 5}'),
              (false, false) => '$n-${n + 5}',
            },
            intensita: l10n.n10Fatica(par.rpe),
            recupero: '$_recuperoCircuito',
            note: i > 0
                ? ''
                : [
                    l10n.circuitoFacili,
                    if (sb == 3) l10n.settimanaScaricoPiuLeggera,
                  ].join(' '),
            circuito: 1,
          ),
        );
      }
    }

    // Mobilità finale sui muscoli allenati (e su anche e polpacci, per la corsa).
    final allenati = {
      for (final e in scelti) ...{...e.muscoli, ...e.muscoliSecondari},
    };
    for (final e in mobilitaFinale(
      esercizi,
      attrezzatura,
      allenati,
      settimane + k,
      math.max(durata < _sedutaMinima ? 2 : 3, minMobilita ~/ 2),
    )) {
      passi.add(passo('mobilità', e, rip: durataMobilita(e)));
    }

    if (data.isBefore(da)) {
      passi.length = primaDi; // già passato: serviva solo per le scelte
      continue;
    }
    programma.add(ProgrammaRiga(data: data, sport: 'Forza', idWorkout: id));
  }
  return PianoForza(passi, programma);
}

/// Quanto sale la difficoltà a corpo libero ogni quattro settimane.
const _passoDifficolta = 2;

/// Attrezzi con cui si solleva il proprio corpo: il peso non si può scegliere.
const _controIlCorpo = {'sbarra', 'parallele', 'trx'};

/// Cosa è già finito nel piano: serve a non ripetere gli esercizi e a far
/// lavorare i muscoli rimasti indietro.
class _Scelte {
  /// L'esercizio di ogni posto: blocco, seduta, ritorno e movimento.
  final perPosto = <(int, String, int?, String), Esercizio>{};
  final _fatti = <(DateTime, int, Esercizio)>[];

  void fatto(Esercizio e, DateTime data, int blocco) =>
      _fatti.add((data, blocco, e));

  Iterable<DateTime> giorniDi(Esercizio e) =>
      _fatti.where((f) => f.$3.id == e.id).map((f) => f.$1);

  /// L'ultimo blocco in cui c'era [e], -1 se mai.
  int ultimoBlocco(Esercizio e) =>
      _fatti.fold(-1, (b, f) => f.$3.id == e.id ? math.max(b, f.$2) : b);

  /// Se nel blocco di prima [e] cadeva già in questo giorno della settimana:
  /// altrimenti chi è solo in fondo alla classifica dei muscoli avrebbe ogni
  /// mese lo stesso posto.
  bool stessoGiorno(Esercizio e, DateTime data) {
    final b = ultimoBlocco(e);
    return _fatti.any(
      (f) => f.$2 == b && f.$3.id == e.id && f.$1.weekday == data.weekday,
    );
  }

  /// Quanto hanno lavorato nell'ultima settimana i muscoli di [e], in media: i
  /// secondari contano la metà.
  double lavoro(Esercizio e, DateTime data) {
    final da = DateTime(data.year, data.month, data.day - 7);
    final muscoli = <String, double>{};
    for (final (d, _, x) in _fatti) {
      if (!d.isAfter(da) || d.isAfter(data)) continue;
      for (final m in x.muscoli) {
        muscoli[m] = (muscoli[m] ?? 0) + 1;
      }
      for (final m in x.muscoliSecondari) {
        muscoli[m] = (muscoli[m] ?? 0) + 0.5;
      }
    }
    var somma = 0.0;
    for (final m in e.muscoli) {
      somma += muscoli[m] ?? 0;
    }
    for (final m in e.muscoliSecondari) {
      somma += (muscoli[m] ?? 0) / 2;
    }
    final quanti = e.muscoli.length + e.muscoliSecondari.length / 2;
    return quanti == 0 ? 0 : somma / quanti;
  }

  /// Il migliore di [opzioni], alla pari di difficoltà: prima quelli che non si
  /// fanno da più tempo o che stavano in un altro giorno, così ruotano tutti; poi chi allena i muscoli che hanno
  /// lavorato meno; infine a rotazione da [turno].
  Esercizio migliore(
    List<Esercizio> opzioni, {
    required DateTime data,
    required int turno,
  }) {
    final n = opzioni.length;
    final voti = [
      for (var i = 0; i < n; i++)
        if (opzioni[(i + turno) % n] case final e)
          (
            e,
            2 * ultimoBlocco(e) + (stessoGiorno(e, data) ? 1 : 0),
            lavoro(e, data),
          ),
    ];
    return voti
        .reduce(
          (a, b) =>
              b.$2 < a.$2 || (b.$2 == a.$2 && b.$3 < a.$3 - 0.001) ? b : a,
        )
        .$1;
  }
}

const _minutiRiscaldamento = 4;
const _sedutaBreve = 40; // minuti
const _sedutaMinima = 30; // minuti: sotto, ogni secondo conta
const _recuperoBreve = 45; // secondi
const _cambioEsercizio = 15; // secondi per mettersi in posizione
const _saltoMassimo = 3; // voti in più, al massimo, lasciando uno facile
const _ripetizioniFacili = 20; // da qui in su un esercizio è ormai facile
const _secondiFacili = 60; // e una tenuta anche
const _recuperoCircuito = 15; // secondi tra gli esercizi facili in circuito
const _giriMassimi = 4; // di più, con venti ripetizioni, è troppo
const _recuperoGiri = 60; // e tra un giro e l'altro
const _ripetizioniMax = 25; // oltre non ha senso: serve un esercizio più duro

/// I movimenti leggeri che aprono ogni seduta di forza, con quanti farne.
List<(Esercizio, String)> riscaldamentoForza(
  Map<String, Esercizio> perId, {
  int variante = 0,
}) => [
  for (final id in _riscaldamenti[variante % _riscaldamenti.length])
    if (perId[id] case final e?)
      (
        e,
        // L'affondo con apertura è lungo: cinque per lato bastano.
        id == 'Lunge_And_Reach' || id == 'Bird_Dog'
            ? l10n.ripetizioniPerLato('5')
            : e.tipo == 'mobilita' && !_senzaLato.contains(id)
            ? l10n.n10Lato
            : l10n.n10Lenti,
      ),
];

/// Vero per gli esercizi in cui si resta fermi: vanno a secondi, gli altri a
/// ripetizioni.
bool aTenuta(String esercizio) =>
    _aTenuta.contains(esercizio) ||
    (catalogoNuovo?.tenute.contains(esercizio) ?? false);

/// Le [ripetizioni] scritte dall'assistente per [e]: un allungamento va sempre a
/// tempo, anche se le ha scritte come un movimento ("10 per lato").
String allungamentoATempo(Esercizio? e, String ripetizioni) {
  if (e == null || e.tipo != 'mobilita' || !aTenuta(e.id)) return ripetizioni;
  final aTempo = RegExp(r'\d\s*(s\b|sec|min|δευτ|λεπτ|")');
  return aTempo.hasMatch(ripetizioni) ? ripetizioni : durataMobilita(e);
}

String _nomeCorsa(String? tipo) => switch (tipo) {
  'lungo' => l10n.lungo,
  'fartlek' => l10n.fartlek,
  _ => l10n.tempoRun,
};

/// Sceglie un esercizio per lo schema, ruotando tra le opzioni a ogni blocco.
/// A corpo libero le opzioni sono quelle della difficoltà giusta.
Esercizio? _scegli(
  List<Esercizio> esercizi,
  String schema,
  bool Function(Esercizio) usabile,
  List<Esercizio> giaScelti,
  String obiettivo, {
  required int blocco,
  required int sessione,
  required int Function(String schema, int blocco) difficoltaPer,
  required bool Function(Esercizio) superato,
  required bool Function(Esercizio) ormaiFacile,
  required bool Function(Esercizio) appenaArrivato,
  required _Scelte scelte,
  required DateTime data,
  // Con cinque o più sedute: quante volte questa parte è già tornata nella
  // settimana (null con meno sedute).
  int? ritorno,
}) {
  /// Con due sole scelte la terza seduta (C) avrebbe quella della prima (A).
  int turno(int quante) =>
      (blocco +
          (ritorno ?? 0) +
          (quante == 2 && sessione == 2 ? 1 : sessione)) %
      quante;
  Esercizio migliore(List<Esercizio> tra) =>
      scelte.migliore(tra, data: data, turno: turno(tra.length));
  final schienaFatta = giaScelti.any((e) => _schienaLibera.contains(e.id));
  for (final s in [
    schema,
    if (_alternative[schema] != null) _alternative[schema]!,
  ]) {
    var opzioni = esercizi
        .where(
          (e) =>
              e.tipo == 'forza' &&
              e.schema == s &&
              usabile(e) &&
              !giaScelti.contains(e) &&
              !(schienaFatta && _schienaLibera.contains(e.id)),
        )
        .toList();
    if (opzioni.isEmpty) continue;
    // Un esercizio arrivato a blocco iniziato aspetta il prossimo, se si può.
    final diSempre = opzioni.where((e) => !appenaArrivato(e)).toList();
    if (diSempre.isNotEmpty) opzioni = diSempre;
    // Se c'è l'attrezzatura si preferisce il sovraccarico, tranne per la resistenza.
    if (obiettivo != 'resistenza') {
      final caricati = opzioni.where((e) => !e.corpoLibero).toList();
      if (caricati.isNotEmpty) return migliore(caricati);
    }
    var libere = opzioni.where((e) => e.corpoLibero).toList();
    if (libere.isEmpty) return migliore(opzioni);
    var giusta = difficoltaPer(s, blocco);
    // Chi ne fa tante passa a uno almeno pari, senza salti: se non c'è, resta
    // quello facile.
    final facili = libere.where(ormaiFacile).map((e) => e.difficolta);
    if (facili.isNotEmpty) {
      final facile = facili.reduce(math.max);
      final nuovi = [
        for (final e in libere)
          if (!ormaiFacile(e) &&
              e.difficolta >= facile - 1 &&
              e.difficolta <= math.max(giusta, facile + _saltoMassimo))
            e,
      ];
      if (nuovi.isNotEmpty) {
        libere = nuovi;
        giusta = math.max(
          giusta,
          nuovi.map((e) => e.difficolta).reduce(math.min),
        );
      }
    }
    final sotto = libere.where((e) => e.difficolta <= giusta).toList();
    // Niente di abbastanza facile: il più facile che c'è.
    final cima = sotto.isEmpty
        ? libere.map((e) => e.difficolta).reduce(math.min)
        : sotto.map((e) => e.difficolta).reduce(math.max);
    // Un voto di differenza è come niente: si alternano.
    final prime = [
      for (final e in libere)
        if (e.difficolta <= cima && e.difficolta >= cima - 1) e,
    ];
    if (ritorno != null && ritorno > 0) {
      // Il più duro si fa a inizio settimana; nei ritorni gli altri, dal più
      // difficile in giù e anche se già facili: qui conta non ripetere sempre
      // lo stesso gesto.
      final altri = [
        for (final e in prime)
          if (scelte.ultimoBlocco(e) < blocco) e,
      ];
      for (var d = cima - 2; d > 0 && altri.length < 2; d--) {
        altri.addAll(
          libere.where(
            (e) => e.difficolta == d && scelte.ultimoBlocco(e) < blocco,
          ),
        );
      }
      return migliore(altri.isEmpty ? prime : altri);
    }
    // La prima seduta della settimana ha sempre la variante più difficile tra
    // quelle alla portata; le altre, per variare, anche quella subito sotto.
    if (ritorno != null || sessione == 0 || prime.length > 1) {
      return migliore(prime);
    }
    return migliore([
      ...prime,
      for (final e in libere)
        if (e.difficolta < cima - 1 && e.difficolta >= cima - 3 && !superato(e))
          e,
    ]);
  }
  if (schema.startsWith('trazione')) {
    final schiena = [
      for (final id in _schienaLibera)
        for (final e in esercizi)
          if (e.id == id && usabile(e) && !giaScelti.contains(e)) e,
    ];
    if (schiena.isNotEmpty) return migliore(schiena);
  }
  return null;
}

/// Esercizi di mobilità più utili per i muscoli allenati, a rotazione.
List<Esercizio> mobilitaFinale(
  List<Esercizio> esercizi,
  Attrezzatura a,
  Set<String> allenati,
  int rotazione,
  int quanti,
) {
  final opzioni = esercizi
      // Solo allungamenti da fermi: i movimenti servono a scaldarsi.
      .where(
        (e) =>
            e.tipo == 'mobilita' &&
            aTenuta(e.id) &&
            !_nonDefaticano.contains(e.id) &&
            e.fattibile(a),
      )
      .toList();
  if (opzioni.isEmpty) return [];
  final n = opzioni.length;
  int punteggio(Esercizio e) {
    final m = {...e.muscoli, ...e.muscoliSecondari};
    // Anche, femorali e polpacci contano di più: servono alla corsa.
    final corsa = m.intersection({
      'quadriceps',
      'hamstring',
      'calves',
      'gluteal',
    }).length;
    return 2 * m.intersection(allenati).length + corsa;
  }

  final ordinati = [for (var i = 0; i < n; i++) opzioni[(i + rotazione) % n]]
    ..sort((x, y) => punteggio(y).compareTo(punteggio(x)));
  // I più adatti sono sempre gli stessi: si alternano con quelli subito dopo.
  final adatti = ordinati.take(quanti * 3).toList();
  return [
    for (var i = 0; i < math.min(quanti, adatti.length); i++)
      adatti[(rotazione * quanti + i) % adatti.length],
  ];
}

/// Frase con il peso di partenza indicativo tra quelli disponibili;
/// poi i feedback lo correggeranno.
/// Fatica prevista (da 1 a 10) per l'obiettivo, con cui si confrontano i feedback.
int faticaObiettivo(String obiettivo) =>
    (_parametri[obiettivo] ?? _parametri['generale']!).rpe;

/// Pesi disponibili per l'esercizio (vuoto se è a corpo libero o col bilanciere).
List<double> _pesiDisponibili(Esercizio e, Attrezzatura a) {
  final chiave = _attrezzoConPeso(e, a);
  return chiave.isEmpty || chiave == 'bilanciere'
      ? const []
      : a[chiave] ?? const [];
}

String _attrezzoConPeso(Esercizio e, Attrezzatura a) {
  if (e.corpoLibero) return '';
  final gruppo = e.attrezzi.firstWhere(
    (g) => g.every(a.containsKey),
    orElse: () => const [],
  );
  return _conPeso.firstWhere(gruppo.contains, orElse: () => '');
}

///
/// Se si sa quanto ha usato l'ultima volta si parte da lì: a inizio blocco, se
/// era arrivato al massimo, un peso in più; se non ci riusciva, uno in meno.
String _pesoSuggerito(
  Esercizio e,
  Attrezzatura a,
  String livello,
  int passi, {
  RisultatoEsercizio? ultimo,
  bool nuovoBlocco = false,
}) {
  if (e.corpoLibero) return '';
  final kg = ultimo?.kg ?? 0;
  final scatto = switch (ultimo?.esito) {
    EsitoEsercizio.superato when nuovoBlocco => 1,
    EsitoEsercizio.insufficiente => -1,
    _ => 0,
  };
  final gruppo = e.attrezzi.firstWhere(
    (g) => g.every(a.containsKey),
    orElse: () => const [],
  );
  final chiave = _conPeso.firstWhere(gruppo.contains, orElse: () => '');
  if (chiave.isEmpty) return '';
  if (chiave == 'bilanciere') {
    if (kg > 0) {
      final disco = _gambe.contains(e.schema) ? 5.0 : 2.5;
      return l10n.pesoCircaKg(fmtNum(math.max(disco, kg + scatto * disco)));
    }
    return l10n.partiSolaBarraAggiungi;
  }
  final pesi = a[chiave] ?? const [];
  if (pesi.isEmpty) return '';
  if (pesi.length == 1) {
    return l10n.pesoKg(
      attrezzoDa(chiave)!.nome.toLowerCase(),
      fmtNum(pesi.first),
    );
  }
  final quota =
      switch (livello) {
        'principiante' => 0.2,
        'avanzato' => 0.7,
        _ => 0.45,
      } +
      (_gambe.contains(e.schema) ? 0.2 : 0);
  final base = ((pesi.length - 1) * math.min(quota, 1.0)).round();
  var i = base + passi;
  final usato = pesi.lastIndexWhere((p) => p <= kg);
  if (kg > 0 && usato >= 0) {
    // I voti possono ancora spingere più su (o più giù) di quanto usato.
    final reale = usato + scatto;
    i = passi > 0
        ? math.max(i, reale)
        : passi < 0
        ? math.min(i, reale)
        : reale;
  }
  final p = pesi[i.clamp(0, pesi.length - 1)];
  return l10n.pesoCircaKg(fmtNum(p));
}
