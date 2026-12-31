import 'carico.dart';
import 'esercizi.dart';
import 'generatore_forza.dart';
import 'models.dart';
import 'obiettivo.dart';
import 'recupero.dart';
import 'registro_forza.dart';
import 'riepilogo_condiviso.dart';
import 'l10n/lingua.dart';
import 'l10n/vocabolario.dart';

// Il consiglio del giorno, in Oggi: poche regole semplici sui dati che l'app
// ha già (recupero da Health Connect, sedute fatte, programma, carico).
// Tutto sul telefono, niente assistente. Ogni consiglio dice cosa fare e
// perché, con il dato che l'ha fatto scattare.

enum TipoConsiglio {
  recupero,
  carico,
  riposo,
  reintegro,
  bere,
  ripresa,
  sposta,
  attrezzo,
}

/// Un consiglio: [cosa] fare e [perche], con i numeri veri.
class Consiglio {
  final TipoConsiglio tipo;
  final String cosa;
  final String perche;

  /// Il cambio proposto, da fare con un tocco.
  final Spostamento? sposta;
  const Consiglio(this.tipo, this.cosa, this.perche, {this.sposta});
}

/// Un allenamento della settimana tipo da portare dal giorno [da] al giorno
/// [a] (1 = lunedì).
class Spostamento {
  final String sport;
  final int da;
  final int a;
  const Spostamento(this.sport, this.da, this.a);
}

/// Quante volte di fila deve saltare lo stesso giorno prima di proporne un
/// altro: una o due capitano a tutti.
const volteSaltate = 3;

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

/// L'allenamento che salta sempre lo stesso giorno, e un giorno libero in cui
/// invece ci si allena (o l'altro giorno del fine settimana). Null se chi usa
/// l'app è fermo del tutto: lì il giorno non c'entra.
Spostamento? daSpostare({
  required List<Slot> settimana,
  required List<PianoRiga> piano,
  required List<Sessione> sessioni,
  required DateTime oggi,
}) {
  final o = soloData(oggi);
  final da = DateTime(o.year, o.month, o.day - 7 * volteSaltate);
  final recenti = [
    for (final s in sessioni)
      if (!soloData(s.data).isBefore(da) && soloData(s.data).isBefore(o)) s,
  ];
  final date = {for (final s in recenti) soloData(s.data)};
  if (date.length < volteSaltate) return null;
  final occupati = {for (final s in settimana) s.giorno};
  int volte(int g) => date.where((d) => d.weekday == g).length;
  final liberi = [
    for (var g = 1; g <= 7; g++)
      if (!occupati.contains(g) &&
          // Chi si allena il sabato di solito può anche la domenica.
          (volte(g) >= 2 || g >= 6 && volte(g == 6 ? 7 : 6) >= 2))
        g,
  ]..sort((a, b) => volte(b).compareTo(volte(a)));
  if (liberi.isEmpty) return null;
  final saltati = [
    for (final s in settimana)
      if (!stessoSport(s.sport, 'Riposo') &&
          volte(s.giorno) == 0 &&
          piano
                  .where(
                    (r) =>
                        r.data.weekday == s.giorno &&
                        !r.data.isBefore(da) &&
                        r.data.isBefore(o) &&
                        stessoSport(r.sport, s.sport),
                  )
                  .length >=
              volteSaltate)
        s,
  ];
  if (saltati.isEmpty) return null;
  // Prima lo sport che non si fa mai: è quello che manca di più.
  final s =
      saltati
          .where((x) => !recenti.any((r) => stessoSport(r.sport, x.sport)))
          .firstOrNull ??
      saltati.first;
  return Spostamento(s.sport, s.giorno, liberi.first);
}

Consiglio? _sposta(Spostamento? s) => s == null
    ? null
    : Consiglio(
        TipoConsiglio.sposta,
        l10n.cnsSpostaCosa(
          mostra(s.sport),
          giornoInFrase(s.da),
          giornoInFrase(s.a),
        ),
        l10n.cnsSpostaPerche(volteSaltate),
        sposta: s,
      );

/// Quanti esercizi a corpo libero devono essere ormai facili prima di
/// consigliare un attrezzo.
const faciliPerAttrezzo = 4;

/// Chi chiude il consiglio dell'attrezzo non lo rivede per questi giorni.
const giorniAttrezzo = 30;

/// Attrezzi con cui si può aggiungere carico.
const _conCarico = {
  'manubri',
  'kettlebell',
  'bilanciere',
  'dischi',
  'palla_medica',
  'elastici',
  'mini_band',
};

/// Quanti esercizi a corpo libero fatti nell'ultimo mese sono ormai facili, per
/// chi è già al livello più alto e non ha niente con cui aggiungere carico;
/// 0 se il corpo libero basta ancora.
int corpoLiberoFinito({
  required List<RisultatoEsercizio> risultati,
  required List<Esercizio> catalogo,
  required Attrezzatura attrezzatura,
  required String livello,
  required String obiettivo,
  required DateTime oggi,
}) {
  final palestra = {
    for (final a in attrezzi)
      if (a.palestra) a.chiave,
  };
  if (livello != 'avanzato' ||
      attrezzatura.keys.any(
        (a) => _conCarico.contains(a) || palestra.contains(a),
      )) {
    return 0;
  }
  final corpoLibero = {
    for (final e in catalogo)
      if (e.corpoLibero) e.id,
  };
  final meseFa = DateTime(oggi.year, oggi.month, oggi.day - 28);
  // Conta l'ultima volta di ognuno.
  final ultimi = {
    for (final x in risultati)
      if (x.data.isAfter(meseFa) && corpoLibero.contains(x.esercizio))
        x.esercizio: x,
  };
  final facili = ultimi.values
      .where((x) => x.media >= sogliaFacile(x.esercizio, obiettivo))
      .length;
  // Pochi su tanti: c'è ancora da fare con gli altri.
  return facili >= faciliPerAttrezzo && facili * 3 >= ultimi.length
      ? facili
      : 0;
}

Consiglio? _attrezzo(int facili) => facili == 0
    ? null
    : Consiglio(
        TipoConsiglio.attrezzo,
        l10n.cnsAttrezzoCosa,
        l10n.cnsAttrezzoPerche(facili),
      );

/// I consigli di oggi, dal più importante; al massimo [consigliMassimi].
/// [previsti] sono le sedute di oggi ancora da fare (senza il riposo),
/// [riposoOggi] dice se oggi in programma c'è il riposo, [rapporto] è il
/// carico degli ultimi 7 giorni sulla media delle ultime 4 settimane,
/// [settimana] e [piano] servono a capire se un giorno salta sempre, [facili]
/// viene da [corpoLiberoFinito].
List<Consiglio> consigliDelGiorno({
  required List<Sessione> sessioni,
  required List<PianoRiga> previsti,
  required DateTime oggi,
  Prontezza? prontezza,
  double? rapporto,
  bool riposoOggi = false,
  List<Slot> settimana = const [],
  List<PianoRiga> piano = const [],
  int facili = 0,
}) {
  final tutti = [
    _recupero(prontezza, previsti.isNotEmpty),
    _carico(rapporto),
    _riposo(sessioni, oggi, riposoOggi),
    _reintegro(sessioni, oggi),
    _bere(previsti),
    _ripresa(sessioni, oggi),
    _sposta(
      daSpostare(
        settimana: settimana,
        piano: piano,
        sessioni: sessioni,
        oggi: oggi,
      ),
    ),
    _attrezzo(facili),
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
