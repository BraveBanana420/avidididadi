import 'dart:math' as math;

import 'adattamento.dart';
import 'assistente.dart';
import 'carico.dart';
import 'models.dart';
import 'obiettivo.dart';
import 'l10n/lingua.dart';
import 'potenza.dart';
import 'test_soglia.dart';

/// Piani di corsa, camminata, nuoto e bici sulle sessioni della settimana tipo, verso la
/// gara obiettivo (se c'è), con blocchi di 4 settimane e zone personali.

const sportEndurance = ['Corsa', 'Camminata', 'Nuoto', 'Bici'];

/// Da quando contare i blocchi di 4 settimane per chi comincia [oggi]: dalla
/// settimana in corso se ne resta più di metà (fino a giovedì), altrimenti da
/// lunedì. Così chi comincia nel fine settimana non perde la prima settimana.
DateTime inizioBlocchi(DateTime oggi) => oggi.weekday <= DateTime.thursday
    ? soloData(oggi)
    : DateTime(oggi.year, oggi.month, oggi.day + 8 - oggi.weekday);

/// Se ha senso contare gli "esercizi" di una seduta: sì per forza e
/// mobilità, no per corsa, nuoto, bici e camminata, dove i blocchi sono
/// riscaldamento, parte centrale e defaticamento, non esercizi.
bool contaEsercizi(String sport) => !sportEndurance.contains(normSport(sport));

/// Prefisso degli id dei workout generati per uno sport (es. "corsa_2026-10-23").
String prefissoEndurance(String sport) => '${sport.toLowerCase()}_';

bool idEndurance(String id) =>
    sportEndurance.any((s) => id.startsWith(prefissoEndurance(s)));

/// Il giorno dopo la fine (un lunedì) di un piano di [settimane] settimane che
/// comincia il giorno [da].
DateTime finePiano(DateTime da, int settimane) {
  final l = lunediDi(inizioBlocchi(da));
  return DateTime(l.year, l.month, l.day + 7 * settimane);
}

/// L'inizio dei blocchi quando un piano finito il giorno [ultimo] continua dal
/// giorno [da]: le settimane di pausa non contano, e dopo un mese o più
/// fermi si ripete l'ultimo blocco.
DateTime inizioDopoPausa(DateTime inizio, DateTime ultimo, DateTime da) {
  final l = lunediDi(ultimo);
  final ripresa = lunediDi(inizioBlocchi(da));
  final pausa = settimaneTra(DateTime(l.year, l.month, l.day + 7), ripresa);
  if (pausa <= 0) return inizio;
  final nuovo = DateTime(
    inizio.year,
    inizio.month,
    inizio.day + 7 * (pausa < 4 ? pausa : pausa + 4),
  );
  return nuovo.isAfter(ripresa) ? ripresa : nuovo;
}

/// Chi parte da zero arriva pian piano alla corsa continua: per ogni tappa i
/// minuti di corsa tra un minuto di cammino e l'altro. Una tappa a settimana;
/// ogni quarta settimana è leggera e torna due tappe indietro.
const _tappeDaZero = [2, 2, 3, 3, 4, 5, 6, 8, 10, 12, 15];

/// La tappa della [settimana], spostata di [spostamento] da com'è andata.
int _tappaDaZero(int settimana, int spostamento, bool scarico) => math.max(
  0,
  settimana -
      settimana ~/ 4 -
      (settimana % 4 == 3 ? 2 : 0) +
      spostamento -
      (scarico && settimana % 4 != 3 ? 1 : 0),
);

/// Di quante tappe chi parte da zero è avanti o indietro rispetto al
/// calendario: una settimana facile ne vale una in più, una pesante o senza
/// corse una in meno. Mai più di una a settimana: il fiato migliora prima di
/// tendini e ginocchia.
int _spostamentoDaZero(
  List<(DateTime, EsitoSeduta)> esiti,
  List<Sessione> storico,
  String sport,
  DateTime lunInizio,
  DateTime da,
) {
  final oraLunedi = lunediDi(da);
  final settimane = settimaneTra(lunInizio, oraLunedi);
  var out = 0;
  for (var i = 0; i <= settimane; i++) {
    final lunedi = DateTime(
      lunInizio.year,
      lunInizio.month,
      lunInizio.day + 7 * i,
    );
    // Chi comincia nel fine settimana ha già corso prima del primo lunedì.
    bool dentro(DateTime d) =>
        lunediDi(d) == lunedi ||
        (i == 0 && d.isBefore(lunedi) && lunedi.difference(d).inDays <= 3);
    final suoi = [
      for (final (d, e) in esiti)
        if (dentro(d)) e,
    ];
    if (suoi.contains(EsitoSeduta.pesante)) {
      out--;
    } else if (suoi.contains(EsitoSeduta.facile)) {
      out++;
    } else if (suoi.isEmpty &&
        lunedi.isBefore(oraLunedi) &&
        !storico.any((s) => stessoSport(s.sport, sport) && dentro(s.data))) {
      out--;
    }
    out = math.max(out, -_tappaDaZero(math.max(0, i), 0, false));
  }
  return out;
}

/// Poi due settimane di corsa continua facile, quattro con qualche allungo e
/// quattro di fartlek; da qui in avanti il piano è quello di tutti.
const _allunghiDaZero = 16, _fartlekDaZero = 20, _finitoDaZero = 24;

/// Tetto del lungo di corsa (minuti) in base alla gara.
const _tettoLungo = {
  '5k': 70,
  '10k': 90,
  'mezza': 120,
  'maratona': 180,
  'sprint': 75,
  'olimpico': 90,
  '703': 120,
  'ironman': 180,
};

/// Tetto della camminata lunga (minuti): un'escursione di mezza giornata
/// nello storico non deve diventare la seduta di ogni settimana.
const _tettoCamminata = 120;

/// Dopo quante settimane allenate la durata è ormai al massimo e il piano
/// continua a crescere con l'intensità (chi parte da zero a correre: quando ha
/// finito le sue tappe).
const _settimaneMaturo = 12;

/// Quante settimane di [sport] sono state allenate davvero da [lunInizio] a
/// [lunOra]. Un mese di stop non è allenamento: dopo tre settimane vuote di
/// fila si torna indietro di due blocchi.
int _settimaneAllenate(
  List<Sessione> storico,
  String sport,
  DateTime lunInizio,
  DateTime lunOra,
) {
  final fatte = {
    for (final s in storico)
      if (stessoSport(s.sport, sport)) lunediDi(s.data),
  };
  var n = 0, vuote = 0;
  for (var i = 0; i < settimaneTra(lunInizio, lunOra); i++) {
    if (fatte.contains(
      DateTime(lunInizio.year, lunInizio.month, lunInizio.day + 7 * i),
    )) {
      n++;
      vuote = 0;
    } else if (++vuote == 3) {
      n = math.max(0, n - 8);
    }
  }
  return n;
}

/// Il tema del blocco di chi è già allenato: ne ruotano tre, così ogni mese si
/// lavora su qualcosa di diverso. [maturo] conta i blocchi, da 1.
int _tema(int maturo) => (maturo - 1) % 3;

/// Quante volte si è già passati da tutti i temi: ogni volta un po' più duri.
int _giro(int maturo) => math.min(3, (maturo - 1) ~/ 3);

/// La parte finale più svelta delle sedute lunghe di chi è già allenato: la
/// durata non sale più, quindi cresce il ritmo. Al massimo un quarto, e la
/// prima settimana del blocco resta tutta facile.
int _finaleMaturo(int maturo, int sb, int durata) =>
    maturo == 0 || sb == 0 || sb == 3
    ? 0
    : math.min(5 * math.min(maturo, 4), durata ~/ 20 * 5);

class PianoEndurance {
  final List<WorkoutStep> passi;
  final List<ProgrammaRiga> programma;

  /// Tipo di seduta deciso per (giorno, sport), da mostrare nel calendario.
  final Map<(DateTime, String), String> tipi;
  const PianoEndurance(this.passi, this.programma, this.tipi);
}

