import 'csv.dart';
import 'esecuzione.dart';
import 'l10n/lingua.dart';
import 'models.dart';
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

/// Lavoro e recupero (secondi) degli schemi più usati, da scegliere con un
/// tocco. 20/10 è il Tabata.
const tempiPronti = [(20, 10), (30, 15), (30, 30), (40, 20), (45, 15)];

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
/// tutti.
List<EsercizioScheda> comeCircuito(
  List<EsercizioScheda> esercizi, {
  required int numero,
  required int giri,
  required int recuperoS,
  required int recuperoGiriS,
}) => [
  for (final e in esercizi)
    e.copyWith(
      circuito: numero,
      serie: giri,
      recuperoS: recuperoS,
      recuperoGiriS: recuperoGiriS,
    ),
];

/// "1 giro", "4 giri".
String quantiGiri(int n) => n == 1 ? l10n.crcUnGiro : l10n.crcQuantiGiri(n);

/// Le ripetizioni con un tempo nuovo: "30 s" → "40 s". Chi è "per lato" lo
/// resta: "10 per lato" → "40 s per lato".
String conTempo(String ripetizioni, int secondi) =>
    '$secondi s${perLato(ripetizioni) ? ' per lato' : ''}';

/// Quanto dura, se è tutto a tempo. Con esercizi a ripetizioni dipende da chi
/// si allena: null.
Duration? durataCircuito(List<EsercizioScheda> esercizi) {
  final b = blocchiDa(passiCircuito('', esercizi));
  if (b.isEmpty || b.any((x) => !x.aTempo)) return null;
  return Duration(seconds: b.fold(0, (t, x) => t + x.secondi!));
}

/// I passi per la modalità allenamento.
List<WorkoutStep> passiCircuito(String nome, List<EsercizioScheda> esercizi) =>
    passiScheda(
      GiornoScheda(nome: nome, esercizi: esercizi),
      DateTime(2000),
      0,
    ).map((p) => p.conId('circuito')).toList();

/// Un circuito salvato, da rifare quando si vuole.
class Circuito {
  final String id;
  final String nome;
  final List<EsercizioScheda> esercizi;
  const Circuito({
    required this.id,
    required this.nome,
    this.esercizi = const [],
  });
}

const circuitiHeader = ['id_circuito', 'nome'];

List<List<String>> righeCircuiti(List<Circuito> circuiti) => [
  for (final c in circuiti) [c.id, c.nome],
];

/// Gli esercizi, nello stesso formato delle schede.
List<List<String>> righeEserciziCircuiti(List<Circuito> circuiti) =>
    righeEserciziSchede([
      for (final c in circuiti)
        Scheda(
          id: c.id,
          nome: '',
          inizio: DateTime(2000),
          giorni: [GiornoScheda(nome: 'circuito', esercizi: c.esercizi)],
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
      s.id: s.giorni.firstOrNull?.esercizi ?? const <EsercizioScheda>[],
  };
  return [
    for (final r in t.righe)
      if (t.v(r, 'id_circuito') case final id when id.isNotEmpty)
        if (perId[id] case final e? when e.isNotEmpty)
          Circuito(id: id, nome: t.v(r, 'nome'), esercizi: e),
  ];
}
