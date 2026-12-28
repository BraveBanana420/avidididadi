import 'circuito.dart';
import 'csv.dart';
import 'esercizi.dart';
import 'forza_agente.dart';
import 'l10n/lingua.dart';
import 'models.dart';

// Circuiti preparati dall'assistente: vanno tra quelli salvati e, con una
// data, anche nel calendario. Qui ci sono il formato da spiegargli, la lettura
// della risposta e le righe sui circuiti da mettere nei dati.

/// Un circuito proposto dall'assistente. L'id si decide quando si salva.
class PropostaCircuito {
  final Circuito circuito;
  final DateTime? data; // null: solo tra i circuiti salvati
  final String motivo;
  const PropostaCircuito(this.circuito, {this.data, this.motivo = ''});
}

String _testo(Object? v, int max) {
  final t = '${v ?? ''}'.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length > max ? t.substring(0, max) : t;
}

/// Legge i circuiti dal JSON dell'assistente. Lancia [FormatException] con un
/// messaggio semplice se qualcosa non va.
List<PropostaCircuito> proposteCircuitiDa(
  List<dynamic> lista, {
  List<Esercizio> catalogo = const [],
}) {
  final out = <PropostaCircuito>[];
  for (final m in lista) {
    if (m is! Map) continue;
    final scritto = _testo(m['nome'], 60);
    final nome = scritto.isEmpty ? l10n.circuito : scritto;
    final testoData = _testo(m['data'], 20);
    final data = parseData(testoData);
    if (testoData.isNotEmpty && data == null) {
      throw FormatException(l10n.crcAgDataNonValida(nome));
    }
    out.add(
      PropostaCircuito(
        Circuito(
          id: '',
          nome: nome,
          esercizi: circuitoForzaDa(m, nome, catalogo),
        ),
        data: data,
        motivo: _testo(m['motivo'], 400),
      ),
    );
  }
  if (out.isEmpty) throw FormatException(l10n.nelBloccoNonCi3);
  return out;
}

/// I circuiti da salvare: uno con lo stesso nome di uno salvato lo aggiorna,
/// gli altri sono nuovi. Lo stesso circuito in più giorni si salva una volta
/// sola; due con lo stesso nome ma diversi restano due.
List<(Circuito, DateTime?)> circuitiDaSalvare(
  List<PropostaCircuito> proposte,
  List<Circuito> salvati,
  DateTime ora,
) {
  String contenuto(Circuito c) => toCsv(
    righeEserciziCircuiti([
      Circuito(id: '', nome: c.nome, esercizi: c.esercizi),
    ]),
  );
  final out = <(Circuito, DateTime?)>[];
  for (final (i, p) in proposte.indexed) {
    bool omonimo(Circuito c) =>
        c.nome.toLowerCase() == p.circuito.nome.toLowerCase();
    final qui = [
      for (final (c, _) in out)
        if (omonimo(c)) c,
    ];
    final uguale = qui
        .where((c) => contenuto(c) == contenuto(p.circuito))
        .firstOrNull;
    final vecchio = qui.isEmpty ? salvati.where(omonimo).firstOrNull : null;
    out.add((
      Circuito(
        id:
            uguale?.id ??
            vecchio?.id ??
            'c${ora.millisecondsSinceEpoch}-${i + 1}',
        nome: p.circuito.nome,
        esercizi: p.circuito.esercizi,
      ),
      p.data,
    ));
  }
  return out;
}

String _riassunto(Circuito c) {
  final e = c.esercizi.first;
  return [
    switch (e.modoCircuito) {
      ModoCircuito.amrap => 'AMRAP ${e.minutiCircuito} min',
      ModoCircuito.emom => 'EMOM, ${e.serie} giri',
      ModoCircuito.giri =>
        '${e.serie} giri, recupero ${e.recuperoS} s, ${e.recuperoGiriS} s tra i giri',
    },
    '(${[for (final x in c.esercizi) '${x.esercizio.isEmpty ? x.nome : x.esercizio} ${x.riassunto}'].join('; ')})',
  ].join(' ');
}