/// Una seduta da generare: giorno, sport, ruolo nella settimana e durata.
class _Seduta {
  final DateTime data;
  final String sport;
  final String ruolo; // lento, qualita, lungo (corsa); tecnica, soglia (nuoto); z2, intervalli, lungo (bici); come la corsa (camminata)
  final int durata;
  final String tipo; // scelto dall'assistente, se la seduta è fissa
  final bool fissa; // tipo e durata decisi dall'assistente: non si toccano
  const _Seduta(
    this.data,
    this.sport,
    this.ruolo,
    this.durata, {
    this.tipo = '',
    this.fissa = false,
  });

  _Seduta conDurata(int minuti) =>
      _Seduta(data, sport, ruolo, minuti, tipo: tipo, fissa: fissa);
}

const _tipiQualita = {
  'Fartlek',
  'Tempo run',
  'Ripetute',
  'Ritmo gara',
  'Allunghi',
};

/// Come cresce il carico quando i feedback dicono che è facile (o cala quando
/// è duro): sedute più lunghe, più intense a parità di tempo, o prima
/// l'intensità e poi la durata.
const progressioneAuto = 'auto';

Map<String, (String, String)> get modiProgressione => {
  'durata': (l10n.durata, l10n.sedutePiuLunghe5),
  'intensita': (l10n.intensita, l10n.stessaDurataPiuSforzo),
  progressioneAuto: (l10n.auto, l10n.primaIntensitaFino2),
};

/// Divide i passi di regolazione [r] in (passi di durata, passi di intensità).
(int, int) dividiProgressione(int r, String modo) => switch (modo) {
  'durata' => (r, 0),
  'intensita' => (0, r),
  _ => (r - r.clamp(-2, 2).toInt(), r.clamp(-2, 2).toInt()),
};

/// Gli sport con sedute future decise dall'assistente che l'app non prepara
/// ancora: senza passi quelle sedute non potrebbero partire.
Set<String> sportDaAttivare(
  List<PianoRiga> piano,
  Set<String> attivi,
  DateTime oggi,
) => {
  for (final r in piano)
    if (!r.data.isBefore(oggi) &&
        rigaDaAssistente(r) &&
        sportEndurance.contains(normSport(r.sport)) &&
        !attivi.contains(normSport(r.sport)))
      normSport(r.sport),
};

/// Ruolo di una seduta dal suo tipo (per quelle decise dall'assistente).
String _ruoloDi(String sport, String tipo) {
  final t = tipo.toLowerCase();
  if (eTest(tipo)) return 'test';
  if (tipoLungo(t)) return 'lungo';
  return switch (sport) {
    'Corsa' =>
      t.isEmpty || t.contains('lento') || t.contains('recupero')
          ? 'lento'
          : 'qualita',
    'Camminata' => t.contains('svelto') ? 'qualita' : 'lento',
    'Nuoto' => t.contains('soglia') ? 'soglia' : 'tecnica',
    _ => t.contains('intervalli') ? 'intervalli' : 'z2',
  };
}

