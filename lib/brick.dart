import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'attivita.dart';
import 'attivita_libera.dart';
import 'csv.dart';
import 'dati_live.dart';
import 'l10n/vocabolario.dart';
import 'models.dart';
import 'percorso.dart';
import 'scheda.dart';

// Brick: più sport di fila in un allenamento solo (rulli e poi corsa, corpo
// libero e poi corsa…), con il tempo dei cambi (T1, T2…). Esiste solo se lo si
// crea: due sedute dello stesso giorno restano separate. Ogni parte si salva
// come una sessione del suo sport, così carico, record e FTP continuano a
// contare bene; brick_fatti.csv dice quali sessioni stanno insieme.

/// La voce "Brick" tra le attività da scegliere: non è uno sport.
const sceltaBrick = 'Brick';

/// I tasti del cambio e quelli delle parti stanno nello stesso punto: per
/// questo tempo un doppio tocco non salta il T1 né chiude la parte nuova.
const attesaDoppioTocco = Duration(seconds: 2);

/// Una parte del brick: uno sport, libero, a tempo o con i suoi passi.
class ParteBrick {
  final String sport;
  final String tipo;
  final String nome;
  final bool alChiuso; // rulli o tapis roulant: niente GPS
  final bool conGps; // altra attività con il percorso (es. kayak)
  final int durataMin; // 0 = finché non si tocca il tasto
  final List<EsercizioScheda> esercizi; // vuoto = libera o a tempo
  const ParteBrick({
    required this.sport,
    required this.tipo,
    required this.nome,
    this.alChiuso = false,
    this.conGps = false,
    this.durataMin = 0,
    this.esercizi = const [],
  });

  ParteBrick copyWith({
    bool? alChiuso,
    int? durataMin,
    List<EsercizioScheda>? esercizi,
  }) => ParteBrick(
    sport: sport,
    tipo: tipo,
    nome: nome,
    alChiuso: alChiuso ?? this.alChiuso,
    conGps: conGps,
    durataMin: durataMin ?? this.durataMin,
    esercizi: esercizi ?? this.esercizi,
  );

  /// Senza tempo né passi: il cronometro sale finché non si cambia sport.
  bool get libera => esercizi.isEmpty && durataMin <= 0;

  /// Il GPS del telefono serve: si accende già durante il cambio.
  bool get usaGps =>
      (sportConPercorso(sport, tipo) || conGps) &&
      !alChiuso &&
      !tipoAlChiuso(tipo);

  /// I passi per la modalità allenamento.
  List<WorkoutStep> get passi {
    if (esercizi.isNotEmpty) {
      return passiScheda(
        GiornoScheda(nome: nome, esercizi: esercizi),
        DateTime(2000),
        durataMin,
        sport: sport,
      ).map((p) => p.conId('brick')).toList();
    }
    if (durataMin <= 0) return passiLiberi(sport, nome);
    return [
      WorkoutStep(
        id: 'brick',
        sport: sport,
        nome: nome,
        durataTot: durataMin,
        ordine: 1,
        fase: 'principale',
        descrizione: nome,
        serie: '',
        ripetizioni: '',
        distanzaM: '',
        durataMin: '$durataMin',
        intensita: '',
        recuperoS: '',
        note: '',
      ),
    ];
  }
}

/// Il nome di un brick con gli sport in maiuscolo: "Natale: bici + corsa"
/// diventa "Natale: Bici + Corsa", come nel resto dell'app. Serve per i nomi
/// scritti dall'assistente o a mano.
String nomeConSport(String nome) {
  final sport = {
    for (final a in attivitaLibere)
      if (a.$2 != tipoAltraAttivita) ...[a.$1, mostra(a.$1)],
  }.map((s) => RegExp.escape(s.toLowerCase())).join('|');
  // Solo parole intere: "corsaro" resta com'è.
  return nome.replaceAllMapped(
    RegExp('(?<!\\p{L})(?:$sport)(?!\\p{L})', unicode: true),
    (m) => maiuscola(m[0]!),
  );
}

/// Un brick creato dall'utente, da rifare quando vuole.
class Brick {
  final String id;
  final String nome;
  final List<ParteBrick> parti;
  const Brick({required this.id, required this.nome, this.parti = const []});

  /// Con una parte sola non ci sono cambi: è un allenamento normale.
  bool get valido => parti.length >= 2;
}

const brickHeader = [
  'id_brick',
  'nome',
  'ordine',
  'sport',
  'tipo_sessione',
  'nome_parte',
  'al_chiuso',
  'gps',
  'durata_min',
];

