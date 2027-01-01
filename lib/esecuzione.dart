import 'circuito.dart';
import 'generatore_mobilita.dart' show sportMobilita;
import 'l10n/vocabolario.dart';
import 'models.dart';
import 'l10n/lingua.dart';

// Modalità allenamento: i passi di un workout diventano blocchi da eseguire uno
// alla volta. Quelli a tempo hanno un conto alla rovescia e passano da soli;
// quelli a ripetizioni o a distanza finiscono quando si tocca "Avanti".

enum TipoBlocco { lavoro, recupero }

class Blocco {
  final TipoBlocco tipo;
  final String titolo; // nome dell'esercizio (o "Recupero")
  final String dettaglio; // "Serie 2 di 3 · 8-10 ripetizioni"
  final String intensita;
  final String obiettivo2; // obiettivo secondario, es. "85-90 rpm"
  final String note;
  final String fase; // riscaldamento, principale, mobilità…
  final String esercizio; // id nel catalogo, per la figura dei muscoli
  final int? secondi; // null: si va avanti toccando "Avanti"
  final int passo; // a quale passo del workout appartiene (da 0)
  final int serie; // numero della serie (da 1)
  final String ripetizioni; // previste: "8-10", "45 s"…
  final double? kg; // dalla scheda del personal trainer, se c'è
  final bool kgPerSerie; // la scheda dà pesi diversi per serie

  /// Metri previsti del blocco ("4 × 50 m" → 50), null se non è a distanza.
  final double? metri;

  /// Il lato degli esercizi a tempo "per lato", divisi in due blocchi:
  /// [latoDestro] o [latoSinistro]; 0 se si fa con tutti e due insieme.
  /// In un recupero è il lato che viene dopo la pausa per girarsi
  /// ([cambioLato]).
  final int lato;

  /// EMOM: dura il minuto intero, esercizio e riposo insieme.
  final bool emom;

  /// AMRAP: gli esercizi del giro, da ripetere fino allo scadere del tempo.
  /// Vuoto negli altri blocchi.
  final List<WorkoutStep> amrap;

  /// Il nome dell'esercizio dopo, nella pausa per prepararsi
  /// ([preparazione]). Vuoto negli altri blocchi.
  final String poi;
  const Blocco({
    required this.tipo,
    required this.titolo,
    this.dettaglio = '',
    this.intensita = '',
    this.obiettivo2 = '',
    this.note = '',
    this.fase = '',
    this.esercizio = '',
    this.secondi,
    required this.passo,
    this.serie = 1,
    this.ripetizioni = '',
    this.kg,
    this.kgPerSerie = false,
    this.metri,
    this.lato = 0,
    this.emom = false,
    this.amrap = const [],
    this.poi = '',
  });

  bool get aTempo => secondi != null;

  /// Un AMRAP è un blocco solo per più passi.
  int get ultimoPasso => amrap.isEmpty ? passo : passo + amrap.length - 1;

  /// La pausa breve tra lato destro e lato sinistro.
  bool get cambioLato => tipo == TipoBlocco.recupero && lato != 0;

  /// La pausa breve per mettersi in posizione prima dell'esercizio dopo.
  bool get preparazione => poi.isNotEmpty;
}

/// Il titolo di un recupero: "Cambia lato" tra i due lati, "Preparati" prima
/// di un altro esercizio, se no "Recupero".
String titoloRecupero(Blocco b) => b.cambioLato
    ? l10n.cambiaLato
    : b.preparazione
    ? l10n.preparati
    : l10n.parolaRecupero;

const latoDestro = 1;
const latoSinistro = 2;

/// Se la figura va specchiata per mostrare il [lato]. Le animazioni degli
/// esercizi per lato fanno vedere il sinistro: nel kit 3D "dx" è la destra di
/// chi guarda la figura di fronte, non quella della figura.
bool daSpecchiare(int lato) => lato == latoDestro;

/// Secondi per girarsi dall'altro lato, tra i due blocchi di "per lato".
const pausaCambioLato = 5;

/// Secondi per cambiare posizione prima di un altro esercizio a tempo, se la
/// seduta non prevede già un recupero.
const pausaCambioEsercizio = 5;