PianoEndurance generaPianoEndurance({
  required List<PianoRiga> piano,
  required List<Sessione> storico,
  required Set<String> sport,
  required DateTime inizio,
  required DateTime da,
  Obiettivo? obiettivo,
  int?
  passoCritico, // passo di riferimento in piscina (s/100 m), dai dati reali
  Map<String, int> regolazione = const {}, // per sport, dai feedback (vecchio)
  // Esiti dei feedback per sport: se ci sono, la progressione viene da qui.
  Map<String, List<(DateTime, EsitoSeduta)>> esiti = const {},
  Map<String, String> progressione =
      const {}, // per sport: durata, intensità, auto
  bool principiante = false, // si parte da zero: prima solo corse facili
  bool lungo = true, // falso: niente seduta lunga, durano tutte uguale
  int? ftpBici, // per i watt del test in bici
  bool rampaBici = false, // c'è il rullo smart: test a rampa in ERG
  int vascaM = 25, // la vasca dell'ultima nuotata scritta a mano
}) {
  final passi = <WorkoutStep>[];
  final programma = <ProgrammaRiga>[];
  final tipi = <(DateTime, String), String>{};

  for (final sp in sport) {
    // Una seduta per giorno e sport, raggruppate per settimana.
    final perSettimana = <DateTime, List<PianoRiga>>{};
    final visti = <DateTime>{};
    for (final r in piano.toList()..sort((a, b) => a.data.compareTo(b.data))) {
      // Anche le sedute già passate di questa settimana: senza, il giorno del
      // lungo sembrerebbe l'unica della settimana e cambierebbe ruolo.
      if (!stessoSport(r.sport, sp) ||
          r.data.isBefore(lunediDi(da)) ||
          !visti.add(r.data)) {
        continue;
      }
      (perSettimana[lunediDi(r.data)] ??= []).add(r);
    }
    // Il riferimento è preso all'inizio del blocco in corso, così rigenerando
    // il piano durante il blocco le durate non salgono da sole.
    final lunInizio = lunediDi(inizio);
    final bloccoDa = math.max(0, settimaneTra(lunInizio, lunediDi(da)) ~/ 4);
    final inizioBlocco = DateTime(
      lunInizio.year,
      lunInizio.month,
      lunInizio.day + 28 * bloccoDa,
    );
    // Chi comincia da venerdì a domenica ha il primo blocco da lunedì, ma le
    // sedute fatte prima contano già.
    final esitiDa = bloccoDa == 0
        ? inizioBlocco.subtract(const Duration(days: 3))
        : inizioBlocco;
    final base = _base(storico, sp, inizioBlocco);
    // Il lungo però segue quello fatto davvero: se nelle ultime 4 settimane
    // la seduta più lunga ha superato il riferimento del blocco, si riparte
    // da lì (anche oltre il tetto della gara, perché l'hai già fatto).
    final lungoFatto = _base(storico, sp, da).lungoMin;
    // Con dei feedback la progressione viene solo dall'adattamento (contano
    // quelli del blocco in corso: la base riparte dai dati recenti).
    final esitiSp = esiti[sp] ?? const [];
    final ad = esitiSp.isEmpty
        ? null
        : adatta([
            for (final e in esitiSp)
              if (!e.$1.isBefore(esitiDa)) e,
          ], modo: progressione[sp] ?? progressioneAuto);
    // Volume delle due settimane prima, per il tetto del +10%.
    var prima1 = _volumeFatto(storico, sp, lunediDi(da));
    var prima2 = _volumeFatto(
      storico,
      sp,
      lunediDi(da).subtract(const Duration(days: 7)),
    );
    // Una settimana più indietro conta un po' meno: dopo una seduta saltata e
    // poi lo scarico, senza questa le sedute resterebbero corte per settimane.
    var prima3 = _volumeFatto(
      storico,
      sp,
      lunediDi(da).subtract(const Duration(days: 14)),
    );
    // Chi comincia ora ha la prima settimana incompleta: una seduta sola non
    // può fare da riferimento, o il tetto accorcerebbe tutte le successive.
    final primaIntera = inizio.weekday == DateTime.monday
        ? lunInizio
        : lunInizio.add(const Duration(days: 7));
    final daPoco = !storico.any(
      (s) =>
          stessoSport(s.sport, sp) &&
          s.data.isBefore(esitiDa) &&
          esitiDa.difference(s.data).inDays <= 28,
    );
    final spostamento = principiante && sp == 'Corsa'
        ? _spostamentoDaZero(esitiSp, storico, sp, lunInizio, da)
        : 0;
    final perData = [...esitiSp]..sort((a, b) => a.$1.compareTo(b.$1));
    final pesanteDaPoco = perData.any(
      (x) =>
          x.$2 == EsitoSeduta.pesante && da.difference(x.$1).inDays.abs() < 10,
    );
    final ultimoPesante = perData.lastOrNull?.$2 == EsitoSeduta.pesante;
    final allenate = _settimaneAllenate(storico, sp, lunInizio, lunediDi(da));
    var lungoPrima = lungoFatto; // il più lungo fatto o già messo nel piano
    for (final e in perSettimana.entries) {
      final settimane = math.max(0, settimaneTra(lunInizio, e.key));
      // Chi è rimasto indietro con la corsa comincia dopo anche la qualità.
      // Chi corre già di continuo prima del previsto, invece, la anticipa.
      final raggiunta = _tappaDaZero(settimane, spostamento, false);
      final int percorse = spostamento > 0
          ? raggiunta < _tappeDaZero.length
                ? settimane
                : math.max(settimane, 3 + raggiunta)
          : math.max(0, settimane + spostamento);
      final daZero = principiante && percorse < _finitoDaZero;
      final sb = settimane % 4; // 0-2 progressione, 3 scarico
      final fase = faseDel(obiettivo, e.key);
      final (passiDurata, passiIntensita) = dividiProgressione(
        regolazione[sp] ?? 0,
        progressione[sp] ?? progressioneAuto,
      );
      var fattore = _fattore(sb, fase, passiDurata);
      // Nelle settimane di scarico l'intensità non sale.
      var scarico = sb == 3 || fase == Fase.scarico || fase == Fase.gara;
      var intensita = scarico ? math.min(0, passiIntensita) : passiIntensita;
      if (ad != null) {
        final settimanaScarico =
            ad.scaricoFino != null && !e.key.isAfter(ad.scaricoFino!);
        final f = fase == Fase.scarico
            ? 0.7
            : fase == Fase.gara
            ? 0.5
            // Ogni quarta settimana si recupera, anche se va tutto bene.
            : settimanaScarico || sb == 3
            ? 0.75
            : 1.0;
        // Un "va bene" non deve accorciare le sedute previste: il piano cresce
        // come da calendario, e solo una seduta pesante lo frena.
        fattore = ad.volume >= 1
            ? f < 1
                  ? f
                  : math.max(ad.volume, _fattore(sb, fase, 0))
            : f * ad.volume;
        // Dopo una seduta pesante (o con dolore) le prossime sono più corte
        // davvero, anche se prima era andata bene.
        if (ultimoPesante && e.key.difference(lunediDi(da)).inDays <= 7) {
          fattore = math.min(fattore, 0.85);
        }
        fattore = fattore.clamp(0.4, 1.5).toDouble();
        scarico = f < 1;
        intensita = scarico ? math.min(0, ad.intensita) : ad.intensita;
      }
      // Quanti blocchi sono passati da quando la durata è al massimo (0 = non
      // ancora). Chi fa fatica, chi prepara una gara vicina e chi ha chiesto di
      // crescere solo in durata restano alle sedute di prima.
      final daZeroCorsa = principiante && sp == 'Corsa';
      final previste = allenate + settimaneTra(lunediDi(da), e.key);
      final alBlocco =
          (daZeroCorsa ? math.min(previste, percorse) : previste) - sb;
      final partenzaMaturo = daZeroCorsa ? _finitoDaZero : _settimaneMaturo;
      final maturo =
          alBlocco < partenzaMaturo ||
              intensita < 0 ||
              ultimoPesante ||
              (progressione[sp] ?? progressioneAuto) == 'durata' ||
              !(fase == Fase.libera || fase == Fase.base)
          ? 0
          : (alBlocco - partenzaMaturo) ~/ 4 + 1;
      List<_Seduta> ruoli(double fat) => _ruoli(
        e.value,
        sp,
        percorse,
        fat,
        base,
        obiettivo,
        daZero,
        lungoFatto,
        lungo,
        lungoPrima,
        pesanteDaPoco && e.key.difference(lunediDi(da)).inDays <= 7,
        maturo > 0 && sb != 3,
      );
      // Le sedute facili restano facili: il finale svelto va in una sola.
      final primaFacile = ruoli(1)
          .where((s) => s.ruolo == 'lento' || s.ruolo == 'z2')
          .firstOrNull
          ?.data;
      // Con corsa e bici insieme i due finali svelti cadono in settimane diverse.
      final conFinale =
          sport.where((x) => siCammina(x) || x == 'Bici').length < 2 ||
          sb == (sp == 'Bici' ? 2 : 1);
      int finaleDi(_Seduta s) => s.fissa || s.ruolo != 'lungo' || !conFinale
          ? 0
          : _finaleMaturo(maturo, sb, s.durata);
      int passiDi(_Seduta s) => s.fissa
          ? 0
          : (s.ruolo == 'lento' || s.ruolo == 'z2') && s.data != primaFacile
          ? math.min(0, intensita)
          : intensita;
      List<(_Seduta, (String, List<WorkoutStep>))> costruisci(
        double fat, [
        List<_Seduta>? sedute,
      ]) => [
        for (final s in sedute ?? ruoli(fat).where((s) => !s.data.isBefore(da)))
          (
            s,
            s.ruolo == 'test'
                ? _test(s, ftpBici, rampaBici)
                : switch (sp) {
                    'Corsa' => _corsa(
                      s,
                      fase,
                      sb,
                      percorse,
                      obiettivo,
                      passiDi(s),
                      daZero,
                      settimane >= _tappeDaZero.length + 3 && spostamento >= 0
                          ? null
                          : _tappaDaZero(settimane, spostamento, scarico),
                      s.fissa ? 0 : maturo,
                      finaleDi(s),
                    ),
                    'Nuoto' => _inVasche(
                      vascaM,
                      _nuoto(
                        s,
                        fase,
                        sb,
                        base,
                        fat,
                        passoCritico,
                        passiDi(s),
                        // Finché nuota poco resta sulle vasche brevi, anche
                        // dopo mesi.
                        principiante && !s.fissa ? settimane : null,
                        s.fissa ? 0 : maturo,
                      ),
                    ),
                    'Camminata' => _camminata(
                      s,
                      passiDi(s),
                      s.fissa ? null : settimane,
                      daZero,
                      s.fissa ? 0 : maturo,
                      sb,
                      finaleDi(s),
                    ),
                    _ => _bici(
                      s,
                      passiDi(s),
                      daZero && !s.fissa ? settimane : null,
                      sb,
                      settimane ~/ 4,
                      s.fissa ? 0 : maturo,
                      finaleDi(s),
                    ),
                  },
          ),
      ];
      var settimana = costruisci(fattore);
      // Tetto: al massimo +10% sulla più impegnativa delle due settimane
      // prima (così dopo uno scarico si torna al livello di prima).
      // La camminata non ne ha bisogno: cresce già poco ed è leggera.
      final senzaTetto =
          sp == 'Camminata' || (daPoco && !e.key.isAfter(primaIntera));
      final riferimento = senzaTetto
          ? 0.0
          : math.max(prima3 * 0.9, math.max(prima1, prima2));
      // Le durate vanno di 5 minuti in 5: con poche sedute corte il 10% è meno
      // di uno scatto, e senza questo minimo non si crescerebbe mai.
      final crescita = math.max(
        riferimento * 1.1,
        riferimento + (sp == 'Nuoto' ? 0 : 5),
      );
      // Saltare una seduta non vuol dire essersi persi: se ha fatto almeno metà
      // del tempo scelto, la settimana dopo quel tempo resta a disposizione.
      final scelto = sp == 'Nuoto'
          ? 0
          : e.value.fold(0, (t, r) => t + r.durataMin);
      final limite = riferimento >= scelto / 2
          ? math.max(crescita, scelto.toDouble())
          : crescita;
      // Della settimana in corso contano anche le sedute già fatte.
      final gia = e.key == lunediDi(da)
          ? _volumeFatto(
              storico.where((s) => s.data.isBefore(da)).toList(),
              sp,
              e.key.add(const Duration(days: 7)),
            )
          : 0.0;
      // Quanto resta. Un'attività in più non svuota il resto della settimana.
      final resta = math.max(
        limite - gia,
        0.7 * _volumeSettimana(sp, settimana.map((x) => x.$2.$2)),
      );
      final desiderate = [for (final (s, _) in settimana) s.durata];
      // Le serie arrotondano i metri: si riduce finché si sta nel limite.
      for (var prova = 0; prova < 6 && riferimento > 0; prova++) {
        final volume = _volumeSettimana(sp, settimana.map((x) => x.$2.$2));
        if (volume <= resta) break;
        fattore *= resta / volume * 0.97;
        settimana = costruisci(fattore);
      }
      // La riduzione accorcia tutte le sedute insieme: i minuti avanzati si
      // ridanno una seduta alla volta, a cominciare dall'ultima (il lungo).
      if (riferimento > 0 && sp != 'Nuoto') {
        final sedute = [for (final (s, _) in settimana) s];
        var avanzo =
            resta - _volumeSettimana(sp, settimana.map((x) => x.$2.$2));
        for (var i = sedute.length - 1; i >= 0; i--) {
          while (!sedute[i].fissa &&
              avanzo >= 5 &&
              sedute[i].durata + 5 <= desiderate[i]) {
            sedute[i] = sedute[i].conDurata(sedute[i].durata + 5);
            avanzo -= 5;
          }
        }
        settimana = costruisci(fattore, sedute);
      }
      prima3 = prima2;
      prima2 = prima1;
      prima1 = _volumeSettimana(sp, settimana.map((x) => x.$2.$2));
      prima1 += gia;
      for (final (s, _) in settimana) {
        if (s.ruolo == 'lungo') lungoPrima = math.max(lungoPrima, s.durata);
      }
      for (final (s, w) in settimana) {
        passi.addAll(w.$2);
        programma.add(
          ProgrammaRiga(data: s.data, sport: sp, idWorkout: w.$2.first.id),
        );
        tipi[(s.data, sp)] = w.$1;
      }
    }
  }
  return PianoEndurance(passi, programma, tipi);
}

