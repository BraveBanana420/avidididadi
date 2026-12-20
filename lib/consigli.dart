import 'carico.dart';
import 'models.dart';
import 'obiettivo.dart';
import 'recupero.dart';
import 'riepilogo_condiviso.dart';
import 'l10n/lingua.dart';
import 'l10n/vocabolario.dart';

// Il consiglio del giorno, in Oggi: poche regole semplici sui dati che l'app
// ha già (recupero da Health Connect, sedute fatte, programma, carico).
// Tutto sul telefono, niente assistente. Ogni consiglio dice cosa fare e
// perché, con il dato che l'ha fatto scattare.

enum TipoConsiglio { recupero, carico, riposo, reintegro, bere, ripresa }

/// Un consiglio: [cosa] fare e [perche], con i numeri veri.
class Consiglio {
  final TipoConsiglio tipo;
  final String cosa;
  final String perche;
  const Consiglio(this.tipo, this.cosa, this.perche);
}

/// Al massimo tanti consigli insieme: di più non li legge nessuno.
const consigliMassimi = 2;

/// Dopo una seduta di questi minuti conviene reintegrare (per sport).
const _minutiReintegro = {
  'Corsa': 75,
  'Bici': 120,
  'Nuoto': 60,
  'Camminata': 180,
};

/// Da questi minuti in programma conviene portarsi da bere (per sport).
const _minutiBere = {'Corsa': 60, 'Bici': 70, 'Camminata': 120};

/// Giorni di fila con un allenamento oltre i quali proporre un riposo.
const giorniFilaRiposo = 6;

/// Giorni senza allenamenti dopo i quali ripartire con calma.
const giorniPausa = 10;

String? _sportDi(String sport, Map<String, int> soglie) {
  for (final k in soglie.keys) {
    if (stessoSport(sport, k)) return k;
  }
  return null;
}

