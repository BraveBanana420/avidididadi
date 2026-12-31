import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'catalogo_nuovo.dart';
import 'csv.dart';
import 'models.dart';
import 'l10n/lingua.dart';
import 'l10n/vocabolario.dart';

/// Un attrezzo che si può avere a disposizione.
class Attrezzo {
  final String chiave;
  final String nome;
  final IconData icona;
  final bool conPeso; // se selezionato, chiede i pesi disponibili
  final String aiutoPeso;
  final bool palestra; // macchine e cavi: i pesi li legge sulla macchina
  const Attrezzo(
    this.chiave,
    this.nome,
    this.icona, {
    this.conPeso = false,
    this.aiutoPeso = '',
    this.palestra = false,
  });
}

List<Attrezzo> get attrezzi => [
  Attrezzo(
    'manubri',
    l10n.manubri,
    Icons.fitness_center_rounded,
    conPeso: true,
    aiutoPeso: l10n.pesoOgniManubrioEs,
  ),
  Attrezzo(
    'kettlebell',
    l10n.kettlebell,
    Icons.fitness_center_rounded,
    conPeso: true,
    aiutoPeso: l10n.pesoOgniKettlebellHai,
  ),
  Attrezzo(
    'bilanciere',
    l10n.bilanciere,
    Icons.fitness_center_rounded,
    conPeso: true,
    aiutoPeso: l10n.pesoSolaBarraSolito,
  ),
  Attrezzo(
    'dischi',
    l10n.dischi,
    Icons.album_rounded,
    conPeso: true,
    aiutoPeso: l10n.pesoDeiDischiHai,
  ),
  Attrezzo(
    'palla_medica',
    l10n.pallaMedica,
    Icons.sports_volleyball_rounded,
    conPeso: true,
    aiutoPeso: l10n.pesoPalla,
  ),
  Attrezzo('elastici', l10n.elastici, Icons.gesture_rounded),
  Attrezzo('mini_band', l10n.miniBand, Icons.all_inclusive_rounded),
  Attrezzo('sbarra', l10n.sbarraTrazioni, Icons.horizontal_rule_rounded),
  Attrezzo('parallele', l10n.paralleleDip, Icons.drag_handle_rounded),
  Attrezzo('trx', l10n.anelliOTrx, Icons.link_rounded),
  Attrezzo('panca', l10n.panca, Icons.weekend_rounded),
  Attrezzo('rialzo', l10n.stepOBox, Icons.crop_square_rounded),
  Attrezzo('fitball', l10n.fitball, Icons.circle_outlined),
  Attrezzo('rullo', l10n.rulloFoamRoller, Icons.view_week_rounded),
  // In palestra: macchine e cavi.
  Attrezzo(
    'lat_machine',
    l10n.latMachine,
    Icons.vertical_align_bottom_rounded,
    palestra: true,
  ),
  Attrezzo('pulley', l10n.pulleyBasso, Icons.rowing_rounded, palestra: true),
  Attrezzo(
    'cavi',
    l10n.caviRegolabiliCroceAi,
    Icons.cable_rounded,
    palestra: true,
  ),
  Attrezzo(
    'chest_press',
    l10n.chestPress,
    Icons.fitness_center_rounded,
    palestra: true,
  ),
  Attrezzo(
    'pectoral',
    l10n.pectoralMachine,
    Icons.fitness_center_rounded,
    palestra: true,
  ),
  Attrezzo(
    'shoulder_press',
    l10n.shoulderPress,
    Icons.fitness_center_rounded,
    palestra: true,
  ),
  Attrezzo(
    'rematore_macchina',
    l10n.rematoreAllaMacchina,
    Icons.rowing_rounded,
    palestra: true,
  ),
  Attrezzo(
    'multipower',
    l10n.multipowerSmithMachine,
    Icons.fitness_center_rounded,
    palestra: true,
  ),
  Attrezzo(
    'leg_press',
    l10n.legPress,
    Icons.airline_seat_legroom_extra_rounded,
    palestra: true,
  ),
  Attrezzo(
    'hack_squat',
    l10n.hackSquat,
    Icons.airline_seat_legroom_extra_rounded,
    palestra: true,
  ),
  Attrezzo(
    'leg_extension',
    l10n.legExtension,
    Icons.airline_seat_legroom_normal_rounded,
    palestra: true,
  ),
  Attrezzo(
    'leg_curl',
    l10n.legCurl,
    Icons.airline_seat_legroom_normal_rounded,
    palestra: true,
  ),
  Attrezzo(
    'adduttori',
    l10n.adduttoriAbduttori,
    Icons.airline_seat_legroom_reduced_rounded,
    palestra: true,
  ),
  Attrezzo(
    'calf_machine',
    l10n.calfMachinePolpacci,
    Icons.directions_walk_rounded,
    palestra: true,
  ),
];

Attrezzo? attrezzoDa(String chiave) {
  for (final a in attrezzi) {
    if (a.chiave == chiave) return a;
  }
  return null;
}

const attrezzaturaHeader = ['attrezzo', 'pesi_kg'];

