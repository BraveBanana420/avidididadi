import 'brick.dart';
import 'carico.dart';
import 'circuito.dart';
import 'models.dart';

// Tutto quello che è in programma, da qualunque parte arrivi: le sedute del
// piano (di ogni sport), i circuiti e i brick stanno in file diversi. Chi
// mostra o conta gli allenamenti da fare passa da qui, così non ne salta uno.

/// Un allenamento in programma e non ancora fatto.
sealed class Previsto {
  final DateTime data;
  const Previsto(this.data);

  /// Gli sport, in ordine: più di uno solo nei brick.
  List<String> get sport;

  /// Il nome dato dall'utente a un circuito o a un brick, o lo sport.
  String get nome;
}

class SedutaPrevista extends Previsto {
  final PianoRiga riga;
  SedutaPrevista(this.riga) : super(riga.data);

  @override
  List<String> get sport => [riga.sport];
  @override
  String get nome => riga.sport;
}

/// Un circuito è una seduta di forza.
class CircuitoDaFare extends Previsto {
  final Circuito circuito;
  const CircuitoDaFare(super.data, this.circuito);

  @override
  List<String> get sport => const ['Forza'];
  @override
  String get nome => circuito.nome;
}

class BrickDaFare extends Previsto {
  final Brick brick;
  const BrickDaFare(super.data, this.brick);

  @override
  List<String> get sport => [for (final p in brick.parti) p.sport];
  @override
  String get nome => brick.nome;
}

/// Le sedute del piano di quel giorno ancora da fare: se lo sport è già stato
/// svolto, il programma non serve più.
List<PianoRiga> sedutePreviste(
  List<PianoRiga> piano,
  List<Sessione> sessioni,
  DateTime giorno,
) {
  final d = soloData(giorno);
  final fatti = {
    for (final s in sessioni)
      if (soloData(s.data) == d) s.sport.trim().toLowerCase(),
  };
  return [
    for (final r in piano)
      if (r.data == d &&
          !stessoSport(r.sport, 'Riposo') &&
          !fatti.contains(r.sport.trim().toLowerCase()))
        r,
  ];
}

/// Quanti allenamenti fatti e in programma in una settimana, circuiti e brick
/// compresi.
class AvanzamentoSettimana {
  final int fatte;

  /// 0 se non c'era niente in programma; altrimenti mai meno di [fatte] più
  /// quelle ancora da fare: un allenamento in più non ne sostituisce uno che
  /// deve ancora arrivare.
  final int previste;
  final List<(DateTime, String)> saltate;
  const AvanzamentoSettimana(this.fatte, this.previste, this.saltate);

  bool get completata => previste > 0 && fatte >= previste;
}

/// Aggiunge al confronto del piano ([c]) i circuiti e i brick della settimana:
/// [altri] sono quelli non fatti, [altriFatti] quelli in programma già fatti.
/// [brick] sono gli id delle sessioni di ogni brick fatto, che vale come un
/// allenamento solo.
AvanzamentoSettimana avanzamentoSettimana(
  Confronto c,
  DateTime oggi, {
  List<Previsto> altri = const [],
  int altriFatti = 0,
  List<Set<String>> brick = const [],
}) {
  final fuoriPiano = {for (final s in c.extra) s.id};
  var extra = c.extra.length;
  for (final ids in brick) {
    final n = ids.intersection(fuoriPiano).length;
    // Se una sua parte vale già per il piano, il brick è già contato.
    extra -= n == ids.length && n > 0 ? n - 1 : n;
  }
  final saltati = altri.where((p) => p.data.isBefore(soloData(oggi))).toList();
  final daFare = c.daFare.length + altri.length - saltati.length;
  final fatte = c.fatte.length + extra;
  // Ogni circuito o brick fatto ha la sua sessione tra quelle fuori dal piano,
  // a meno che non sia già servita per una seduta del piano.
  final inProgramma =
      c.previste + altri.length + (altriFatti < extra ? altriFatti : extra);
  final minimo = fatte + daFare;
  return AvanzamentoSettimana(
    fatte,
    inProgramma == 0
        ? 0
        : inProgramma > minimo
        ? inProgramma
        : minimo,
    [
      for (final r in c.saltate) (r.data, r.sport),
      for (final p in saltati) (p.data, p.nome),
    ]..sort((a, b) => a.$1.compareTo(b.$1)),
  );
}