// "45 s", e in greco "45 δευτ.": i generatori scrivono nella lingua dell'app.
final _secondi = RegExp(r'^(\d+)\s*(?:s\b|δευτ\.?)(.*)$');

/// "per lato" nelle tre lingue in cui i generatori lo scrivono.
final _perLato = RegExp(r'per lato|per side|ανά πλευρά');

/// Vero se le ripetizioni previste valgono per ogni lato ("10 per lato").
bool perLato(String ripetizioni) => _perLato.hasMatch(ripetizioni);

/// Secondi di un passo a tempo: "10" minuti, oppure ripetizioni come "45 s" o
/// "30 s per lato" (che vale il doppio). Null se è a ripetizioni o distanza.
int? secondiDi(WorkoutStep s) {
  final lato = _secondiPerLato(s);
  if (lato != null) return lato * 2;
  final min = double.tryParse(s.durataMin.replaceAll(',', '.'));
  if (min != null && min > 0) return (min * 60).round();
  final m = _secondi.firstMatch(s.ripetizioni.trim());
  return m == null ? null : int.parse(m.group(1)!);
}

/// I secondi di ogni lato di "30 s per lato"; null se non è a tempo per lato.
int? _secondiPerLato(WorkoutStep s) {
  final min = double.tryParse(s.durataMin.replaceAll(',', '.'));
  if (min != null && min > 0) return null;
  final m = _secondi.firstMatch(s.ripetizioni.trim());
  if (m == null || !perLato(m.group(2)!)) return null;
  return int.parse(m.group(1)!);
}

/// "10 ripetizioni", "30 s", "400 m": quanto fare, com'è scritto nei dati.
String quantitaPasso(WorkoutStep s) {
  if (s.distanzaM.isNotEmpty) return '${s.distanzaM} m';
  final r = quantitaRipetizioni(s.ripetizioni);
  if (r.isNotEmpty) return r;
  final min = s.durataMin.trim();
  return min.isEmpty ? '' : '$min min';
}

/// "10" → "10 ripetizioni"; "30 s" e "10 per lato" restano così.
String quantitaRipetizioni(String ripetizioni) {
  final r = ripetizioni.trim();
  if (r.isEmpty || _secondi.hasMatch(r)) return r;
  return RegExp(r'[a-zA-Z]').hasMatch(r) ? r : '$r ripetizioni';
}

/// I kg della serie [n] da "20;22,5;25": l'ultimo vale per le serie dopo.
double? kgDellaSerie(String kg, int n) {
  final v = [
    for (final x in kg.split(';'))
      ?double.tryParse(x.trim().replaceAll(',', '.')),
  ];
  return v.isEmpty ? null : v[(n - 1).clamp(0, v.length - 1)];
}

double? _metriPrevisti(String testo) {
  final m = double.tryParse(testo.trim().replaceAll(',', '.'));
  return m != null && m > 0 ? m : null;
}

/// I blocchi da eseguire, nell'ordine dei passi. I passi di un circuito si
/// alternano: un giro di tutti, poi il giro dopo.
List<Blocco> blocchiDa(List<WorkoutStep> passi) {
  final ordinati = [...passi]..sort((a, b) => a.ordine.compareTo(b.ordine));
  return _conPause(_blocchi(ordinati), ordinati);
}

