import 'dart:math' as math;

import 'carico.dart';
import 'models.dart';
import 'obiettivo.dart';

// Pronto per la gara: quello che sai fare oggi rispetto a quello che serve il
// giorno dell'obiettivo. Solo numeri dello storico, niente assistente.

/// Una disciplina della gara: quanto è lunga in gara (km).
typedef Frazione = ({String sport, double km});

/// Le frazioni di ogni gara, nell'ordine in cui si fanno.
const Map<String, List<Frazione>> frazioniGara = {
  '5k': [(sport: 'Corsa', km: 5)],
  '10k': [(sport: 'Corsa', km: 10)],
  'mezza': [(sport: 'Corsa', km: 21.0975)],
  'maratona': [(sport: 'Corsa', km: 42.195)],
  '750m': [(sport: 'Nuoto', km: 0.75)],
  '1500m': [(sport: 'Nuoto', km: 1.5)],
  '3800m': [(sport: 'Nuoto', km: 3.8)],
  'mediofondo': [(sport: 'Bici', km: 100)],
  'granfondo': [(sport: 'Bici', km: 150)],
  'sprint': [
    (sport: 'Nuoto', km: 0.75),
    (sport: 'Bici', km: 20),
    (sport: 'Corsa', km: 5),
  ],
  'olimpico': [
    (sport: 'Nuoto', km: 1.5),
    (sport: 'Bici', km: 40),
    (sport: 'Corsa', km: 10),
  ],
  '703': [
    (sport: 'Nuoto', km: 1.9),
    (sport: 'Bici', km: 90),
    (sport: 'Corsa', km: 21.0975),
  ],
  'ironman': [
    (sport: 'Nuoto', km: 3.8),
    (sport: 'Bici', km: 180),
    (sport: 'Corsa', km: 42.195),
  ],
};

/// La seduta più lunga che conviene aver fatto prima della gara (km), per
/// gara e sport. Nel triathlon le frazioni si fanno da stanchi: bici e
/// corsa un po' oltre la distanza di gara nelle prove corte, sotto in quelle
/// lunghe (un Ironman non si prova tutto in allenamento).
const Map<String, Map<String, double>> lungoConsigliato = {
  '5k': {'Corsa': 8},
  '10k': {'Corsa': 14},
  'mezza': {'Corsa': 18},
  'maratona': {'Corsa': 32},
  '750m': {'Nuoto': 1},
  '1500m': {'Nuoto': 1.8},
  '3800m': {'Nuoto': 3.8},
  'mediofondo': {'Bici': 100},
  'granfondo': {'Bici': 140},
  'sprint': {'Nuoto': 0.75, 'Bici': 30, 'Corsa': 6},
  'olimpico': {'Nuoto': 1.5, 'Bici': 50, 'Corsa': 12},
  '703': {'Nuoto': 1.9, 'Bici': 90, 'Corsa': 18},
  'ironman': {'Nuoto': 3.8, 'Bici': 160, 'Corsa': 30},
};

/// Volume settimanale consigliato (km), per le gare di uno sport solo.
const Map<String, double> volumeConsigliato = {
  '5k': 20,
  '10k': 30,
  'mezza': 40,
  'maratona': 55,
  '750m': 3,
  '1500m': 5,
  '3800m': 9,
  'mediofondo': 150,
  'granfondo': 200,
};

/// Minuti di cambi (transizioni) in un triathlon.
const Map<String, int> minutiCambi = {
  'sprint': 3,
  'olimpico': 4,
  '703': 8,
  'ironman': 15,
};

/// La seduta più lunga si cerca in queste settimane.
const settimaneLungo = 6;

/// Il tempo previsto si stima dalle sedute di queste settimane.
const settimaneStima = 8;

enum TipoVoceGara { lungo, volume }