/// Volume di una seduta: metri nel nuoto, minuti negli altri sport.
double _volumeSeduta(String sport, List<WorkoutStep> passi) {
  if (sport != 'Nuoto') {
    return passi.isEmpty ? 0 : passi.first.durataTot.toDouble();
  }
  return passi.fold(0.0, (t, p) {
    final m = double.tryParse(p.distanzaM) ?? 0;
    final n = int.tryParse(p.serie) ?? 1;
    return t + m * math.max(1, n);
  });
}

double _volumeSettimana(String sport, Iterable<List<WorkoutStep>> sedute) =>
    sedute.fold(0.0, (t, p) => t + _volumeSeduta(sport, p));

/// Volume fatto nella settimana prima di [lunedi] (metri nel nuoto, minuti
/// negli altri sport).
double _volumeFatto(List<Sessione> storico, String sport, DateTime lunedi) {
  final da = lunedi.subtract(const Duration(days: 7));
  return storico
      .where(
        (s) =>
            stessoSport(s.sport, sport) &&
            !s.data.isBefore(da) &&
            s.data.isBefore(lunedi),
      )
      .fold(
        0.0,
        // Le sedute vanno di 5 minuti in 5: quella da 30 si chiude spesso a 29,
        // perché l'ultimo recupero non si conta, e resta una da 30.
        (t, s) =>
            t +
            (sport == 'Nuoto'
                ? s.distanzaKm * 1000
                : (s.durataMin / 5).ceil() * 5),
      );
}

/// Riferimenti dai dati recenti (ultime 4 settimane): durata della seduta più
/// lunga (corsa, bici) e distanza media in piscina in metri (nuoto).
({int lungoMin, int metri}) _base(
  List<Sessione> storico,
  String sport,
  DateTime da,
) {
  final recenti = storico.where(
    (s) =>
        stessoSport(s.sport, sport) &&
        s.data.isBefore(da) &&
        da.difference(s.data).inDays <= 28,
  );
  // La seduta da 35 si chiude spesso a 34 (l'ultimo recupero non si conta):
  // vale 35, o la crescita si perderebbe a ogni blocco.
  final lungo = recenti.fold(
    0,
    (m, s) => math.max(
      m,
      s.durataMin % 5 >= 3 ? (s.durataMin / 5).ceil() * 5 : s.durataMin,
    ),
  );
  // In piscina la media della settimana migliore: con quella di tutto il mese
  // la settimana di scarico cancellerebbe la crescita del blocco.
  final perSettimana = <DateTime, List<double>>{};
  for (final s in recenti.where((s) => s.distanzaKm > 0)) {
    (perSettimana[lunediDi(s.data)] ??= []).add(s.distanzaKm);
  }
  final metri = perSettimana.values
      .map((l) => (l.reduce((a, b) => a + b) / l.length * 1000).round())
      .fold(0, (int a, b) => math.max(a, b));
  return (lungoMin: lungo, metri: metri);
}

/// Moltiplicatore del volume: +10% a settimana nel blocco, scarico al 75%,
/// fasi finali più corte, e ±5% per ogni passo deciso dai feedback.
double _fattore(int sb, Fase fase, int regolazione) {
  var f = sb == 3 ? 0.75 : 1 + 0.1 * sb;
  if (fase == Fase.scarico) f = 0.7;
  if (fase == Fase.gara) f = 0.5;
  return (f * (1 + 0.05 * regolazione)).clamp(0.4, 1.5).toDouble();
}

int _arrotonda5(double v) => math.max(15, (v / 5).round() * 5);

/// Ruolo di ogni seduta della settimana e sua durata.
List<_Seduta> _ruoli(
  List<PianoRiga> righe,
  String sport,
  int settimane,
  double fattore,
  ({int lungoMin, int metri}) base,
  Obiettivo? obiettivo,
  bool principiante,
  int lungoFatto,
  bool conLungo,
  int lungoPrima,
  bool fermo,
  bool allunghi, // una delle tante corse facili con qualche allungo
) {
  final n = righe.length;
  // L'ultima della settimana è il lungo (la corsa anche se è l'unica); la
  // qualità è l'ultima ad almeno due giorni dal lungo; le altre sono facili.
  // Con una sola seduta di nuoto, bici o camminata, qualità a settimane alterne.
  // Senza lungo (scelta dell'utente) tutte le sedute durano quanto lo slot.
  final lungo =
      !conLungo ||
          sport == 'Nuoto' ||
          ((sport == 'Bici' || sport == 'Camminata') && n < 2)
      ? -1
      : n - 1;
  var qualita = -1;
  if (n == 1 && lungo < 0) {
    if (settimane.isOdd) qualita = 0;
  } else {
    for (var i = n - 1; i >= 0; i--) {
      if (i != lungo &&
          righe[n - 1].data.difference(righe[i].data).inDays >= 2) {
        qualita = i;
        break;
      }
    }
    // Nuoto senza lungo: la qualità può essere anche l'ultima seduta.
    if (lungo < 0 && qualita < 0) qualita = n - 1;
  }
  // Chi parte da zero fa solo sedute facili nel primo mese; nella corsa
  // finché non corre di continuo da un paio di settimane.
  if (principiante && settimane < (sport == 'Corsa' ? _allunghiDaZero : 4)) {
    qualita = -1;
  }
  final conAllunghi = allunghi && sport == 'Corsa' && n >= 4
      ? [
          for (var i = 1; i < n; i++)
            if (i != lungo && i != qualita) i,
        ].lastOrNull
      : null;
  return [
    for (var i = 0; i < n; i++)
      () {
        final r = righe[i];
        final slot = r.durataMin > 0 ? r.durataMin : 45;
        if (rigaDaAssistente(r)) {
          return _Seduta(
            r.data,
            sport,
            _ruoloDi(sport, r.tipo),
            slot,
            tipo: r.tipo,
            fissa: true,
          );
        }
        final facile = _arrotonda5(slot * math.min(fattore, 1.0));
        if (sport == 'Nuoto') {
          return _Seduta(
            r.data,
            sport,
            i == qualita ? 'soglia' : 'tecnica',
            facile,
          );
        }
        if (i == lungo) {
          // Mai più di uno scatto (o del 10%) sopra il più lungo già fatto.
          final fatto = math.max(slot, lungoPrima);
          final passo = fermo
              ? fatto
                    .toDouble() // dopo una seduta dura non si allunga
              : math.max(fatto * 1.1, fatto + 5.0);
          final libero = obiettivo == null; // senza gara conta il suo tempo
          if (sport == 'Camminata') {
            final tetto = math.max(
              slot,
              math.min(
                _tettoCamminata,
                math.max(lungoFatto, (slot * 2.5).round()),
              ),
            );
            final partenza = math.max(slot, lungoFatto);
            return _Seduta(
              r.data,
              sport,
              'lungo',
              _arrotonda5(
                math.min(math.min(partenza * fattore, passo), tetto.toDouble()),
              ),
            );
          }
          final tetto = math.max(
            sport == 'Corsa'
                ? (libero
                      ? math.min(90, (slot * (principiante ? 1.5 : 2)).round())
                      : (_tettoLungo[obiettivo.gara] ?? 90))
                : (libero ? math.min(240, slot * 2) : 240),
            lungoFatto,
          );
          final partenza = math.max(math.max(slot, base.lungoMin), lungoFatto);
          return _Seduta(
            r.data,
            sport,
            'lungo',
            _arrotonda5(
              math.min(math.min(partenza * fattore, passo), tetto.toDouble()),
            ),
          );
        }
        if (i == qualita) {
          return _Seduta(
            r.data,
            sport,
            siCammina(sport) ? 'qualita' : 'intervalli',
            facile,
          );
        }
        return _Seduta(
          r.data,
          sport,
          i == conAllunghi
              ? 'allunghi'
              : siCammina(sport)
              ? 'lento'
              : 'z2',
          facile,
        );
      }(),
  ];
}