/// Nella forza e nella mobilità un esercizio a tempo parte da solo: senza
/// recupero prima, non si farebbe in tempo a mettersi in posizione. Quelli a
/// ripetizioni aspettano "Avanti", quindi non serve.
List<Blocco> _conPause(List<Blocco> blocchi, List<WorkoutStep> passi) {
  final out = <Blocco>[];
  for (final b in blocchi) {
    final prima = out.lastOrNull;
    final sport = passi[b.passo].sport;
    if (prima != null &&
        prima.tipo == TipoBlocco.lavoro &&
        b.tipo == TipoBlocco.lavoro &&
        b.aTempo &&
        (stessoSport(sport, 'Forza') || stessoSport(sport, sportMobilita))) {
      final giro = passi[b.passo].circuito;
      final stessoCircuito =
          giro > 0 && giro == passi[prima.ultimoPasso].circuito;
      if (prima.passo == b.passo) {
        // La serie dopo ricomincia dall'altro lato.
        if (b.lato != 0) out.add(_cambioLato(b));
      } else if (!stessoCircuito || prima.lato != 0) {
        // Dentro un circuito il ritmo senza pause è una scelta: ci si ferma
        // solo dopo un esercizio per lato.
        out.add(
          Blocco(
            tipo: TipoBlocco.recupero,
            titolo: 'Recupero',
            fase: b.fase,
            secondi: pausaCambioEsercizio,
            passo: prima.ultimoPasso,
            poi: b.titolo,
          ),
        );
      }
    }
    out.add(b);
  }
  return out;
}

/// La pausa per girarsi prima di [b], dal suo lato.
Blocco _cambioLato(Blocco b) => Blocco(
  tipo: TipoBlocco.recupero,
  titolo: 'Cambia lato',
  fase: b.fase,
  secondi: pausaCambioLato,
  passo: b.passo,
  serie: b.serie,
  lato: b.lato,
);

List<Blocco> _blocchi(List<WorkoutStep> ordinati) {
  final out = <Blocco>[];
  final indici = [for (var p = 0; p < ordinati.length; p++) p];
  for (final g in gruppiCircuito(indici, (p) => ordinati[p].circuito)) {
    final primo = ordinati[g.first];
    final n = (int.tryParse(primo.serie.trim()) ?? 1).clamp(1, 50).toInt();
    final circuito = primo.circuito > 0;
    if (circuito && primo.modoCircuito != ModoCircuito.giri) {
      final passiGiro = [for (final p in g) ordinati[p]];
      out.addAll(
        primo.modoCircuito == ModoCircuito.amrap
            ? [_amrap(passiGiro, g.first)]
            : _emom(passiGiro, g.first, n),
      );
      if (primo.recuperoGiriS > 0 && g.last < ordinati.length - 1) {
        out.add(
          Blocco(
            tipo: TipoBlocco.recupero,
            titolo: 'Recupero',
            note: l10n.respiraBeviSorsoAcqua,
            fase: primo.fase,
            secondi: primo.recuperoGiriS,
            passo: g.last,
          ),
        );
      }
      continue;
    }
    for (var i = 1; i <= n; i++) {
      for (final p in g) {
        final s = ordinati[p];
        out.addAll(_lavoro(s, p, i, n));
        // Recupero tra le serie (o i giri), e dopo l'ultima se c'è un altro
        // passo.
        final fineGiro = p == g.last;
        final rec = circuito && fineGiro
            ? s.recuperoGiriS
            : int.tryParse(s.recuperoS.trim()) ?? 0;
        final ultimoDelWorkout = i == n && fineGiro && p == ordinati.length - 1;
        if (rec <= 0 || ultimoDelWorkout) continue;
        out.add(
          Blocco(
            tipo: TipoBlocco.recupero,
            titolo: 'Recupero',
            dettaglio: i == n || !fineGiro
                ? ''
                : circuito
                ? l10n.crcPoiGiro(i + 1, n)
                : s.sport == 'Arrampicata'
                ? l10n.poiRipetizione(i + 1, n)
                : l10n.poiSerie(i + 1, n),
            note: s.descrizione == l10n.corsaLeggeraAlternataCamminata
                ? l10n.camminaRiprendiFiato
                : s.sport == 'Corsa' || s.sport == 'Bici'
                ? l10n.continuaPianoSenzaFermarti
                : l10n.respiraBeviSorsoAcqua,
            fase: s.fase,
            secondi: rec,
            passo: p,
          ),
        );
      }
    }
  }
  return out;
}

/// AMRAP: un conto alla rovescia solo, e i giri si contano con un tasto.
Blocco _amrap(List<WorkoutStep> giro, int p) => Blocco(
  tipo: TipoBlocco.lavoro,
  titolo: 'AMRAP',
  // Prima il nome: così la voce lo legge bene e non sembra una durata.
  dettaglio: [
    for (final s in giro)
      '${mostra(s.descrizione)} ${mostraTesto(quantitaPasso(s))}',
  ].join(' · '),
  fase: giro.first.fase,
  secondi: giro.first.minutiCircuito.clamp(1, 600) * 60,
  passo: p,
  amrap: giro,
);

