import 'circuito.dart';
import 'esercizi.dart';
import 'intervalli.dart';
import 'l10n/lingua.dart';
import 'l10n/vocabolario.dart';
import 'models.dart';
import 'registro_forza.dart';
import 'riepilogo_condiviso.dart';
import 'scheda.dart';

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
/// Se della parte centrale non è rimasto niente (sedute vecchie), valgono i
/// [previsti]: gli esercizi del circuito che si era fatto.
RiepilogoForza riepilogoForza(
  Map<String, List<SerieFatta>> serie,
  List<IntervalloFatto> tratti,
  List<Esercizio> catalogo, {
  List<EsercizioScheda> previsti = const [],
}) {
  final perId = {for (final e in catalogo) e.id: e};
  final perNome = {
    for (final e in catalogo)
      for (final n in [e.nomeIt, e.nomeEn, e.nomeEl])
        if (n.isNotEmpty) n: e,
  };
  // Il nome può essere cambiato da quando la seduta è stata fatta.
  Esercizio? cerca(String id, String nome) {
    final (idOra, nomeOra) = esercizioAttuale(id, nome);
    return perId[idOra] ?? perNome[nomeOra] ?? perNome[nome];
  }

  bool contorno(IntervalloFatto t) => fasiContorno.contains(t.fase);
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
    final e = cerca(fatte.first.esercizio, nome);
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
  // Un esercizio a ripetizioni senza serie scritte è stato saltato, a meno che
  // non ne manchi nessuna: allora sono andate perse e si mostra il tempo.
  final senzaSerie = out.isEmpty;
  final aTempo = eserciziDaTratti([
    for (final t in tratti)
      if ((t.previstoS > 0 || senzaSerie) && t.nome != 'AMRAP' && !contorno(t))
        t,
  ]);
  for (final (nome, secondi) in aTempo) {
    final e = cerca('', nome);
    if (e != null && e.tipo != 'forza' || serie.containsKey(nome)) continue;
    out.add((
      esercizio: e,
      nome: e?.nome ?? nome,
      serie: fmtSecondi(secondi),
      ripetizioni: 0,
      secondi: secondi,
      kg: 0,
    ));
  }
  if (out.isEmpty) {
    for (final p in previsti) {
      if (p.contorno || p.modoCircuito == ModoCircuito.amrap) continue;
      final e = cerca(p.esercizio, p.nome);
      final q = quantoDa(p.ripetizioni);
      final totale = q.numero * p.serie * (q.lato ? 2 : 1);
      out.add((
        esercizio: e,
        nome: e?.nome ?? p.nome,
        serie: '${p.serie} × ${mostraTesto(p.ripetizioni)}',
        ripetizioni: q.secondi ? 0 : totale,
        secondi: q.secondi ? totale : 0,
        kg: 0,
      ));
    }
  }
  return RiepilogoForza(out);
}