List<List<String>> righeBrick(List<Brick> brick) => [
  for (final b in brick)
    for (final (i, p) in b.parti.indexed)
      [
        b.id,
        b.nome,
        '${i + 1}',
        p.sport,
        p.tipo,
        p.nome,
        p.alChiuso ? 'si' : '',
        p.conGps ? 'si' : '',
        p.durataMin > 0 ? '${p.durataMin}' : '',
      ],
];

String _idEsercizi(String brick, int ordine) => '$brick|$ordine';

/// Esercizi e passi delle parti, nello stesso formato delle schede.
List<List<String>> righeEserciziBrick(List<Brick> brick) =>
    righeEserciziSchede([
      for (final b in brick)
        for (final (i, p) in b.parti.indexed)
          if (p.esercizi.isNotEmpty)
            Scheda(
              id: _idEsercizi(b.id, i + 1),
              nome: '',
              inizio: DateTime(2000),
              giorni: [GiornoScheda(nome: 'parte', esercizi: p.esercizi)],
            ),
    ]);

List<Brick> brickDa(Tabella? t, Tabella? esercizi) {
  if (t == null) return [];
  final chiavi = {
    for (final r in t.righe)
      _idEsercizi(t.v(r, 'id_brick'), int.tryParse(t.v(r, 'ordine')) ?? 0),
  };
  final perParte = {
    for (final s in schedeDa(
      Tabella(
        const {'id': 0, 'inizio': 1},
        [
          for (final k in chiavi) [k, '2000-01-01'],
        ],
      ),
      esercizi,
    ))
      s.id: s.giorni.firstOrNull?.esercizi ?? const <EsercizioScheda>[],
  };
  final nomi = <String, String>{};
  final parti = <String, List<(int, ParteBrick)>>{};
  for (final r in t.righe) {
    final id = t.v(r, 'id_brick');
    final sport = normSport(t.v(r, 'sport'));
    if (id.isEmpty || sport.isEmpty) continue;
    final ordine = int.tryParse(t.v(r, 'ordine')) ?? 0;
    final nome = t.v(r, 'nome_parte');
    nomi[id] = nomeConSport(t.v(r, 'nome'));
    (parti[id] ??= []).add((
      ordine,
      ParteBrick(
        sport: sport,
        tipo: t.v(r, 'tipo_sessione'),
        nome: nome.isEmpty ? sport : nome,
        alChiuso: t.v(r, 'al_chiuso') == 'si',
        conGps: t.v(r, 'gps') == 'si',
        durataMin: (int.tryParse(t.v(r, 'durata_min')) ?? 0).clamp(0, 600),
        esercizi: perParte[_idEsercizi(id, ordine)] ?? const [],
      ),
    ));
  }
  return [
    for (final e in parti.entries)
      Brick(
        id: e.key,
        nome: nomi[e.key]!,
        parti: [
          for (final (_, p) in e.value..sort((a, b) => a.$1.compareTo(b.$1))) p,
        ],
      ),
  ];
}

/// Un passo già pronto (seduta del piano) come esercizio da mettere nel brick.
EsercizioScheda esercizioDaPasso(WorkoutStep p, String sport) {
  final forza = stessoSport(sport, 'Forza');
  final min = double.tryParse(p.durataMin.replaceAll(',', '.'));
  return EsercizioScheda(
    esercizio: p.esercizio,
    nome: p.descrizione.isEmpty ? p.nome : p.descrizione,
    serie: int.tryParse(p.serie.trim()) ?? 1,
    // La forza non ha i minuti: "5" minuti diventano "300 s".
    ripetizioni: forza && min != null && min > 0
        ? '${(min * 60).round()} s'
        : p.ripetizioni,
    recuperoS: int.tryParse(p.recuperoS.trim()) ?? 0,
    kg: [
      for (final x in p.kg.split(';'))
        ?double.tryParse(x.trim().replaceAll(',', '.')),
    ],
    note: p.note,
    fase: p.fase.isEmpty ? 'principale' : p.fase,
    durataMin: forza ? '' : p.durataMin,
    distanzaM: p.distanzaM,
    intensita: p.intensita,
    obiettivo2: p.obiettivo2,
    circuito: p.circuito,
    recuperoGiriS: p.recuperoGiriS,
    modoCircuito: p.modoCircuito,
    minutiCircuito: p.minutiCircuito,
  );
}

/// Gli sport a cui si possono dare passi precisi (gli altri: liberi o a tempo).
bool conPassiPropri(String sport) =>
    const ['Forza', 'Corsa', 'Bici', 'Nuoto'].any((s) => stessoSport(s, sport));

// ---------------------------------------------------------------------------
// Brick in programma

const brickPianoHeader = ['data', 'id_brick'];

typedef BrickPrevisto = ({DateTime data, String idBrick});