/// EMOM: un blocco da un minuto per ogni esercizio, a rotazione per [n] giri.
/// Chi finisce prima riposa fino al minuto dopo, che parte da solo.
List<Blocco> _emom(List<WorkoutStep> giro, int p, int n) => [
  for (var i = 1; i <= n; i++)
    for (final (k, s) in giro.indexed)
      Blocco(
        tipo: TipoBlocco.lavoro,
        titolo: s.descrizione.isEmpty ? s.nome : s.descrizione,
        dettaglio: [
          l10n.crcMinuto((i - 1) * giro.length + k + 1, n * giro.length),
          mostraTesto(quantitaPasso(s)),
        ].join(' · '),
        note: s.note,
        fase: s.fase,
        esercizio: s.esercizio,
        secondi: 60,
        passo: p + k,
        serie: i,
        ripetizioni: s.ripetizioni,
        kg: kgDellaSerie(s.kg, i),
        kgPerSerie: s.kg.split(';').toSet().length > 1,
        emom: true,
      ),
];

/// La serie (o il giro) [i] di [n] del passo [s]. "30 s per lato": due blocchi
/// da 30 s, prima a destra e poi a sinistra, ognuno con il suo conto alla
/// rovescia e la voce che dice il lato, con in mezzo qualche secondo per
/// girarsi.
List<Blocco> _lavoro(WorkoutStep s, int p, int i, int n) {
  final quanti = quantitaPasso(s);
  final perLatoS = _secondiPerLato(s);
  Blocco lavoro({int lato = 0}) => Blocco(
    tipo: TipoBlocco.lavoro,
    titolo: s.descrizione.isEmpty ? s.nome : s.descrizione,
    dettaglio: [
      // Nell'arrampicata le "serie" di un passo sono le ripetizioni.
      if (n > 1)
        s.circuito > 0
            ? l10n.crcGiro(i, n)
            : s.sport == 'Arrampicata'
            ? l10n.ripetizione(i, n)
            : l10n.serie(i, n),
      if (lato == latoDestro) l10n.latoDestro,
      if (lato == latoSinistro) l10n.latoSinistro,
      if (lato != 0) '$perLatoS s' else if (quanti.isNotEmpty) quanti,
    ].join(' · '),
    intensita: s.intensita,
    obiettivo2: s.obiettivo2,
    // Il consiglio del passo una volta sola, sul primo lato.
    note: lato == latoSinistro ? '' : s.note,
    fase: s.fase,
    esercizio: s.esercizio,
    secondi: lato != 0 ? perLatoS : secondiDi(s),
    passo: p,
    serie: i,
    ripetizioni: s.ripetizioni,
    kg: kgDellaSerie(s.kg, i),
    kgPerSerie: s.kg.split(';').toSet().length > 1,
    metri: _metriPrevisti(s.distanzaM),
    lato: lato,
  );
  if (perLatoS == null) return [lavoro()];
  final sinistro = lavoro(lato: latoSinistro);
  return [lavoro(lato: latoDestro), _cambioLato(sinistro), sinistro];
}

enum StatoPasso { daFare, iniziato, fatto }

/// A che punto è ogni passo quando si è al blocco [i], per la barra in alto.
/// In un circuito si torna sugli stessi passi a ogni giro: un passo è fatto
/// solo dopo l'ultimo. Con [i] a -1 non si è ancora partiti.
List<StatoPasso> statoPassi(List<Blocco> blocchi, int i) {
  final n = blocchi.isEmpty ? 0 : blocchi.last.ultimoPasso + 1;
  final out = List.filled(n, StatoPasso.fatto);
  for (var k = blocchi.length - 1; k >= i && k >= 0; k--) {
    for (var p = blocchi[k].passo; p <= blocchi[k].ultimoPasso; p++) {
      out[p] = StatoPasso.daFare;
    }
  }
  for (var k = 0; k <= i && k < blocchi.length; k++) {
    for (var p = blocchi[k].passo; p <= blocchi[k].ultimoPasso; p++) {
      if (out[p] == StatoPasso.daFare) out[p] = StatoPasso.iniziato;
    }
  }
  return out;
}

