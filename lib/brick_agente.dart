import 'allenamento_agente.dart';
import 'attivita_libera.dart';
import 'brick.dart';
import 'esercizi.dart';
import 'forza_agente.dart';
import 'l10n/lingua.dart';
import 'models.dart';
import 'scheda.dart';

// Brick preparati dall'assistente (per esempio Claude): più sport di fila in
// un allenamento solo. Vanno tra i brick salvati e, con una data, anche nel
// calendario. Qui ci sono il formato da spiegargli, la lettura della risposta
// e le righe sui brick da mettere nei dati.

/// Parti massime di un brick dell'assistente.
const partiMaxBrick = 8;

/// Un brick proposto dall'assistente. L'id si decide quando si salva.
class PropostaBrick {
  final Brick brick;
  final DateTime? data; // null: solo tra i brick salvati
  final String motivo;
  const PropostaBrick(this.brick, {this.data, this.motivo = ''});
}

String _testo(Object? v, int max) {
  final t = '${v ?? ''}'.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length > max ? t.substring(0, max) : t;
}

bool _alChiuso(String sport) =>
    const ['Bici', 'Corsa', sportCamminata].any((s) => stessoSport(s, sport));

ParteBrick _parte(
  Map<dynamic, dynamic> m,
  String nome,
  int numero,
  String data,
  List<Esercizio> catalogo,
) {
  Never errore() =>
      throw FormatException(l10n.brkAgParteNonValida(nome, numero));
  final sport = normSport(_testo(m['sport'], 40));
  // Tipo e nome come quando la parte si aggiunge a mano nell'app.
  final libera = attivitaLibere
      .where((a) => a.$2 != tipoAltraAttivita && stessoSport(a.$1, sport))
      .firstOrNull;
  if (libera == null) errore();
  final passi = m['passi'], esercizi = m['esercizi'], minuti = m['minuti'];
  var elenco = const <EsercizioScheda>[];
  if (passi != null) {
    // Stessi passi (e stessi controlli) degli allenamenti precisi.
    elenco = [
      for (final p in allenamentoDa({
        'data': data,
        'sport': sport,
        'passi': passi,
      }).passi)
        esercizioDaPasso(p, sport),
    ];
  } else if (esercizi != null) {
    if (!stessoSport(sport, 'Forza') ||
        esercizi is! List ||
        esercizi.isEmpty ||
        esercizi.length > 20 ||
        esercizi.any((e) => e is! Map)) {
      errore();
    }
    elenco = sedutaForzaDa(m, '$nome, $numero', '$nome, $numero.', catalogo);
  }
  final min = minuti is num
      ? minuti.round()
      : int.tryParse('${minuti ?? 0}'.trim());
  if (min == null || min < 0 || min > 300) errore();
  return ParteBrick(
    sport: libera.$1,
    tipo: libera.$2,
    nome: libera.$3,
    alChiuso: m['indoor'] == true && _alChiuso(sport),
    durataMin: elenco.isEmpty ? min : 0,
    esercizi: elenco,
  );
}

/// Legge i brick dal JSON dell'assistente. Lancia [FormatException] con un
/// messaggio semplice se qualcosa non va.
List<PropostaBrick> proposteBrickDa(
  List<dynamic> lista,
  DateTime oggi, {
  List<Esercizio> catalogo = const [],
}) {
  final out = <PropostaBrick>[];
  for (final m in lista) {
    if (m is! Map) continue;
    final scritto = nomeConSport(_testo(m['nome'], 60));
    final chiamato = scritto.isEmpty ? sceltaBrick : scritto;
    final parti = m['parti'];
    if (parti is! List || parti.length < 2 || parti.length > partiMaxBrick) {
      throw FormatException(l10n.brkAgServonoParti(chiamato, partiMaxBrick));
    }
    final testoData = _testo(m['data'], 20);
    final data = parseData(testoData);
    if (testoData.isNotEmpty && data == null) {
      throw FormatException(l10n.brkAgDataNonValida(chiamato));
    }
    final lette = [
      for (final (i, p) in parti.indexed)
        if (p is Map)
          _parte(p, chiamato, i + 1, isoData(data ?? oggi), catalogo)
        else
          throw FormatException(l10n.brkAgParteNonValida(chiamato, i + 1)),
    ];
    out.add(
      PropostaBrick(
        Brick(
          id: '',
          nome: scritto.isEmpty ? lette.map(nomeParte).join(' → ') : scritto,
          parti: lette,
        ),
        data: data,
        motivo: _testo(m['motivo'], 400),
      ),
    );
  }
  if (out.isEmpty) throw FormatException(l10n.nelBloccoNonCi3);
  return out;
}

/// I brick da salvare: uno con lo stesso nome si aggiorna, gli altri sono
/// nuovi. Due nella stessa risposta con lo stesso nome ma diversi restano due.
List<(Brick, DateTime?)> brickDaSalvare(
  List<PropostaBrick> proposte,
  List<Brick> salvati,
  DateTime ora,
) {
  String contenuto(Brick b) => '${righeBrick([b])}${righeEserciziBrick([b])}';
  final out = <(Brick, DateTime?)>[];
  for (final (i, p) in proposte.indexed) {
    Brick con(String id) =>
        Brick(id: id, nome: p.brick.nome, parti: p.brick.parti);
    bool omonimo(Brick b) => b.nome.toLowerCase() == p.brick.nome.toLowerCase();
    final qui = [
      for (final (b, _) in out)
        if (omonimo(b)) b,
    ];
    final uguale = qui
        .where((b) => contenuto(b) == contenuto(con(b.id)))
        .firstOrNull;
    final vecchio = qui.isEmpty ? salvati.where(omonimo).firstOrNull : null;
    out.add((
      con(
        uguale?.id ?? vecchio?.id ?? 'b${ora.millisecondsSinceEpoch}-${i + 1}',
      ),
      p.data,
    ));
  }
  return out;
}

