import 'csv.dart';
import 'esecuzione.dart';
import 'esercizi.dart';
import 'generatore_forza.dart';
import 'generatore_mobilita.dart';
import 'l10n/lingua.dart';
import 'models.dart';
import 'registro_forza.dart';
import 'scheda.dart';

// Circuito: più esercizi di fila, da ripetere per un certo numero di giri
// (HIIT, cardio, corpo libero). Non è un elenco a parte: sono esercizi vicini
// della stessa scheda con lo stesso numero in EsercizioScheda.circuito, e le
// loro "serie" sono i giri. Così valgono dovunque ci siano esercizi: nelle
// schede, nei brick e da soli, dal "+".

/// La voce "Circuito" tra le attività da scegliere, e il tipo della sessione
/// salvata. Nei dati resta in italiano.
const sceltaCircuito = 'Circuito';

const giriMax = 30;
const minutiMaxAmrap = 60;

/// Divide un elenco in gruppi: ogni circuito intero, gli altri da soli.
List<List<T>> gruppiCircuito<T>(List<T> elenco, int Function(T) circuito) {
  final out = <List<T>>[];
  for (final x in elenco) {
    final c = circuito(x);
    if (c > 0 && out.isNotEmpty && circuito(out.last.last) == c) {
      out.last.add(x);
    } else {
      out.add([x]);
    }
  }
  return out;
}

/// Il numero per un circuito nuovo in questo elenco.
int circuitoNuovo(List<EsercizioScheda> esercizi) =>
    1 + esercizi.fold(0, (m, e) => e.circuito > m ? e.circuito : m);

/// Gli stessi esercizi come un circuito solo: giri e recuperi uguali per
/// tutti. AMRAP ed EMOM non hanno recuperi in mezzo: [recuperoGiriS] è quello
/// alla fine, prima degli altri esercizi.
List<EsercizioScheda> comeCircuito(
  List<EsercizioScheda> esercizi, {
  required int numero,
  required int giri,
  required int recuperoS,
  required int recuperoGiriS,
  ModoCircuito modo = ModoCircuito.giri,
  int minuti = 0,
}) => [
  for (final e in esercizi)
    e.copyWith(
      circuito: numero,
      serie: modo == ModoCircuito.amrap ? 1 : giri,
      recuperoS: modo == ModoCircuito.giri ? recuperoS : 0,
      recuperoGiriS: recuperoGiriS,
      modoCircuito: modo,
      minutiCircuito: modo == ModoCircuito.amrap ? minuti : 0,
    ),
];

/// "1 giro", "4 giri".
String quantiGiri(int n) => n == 1 ? l10n.crcUnGiro : l10n.crcQuantiGiri(n);

/// "4 giri", "AMRAP 12 min" o "EMOM 12 min", per un circuito di [esercizi]
/// esercizi.
String formulaCircuito(
  ModoCircuito modo, {
  required int giri,
  required int minuti,
  required int esercizi,
}) => switch (modo) {
  ModoCircuito.giri => quantiGiri(giri),
  ModoCircuito.amrap => 'AMRAP $minuti min',
  ModoCircuito.emom => 'EMOM ${giri * esercizi} min',
};

/// Le serie fatte in un AMRAP: a ogni giro completo, tutti gli esercizi a
/// ripetizioni con quelle previste. Quelli a tempo non si segnano, come nel
/// resto dell'app.
List<SerieFatta> serieAmrap(Blocco b, int giri, DateTime data) => [
  for (final s in b.amrap)
    if (ripetizioniPreviste(s.ripetizioni) case (final rip, _))
      for (var g = 1; g <= giri; g++)
        SerieFatta(
          data: data,
          esercizio: s.esercizio,
          nome: s.descrizione,
          serie: g,
          ripetizioni: rip,
          kg: kgDellaSerie(s.kg, g) ?? 0,
        ),
];

/// Quanto fare di un esercizio: ripetizioni, oppure secondi per le tenute; con
/// [lato] vale per ogni lato ("12 per lato" sono 12 a destra e 12 a sinistra).
typedef Quanto = ({int numero, bool secondi, bool lato});