enum TipoSezione { riscaldamento, circuito, esercizi, defaticamento }

/// Un pezzo della seduta di forza, con i passi che ne fanno parte.
typedef Sezione = ({TipoSezione tipo, int primo, int quanti});

/// Riscaldamento, parte centrale e defaticamento di una seduta di forza: ognuno
/// ha il suo titolo e il suo avanzamento. Vuota se la seduta è un pezzo solo o
/// se le parti non sono in quest'ordine.
List<Sezione> sezioniDi(List<WorkoutStep> passi) {
  final ordinati = [...passi]..sort((a, b) => a.ordine.compareTo(b.ordine));
  final out = <Sezione>[];
  for (final (i, s) in ordinati.indexed) {
    if (s.sport != 'Forza') return const [];
    final tipo = switch (s.fase) {
      'riscaldamento' => TipoSezione.riscaldamento,
      'mobilità' || 'defaticamento' => TipoSezione.defaticamento,
      _ => s.circuito > 0 ? TipoSezione.circuito : TipoSezione.esercizi,
    };
    final prima = out.lastOrNull;
    if (prima == null) {
      out.add((tipo: tipo, primo: i, quanti: 1));
      continue;
    }
    bool centro(TipoSezione t) =>
        t == TipoSezione.circuito || t == TipoSezione.esercizi;
    if (prima.tipo == tipo || centro(prima.tipo) && centro(tipo)) {
      out.last = (
        // Circuito ed esercizi normali insieme: "Esercizi".
        tipo: prima.tipo == tipo ? tipo : TipoSezione.esercizi,
        primo: prima.primo,
        quanti: prima.quanti + 1,
      );
    } else if (tipo.index < prima.tipo.index) {
      return const [];
    } else {
      out.add((tipo: tipo, primo: i, quanti: 1));
    }
  }
  return out.length < 2 ? const [] : out;
}

String titoloSezione(TipoSezione t) => switch (t) {
  TipoSezione.riscaldamento => l10n.crcRiscaldamento,
  TipoSezione.circuito => l10n.circuito,
  TipoSezione.esercizi => l10n.esercizi,
  TipoSezione.defaticamento => l10n.defaticamento,
};

/// Il dettaglio da mostrare durante il blocco: "Serie 2 di 5" resta, "10 min"
/// no, perché nei blocchi a tempo lo dice già il timer.
String dettaglioBreve(Blocco b) => b.dettaglio
    .split(' · ')
    .where(
      (x) =>
          x.isNotEmpty &&
          // Nell'EMOM il timer è il minuto: "40 s" di lavoro va detto.
          !(b.aTempo &&
              !b.emom &&
              RegExp(r'^\d+([.,]\d+)?\s*(min\b|s\b|δευτ|λεπ)').hasMatch(x)),
    )
    .join(' · ');

/// "4:05" o "1:02:30".
String fmtTimer(Duration d) {
  final s = d.inSeconds.abs();
  String due(int n) => n.toString().padLeft(2, '0');
  return s >= 3600
      ? '${s ~/ 3600}:${due(s % 3600 ~/ 60)}:${due(s % 60)}'
      : '${s ~/ 60}:${due(s % 60)}';
}

/// Da dove riprende un blocco a cui si torna con "indietro". Di solito si
/// torna per sbaglio dopo aver toccato "avanti": se il blocco a tempo era
/// stato lasciato a metà riparte da [fatto], il tempo già fatto (null =
/// da capo). Se era finito, o non è a tempo, si ricomincia da zero.
Duration? ripresaBlocco(Blocco b, Duration? fatto, {int extra = 0}) {
  final s = b.secondi;
  if (s == null || s <= 0 || fatto == null || fatto <= Duration.zero) {
    return null;
  }
  return fatto.inSeconds < s + extra ? fatto : null;
}