List<BrickPrevisto> brickPianoDa(Tabella? t) => [
  if (t != null)
    for (final r in t.righe)
      if (parseData(t.v(r, 'data')) case final d?)
        if (t.v(r, 'id_brick') case final id when id.isNotEmpty)
          (data: d, idBrick: id),
];

// ---------------------------------------------------------------------------
// Brick fatti

/// Una parte fatta: la sessione salvata e il cambio che l'ha preceduta.
class TappaFatta {
  final String idSessione;
  final String sport;
  final String tipo;
  final DateTime inizio;
  final DateTime fine; // inizio + tempo a cronometro acceso
  final Duration cambio; // T1, T2… prima di questa parte (zero la prima)
  const TappaFatta({
    required this.idSessione,
    required this.sport,
    this.tipo = '',
    required this.inizio,
    required this.fine,
    this.cambio = Duration.zero,
  });

  Duration get tempo => fine.difference(inizio);

  Map<String, Object?> toJson() => {
    'id': idSessione,
    'sport': sport,
    'tipo': tipo,
    'inizio': inizio.toIso8601String(),
    'fine': fine.toIso8601String(),
    'cambio_ms': cambio.inMilliseconds,
  };

  static TappaFatta daJson(Map<String, dynamic> j) => TappaFatta(
    idSessione: j['id'] as String,
    sport: j['sport'] as String,
    tipo: j['tipo'] as String,
    inizio: DateTime.parse(j['inizio'] as String),
    fine: DateTime.parse(j['fine'] as String),
    cambio: Duration(milliseconds: (j['cambio_ms'] as num).toInt()),
  );
}

class BrickFatto {
  final String id;
  final String idBrick; // quello da cui è partito (può non esserci più)
  final String nome;
  final List<TappaFatta> tappe;
  const BrickFatto({
    required this.id,
    required this.idBrick,
    required this.nome,
    required this.tappe,
  });

  DateTime get data => soloData(tappe.first.inizio);

  Duration get tempoCambi => tappe.fold(Duration.zero, (a, t) => a + t.cambio);

  /// Tempo totale come in gara: le parti più i cambi.
  Duration get totale =>
      tappe.fold(Duration.zero, (a, t) => a + t.tempo + t.cambio);
}

const brickFattiHeader = [
  'id',
  'id_brick',
  'nome',
  'ordine',
  'id_sessione',
  'sport',
  'tipo_sessione',
  'inizio',
  'fine',
  'cambio_s',
];

List<List<String>> righeBrickFatti(List<BrickFatto> fatti) => [
  for (final f in fatti)
    for (final (i, t) in f.tappe.indexed)
      [
        f.id,
        f.idBrick,
        f.nome,
        '${i + 1}',
        t.idSessione,
        t.sport,
        t.tipo,
        t.inizio.toIso8601String(),
        t.fine.toIso8601String(),
        '${t.cambio.inSeconds}',
      ],
];

List<BrickFatto> brickFattiDa(Tabella? t) {
  if (t == null) return [];
  final testa = <String, (String, String)>{};
  final tappe = <String, List<(int, TappaFatta)>>{};
  for (final r in t.righe) {
    final id = t.v(r, 'id');
    final inizio = DateTime.tryParse(t.v(r, 'inizio'));
    final fine = DateTime.tryParse(t.v(r, 'fine'));
    if (id.isEmpty || inizio == null || fine == null) continue;
    testa[id] = (t.v(r, 'id_brick'), nomeConSport(t.v(r, 'nome')));
    (tappe[id] ??= []).add((
      int.tryParse(t.v(r, 'ordine')) ?? 0,
      TappaFatta(
        idSessione: t.v(r, 'id_sessione'),
        sport: normSport(t.v(r, 'sport')),
        tipo: t.v(r, 'tipo_sessione'),
        inizio: inizio,
        fine: fine,
        cambio: Duration(seconds: int.tryParse(t.v(r, 'cambio_s')) ?? 0),
      ),
    ));
  }
  return [
    for (final e in tappe.entries)
      BrickFatto(
        id: e.key,
        idBrick: testa[e.key]!.$1,
        nome: testa[e.key]!.$2,
        tappe: [
          for (final (_, x) in e.value..sort((a, b) => a.$1.compareTo(b.$1))) x,
        ],
      ),
  ];
}

/// La sessione di una parte. Se l'orologio ha registrato la stessa cosa, la
/// sua ha preso il posto di quella dell'app: si riconosce dall'orario.
Sessione? sessioneDiTappa(TappaFatta t, List<Sessione> sessioni) {
  for (final s in sessioni) {
    if (s.id == t.idSessione) return s;
  }
  for (final s in sessioni) {
    final a = s.inizio, b = s.fine;
    if (a == null || b == null || !stessoSport(s.sport, t.sport)) continue;
    // Un'altra parte di un brick è un'altra cosa, anche se è vicina.
    if (diBrick(s.id)) continue;
    if (a.isBefore(t.fine) && t.inizio.isBefore(b)) return s;
  }
  return null;
}