/// Legge "12", "8-10", "30 s", "12 per lato".
Quanto quantoDa(String ripetizioni) {
  final n = RegExp(r'\d+').firstMatch(ripetizioni);
  return (
    numero: n == null ? 12 : int.parse(n[0]!),
    secondi: RegExp(r'^\s*\d+\s*(?:s\b|δευτ)').hasMatch(ripetizioni),
    lato: perLato(ripetizioni),
  );
}

/// Come si scrive nei dati: "12", "30 s", "12 per lato".
String scriviQuanto(Quanto q) =>
    '${q.numero}${q.secondi ? ' s' : ''}${q.lato ? ' per lato' : ''}';

/// Da dove si parte con un esercizio appena scelto: ripetizioni per i
/// movimenti, secondi solo per le tenute, e per lato se si fa un lato alla
/// volta.
String quantoIniziale(Esercizio? e) {
  final tenuta = e != null && aTenuta(e.id);
  return scriviQuanto((
    numero: tenuta ? 30 : 12,
    secondi: tenuta,
    lato: e?.lati ?? false,
  ));
}

/// Quanto dura più o meno: i blocchi a ripetizioni si stimano, circa 3 secondi
/// per ognuna.
Duration durataStimata(List<WorkoutStep> passi) {
  var s = 0;
  for (final b in blocchiDa(passi)) {
    final (_, rip) = ripetizioniPreviste(b.ripetizioni) ?? (10, 10);
    s += b.secondi ?? rip * 3 * (perLato(b.ripetizioni) ? 2 : 1);
  }
  return Duration(seconds: s);
}

const _prefisso = 'circuito-';

/// Il circuito salvato da cui vengono questi passi, null se sono altro. Sta
/// nell'id dei passi: così si ritrova anche riprendendo una seduta interrotta.
String? idCircuitoDi(List<WorkoutStep> passi) {
  final id = passi.firstOrNull?.id ?? '';
  return id.startsWith(_prefisso) ? id.substring(_prefisso.length) : null;
}

/// I passi per la modalità allenamento.
List<WorkoutStep> passiCircuito(
  String nome,
  List<EsercizioScheda> esercizi, {
  String id = '',
}) => passiScheda(
  GiornoScheda(nome: nome, esercizi: esercizi),
  DateTime(2000),
  0,
).map((p) => p.conId('$_prefisso$id')).toList();

/// Un circuito fatto da solo, dal riscaldamento al defaticamento. Se li ha
/// scritti l'assistente valgono i suoi; quello che manca lo mette l'app, come
/// nelle sue sedute di forza: movimenti leggeri prima e allungamenti dei
/// muscoli usati alla fine. Nelle schede e nei brick no: lì il circuito è solo
/// un pezzo dell'allenamento.
List<WorkoutStep> passiCircuitoInteri(
  Circuito c, {
  required List<Esercizio> catalogo,
  required Attrezzatura attrezzatura,
}) {
  final perId = {for (final e in catalogo) e.id: e};
  EsercizioScheda dellApp(String fase, Esercizio e, String ripetizioni) =>
      EsercizioScheda(
        esercizio: e.id,
        nome: e.nome,
        serie: 1,
        ripetizioni: ripetizioni,
        recuperoS: 0,
        fase: fase,
      );
  final prima = c.riscaldamento.isNotEmpty
      ? c.riscaldamento
      : [
          for (final (e, rip) in riscaldamentoForza(perId))
            dellApp('riscaldamento', e, rip),
        ];
  final dopo = c.defaticamento.isNotEmpty
      ? c.defaticamento
      : [
          for (final e in mobilitaFinale(
            catalogo,
            attrezzatura,
            {
              for (final x in c.esercizi)
                if (perId[x.esercizio] case final e?) ...{
                  ...e.muscoli,
                  ...e.muscoliSecondari,
                },
            },
            0,
            _allungamenti,
          ))
            dellApp('mobilità', e, durataMobilita(e)),
        ];
  return passiCircuito(c.nome, [
    for (final (i, e) in prima.indexed)
      i == prima.length - 1 && e.recuperoS < _primaDelVia
          ? e.copyWith(recuperoS: _primaDelVia)
          : e,
    ...c.esercizi,
    ...dopo,
  ], id: c.id);
}