WorkoutStep _passo(
  _Seduta s,
  String nome,
  int ordine,
  String fase,
  String descrizione, {
  String serie = '',
  String rip = '',
  String metri = '',
  String minuti = '',
  String intensita = '',
  String recupero = '',
  String note = '',
}) => WorkoutStep(
  id: '${prefissoEndurance(s.sport)}${isoData(s.data)}',
  sport: s.sport,
  nome: nome,
  durataTot: s.durata,
  ordine: ordine,
  fase: fase,
  descrizione: descrizione,
  serie: serie,
  ripetizioni: rip,
  distanzaM: metri,
  durataMin: minuti,
  intensita: intensita,
  recuperoS: recupero,
  note: note,
);

/// Corsa: lento, lungo e qualità che cambia con la fase.
(String, List<WorkoutStep>) _corsa(
  _Seduta s,
  Fase fase,
  int sb,
  int settimane,
  Obiettivo? o,
  int k, // passi di intensità, da -3 a +3
  bool principiante,
  int? tappa, // di chi parte da zero; null: corre già di continuo
  int maturo, // blocchi da quando cresce solo l'intensità (0 = non ancora)
  int svelto, // minuti finali più svelti della seduta lunga
) {
  final d = s.durata;
  // Chi parte da zero: corsa e camminata alternate, con tratti di corsa che
  // si allungano poco per volta.
  if (principiante &&
      !s.fissa &&
      s.ruolo != 'qualita' &&
      tappa != null &&
      tappa < _tappeDaZero.length) {
    final corsa = _tappeDaZero[tappa];
    // Chi ha tanto tempo non corre subito di più: il resto si cammina.
    final serie = math.max(
      1,
      math.min((d / (corsa + 1)).round(), ((20 + 5 * tappa) / corsa).round()),
    );
    final resto = d - serie * (corsa + 1);
    final cammina = resto >= 4 ? resto ~/ 2 : 0;
    final tipo = s.ruolo == 'lungo' ? 'Lungo' : 'Lento';
    return (
      tipo,
      [
        if (cammina > 0)
          _passo(
            s,
            l10n.min2(tipo, d),
            1,
            'riscaldamento',
            l10n.camminataPassoComodo,
            minuti: '${resto - cammina}',
          ),
        _passo(
          s,
          l10n.min2(tipo, d),
          cammina > 0 ? 2 : 1,
          'principale',
          l10n.corsaLeggeraAlternataCamminata,
          serie: '$serie',
          minuti: '$corsa',
          intensita: 'zona 2',
          recupero: '60',
          note: l10n.dopoMinutiCorsa(corsa),
        ),
        if (cammina > 0)
          _passo(
            s,
            l10n.min2(tipo, d),
            3,
            'defaticamento',
            l10n.camminataPassoComodo,
            minuti: '$cammina',
          ),
      ],
    );
  }
  // Minuti finali più svelti a parità di durata (al massimo un terzo).
  final progressivo = math.max(k > 0 ? math.min(5 * k, d ~/ 3) : 0, svelto);
  const piuFacile = 'Ancora più tranquillo del solito: resta in zona 1-2.';
  final ritmoGara = o?.gara == '5k' || o?.gara == '10k' ? 'zona 4' : 'zona 3';
  switch (s.ruolo) {
    case 'lungo':
      final finale =
          (fase == Fase.sviluppo || fase == Fase.rifinitura) &&
          {'mezza', 'maratona', '703', 'ironman'}.contains(o?.gara);
      final nome = l10n.lungoMin(d);
      final minFinale = finale ? 20 + progressivo : progressivo;
      return (
        'Lungo',
        [
          _passo(
            s,
            nome,
            1,
            'principale',
            l10n.corsaLungaContinua,
            minuti: '${d - minFinale}',
            intensita: 'zona 2',
            note: k < 0 ? piuFacile : l10n.ritmoFacileCostanteDevi,
          ),
          if (minFinale > 0)
            _passo(
              s,
              nome,
              2,
              'principale',
              finale ? l10n.finaleRitmoGara : l10n.finaleProgressione,
              minuti: '$minFinale',
              intensita: finale ? ritmoGara : 'zona 3',
            ),
        ],
      );
    case 'qualita' when maturo > 0 && sb != 3 && d >= 20:
      return _corsaMatura(s, sb, k, maturo);
    case 'qualita' || 'allunghi':
      final tipo = s.ruolo == 'allunghi'
          ? 'Allunghi'
          : s.fissa && _tipiQualita.contains(s.tipo)
          ? s.tipo
          // Sotto i venti minuti riscaldamento, tratti veloci e defaticamento
          // non ci stanno: durerebbe più di quanto c'è scritto.
          : d < 20
          ? 'Allunghi'
          : principiante && sb != 3 && fase != Fase.scarico && fase != Fase.gara
          ? (settimane < _fartlekDaZero ? 'Allunghi' : 'Fartlek')
          : switch (fase) {
              Fase.scarico || Fase.gara => 'Allunghi',
              _ when sb == 3 => 'Allunghi',
              Fase.base => settimane.isEven ? 'Fartlek' : 'Tempo run',
              Fase.sviluppo => settimane.isEven ? 'Ripetute' : 'Tempo run',
              Fase.rifinitura => 'Ritmo gara',
              Fase.libera => settimane.isEven ? 'Fartlek' : 'Tempo run',
            };
      // Una seduta breve (scelta dall'assistente) resta breve.
      final margine = d < 30 ? 5 : 10;
      final nucleo = math.max(10, d - 2 * margine);
      final nome = l10n.min2(tipo, d);
      final defaticamento = _passo(
        s,
        nome,
        9,
        'defaticamento',
        l10n.corsaFacile,
        minuti: '$margine',
        intensita: 'zona 1',
      );
      // Più intensità = recuperi più corti e più minuti veloci nello stesso tempo.
      final recFartlek = (120 - 30 * k - 15 * math.min(settimane ~/ 8, 3))
          .clamp(60, 180)
          .toInt();
      // Un blocco a tratti da 2 minuti e uno da 3: non sempre la stessa seduta.
      final trattoFartlek = (settimane ~/ 4).isOdd ? 3 : 2;
      final recRipetute = (120 - 20 * k).clamp(60, 180).toInt();
      final recGara = (180 - 30 * k).clamp(90, 270).toInt();
      final centrale = switch (tipo) {
        'Fartlek' => [
          _passo(
            s,
            nome,
            2,
            'principale',
            l10n.corsaVeloce,
            serie:
                '${(nucleo * 60 / (60 * trattoFartlek + recFartlek)).floor().clamp(3, 16)}',
            minuti: '$trattoFartlek',
            intensita: 'zona 4',
            recupero: '$recFartlek',
            note: l10n.recuperoCorricchiandoZona2,
          ),
        ],
        'Tempo run' => [
          _passo(
            s,
            nome,
            2,
            'principale',
            l10n.corsaRitmoSostenuto,
            minuti:
                '${(math.min(nucleo, 30) + 5 * k).clamp(10, math.max(10, nucleo))}',
            intensita: 'zona 3',
          ),
        ],
        'Ripetute' => [
          _passo(
            s,
            nome,
            2,
            'principale',
            l10n.ripetuteVeloci,
            serie:
                '${(nucleo * 60 / (180 + recRipetute)).floor().clamp(4, 10)}',
            minuti: '3',
            intensita: 'zona 5',
            recupero: '$recRipetute',
            note: l10n.recuperoCorricchiandoPiano,
          ),
        ],
        'Ritmo gara' => [
          _passo(
            s,
            nome,
            2,
            'principale',
            l10n.blocchiRitmoGara,
            serie: '2',
            minuti: '${math.max(8, (nucleo * 60 - recGara) ~/ 120)}',
            intensita: ritmoGara,
            recupero: '$recGara',
          ),
        ],
        _ => [
          _passo(
            s,
            nome,
            2,
            'principale',
            l10n.corsaFacile,
            // Gli allunghi durano circa 8 minuti, recuperi compresi.
            minuti: '${math.max(5, d - 8)}',
            intensita: 'zona 2',
          ),
          _passo(
            s,
            nome,
            3,
            'principale',
            l10n.allunghiProgressione,
            serie: '${(6 + k).clamp(4, 10)}',
            rip: '20 s',
            recupero: '60',
            note: l10n.velociMaRilassatiNon,
          ),
        ],
      };
      // Il tempo che avanza dai tratti va nel riscaldamento: la seduta dura
      // quanto c'è scritto.
      final lavoro = _minutiLavoro(centrale.first);
      final riscaldamento = _passo(
        s,
        nome,
        1,
        'riscaldamento',
        l10n.corsaFacile,
        minuti: '${math.max(margine, d - lavoro - margine)}',
        intensita: 'zona 2',
      );
      return (
        tipo,
        [
          if (tipo != 'Allunghi') riscaldamento,
          ...centrale,
          if (tipo != 'Allunghi') defaticamento,
        ],
      );
    default:
      return (
        'Lento',
        [
          _passo(
            s,
            l10n.lentoMin(d),
            1,
            'principale',
            l10n.corsaLenta,
            minuti: '${d - progressivo}',
            intensita: 'zona 2',
            note: k < 0 ? piuFacile : '',
          ),
          if (progressivo > 0)
            _passo(
              s,
              l10n.lentoMin(d),
              2,
              'principale',
              l10n.finaleProgressione,
              minuti: '$progressivo',
              intensita: 'zona 3',
            ),
        ],
      );
  }
}