/// Un indicatore: quanto hai fatto e quanto serve (stessa unità, km).
class VoceGara {
  final TipoVoceGara tipo;
  final String sport;
  final double fatto;
  final double serve;
  const VoceGara(this.tipo, this.sport, this.fatto, this.serve);

  /// Da 0 a 1: oltre quello che serve non conta di più.
  double get quota => serve <= 0 ? 0 : (fatto / serve).clamp(0.0, 1.0);
}

enum Andamento { indietro, inLinea, avanti }

/// Tempo previsto in gara: il totale (null se manca una frazione) e quello
/// di ogni sport che si può stimare (secondi).
class TempoPrevisto {
  final int? totale;
  final Map<String, int> frazioni;
  const TempoPrevisto(this.totale, this.frazioni);
}

/// Quanto sei pronto per la gara, oggi.
class ProntoGara {
  final List<VoceGara> voci;

  /// Da 0 a 1: la media degli indicatori.
  final double quota;

  /// Da 0 a 1: dove conviene essere a questo punto della preparazione.
  final double attesa;
  final TempoPrevisto previsto;

  /// Sedute fatte e previste nelle ultime 4 settimane: una stima, perché le
  /// sedute non fatte si possono cancellare dal calendario.
  final int fatte;
  final int previste;
  const ProntoGara({
    required this.voci,
    required this.quota,
    required this.attesa,
    required this.previsto,
    this.fatte = 0,
    this.previste = 0,
  });

  Andamento get andamento => quota >= attesa + 0.15
      ? Andamento.avanti
      : quota >= attesa - 0.05
      ? Andamento.inLinea
      : Andamento.indietro;
}

bool _entro(DateTime d, DateTime oggi, int settimane) {
  final g = soloData(oggi).difference(soloData(d)).inDays;
  return g >= 0 && g < settimane * 7;
}

/// La distanza più lunga di [sport] nelle ultime [settimane] (km).
double lungoRecente(
  List<Sessione> sessioni,
  String sport,
  DateTime oggi, {
  int settimane = settimaneLungo,
}) => sessioni
    .where(
      (s) => stessoSport(s.sport, sport) && _entro(s.data, oggi, settimane),
    )
    .fold(0.0, (m, s) => math.max(m, s.distanzaKm));

/// Km a settimana di [sport], in media sulle ultime 4 settimane.
double volumeRecente(List<Sessione> sessioni, String sport, DateTime oggi) =>
    sessioni
        .where((s) => stessoSport(s.sport, sport) && _entro(s.data, oggi, 4))
        .fold(0.0, (t, s) => t + s.distanzaKm) /
    4;

/// Dove conviene essere oggi, da 0,3 a 1: si sale fino all'inizio dello
/// scarico, quando si dovrebbe essere pronti.
double quotaAttesa(Obiettivo o, DateTime oggi) {
  final scarico = {'maratona', 'ironman', '703', 'granfondo'}.contains(o.gara)
      ? 3
      : 2;
  final alPicco = o.settimaneMancanti(oggi) - scarico;
  return (1 - alPicco / 24).clamp(0.3, 1.0);
}

/// Riegel: il tempo su [km] da una prova di [kmFatti] in [secondi].
double riegel(double secondi, double kmFatti, double km) =>
    secondi * math.pow(km / kmFatti, 1.06);

/// Distanza minima di una seduta per stimare il tempo di gara (km).
const _minimiStima = {'Corsa': 3.0, 'Bici': 15.0, 'Nuoto': 0.4};