/// Attrezzatura posseduta: chiave -> pesi disponibili in kg (vuoto se senza peso).
typedef Attrezzatura = Map<String, List<double>>;

Attrezzatura attrezzaturaDa(Tabella? t) => {
  if (t != null)
    for (final r in t.righe)
      if (t.v(r, 'attrezzo').isNotEmpty)
        t.v(r, 'attrezzo'): [
          for (final p in t.v(r, 'pesi_kg').split(';'))
            if (numero(p) > 0) numero(p),
        ],
};

List<List<String>> attrezzaturaRighe(Attrezzatura a) => [
  for (final e in a.entries) [e.key, e.value.map(fmtNum).join(';')],
];

/// Pesi scritti come "8, 12, 16"; un intervallo "2-20" (manubri regolabili)
/// diventa tutti i pesi a passi di 2 kg.
List<double> leggiPesi(String testo) {
  final pesi = <double>{};
  final intervallo = RegExp(r'^(\d+(?:[.,]\d+)?)-(\d+(?:[.,]\d+)?)$');
  // Separano i pesi spazi, punto e virgola e ", ". Una sola virgola tra cifre
  // è il decimale (2,5); più virgole senza spazi sono una lista (8,12,16).
  final parole = testo.replaceAll(', ', ' ').split(RegExp(r'[;\s]+'));
  for (final t in [
    for (final p in parole)
      ...(','.allMatches(p).length > 1 ? p.split(',') : [p]),
  ]) {
    final m = intervallo.firstMatch(t);
    if (m != null) {
      final a = math.min(numero(m[1]!), numero(m[2]!));
      final b = math.max(numero(m[1]!), numero(m[2]!));
      for (var p = a; p < b; p += 2) {
        if (p > 0) pesi.add(p);
      }
      pesi.add(b);
    } else if (numero(t) > 0) {
      pesi.add(numero(t));
    }
  }
  return pesi.toList()..sort();
}

String scriviPesi(List<double> pesi) =>
    pesi.isEmpty ? '' : '${pesi.map(fmtNum).join(', ')} kg';

/// Muscoli della mappa (lib/muscoli_dati.dart) in italiano.
Map<String, String> get nomiMuscoli => {
  'abs': l10n.addominali,
  'obliques': l10n.obliqui,
  'adductors': l10n.adduttori,
  'biceps': l10n.bicipiti,
  'calves': l10n.polpacci,
  'tibialis': l10n.tibiali,
  'chest': l10n.petto,
  'forearm': l10n.avambracci,
  'gluteal': l10n.glutei,
  'hamstring': l10n.femorali,
  'upper-back': l10n.dorsali,
  'lower-back': l10n.lombari,
  'neck': l10n.collo,
  'quadriceps': l10n.quadricipiti,
  'deltoids': l10n.spalle,
  'trapezius': l10n.trapezio,
  'triceps': l10n.tricipiti,
};

Map<String, String> get nomiSchemi => {
  'spinta_orizzontale': l10n.spintaOrizzontalePetto,
  'spinta_verticale': l10n.spintaVerticaleSpalle,
  'trazione_orizzontale': l10n.trazioneOrizzontaleRematori,
  'trazione_verticale': l10n.trazioneVerticaleTrazioni,
  'squat': l10n.squat,
  'affondo': l10n.affondiStep,
  'cerniera': l10n.cernieraAncaStacchiPonti,
  'core': l10n.core,
  'spalle': l10n.spallePostura,
  'braccia': l10n.braccia,
  'polpacci': l10n.polpacci,
  'isolamento_gambe': l10n.gambeAlleMacchine,
  'pliometria': l10n.pliometria,
  'total_body': l10n.totalBody,
  'mobilita': mostra('Mobilità e stretching'),
  'rullo': l10n.rulloAutomassaggio,
};

/// Un esercizio del catalogo (selezione in italiano di free-exercise-db).
/// Il voto scritto nel catalogo. Se manca o non ha senso si stima dal livello.
int _difficoltaDa(Map<String, dynamic> j) => switch (j['difficolta']) {
  final int d when d >= 1 && d <= difficoltaMax => d,
  _ => switch (j['livello']) {
    'principiante' => 4,
    'intermedio' => 6,
    _ => 8,
  },
};

const difficoltaMax = 10;

class Esercizio {
  final String id;
  final String nomeIt;
  final String nomeEn;
  final String nomeEl;
  final String tipo; // forza | mobilita
  final String schema;
  final String livello;

  /// Da 1 (lo fa chiunque) a 10 (per esperti), solo per la forza. Decide quando
  /// il piano propone l'esercizio (vedi tool/genera_esercizi.py).
  final int difficolta;

  /// Si fa prima su un lato e poi sull'altro (non alternato): in
  /// allenamento il tempo si divide tra lato destro e lato sinistro.
  final bool lati;

  /// Aggiunto dopo la 1.7.1, l'ultima versione senza l'etichetta "Nuovo".
  final bool aggiunto;
  final List<List<String>>
  attrezzi; // basta uno dei gruppi; vuoto = corpo libero
  final List<String> muscoli;
  final List<String> muscoliSecondari;
  final List<String> istruzioniIt;
  final List<String> istruzioniEn;
  final List<String> istruzioniEl;
  final List<String> immagini;