/// Quanto dura un passo a tempo, recuperi compresi (minuti, per eccesso).
int _minutiLavoro(WorkoutStep p) {
  final serie = int.tryParse(p.serie) ?? 1;
  final secondi =
      serie * (int.tryParse(p.durataMin) ?? 0) * 60 +
      (serie - 1) * (int.tryParse(p.recuperoS) ?? 0);
  return (secondi / 60).ceil();
}

/// Quanti tratti da [minuti] con [recupero] (secondi) stanno in [spazio]
/// minuti: l'ultimo recupero non conta.
int _quanti(int spazio, int minuti, int recupero) =>
    (spazio * 60 + recupero) ~/ (minuti * 60 + recupero);

/// Il tratto più lungo tra [scelte] che si può fare almeno [volte] volte.
int _trattoPer(List<int> scelte, int spazio, int recupero, int volte) =>
    scelte.firstWhere(
      (m) => _quanti(spazio, m, recupero) >= volte,
      orElse: () => scelte.last,
    );

/// La corsa di qualità di chi è già allenato. Un tema al mese: tratti veloci
/// lunghi, ritmo sostenuto, ripetute corte e forti. Nel blocco i tratti si
/// allungano e a ogni giro dei temi i recuperi si accorciano.
(String, List<WorkoutStep>) _corsaMatura(_Seduta s, int sb, int k, int maturo) {
  final d = s.durata;
  final margine = d < 30
      ? 5
      : d < 40
      ? 7
      : 10;
  final nucleo = d - 2 * margine;
  final giro = _giro(maturo);
  final (tipo, descrizione, zona) = switch (_tema(maturo)) {
    0 => ('Fartlek', l10n.corsaVeloce, 'zona 4'),
    1 => ('Tempo run', l10n.corsaRitmoSostenuto, 'zona 3'),
    _ => ('Ripetute', l10n.ripetuteVeloci, 'zona 5'),
  };
  final int minuti, serie, recupero;
  switch (tipo) {
    case 'Tempo run':
      // Due blocchi, poi con meno pausa, poi tutto di fila.
      serie = sb == 2 ? 1 : 2;
      recupero = sb == 0 ? 120 : 60;
      minuti = serie == 1
          ? math.min(nucleo, 30 + 5 * giro)
          : math.min((nucleo * 60 - recupero) ~/ 120, 20);
    case 'Fartlek':
      recupero = (90 - 10 * k - 10 * giro).clamp(45, 90).toInt();
      minuti = _trattoPer(
        const [
          [3, 2],
          [4, 3, 2],
          [5, 4, 3, 2],
        ][sb],
        nucleo,
        recupero,
        3,
      );
      serie = _quanti(nucleo, minuti, recupero).clamp(2, 30 ~/ minuti);
    default:
      recupero = (120 - 10 * k - 10 * giro).clamp(60, 120).toInt();
      minuti = _trattoPer(
        const [
          [2, 1],
          [3, 2, 1],
          [4, 3, 2, 1],
        ][sb],
        nucleo,
        recupero,
        3,
      );
      serie = _quanti(nucleo, minuti, recupero).clamp(2, 20 ~/ minuti);
  }
  final nome = l10n.min2(tipo, d);
  // Il tempo che avanza dai tratti va nel riscaldamento.
  final lavoro = ((serie * minuti * 60 + (serie - 1) * recupero) / 60).ceil();
  return (
    tipo,
    [
      _passo(
        s,
        nome,
        1,
        'riscaldamento',
        l10n.corsaFacile,
        minuti: '${math.max(margine, d - lavoro - margine)}',
        intensita: 'zona 2',
      ),
      _passo(
        s,
        nome,
        2,
        'principale',
        descrizione,
        serie: serie > 1 ? '$serie' : '',
        minuti: '$minuti',
        intensita: zona,
        recupero: serie > 1 ? '$recupero' : '',
        note: serie > 1 ? l10n.recuperoCorricchiandoPiano : '',
      ),
      _passo(
        s,
        nome,
        9,
        'defaticamento',
        l10n.corsaFacile,
        minuti: '$margine',
        intensita: 'zona 1',
      ),
    ],
  );
}

