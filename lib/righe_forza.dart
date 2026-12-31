import 'circuito.dart';
import 'esecuzione.dart';
import 'intervalli.dart';
import 'l10n/lingua.dart';
import 'l10n/vocabolario.dart';
import 'models.dart';
import 'registro_forza.dart';

// Una seduta di forza finita, blocco per blocco: quante ripetizioni e di quale
// giro.

/// Un esercizio lasciato prima di questi secondi è saltato, dopo è fatto.
const secondiPerContare = 5;

/// "Piegamenti 2/4" diventa ("Piegamenti", 2, 4); senza numero (nome, 1, 1).
(String, int, int) nomeESerie(String nome) {
  final m = RegExp(r'^(.*) (\d+)/(\d+)$').firstMatch(nome);
  return m == null
      ? (nome, 1, 1)
      : (m.group(1)!, int.parse(m.group(2)!), int.parse(m.group(3)!));
}

/// Le serie della seduta: quelle [scritte] e, per i blocchi a ripetizioni che
/// ne sono rimasti senza, quante ne chiedeva il passo in programma. Fino alla
/// 1.9.3 chi andava avanti con la freccia invece che con "Fatto" le perdeva.
Map<String, List<SerieFatta>> serieConMancanti(
  Map<String, List<SerieFatta>> scritte,
  List<IntervalloFatto> tratti,
  List<WorkoutStep> passi,
  DateTime giorno,
) {
  final out = {
    for (final e in scritte.entries) e.key: [...e.value],
  };
  for (final t in tratti) {
    if (t.recupero || t.previstoS > 0 || t.secondi < secondiPerContare) {
      continue;
    }
    final (nome, n, _) = nomeESerie(t.nome);
    if (out[nome]?.any((s) => s.serie == n) ?? false) continue;
    // Lo stesso esercizio può stare anche nel riscaldamento.
    final suoi = passi.where((p) => p.descrizione == nome);
    final passo =
        suoi.where((p) => p.fase == t.fase).firstOrNull ?? suoi.firstOrNull;
    if (passo == null || ripetizioniPreviste(passo.ripetizioni) == null) {
      continue;
    }
    (out[nome] ??= []).add(
      SerieFatta(
        data: giorno,
        esercizio: passo.esercizio,
        nome: nome,
        serie: n,
        ripetizioni: quantoDa(passo.ripetizioni).numero,
        kg: kgDellaSerie(passo.kg, n) ?? 0,
      ),
    );
  }
  for (final l in out.values) {
    l.sort((a, b) => a.serie.compareTo(b.serie));
  }
  return out;
}

/// Come si mostra un tratto: la serie che comincia ("Serie 1 di 4", vuoto se è
/// lo stesso di prima) e il titolo ("Piegamenti x20").
typedef RigaForza = ({String giro, String titolo});

/// Una riga per ogni tratto. In un circuito il numero del giro sta una volta
/// sola, sopra i suoi esercizi; nelle serie di fila ("Squat 2/3") resta
/// accanto al nome.
List<RigaForza> righeForza(
  List<IntervalloFatto> tratti,
  Map<String, List<SerieFatta>> serie, {
  Set<String> perLato = const {}, // nomi degli esercizi per lato
}) {
  final lavori = [
    for (final (k, t) in tratti.indexed)
      if (!t.recupero) k,
  ];
  (String, int, int) di(int k) => nomeESerie(tratti[k].nome);
  bool vicino(int p, int q, bool Function((String, int, int)) prova) =>
      q >= 0 &&
      q < lavori.length &&
      tratti[lavori[q]].fase == tratti[lavori[p]].fase &&
      prova(di(lavori[q]));

  final out = List<RigaForza>.filled(tratti.length, (giro: '', titolo: ''));
  var corrente = '';
  for (final (p, k) in lavori.indexed) {
    final t = tratti[k];
    final (nome, n, quanti) = di(k);
    // Stesso giro ma un altro esercizio accanto: è un circuito.
    bool compagno((String, int, int) x) =>
        x.$1 != nome && x.$2 == n && x.$3 == quanti;
    final circuito =
        quanti > 1 &&
        (vicino(p, p - 1, compagno) || vicino(p, p + 1, compagno));
    // Due blocchi uguali di fila sono i due lati.
    bool gemello((String, int, int) x) =>
        x.$1 == nome && x.$2 == n && x.$3 == quanti;
    final sinistro = vicino(p, p - 1, gemello);
    final destro = !sinistro && vicino(p, p + 1, gemello);

    final giro = circuito ? '${t.fase} $n/$quanti' : '';
    final nuovo = circuito && giro != corrente;
    corrente = giro;
    final rip =
        serie[nome]?.where((s) => s.serie == n).firstOrNull?.ripetizioni ?? 0;
    final numero = circuito || destro || sinistro || quanti < 2
        ? ''
        : ' $n/$quanti';
    // "x20", o "x12 per lato".
    final quante = rip == 0 || t.previstoS > 0
        ? ''
        : perLato.contains(nome)
        ? ' ${l10n.ripetizioniPerLato('x$rip')}'
        : ' x$rip';
    out[k] = (
      giro: nuovo ? l10n.serie(n, quanti) : '',
      titolo: [
        '${mostra(nome)}$numero$quante',
        if (destro) l10n.latoDestro,
        if (sinistro) l10n.latoSinistro,
      ].join(' · '),
    );
  }
  return out;
}