/// Le righe sui circuiti per l'assistente: quelli in programma nei prossimi 14
/// giorni e quelli salvati, con i loro esercizi. Quelli fatti sono già tra le
/// sessioni.
List<String> righeCircuitiAssistente({
  required DateTime oggi,
  required List<Circuito> salvati,
  required List<CircuitoPrevisto> previsti,
}) {
  final o = soloData(oggi);
  final perId = {for (final c in salvati) c.id: c};
  final prossimi = [
    for (final p in previsti)
      if (!p.fatto && !p.data.isBefore(o) && p.data.difference(o).inDays < 14)
        if (perId[p.idCircuito] case final c?) (p.data, c),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [
    if (prossimi.isNotEmpty) ...[
      'In programma, oltre alle sedute del piano:',
      for (final (d, c) in prossimi) '- ${isoData(d)} "${c.nome}"',
    ],
    if (salvati.isNotEmpty) ...[
      'Salvati nell\'app:',
      for (final c in salvati) '- "${c.nome}": ${_riassunto(c)}',
    ],
  ];
}

/// Il formato per l'assistente. [apri] e [chiudi] sono i segni attorno al JSON.
String formatoCircuiti(String apri, String chiudi) =>
    '''Per un CIRCUITO da solo (HIIT, cardio, corpo libero: più esercizi di fila da ripetere) usa:
```
$apri
{"circuiti": [
  {"nome": "HIIT del mattino", "data": "AAAA-MM-GG", "motivo": "...", "modo": "giri", "giri": 4, "recupero_s": 20, "recupero_giri_s": 60, "esercizi": [
    {"esercizio": "Bodyweight_Squat", "ripetizioni": "20"},
    {"esercizio": "Single_Leg_Glute_Bridge", "ripetizioni": "12 per lato"},
    {"esercizio": "Plank", "ripetizioni": "40 s"},
    {"esercizio": "Pushups", "ripetizioni": "10"}
  ]},
  {"nome": "AMRAP 12", "modo": "amrap", "minuti": 12, "esercizi": [{"esercizio": "Bodyweight_Squat", "ripetizioni": "15"}]},
  {"nome": "EMOM 10", "modo": "emom", "giri": 5, "esercizi": [{"esercizio": "Pushups", "ripetizioni": "10"}, {"esercizio": "Mountain_Climbers", "ripetizioni": "20"}]}
]}
$chiudi
```
"modo": "giri" (un numero fisso di "giri", da 1 a $giriMax, con "recupero_s" tra gli esercizi e "recupero_giri_s" tra i giri), "amrap" (più giri possibili in "minuti", da 1 a $minutiMaxAmrap) o "emom" (un esercizio all'inizio di ogni minuto, a rotazione: dura "giri" × numero di esercizi; ogni esercizio deve stare in meno di 60 s). Gli esercizi come nelle schede di forza ("esercizio" con l'id della lista oppure "nome", "ripetizioni", "kg"), senza "serie" né recuperi; da 1 a 20. Con "data" va anche nel calendario, in più rispetto al piano; senza, resta tra i circuiti salvati. Uno con il nome di uno già salvato lo sostituisce. Se deve stare in una scheda o in un brick, mettilo lì come {"circuito": {...}} con le stesse chiavi.''';

/// Le regole degli esercizi di forza, valide in schede, brick e circuiti.
/// Vanno in ogni messaggio all'assistente, insieme ai formati.
const regoleEsercizi =
    '''REGOLE PER GLI ESERCIZI (schede di forza, brick e circuiti):
- I movimenti (squat, piegamenti, ponti, crunch) sempre a ripetizioni: "40", "8-10". I secondi solo per le tenute, come il plank ("30 s"), o se li chiedo io.
- Gli esercizi segnati "per lato" nella lista si fanno prima da una parte e poi dall'altra: scrivi quante per ogni lato, "12 per lato" o "30 s per lato", mai il totale ("24").
- I numeri scritti qui e nei formati sono solo esempi: scegli ripetizioni, secondi, giri e recuperi in base all'esercizio, al mio livello, al mio obiettivo e a quello che ho fatto davvero.
- Ogni allenamento ha riscaldamento e defaticamento. A un circuito da solo ("circuiti") li aggiunge l'app: non metterli tu. In una scheda di forza o in un brick l'app non li aggiunge: apri con 2-3 esercizi leggeri e chiudi con gli allungamenti dei muscoli usati, a meno che nel brick non ci pensi già un'altra parte.
- Più esercizi da ripetere di fila sono un circuito: mai tante sedute o parti di forza una dopo l'altra. "Giri fissi": un numero di giri con il recupero in mezzo. "AMRAP": più giri possibili in un tempo. "EMOM": un esercizio all'inizio di ogni minuto, poi recupero fino al minuto dopo.
- Se non conosco una sigla o sono principiante, spiegamela in una riga e parti dai giri fissi.''';