/// Camminata: passeggiata, passo svelto a tratti e la più lunga della
/// settimana. [k]: passi di intensità, da -3 a +3. [daZero]: la settimana del
/// piano di chi parte da zero, con i tratti svelti che si allungano.
(String, List<WorkoutStep>) _camminata(
  _Seduta s,
  int k,
  int? settimane, // null: seduta decisa dall'assistente
  bool daZero,
  int maturo, // blocchi da quando cresce solo l'intensità (0 = non ancora)
  int sb,
  int svelto, // minuti finali più svelti della seduta lunga
) {
  final d = s.durata;
  // Minuti finali a passo svelto a parità di durata (al massimo un terzo).
  final finale = math.max(k > 0 ? math.min(5 * k, d ~/ 3) : 0, svelto);
  if (s.ruolo == 'qualita') {
    const tipo = 'Passo svelto';
    final nome = l10n.min2(tipo, d);
    final margine = d < 30 ? 3 : 5;
    // Più intensità = recuperi più corti e più minuti svelti nello stesso tempo.
    final rec = maturo > 0 ? 60 : (120 - 20 * k).clamp(60, 180).toInt();
    // I tratti svelti si allungano di un minuto ogni blocco; in poco tempo si
    // accorciano, purché siano almeno due.
    final previsti = switch (settimane) {
      null => 3,
      // Dopo mesi i tratti si allungano ancora, fino a un quarto d'ora.
      _ when maturo > 0 && sb != 3 => math.min(15, 4 + 2 * maturo + sb),
      final w when daZero && w < 8 => (w - 3).clamp(1, 3),
      final w => 3 + ((w - (daZero ? 4 : 0)) ~/ 4).clamp(0, 2),
    };
    var svelti = previsti;
    while (svelti > 1 && (d - 2 * margine) * 60 < 2 * (60 * svelti + rec)) {
      svelti--;
    }
    WorkoutStep comodo(int ordine, String fase, int minuti) => _passo(
      s,
      nome,
      ordine,
      fase,
      l10n.camminataPassoComodo,
      minuti: '$minuti',
    );
    final tratti = _passo(
      s,
      nome,
      2,
      'principale',
      l10n.camminataPassoSvelto,
      serie:
          '${((d - 2 * margine) * 60 / (60 * svelti + rec)).floor().clamp(1, 20)}',
      minuti: '$svelti',
      intensita: 'zona 2',
      recupero: '$rec',
      note: l10n.comeSeFossiInRitardo,
    );
    return (
      tipo,
      [
        // Il tempo che avanza si cammina comodi.
        comodo(
          1,
          'riscaldamento',
          math.max(margine, d - _minutiLavoro(tratti) - margine),
        ),
        tratti,
        comodo(9, 'defaticamento', margine),
      ],
    );
  }
  final lunga = s.ruolo == 'lungo';
  final tipo = lunga ? 'Camminata lunga' : 'Passeggiata';
  final nome = l10n.min2(tipo, d);
  return (
    tipo,
    [
      _passo(
        s,
        nome,
        1,
        'principale',
        lunga ? l10n.camminataLungaCostante : l10n.camminataPassoComodo,
        minuti: '${d - finale}',
        note: l10n.passoComodoChiacchiera,
      ),
      if (finale > 0)
        _passo(
          s,
          nome,
          2,
          'principale',
          l10n.finalePassoSvelto,
          minuti: '$finale',
          intensita: 'zona 2',
          note: l10n.comeSeFossiInRitardo,
        ),
    ],
  );
}

/// Nuoto: tecnica e aerobico, oppure soglia, al passo critico personale.
(String, List<WorkoutStep>) _nuoto(
  _Seduta s,
  Fase fase,
  int sb,
  ({int lungoMin, int metri}) base,
  double fattore,
  int? pc,
  int k, // passi di intensità: passo più svelto e recuperi più brevi
  int? daZero, // la settimana di chi comincia ora
  int maturo, // blocchi da quando cresce solo l'intensità (0 = non ancora)
) {
  if (daZero != null && base.metri < 800) {
    return _nuotoDaZero(s, base.metri, fattore, daZero);
  }
  // Metri totali: dai dati recenti (o dalla durata), con la progressione.
  final partenza = base.metri > 0 && !s.fissa
      ? base.metri
      : (s.durata * 60 / ((pc ?? 150) + 25) * 100 * 0.7);
  final f = s.fissa ? 1.0 : fattore;
  // Più di così non ci sta nel tempo scelto, pause comprese: da lì si cresce
  // con il ritmo e le distanze. Il tetto dipende solo dal tempo e dal passo,
  // mai dai metri già fatti: così non può salire da solo con i mesi.
  final passoMedio = pc ?? (daZero != null ? 170 : 130);
  final tetto = s.fissa
      ? double.infinity
      : s.durata * 60 / (passoMedio + 15) * 100;
  final obiettivo = math.max(
    600,
    (math.min(partenza * f, tetto) / 50).round() * 50,
  );
  // Nelle sedute corte si accorcia il contorno, non la parte che allena.
  final corta = obiettivo < 900;
  final contorno = corta ? 100 : 200;
  final tecnica = corta ? 100 : 200;
  final principale = math.max(200, obiettivo - tecnica - 2 * contorno);
  String passo({required bool soglia}) => pc == null
      ? ''
      : 'passo ${fmtPasso100(targetNuoto(pc, soglia: soglia, k: k))}';
  final soglia = s.fissa
      ? s.ruolo == 'soglia'
      : s.ruolo == 'soglia' && sb != 3 && fase != Fase.scarico;
  final tipo = soglia ? 'Soglia' : 'Tecnica';
  // Chi è già allenato cambia distanza ogni mese; quando si ricomincia il giro
  // le pause sono più brevi.
  int distanza(int normale, List<int> temi) {
    if (maturo == 0 || sb == 3) return normale;
    final m = temi[_tema(maturo)];
    return principale >= 2 * m ? m : normale;
  }

  final vasca = soglia
      ? distanza(100, const [200, 50, 100])
      : distanza(
          // Con poco spazio i 100 riempiono meglio la seduta.
          principale >= 600 || principale % 200 == 0 ? 200 : 100,
          const [300, 400, 100],
        );
  // Arrotondato e non tagliato: perdere qualche metro ogni volta farebbe
  // scendere piano piano le sedute, mese dopo mese.
  final serie = math.max(1, (principale / vasca).round());
  final nome = '$tipo · ${serie * vasca + tecnica + 2 * contorno} m';
  final menoPausa = maturo == 0 ? 0 : 3 * _giro(maturo);
  return (
    tipo,
    [
      _passo(
        s,
        nome,
        1,
        'riscaldamento',
        l10n.stileLiberoFacile,
        metri: '$contorno',
        recupero: '30',
      ),
      _passo(
        s,
        nome,
        2,
        'tecnica',
        l10n.gambeTavolettaBraccioSingolo,
        serie: '${tecnica ~/ 50}',
        metri: '50',
        recupero: '20',
        note: l10n.n2GambeTavoletta1,
      ),
      if (soglia)
        _passo(
          s,
          nome,
          3,
          'principale',
          l10n.stileLiberoSostenuto,
          serie: '$serie',
          metri: '$vasca',
          intensita: pc == null ? l10n.sostenutoCostante : passo(soglia: true),
          recupero:
              '${(vasca * 0.05 + 10 - 3 * k - menoPausa).round().clamp(5, 30)}',
        )
      else
        _passo(
          s,
          nome,
          3,
          'principale',
          l10n.stileLiberoAerobico,
          serie: '$serie',
          metri: '$vasca',
          intensita: pc == null
              ? l10n.medioRespirazioneRegolare
              : passo(soglia: false),
          recupero: '${(30 - 5 * k - menoPausa).clamp(10, 45)}',
        ),
      _passo(s, nome, 4, 'defaticamento', l10n.dorsoFacile, metri: '$contorno'),
    ],
  );
}