String _giorno(DateTime d) =>
    '${isoData(d)} ${giorniSettimana[d.weekday - 1].substring(0, 3).toLowerCase()}';

String _tempo(Duration d) => '${d.inMinutes}:${two(d.inSeconds.remainder(60))}';

String _riassunto(ParteBrick p) => [
  p.sport,
  if (p.alChiuso) 'indoor',
  if (p.esercizi.isNotEmpty)
    '(${p.esercizi.map((e) => '${e.nome} ${e.riassuntoCompleto}').join('; ')})'
  else if (p.durataMin > 0)
    '${p.durataMin} min'
  else
    'libero',
].join(' ');

/// Le righe sui brick per l'assistente: quelli fatti nelle ultime 4 settimane
/// con i cambi, quelli in programma nei prossimi 14 giorni e quelli salvati.
List<String> righeBrickAssistente({
  required DateTime oggi,
  required List<Brick> salvati,
  required List<BrickPrevisto> previsti,
  required List<BrickFatto> fatti,
}) {
  final o = soloData(oggi);
  final recenti = [
    for (final f in fatti)
      if (!f.data.isAfter(o) && o.difference(f.data).inDays < 28) f,
  ]..sort((a, b) => a.data.compareTo(b.data));
  final perId = {for (final b in salvati) b.id: b};
  final prossimi = [
    for (final p in previsti)
      if (!p.data.isBefore(o) &&
          p.data.difference(o).inDays < 14 &&
          !fatti.any((f) => f.idBrick == p.idBrick && f.data == p.data))
        if (perId[p.idBrick] case final b?) (p.data, b),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [
    if (recenti.isNotEmpty) ...[
      'Fatti (minuti:secondi; le parti sono già contate tra le sessioni):',
      for (final f in recenti)
        '- ${_giorno(f.data)} "${f.nome}": ${[
          for (final (i, t) in f.tappe.indexed) ...[if (i > 0) 'T$i ${_tempo(t.cambio)}', '${t.sport} ${_tempo(t.tempo)}'],
        ].join(', ')}, totale ${_tempo(f.totale)}',
    ],
    if (prossimi.isNotEmpty) ...[
      'In programma, oltre alle sedute del piano:',
      for (final (d, b) in prossimi)
        '- ${_giorno(d)} "${b.nome}": ${b.parti.map(_riassunto).join(' → ')}',
    ],
    if (salvati.isNotEmpty)
      'Salvati nell\'app: ${salvati.map((b) => '"${b.nome}"').join(', ')}',
  ];
}

/// Il formato per l'assistente. [apri] e [chiudi] sono i segni attorno al JSON.
String formatoBrick(String apri, String chiudi) =>
    '''Per un BRICK, cioè più sport di fila in un allenamento solo con il tempo dei cambi (T1, T2…), usa:
```
$apri
{"brick": [
  {"nome": "Rulli e Corsa", "data": "AAAA-MM-GG", "motivo": "...", "parti": [
    {"sport": "Bici", "indoor": true, "passi": [
      {"fase": "riscaldamento", "nome": "Agile", "minuti": 15, "intensita": "55-65%"},
      {"fase": "principale", "nome": "Ritmo gara", "ripeti": 3, "minuti": 10, "intensita": "80-85%", "recupero_s": 180}
    ]},
    {"sport": "Corsa", "minuti": 20}
  ]},
  {"nome": "Corpo libero e Corsa", "parti": [
    {"sport": "Forza", "esercizi": [{"esercizio": "Pushups", "serie": 3, "ripetizioni": "10", "recupero_s": 60}]},
    {"sport": "Corsa"}
  ]}
]}
$chiudi
```
Da 2 a $partiMaxBrick parti, in ordine; lo stesso sport può tornare. Sport: Corsa, Bici, Nuoto, Forza, Mobilità, Camminata, Arrampicata. Ogni parte ha una sola di queste cose: "passi" (corsa, bici e nuoto: "fase", "nome", "minuti" oppure "metri", "ripeti", "recupero_s", "intensita", "secondario"), "esercizi" (forza: "esercizio" con l'id della lista nei miei dati oppure "nome", "serie", "ripetizioni", "recupero_s", "kg", oppure un circuito intero {"circuito": {...}} come nelle schede; accanto a "esercizi" possono stare "riscaldamento" e "defaticamento"), "minuti" (a tempo) o niente (libera, finché non passo al cambio). "indoor": true per rulli o tapis roulant. I cambi non si scrivono: li cronometra l'app. Con "data" va anche nel calendario; senza, resta tra i brick salvati. Un brick con il nome di uno già salvato lo sostituisce: per uno diverso usa un nome nuovo. Nel nome scrivi gli sport con la maiuscola.
Proponi un brick solo se lo chiedo o se serve davvero (per esempio per una gara di triathlon o duathlon): due sedute separate nello stesso giorno restano separate. Il brick si aggiunge al piano: se prende il posto di sedute di quel giorno, toglile con "modifiche" e "rimuovi" nello stesso blocco. Conta i suoi minuti nelle regole della settimana. Per togliere dal calendario un brick già messo, dimmelo: lo faccio io nell'app.''';