/// Giorni di fila con almeno un allenamento, fino a oggi (o a ieri, se oggi
/// non c'è ancora niente).
int giorniDiFila(Iterable<Sessione> sessioni, DateTime oggi) {
  final fatti = {for (final s in sessioni) soloData(s.data)};
  var d = soloData(oggi);
  if (!fatti.contains(d)) d = DateTime(d.year, d.month, d.day - 1);
  var n = 0;
  while (fatti.contains(d)) {
    n++;
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return n;
}

Consiglio? _recupero(Prontezza? p, bool inProgramma) {
  if (p == null) return null;
  final campanelli = [
    for (final i in p.indicatori)
      if (i.verso < 0) l10n.cnsDato(i.nome, i.valore, i.riferimento),
  ];
  if (campanelli.isEmpty) return null;
  final dati = campanelli.join('; ');
  if (p.stato == StatoRecupero.basso) {
    return Consiglio(
      TipoConsiglio.recupero,
      inProgramma ? l10n.cnsAccorciaCosa : l10n.cnsRiposaCosa,
      l10n.cnsRecuperoBassoPerche(dati),
    );
  }
  // Un solo campanello: niente allarmi, ma meglio ascoltarsi.
  final sonno = p.giorno.sonnoMin > 0 && p.giorno.sonnoMin < 360;
  return Consiglio(
    TipoConsiglio.recupero,
    sonno ? l10n.cnsSonnoCosa : l10n.cnsAscoltaCosa,
    sonno ? l10n.cnsSonnoPerche(dati) : l10n.cnsCuorePerche(dati),
  );
}

Consiglio? _carico(double? rapporto) {
  if (rapporto == null || rapporto <= 1.5) return null;
  return Consiglio(
    TipoConsiglio.carico,
    l10n.cnsCaricoCosa,
    l10n.cnsCaricoPerche(((rapporto - 1) * 100).round()),
  );
}

Consiglio? _riposo(List<Sessione> sessioni, DateTime oggi, bool riposoOggi) {
  if (riposoOggi) return null;
  final n = giorniDiFila(sessioni, oggi);
  if (n < giorniFilaRiposo) return null;
  return Consiglio(
    TipoConsiglio.riposo,
    l10n.cnsRiposoCosa,
    l10n.cnsRiposoPerche(n),
  );
}

/// Dopo una seduta lunga di oggi o di ieri: liquidi, sali e carboidrati.
Consiglio? _reintegro(List<Sessione> sessioni, DateTime oggi) {
  final o = soloData(oggi);
  Sessione? lunga;
  for (final s in sessioni) {
    final g = o.difference(soloData(s.data)).inDays;
    if (g < 0 || g > 1) continue;
    final k = _sportDi(s.sport, _minutiReintegro);
    if (k == null || s.durataMin < _minutiReintegro[k]!) continue;
    if (lunga == null || s.durataMin > lunga.durataMin) lunga = s;
  }
  if (lunga == null) return null;
  final seduta = [
    mostra(lunga.sport),
    fmtDurataBreve(lunga.durataMin),
    if (lunga.distanzaKm > 0) fmtDistanza(lunga.sport, lunga.distanzaKm),
  ].join(', ');
  return Consiglio(
    TipoConsiglio.reintegro,
    l10n.cnsReintegroCosa,
    soloData(lunga.data) == o
        ? l10n.cnsReintegroOggiPerche(seduta)
        : l10n.cnsReintegroIeriPerche(seduta),
  );
}

/// Una seduta lunga in programma oggi: bere durante, e mangiare se è lunghissima.
Consiglio? _bere(List<PianoRiga> previsti) {
  PianoRiga? lunga;
  for (final r in previsti) {
    final k = _sportDi(r.sport, _minutiBere);
    if (k == null || r.durataMin < _minutiBere[k]!) continue;
    if (lunga == null || r.durataMin > lunga.durataMin) lunga = r;
  }
  if (lunga == null) return null;
  final seduta = '${mostra(lunga.sport)}, ${fmtDurataBreve(lunga.durataMin)}';
  return Consiglio(
    TipoConsiglio.bere,
    lunga.durataMin >= 90 ? l10n.cnsBereMangiareCosa : l10n.cnsBereCosa,
    l10n.cnsBerePerche(seduta),
  );
}

/// Dopo una pausa lunga: la prima seduta più corta e facile.
Consiglio? _ripresa(List<Sessione> sessioni, DateTime oggi) {
  if (sessioni.isEmpty) return null;
  final ultima = sessioni
      .map((s) => soloData(s.data))
      .reduce((a, b) => a.isAfter(b) ? a : b);
  final g = soloData(oggi).difference(ultima).inDays;
  if (g < giorniPausa) return null;
  return Consiglio(
    TipoConsiglio.ripresa,
    l10n.cnsRipresaCosa,
    l10n.cnsRipresaPerche(g),
  );
}

/// I consigli di oggi, dal più importante; al massimo [consigliMassimi].
/// [previsti] sono le sedute di oggi ancora da fare (senza il riposo),
/// [riposoOggi] dice se oggi in programma c'è il riposo, [rapporto] è il
/// carico degli ultimi 7 giorni sulla media delle ultime 4 settimane.
List<Consiglio> consigliDelGiorno({
  required List<Sessione> sessioni,
  required List<PianoRiga> previsti,
  required DateTime oggi,
  Prontezza? prontezza,
  double? rapporto,
  bool riposoOggi = false,
}) {
  final tutti = [
    _recupero(prontezza, previsti.isNotEmpty),
    _carico(rapporto),
    _riposo(sessioni, oggi, riposoOggi),
    _reintegro(sessioni, oggi),
    _bere(previsti),
    _ripresa(sessioni, oggi),
  ];
  return tutti.whereType<Consiglio>().take(consigliMassimi).toList();
}

/// Le sedute di oggi ancora da fare: niente riposo, niente sport già svolti.
List<PianoRiga> previstiOggi(
  List<PianoRiga> piano,
  List<Sessione> sessioni,
  DateTime oggi,
) {
  final o = soloData(oggi);
  final fatti = [
    for (final s in sessioni)
      if (soloData(s.data) == o) s.sport,
  ];
  return [
    for (final r in piano)
      if (soloData(r.data) == o &&
          !stessoSport(r.sport, 'Riposo') &&
          !fatti.any((f) => stessoSport(f, r.sport)))
        r,
  ];
}

/// Rapporto acuto/cronico del carico di oggi (null se lo storico è corto).
double? rapportoCaricoOggi(
  List<Sessione> sessioni,
  Zone zone,
  DateTime oggi, {
  int? Function(Sessione)? rpeDi,
}) => rapportoAcutoCronico(
  caricoPerGiorno(sessioni, zone, rpeDi: rpeDi),
  soloData(oggi),
);