/// Il tempo previsto su [km] di [sport] (secondi), dalla seduta migliore
/// delle ultime [settimaneStima] settimane. Nel nuoto, se c'è, dal passo
/// critico (secondi per 100 m), con 3 secondi in più ogni 100 m: la gara
/// dura più del test. Null senza sedute adatte.
int? tempoSport(
  List<Sessione> sessioni,
  String sport,
  double km,
  DateTime oggi, {
  int? passoCritico,
}) {
  if (stessoSport(sport, 'Nuoto') && passoCritico != null) {
    return (km * 10 * (passoCritico + 3)).round();
  }
  final minimo = math.max(_minimiStima[sport] ?? 0, km / 4);
  double? migliore;
  for (final s in sessioni) {
    if (!stessoSport(s.sport, sport) || !_entro(s.data, oggi, settimaneStima)) {
      continue;
    }
    if (s.distanzaKm < minimo || s.durataMin <= 0) continue;
    final t = riegel(s.durataMin * 60.0, s.distanzaKm, km);
    if (migliore == null || t < migliore) migliore = t;
  }
  return migliore?.round();
}

/// Il tempo previsto in gara: nel triathlon la somma delle frazioni, la
/// corsa un 5% più lenta (si corre dopo la bici) e i cambi.
TempoPrevisto tempoPrevisto(
  Obiettivo o,
  List<Sessione> sessioni,
  DateTime oggi, {
  int? passoCritico,
}) {
  final frazioni = frazioniGara[o.gara] ?? const [];
  final tri = o.sport == 'Triathlon';
  final tempi = <String, int>{};
  for (final f in frazioni) {
    final t = tempoSport(
      sessioni,
      f.sport,
      f.km,
      oggi,
      passoCritico: passoCritico,
    );
    if (t == null) continue;
    tempi[f.sport] = tri && f.sport == 'Corsa' ? (t * 1.05).round() : t;
  }
  final completo = frazioni.isNotEmpty && tempi.length == frazioni.length;
  final totale = !completo
      ? null
      : tempi.values.fold(0, (a, b) => a + b) +
            (tri ? (minutiCambi[o.gara] ?? 0) * 60 : 0);
  return TempoPrevisto(totale, tempi);
}

/// Quanto sei pronto per [o], oggi. Null se la gara è passata o sconosciuta.
ProntoGara? prontoGara(
  Obiettivo o,
  List<Sessione> sessioni,
  List<PianoRiga> piano,
  DateTime oggi, {
  int? passoCritico,
}) {
  final frazioni = frazioniGara[o.gara];
  if (frazioni == null || o.settimaneMancanti(oggi) < 0) return null;
  final lunghi = lungoConsigliato[o.gara] ?? const {};
  final voci = <VoceGara>[
    for (final f in frazioni)
      VoceGara(
        TipoVoceGara.lungo,
        f.sport,
        lungoRecente(sessioni, f.sport, oggi),
        lunghi[f.sport] ?? f.km,
      ),
    if (volumeConsigliato[o.gara] case final v?)
      VoceGara(
        TipoVoceGara.volume,
        frazioni.first.sport,
        volumeRecente(sessioni, frazioni.first.sport, oggi),
        v,
      ),
  ];
  final quota = voci.fold(0.0, (t, v) => t + v.quota) / voci.length;
  // Costanza delle ultime 4 settimane intere.
  var fatte = 0, previste = 0;
  final lunedi = lunediDi(soloData(oggi));
  for (var w = 1; w <= 4; w++) {
    final c = confrontaSettimana(
      piano,
      sessioni,
      DateTime(lunedi.year, lunedi.month, lunedi.day - 7 * w),
      oggi,
    );
    fatte += c.fatte.length;
    previste += c.fatte.length + c.saltate.length;
  }
  return ProntoGara(
    voci: voci,
    quota: quota,
    attesa: quotaAttesa(o, oggi),
    previsto: tempoPrevisto(o, sessioni, oggi, passoCritico: passoCritico),
    fatte: fatte,
    previste: previste,
  );
}

/// "2:41:05" o "48:30".
String fmtTempoGara(int secondi) {
  String due(int n) => n.toString().padLeft(2, '0');
  final h = secondi ~/ 3600, m = secondi % 3600 ~/ 60, s = secondi % 60;
  return h > 0 ? '$h:${due(m)}:${due(s)}' : '$m:${due(s)}';
}