  /// Nome e istruzioni nella lingua in uso (in italiano se mancano).
  String get nome => switch (codiceLingua) {
    'en' => nomeEn,
    'el' when nomeEl.isNotEmpty => nomeEl,
    _ => nomeIt,
  };
  List<String> get istruzioni => switch (codiceLingua) {
    'en' when istruzioniEn.isNotEmpty => istruzioniEn,
    'el' when istruzioniEl.isNotEmpty => istruzioniEl,
    _ => istruzioniIt,
  };

  Esercizio.da(Map<String, dynamic> j)
    : id = j['id'],
      nomeIt = j['nome'],
      nomeEn = j['nome_en'],
      nomeEl = j['nome_el'] ?? '',
      tipo = j['tipo'],
      schema = j['schema'],
      livello = j['livello'],
      difficolta = _difficoltaDa(j),
      lati = j['lati'] == true,
      aggiunto = j['nuovo'] == true,
      attrezzi = [
        for (final g in j['attrezzi'] as List)
          [for (final a in g as List) a as String],
      ],
      muscoli = List<String>.from(j['muscoli']),
      muscoliSecondari = List<String>.from(j['muscoli_secondari']),
      istruzioniIt = List<String>.from(j['istruzioni']),
      istruzioniEn = List<String>.from(j['istruzioni_en'] ?? const []),
      istruzioniEl = List<String>.from(j['istruzioni_el'] ?? const []),
      immagini = List<String>.from(j['immagini']);

  bool get corpoLibero => attrezzi.isEmpty;

  /// Fattibile con l'attrezzatura indicata.
  bool fattibile(Attrezzatura a) =>
      attrezzi.isEmpty || attrezzi.any((g) => g.every(a.containsKey));

  /// "Corpo libero", oppure le alternative: "Kettlebell o Manubri".
  String get descrizioneAttrezzi => attrezzi.isEmpty
      ? mostra('Corpo libero')
      : attrezzi
            .map((g) => g.map((k) => attrezzoDa(k)?.nome ?? k).join(' + '))
            .join(l10n.oppure);
}

/// Un esercizio del catalogo scaricato, o null se questa versione dell'app non
/// sa mostrarlo (per esempio usa un attrezzo aggiunto dopo).
Esercizio? _esercizioScaricato(Map<String, dynamic> j) {
  try {
    final e = Esercizio.da(j);
    final chiari =
        nomiSchemi.containsKey(e.schema) &&
        [...e.muscoli, ...e.muscoliSecondari].every(nomiMuscoli.containsKey) &&
        e.attrezzi.every((g) => g.every((a) => attrezzoDa(a) != null)) &&
        const {'forza', 'mobilita'}.contains(e.tipo);
    return chiari ? e : null;
  } catch (_) {
    return null;
  }
}

/// Gli esercizi compresi nell'app, con sopra quelli del catalogo scaricato.
Future<List<Esercizio>> caricaEsercizi() async {
  final testo = await rootBundle.loadString('assets/esercizi.json');
  final perId = {
    for (final j in jsonDecode(testo) as List)
      (j as Map<String, dynamic>)['id'] as String: Esercizio.da(j),
  };
  for (final j in catalogoNuovo?.esercizi ?? const <Map<String, dynamic>>[]) {
    if (_esercizioScaricato(j) case final e?) perId[e.id] = e;
  }
  final lista = perId.values.toList();
  // I passi salvano il nome in italiano: così si vedono nella lingua scelta.
  for (final e in lista) {
    registraNomeEsercizio(e.nomeIt, {'en': e.nomeEn, 'el': e.nomeEl});
  }
  return lista;
}

/// La lettera senza accento, per l'ordine alfabetico (italiano e greco).
const _senzaAccento = {
  'à': 'a', 'á': 'a', 'è': 'e', 'é': 'e', 'ì': 'i', 'í': 'i', //
  'ò': 'o', 'ó': 'o', 'ù': 'u', 'ú': 'u',
  'ά': 'α', 'έ': 'ε', 'ή': 'η', 'ί': 'ι', 'ϊ': 'ι', 'ΐ': 'ι',
  'ό': 'ο', 'ύ': 'υ', 'ϋ': 'υ', 'ΰ': 'υ', 'ώ': 'ω', 'ς': 'σ',
};

String _perOrdine(String s) =>
    s.toLowerCase().split('').map((c) => _senzaAccento[c] ?? c).join();

/// Gli esercizi dalla A alla Z, con il nome nella lingua in uso: maiuscole e
/// accenti non contano.
List<Esercizio> inOrdineAlfabetico(Iterable<Esercizio> esercizi) {
  final chiavi = [for (final e in esercizi) (_perOrdine(e.nome), e)]
    ..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, e) in chiavi) e];
}

/// Il conteggio scritto bene: "1 esercizio", "6 esercizi".
String quantiEsercizi(int n) =>
    n == 1 ? l10n.n1Esercizio : l10n.quantiEsercizi(n);