const _allungamenti = 4; // circa un minuto l'uno
const _primaDelVia = 20; // secondi tra il riscaldamento e il primo giro

/// Un circuito salvato, da rifare quando si vuole.
class Circuito {
  final String id;
  final String nome;
  final List<EsercizioScheda> esercizi;

  /// Scritti dall'assistente; vuoti se li mette l'app.
  final List<EsercizioScheda> riscaldamento;
  final List<EsercizioScheda> defaticamento;
  const Circuito({
    required this.id,
    required this.nome,
    this.esercizi = const [],
    this.riscaldamento = const [],
    this.defaticamento = const [],
  });

  Circuito copyWith({
    String? id,
    String? nome,
    List<EsercizioScheda>? esercizi,
  }) => Circuito(
    id: id ?? this.id,
    nome: nome ?? this.nome,
    esercizi: esercizi ?? this.esercizi,
    riscaldamento: riscaldamento,
    defaticamento: defaticamento,
  );
}

const circuitiHeader = ['id_circuito', 'nome'];

List<List<String>> righeCircuiti(List<Circuito> circuiti) => [
  for (final c in circuiti) [c.id, c.nome],
];

/// Gli esercizi, nello stesso formato delle schede. Il circuito è il primo
/// "giorno"; riscaldamento e defaticamento, se ci sono, altri due.
List<List<String>> righeEserciziCircuiti(List<Circuito> circuiti) =>
    righeEserciziSchede([
      for (final c in circuiti)
        Scheda(
          id: c.id,
          nome: '',
          inizio: DateTime(2000),
          giorni: [
            GiornoScheda(nome: 'circuito', esercizi: c.esercizi),
            if (c.riscaldamento.isNotEmpty)
              GiornoScheda(nome: 'riscaldamento', esercizi: c.riscaldamento),
            if (c.defaticamento.isNotEmpty)
              GiornoScheda(nome: 'defaticamento', esercizi: c.defaticamento),
          ],
        ),
    ]);

List<Circuito> circuitiDa(Tabella? t, Tabella? esercizi) {
  if (t == null) return [];
  final perId = {
    for (final s in schedeDa(
      Tabella(
        const {'id': 0, 'inizio': 1},
        [
          for (final r in t.righe) [t.v(r, 'id_circuito'), '2000-01-01'],
        ],
      ),
      esercizi,
    ))
      s.id: {for (final g in s.giorni) g.nome: g.esercizi},
  };
  return [
    for (final r in t.righe)
      if (t.v(r, 'id_circuito') case final id when id.isNotEmpty)
        if (perId[id] case {'circuito': final e} && final parti
            when e.isNotEmpty)
          Circuito(
            id: id,
            nome: t.v(r, 'nome'),
            esercizi: e,
            riscaldamento: parti['riscaldamento'] ?? const [],
            defaticamento: parti['defaticamento'] ?? const [],
          ),
  ];
}

// ---------------------------------------------------------------------------
// Circuiti in programma

const circuitiPianoHeader = ['data', 'id_circuito', 'fatto'];

typedef CircuitoPrevisto = ({DateTime data, String idCircuito, bool fatto});

List<List<String>> righeCircuitiPiano(List<CircuitoPrevisto> piano) => [
  for (final p in piano) [isoData(p.data), p.idCircuito, p.fatto ? 'si' : ''],
];

List<CircuitoPrevisto> circuitiPianoDa(Tabella? t) => [
  if (t != null)
    for (final r in t.righe)
      if (parseData(t.v(r, 'data')) case final d?)
        if (t.v(r, 'id_circuito') case final id when id.isNotEmpty)
          (data: d, idCircuito: id, fatto: t.v(r, 'fatto') == 'si'),
];