/// Le distanze in vasche intere: in una vasca da 50 non ci si ferma a 25, e in
/// una da 33 cento metri sono tre vasche.
(String, List<WorkoutStep>) _inVasche(
  int vascaM,
  (String, List<WorkoutStep>) seduta,
) {
  final v = vascaM.clamp(10, 100);
  final (tipo, passi) = seduta;
  if (passi.every((p) => (int.tryParse(p.distanzaM) ?? 0) % v == 0)) {
    return seduta;
  }
  final nuovi = [
    for (final p in passi)
      () {
        final m = int.tryParse(p.distanzaM) ?? 0;
        if (m == 0 || m % v == 0) return p;
        final tratto = math.max(1, (m / v).round()) * v;
        final n = int.tryParse(p.serie) ?? 1;
        return p.copyWith(
          distanzaM: '$tratto',
          serie: p.serie.isEmpty
              ? null
              : '${math.max(1, (n * m / tratto).round())}',
        );
      }(),
  ];
  final totale = nuovi.fold(
    0,
    (t, p) =>
        t + (int.tryParse(p.distanzaM) ?? 0) * (int.tryParse(p.serie) ?? 1),
  );
  return (tipo, [for (final p in nuovi) p.copyWith(nome: '$tipo · $totale m')]);
}

/// Un test scelto dall'assistente (o messo nel piano): corsa e bici l'FTP,
/// nuoto il passo critico.
(String, List<WorkoutStep>) _test(_Seduta s, int? ftp, bool rampa) {
  final id = '${prefissoEndurance(s.sport)}${isoData(s.data)}';
  return switch (s.sport) {
    'Corsa' => (tipoTestFtp, passiTestFtpCorsa(id)),
    'Nuoto' => (tipoTestNuoto, passiTestNuoto(id)),
    _ => (
      tipoTestFtp,
      rampa ? passiTestRampa(id, ftp: ftp) : passiTestVenti(id, ftp: ftp),
    ),
  };
}

/// Nuoto di chi comincia: vasche brevi con tante pause. Duecento metri di fila
/// non li fa quasi nessuno all'inizio.
(String, List<WorkoutStep>) _nuotoDaZero(
  _Seduta s,
  int metriFatti,
  double fattore,
  int settimana,
) {
  // Circa 3:20 ogni 100 m più le pause; due terzi del tempo in movimento.
  final partenza = metriFatti > 0 ? metriFatti : s.durata * 60 / 225 * 70;
  final tetto = s.durata * 60 / 225 * 100;
  final principale = math.max(
    200,
    ((math.min(partenza * fattore, tetto) - 250) / 50).round() * 50,
  );
  // Se lo sente pesante resta sulle vasche brevi.
  final tratto = settimana < 4 || fattore < 0.95 ? 50 : 100;
  final serie = math.max(2, (principale / tratto).round());
  final nome = 'Tecnica · ${serie * tratto + 250} m';
  return (
    'Tecnica',
    [
      _passo(
        s,
        nome,
        1,
        'riscaldamento',
        l10n.stileLiberoFacile,
        serie: '2',
        metri: '50',
        recupero: '30',
      ),
      _passo(
        s,
        nome,
        2,
        'tecnica',
        l10n.gambeTavolettaBraccioSingolo,
        serie: '4',
        metri: '25',
        recupero: '20',
        note: l10n.n2GambeTavoletta1,
      ),
      _passo(
        s,
        nome,
        3,
        'principale',
        l10n.stileLiberoAerobico,
        serie: '$serie',
        metri: '$tratto',
        intensita: l10n.medioRespirazioneRegolare,
        recupero: '${settimana % 4 < 2 ? 40 : 30}',
      ),
      _passo(s, nome, 4, 'defaticamento', l10n.dorsoFacile, metri: '50'),
    ],
  );
}

/// Bici: Z2, intervalli in zona 4, uscita lunga nel fine settimana.
/// [daZero]: la settimana del piano di chi parte da zero, con gli intervalli
/// che si allungano poco per volta.
(String, List<WorkoutStep>) _bici(
  _Seduta s,
  int k,
  int? daZero,
  int sb,
  int blocco,
  int maturo, // blocchi da quando cresce solo l'intensità (0 = non ancora)
  int svelto, // minuti finali più svelti della seduta lunga
) {
  final d = s.durata;
  final progressivo = k > 0 ? math.min(5 * k, d ~/ 3) : 0;
  switch (s.ruolo) {
    case 'intervalli':
      final nome = l10n.intervalliMin(d);
      // A ogni blocco i recuperi si accorciano un po'.
      // Chi è già allenato cambia tema ogni mese: tratti lunghi a ritmo
      // sostenuto, poi gli intervalli di sempre, poi corti e molto forti.
      final tema = maturo > 0 && sb != 3 ? _tema(maturo) : 1;
      final rec = switch (tema) {
        0 => 120 - 30 * sb,
        2 => 150 - 15 * _giro(maturo),
        _ => (180 - 30 * k - 15 * math.min(blocco, 4)).clamp(90, 270).toInt(),
      };
      // Nelle uscite brevi si accorcia il contorno: con venti minuti non ci
      // stanno un quarto d'ora di riscaldamento e dieci minuti di calma.
      final (caldo, calma) = d < 25
          ? (5, 5)
          : d < 35
          ? (10, 5)
          : (15, 10);
      // L'ultimo recupero non conta: dopo c'è il defaticamento.
      int quante(int m) =>
          ((d - caldo - calma + 1) * 60 + rec) ~/ (60 * m + rec);
      // Nel blocco i tratti si allungano, se ce ne stanno almeno due.
      final minuti = daZero != null && daZero < 8
          ? (daZero - 2).clamp(2, 6)
          : switch (tema) {
              0 => const [
                [7, 5, 3],
                [8, 6, 4],
                [10, 8, 5],
              ][sb],
              2 => const [
                [2],
                [3],
                [4, 3],
              ][sb],
              _ => const [
                [5, 4, 3],
                [8, 6, 5],
                [10, 8, 6],
                [4, 3, 2],
              ][sb],
            }.firstWhere((m) => quante(m) >= 2, orElse: () => 2);
      final serie = quante(minuti)
          .clamp(2, tema == 2 ? math.min(8, 20 ~/ minuti) : 8);
      final tratti = _passo(
        s,
        nome,
        2,
        'principale',
        l10n.ripetuteSalitaOPianura,
        serie: '$serie',
        minuti: '$minuti',
        intensita: 'zona ${3 + (tema == 0 ? 0 : tema)}',
        recupero: '$rec',
      );
      return (
        'Intervalli',
        [
          _passo(
            s,
            nome,
            1,
            'riscaldamento',
            l10n.pedalataAgile,
            minuti: '${math.max(caldo, d - _minutiLavoro(tratti) - calma)}',
            intensita: 'zona 2',
          ),
          tratti,
          _passo(
            s,
            nome,
            3,
            'defaticamento',
            l10n.pedalataSciolta,
            minuti: '$calma',
            intensita: 'zona 1',
          ),
        ],
      );
    case 'lungo':
      return (
        l10n.uscitaLunga,
        [
          _passo(
            s,
            l10n.uscitaLungaMin(d),
            1,
            'principale',
            l10n.uscitaContinua,
            minuti: '${d - svelto}',
            intensita: 'zona 2',
            note: k > 0 && svelto == 0
                ? l10n.inserisciTratti10Minuti(k + 1)
                : l10n.mangiaBeviOgni30,
          ),
          if (svelto > 0)
            _passo(
              s,
              l10n.uscitaLungaMin(d),
              2,
              'principale',
              l10n.finalePiuSpinto,
              minuti: '$svelto',
              intensita: 'zona 3',
            ),
        ],
      );
    default:
      return (
        'Uscita',
        [
          _passo(
            s,
            l10n.uscitaMin(d),
            1,
            'principale',
            l10n.pedalataCostante,
            minuti: '${d - progressivo}',
            intensita: 'zona 2',
          ),
          if (progressivo > 0)
            _passo(
              s,
              l10n.uscitaMin(d),
              2,
              'principale',
              l10n.finalePiuSpinto,
              minuti: '$progressivo',
              intensita: 'zona 3',
            ),
        ],
      );
  }
}