/// Id della sessione di una parte: con il numero, perché nello stesso brick
/// uno sport può tornare (corsa, bici, corsa).
String idTappa(DateTime inizio, String sport, int numero) =>
    '${idLibera(inizio, sport)}-b$numero';

final _idTappa = RegExp(r'^app-.*-b\d+$');

/// La sessione è una parte di un brick: ha percorso e grafici in file suoi.
bool diBrick(String idSessione) => _idTappa.hasMatch(idSessione);

/// Lo sport da mostrare per una parte ("Rulli", "Kayak"…).
String nomeParte(ParteBrick p) =>
    stessoSport(p.sport, sportAttivitaLibera) ? p.nome : p.sport;

// ---------------------------------------------------------------------------
// Brick in corso: se Android chiude l'app, si riprende anche dal cambio.

class BrickInCorso {
  final Brick brick;
  final int indice; // la parte in corso, o quella dopo il cambio
  final bool inCambio;
  final DateTime? fineUltima; // da quando corre il cambio
  final Duration cambio; // quello prima della parte in corso
  final List<TappaFatta> fatte;
  final DateTime salvato;
  const BrickInCorso({
    required this.brick,
    required this.indice,
    required this.inCambio,
    this.fineUltima,
    this.cambio = Duration.zero,
    this.fatte = const [],
    required this.salvato,
  });

  Map<String, Object?> toJson() => {
    'brick': righeBrick([brick]),
    'esercizi': righeEserciziBrick([brick]),
    'indice': indice,
    'in_cambio': inCambio,
    'fine_ultima': fineUltima?.toIso8601String(),
    'cambio_ms': cambio.inMilliseconds,
    'fatte': [for (final t in fatte) t.toJson()],
    'salvato': salvato.toIso8601String(),
  };

  static BrickInCorso? daJson(Map<String, dynamic> j) {
    try {
      Tabella tab(List<String> h, Object? righe) => Tabella(
        {for (final (k, c) in h.indexed) c: k},
        [
          for (final r in righe as List) [for (final c in r as List) '$c'],
        ],
      );
      final b = brickDa(
        tab(brickHeader, j['brick']),
        tab(schedeEserciziHeader, j['esercizi']),
      ).single;
      final indice = (j['indice'] as num).toInt();
      if (indice < 0 || indice >= b.parti.length) return null;
      return BrickInCorso(
        brick: b,
        indice: indice,
        inCambio: j['in_cambio'] as bool,
        fineUltima: DateTime.tryParse('${j['fine_ultima']}'),
        cambio: Duration(milliseconds: (j['cambio_ms'] as num).toInt()),
        fatte: [
          for (final t in j['fatte'] as List)
            TappaFatta.daJson(t as Map<String, dynamic>),
        ],
        salvato: DateTime.parse(j['salvato'] as String),
      );
    } catch (_) {
      return null; // file rovinato: non si propone
    }
  }
}

Future<File> _file() async => File(
  '${(await getApplicationDocumentsDirectory()).path}/brick_in_corso.json',
);

Future<void> salvaBrickInCorso(BrickInCorso b) async {
  try {
    final f = await _file();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(b.toJson()), flush: true);
    await tmp.rename(f.path);
  } catch (_) {
    // al prossimo salvataggio
  }
}

/// Il brick interrotto, se c'è e non è troppo vecchio (altrimenti si butta).
Future<BrickInCorso?> leggiBrickInCorso({DateTime? ora}) async {
  try {
    final f = await _file();
    if (!await f.exists()) return null;
    final b = BrickInCorso.daJson(
      jsonDecode(await f.readAsString()) as Map<String, dynamic>,
    );
    if (b == null ||
        (ora ?? DateTime.now()).difference(b.salvato) >
            const Duration(hours: 24)) {
      await f.delete();
      return null;
    }
    return b;
  } catch (_) {
    return null;
  }
}

Future<void> cancellaBrickInCorso() async {
  try {
    final f = await _file();
    if (await f.exists()) await f.delete();
  } catch (_) {
    // niente da cancellare
  }
}

/// Le parti fatte come un allenamento solo.
BrickFatto brickFattoDa(Brick b, List<TappaFatta> tappe) => BrickFatto(
  id: 'brick-${tappe.first.inizio.millisecondsSinceEpoch}',
  idBrick: b.id,
  nome: b.nome,
  tappe: [...tappe],
);
