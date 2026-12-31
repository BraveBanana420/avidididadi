import 'esercizi.dart';
import 'intervalli.dart';
import 'l10n/lingua.dart';
import 'registro_forza.dart';
import 'riepilogo_condiviso.dart';

// Il riepilogo di una seduta di forza per l'immagine da condividere: le
// ripetizioni in tutto e gli esercizi più duri.

/// Un esercizio della seduta: le serie fatte ("4 × 40") e il totale, in
/// ripetizioni oppure in secondi se è a tempo.
typedef EsercizioSeduta = ({
  Esercizio? esercizio, // null: scritto a mano, non è nel catalogo
  String nome,
  String serie,
  int ripetizioni,
  int secondi,
  double kg, // sollevati in tutto
});

class RiepilogoForza {
  final List<EsercizioSeduta> esercizi; // nell'ordine della seduta
  const RiepilogoForza(this.esercizi);

  int get ripetizioni => esercizi.fold(0, (t, e) => t + e.ripetizioni);

  /// I più duri: prima il voto di difficoltà del catalogo, poi i kg
  /// sollevati, poi quanto se n'è fatto (3 secondi di tenuta come una
  /// ripetizione).
  List<EsercizioSeduta> piuDuri([int quanti = 3]) {
    int voto(EsercizioSeduta e) => e.esercizio?.difficolta ?? 0;
    int quanto(EsercizioSeduta e) => e.ripetizioni + e.secondi ~/ 3;
    final ordinati = [...esercizi]
      ..sort((a, b) {
        final v = voto(b).compareTo(voto(a));
        if (v != 0) return v;
        final kg = b.kg.compareTo(a.kg);
        return kg != 0 ? kg : quanto(b).compareTo(quanto(a));
      });
    return ordinati.take(quanti).toList();
  }
}

/// Mette insieme le serie scritte e gli esercizi a tempo, che stanno solo nei
/// [tratti] della seduta. Riscaldamento, defaticamento e mobilità non contano.
/// Negli esercizi per lato le ripetizioni scritte valgono per ogni lato: nel
/// totale contano due volte.
RiepilogoForza riepilogoForza(
  Map<String, List<SerieFatta>> serie,
  List<IntervalloFatto> tratti,
  List<Esercizio> catalogo,
) {
  final perId = {for (final e in catalogo) e.id: e};
  final perNome = {
    for (final e in catalogo)
      for (final n in [e.nomeIt, e.nomeEn, e.nomeEl])
        if (n.isNotEmpty) n: e,
  };
  bool contorno(IntervalloFatto t) =>
      t.fase == 'riscaldamento' || t.fase == 'defaticamento';
  String senzaNumero(String nome) =>
      nome.replaceFirst(RegExp(r' \d+/\d+$'), '');
  final centrali = {
    for (final t in tratti)
      if (!t.recupero && !contorno(t)) senzaNumero(t.nome),
  };
  final soloContorno = {
    for (final t in tratti)
      if (!t.recupero && contorno(t)) senzaNumero(t.nome),
  }.difference(centrali);

  final out = <EsercizioSeduta>[];
  for (final MapEntry(key: nome, value: fatte) in serie.entries) {
    if (fatte.isEmpty || soloContorno.contains(nome)) continue;
    final e = perId[fatte.first.esercizio] ?? perNome[nome];
    if (e != null && e.tipo != 'forza') continue;
    final lati = e?.lati ?? false ? 2 : 1;
    out.add((
      esercizio: e,
      nome: e?.nome ?? nome,
      serie: lati == 2
          ? l10n.ripetizioniPerLato(fmtSerie(fatte))
          : fmtSerie(fatte),
      ripetizioni: fatte.fold(0, (t, s) => t + s.ripetizioni) * lati,
      secondi: fatte.fold(0, (t, s) => t + s.secondi),
      kg: fatte.fold(0.0, (t, s) => t + s.ripetizioni * s.kg),
    ));
  }
  final aTempo = eserciziDaTratti([
    for (final t in tratti)
      if (t.previstoS > 0 && !contorno(t)) t,
  ]);
  for (final (nome, secondi) in aTempo) {
    final e = perNome[nome];
    if (e == null || e.tipo != 'forza' || serie.containsKey(nome)) continue;
    out.add((
      esercizio: e,
      nome: e.nome,
      serie: fmtSecondi(secondi),
      ripetizioni: 0,
      secondi: secondi,
      kg: 0,
    ));
  }
  return RiepilogoForza(out);
}
