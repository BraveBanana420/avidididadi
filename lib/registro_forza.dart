import 'csv.dart';
import 'models.dart';
import 'l10n/lingua.dart';

// Registro della forza: ripetizioni e kg di ogni serie fatta con la modalità
// allenamento. Serve a vedere lo storico di un esercizio e a proporre il peso
// della volta dopo partendo da quello vero, non solo dalle sensazioni.

const serieHeader = [
  'data',
  'esercizio',
  'nome',
  'serie',
  'ripetizioni',
  'kg',
  'secondi',
];

/// Una serie fatta: quante ripetizioni e con quanti kg (0 = corpo libero),
/// oppure quanti secondi se è a tempo (plank, isometrie).
class SerieFatta {
  final DateTime data;
  final String esercizio; // id nel catalogo (vuoto se non c'è)
  final String nome;
  final int serie; // 1, 2, 3…
  final int ripetizioni;
  final double kg;
  final int secondi; // > 0: serie a tempo (le ripetizioni allora sono 0)
  const SerieFatta({
    required this.data,
    required this.esercizio,
    required this.nome,
    required this.serie,
    required this.ripetizioni,
    this.kg = 0,
    this.secondi = 0,
  });

  bool get aTempo => secondi > 0;

  /// Chiave dell'esercizio: l'id del catalogo, altrimenti il nome.
  String get chiave => esercizio.isEmpty ? nome : esercizio;

  List<String> toRow() => [
    isoData(data),
    esercizio,
    nome,
    '$serie',
    '$ripetizioni',
    kg > 0 ? fmtKg(kg) : '',
    secondi > 0 ? '$secondi' : '',
  ];

  static SerieFatta? da(Tabella t, List<String> r) {
    final d = parseData(t.v(r, 'data'));
    final rip = int.tryParse(t.v(r, 'ripetizioni')) ?? 0;
    final sec = int.tryParse(t.v(r, 'secondi')) ?? 0;
    if (d == null || (rip <= 0 && sec <= 0)) return null;
    final (esercizio, nome) = esercizioAttuale(
      t.v(r, 'esercizio'),
      t.v(r, 'nome'),
    );
    return SerieFatta(
      data: d,
      esercizio: esercizio,
      nome: nome,
      serie: int.tryParse(t.v(r, 'serie')) ?? 1,
      ripetizioni: rip,
      kg: double.tryParse(t.v(r, 'kg').replaceAll(',', '.')) ?? 0,
      secondi: sec > 0 ? sec : 0,
    );
  }
}

/// "45 s", "1:30" (minuti e secondi).
String fmtSecondi(int s) => s < 60 ? '$s s' : '${s ~/ 60}:${two(s % 60)}';

/// Secondi scritti a mano: "45", "45 s", "1:30" o "1'30". Null se non si
/// capisce o è 0.
int? parseSecondi(String testo) {
  final t = testo.trim().toLowerCase().replaceAll(RegExp(r'\s*(s|sec)$'), '');
  final m = RegExp(r"^(\d+)\s*[:'.]\s*(\d{1,2})$").firstMatch(t);
  final v = m != null
      ? int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!)
      : int.tryParse(t);
  return v == null || v <= 0 ? null : v;
}

/// "12.5" → "12,5"; "40.0" → "40".
String fmtKg(double kg) {
  final s = kg == kg.roundToDouble()
      ? kg.round().toString()
      : kg.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  return s.replaceAll('.', ',');
}

/// Ripetizioni previste da "8-10", "12" o "10 per lato"; null se è a tempo.
(int, int)? ripetizioniPreviste(String testo) {
  final t = testo.trim();
  if (RegExp(r'^\d+\s*(?:s\b|δευτ)').hasMatch(t)) return null;
  final m = RegExp(r'^(\d+)(?:\s*[-–]\s*(\d+))?').firstMatch(t);
  if (m == null) return null;
  final lo = int.parse(m.group(1)!);
  final hi = int.tryParse(m.group(2) ?? '') ?? lo;
  return lo <= 0 ? null : (lo, hi < lo ? lo : hi);
}

/// Il peso scritto nelle note del piano ("Peso: circa 12,5 kg."), se c'è.
double? kgDalleNote(String note) {
  final m = RegExp(r'(\d+(?:[.,]\d+)?)\s*kg').firstMatch(note);
  return m == null ? null : double.tryParse(m.group(1)!.replaceAll(',', '.'));
}

/// Le serie dell'ultima volta che hai fatto l'esercizio, prima di [prima].
List<SerieFatta> ultimaVolta(
  List<SerieFatta> tutte,
  String chiave, {
  DateTime? prima,
}) {
  final sue = tutte
      .where(
        (s) =>
            s.chiave == chiave &&
            (prima == null || s.data.isBefore(soloData(prima))),
      )
      .toList();
  if (sue.isEmpty) return const [];
  final ultima = sue.map((s) => s.data).reduce((a, b) => a.isAfter(b) ? a : b);
  return sue.where((s) => s.data == ultima).toList()
    ..sort((a, b) => a.serie.compareTo(b.serie));
}

/// La serie migliore: più kg, a pari kg più ripetizioni; a tempo, la più
/// lunga.
SerieFatta? recordDi(List<SerieFatta> tutte, String chiave) {
  SerieFatta? r;
  for (final s in tutte.where((s) => s.chiave == chiave)) {
    if (r != null && (r.aTempo || s.aTempo)) {
      if (s.secondi > r.secondi) r = s;
      continue;
    }
    if (r == null ||
        s.kg > r.kg ||
        (s.kg == r.kg && s.ripetizioni > r.ripetizioni)) {
      r = s;
    }
  }
  return r;
}

/// "3 × 8 a 40 kg", "8, 8, 7 a 40 kg" o "10, 9, 8" a corpo libero.
String fmtSerie(List<SerieFatta> serie) {
  if (serie.isEmpty) return '';
  // A tempo: "3 × 45 s" o "45 s, 40 s, 30 s".
  if (serie.every((s) => s.aTempo)) {
    final sec = serie.map((s) => s.secondi).toList();
    return sec.toSet().length == 1
        ? '${sec.length} × ${fmtSecondi(sec.first)}'
        : sec.map(fmtSecondi).join(', ');
  }
  final rip = serie.map((s) => s.ripetizioni).toList();
  final kg = serie.map((s) => s.kg).toSet();
  final quante = rip.toSet().length == 1
      ? '${rip.length} × ${rip.first}'
      : rip.join(', ');
  if (kg.length == 1) {
    return kg.first > 0 ? l10n.kg(quante, fmtKg(kg.first)) : quante;
  }
  return serie
      .map(
        (s) => s.kg > 0
            ? l10n.kg2(s.ripetizioni, fmtKg(s.kg))
            : '${s.ripetizioni}',
      )
      .join(', ');
}

/// Vero se l'ultima volta tutte le serie sono arrivate al massimo previsto:
/// è il momento di aumentare il peso.
bool prontoPerAumentare(List<SerieFatta> ultima, int massimo) =>
    ultima.isNotEmpty && ultima.every((s) => s.ripetizioni >= massimo);

/// Valori di partenza per una serie: la serie prima nella stessa seduta, poi
/// la stessa serie dell'ultima volta, poi il previsto dal piano.
(int, double) proposta({
  required int serie,
  required (int, int) previste,
  required List<SerieFatta> ultima,
  (int, double)? precedente,
  double? kgPiano,
  bool kgPerSerie = false,
}) {
  // Pesi diversi serie per serie (piramide della scheda): vale la scheda.
  if (kgPerSerie && kgPiano != null) {
    return (precedente?.$1 ?? previste.$1, kgPiano);
  }
  if (precedente != null) return precedente;
  final stessa =
      ultima.where((s) => s.serie == serie).firstOrNull ?? ultima.lastOrNull;
  if (stessa != null) return (previste.$1, stessa.kg);
  return (previste.$1, kgPiano ?? 0);
}

/// Un esercizio scritto a mano dopo l'allenamento: le sue serie in ordine,
/// ognuna con ripetizioni e kg (0 = corpo libero) oppure, se [aTempo], con
/// i secondi al posto delle ripetizioni (i kg allora non contano).
typedef EsercizioFatto = ({
  String esercizio,
  String nome,
  bool aTempo,
  List<(int, double)> serie,
});

/// Gli esercizi scritti a mano diventano serie numerate da 1; le serie
/// senza ripetizioni non contano.
List<SerieFatta> serieDaEsercizi(DateTime giorno, List<EsercizioFatto> lista) {
  final d = soloData(giorno);
  return [
    for (final e in lista)
      ...() {
        var n = 0;
        return [
          for (final (v, kg) in e.serie)
            if (v > 0)
              SerieFatta(
                data: d,
                esercizio: e.esercizio,
                nome: e.nome,
                serie: ++n,
                ripetizioni: e.aTempo ? 0 : v,
                kg: e.aTempo || kg < 0 ? 0 : kg,
                secondi: e.aTempo ? v : 0,
              ),
        ];
      }(),
  ];
}

/// Le serie di un giorno raggruppate per esercizio, per riscriverle.
List<EsercizioFatto> eserciziDaSerie(List<SerieFatta> serie) {
  final per = <String, List<SerieFatta>>{};
  for (final s in serie) {
    (per[s.chiave] ??= []).add(s);
  }
  return [
    for (final l in per.values)
      (
        esercizio: l.first.esercizio,
        nome: l.first.nome,
        aTempo: l.every((s) => s.aTempo),
        serie: [
          for (final s in l..sort((a, b) => a.serie.compareTo(b.serie)))
            s.aTempo ? (s.secondi, 0.0) : (s.ripetizioni, s.kg),
        ],
      ),
  ];
}

/// Com'è andato un esercizio rispetto alle ripetizioni (o ai secondi) previste.
enum EsitoEsercizio { insufficiente, giusto, superato }

/// Un esercizio di una seduta passata: quante ripetizioni in media a serie
/// (secondi se è a tempo) e com'è andato.
class RisultatoEsercizio {
  final DateTime data;
  final String esercizio;
  final double media;
  final EsitoEsercizio esito;
  final double kg; // il peso più alto usato; 0 = a corpo libero o non scritto
  final bool aTempo;
  const RisultatoEsercizio(
    this.data,
    this.esercizio,
    this.media,
    this.esito, {
    this.kg = 0,
    this.aTempo = false,
  });
}

/// Sotto l'80% del minimo previsto l'esercizio è ancora troppo difficile: una
/// ripetizione in meno capita, tre no.
const quotaInsufficiente = 0.8;

/// Confronta le serie fatte con quelle previste quel giorno in [workout]. Le
/// serie di sedute che non ci sono più, o di riscaldamento, non contano.
List<RisultatoEsercizio> risultatiEsercizi(
  List<SerieFatta> serie,
  List<WorkoutStep> workout,
) {
  final previsti = {
    for (final w in workout)
      if (w.fase == 'principale' && w.esercizio.isNotEmpty)
        (w.id, w.esercizio): w,
  };
  final gruppi = <(String, String), List<SerieFatta>>{};
  for (final s in serie) {
    final chiave = ('forza_${isoData(s.data)}', s.esercizio);
    if (previsti.containsKey(chiave)) (gruppi[chiave] ??= []).add(s);
  }
  final out = <RisultatoEsercizio>[];
  for (final MapEntry(key: chiave, value: fatte) in gruppi.entries) {
    final testo = previsti[chiave]!.ripetizioni;
    final aTempo = fatte.every((s) => s.aTempo);
    final rip = ripetizioniPreviste(testo);
    // Fatto a tempo invece che a ripetizioni, o al contrario: non si confronta.
    if (aTempo == (rip != null)) continue;
    final secondi = int.tryParse(RegExp(r'^\d+').stringMatch(testo) ?? '');
    final (minimo, massimo) = rip ?? (secondi ?? 0, null);
    if (minimo <= 0) continue;
    final valori = [for (final s in fatte) aTempo ? s.secondi : s.ripetizioni];
    final media = valori.reduce((a, b) => a + b) / valori.length;
    out.add(
      RisultatoEsercizio(
        fatte.first.data,
        chiave.$2,
        media,
        media <= minimo * quotaInsufficiente
            ? EsitoEsercizio.insufficiente
            : massimo != null && valori.every((v) => v >= massimo)
            ? EsitoEsercizio.superato
            : EsitoEsercizio.giusto,
        kg: fatte.map((s) => s.kg).reduce((a, b) => a > b ? a : b),
        aTempo: aTempo,
      ),
    );
  }
  return out..sort((a, b) => a.data.compareTo(b.data));
}

/// Vero se nelle ultime tre sedute con le serie segnate, fino al giorno [il],
/// almeno tre quarti degli esercizi in [corpoLibero] sono arrivati al massimo.
/// Con i pesi non conta: lì a crescere è il peso. Le tenute non hanno un
/// massimo. Sedute prima di [dopo] o vecchie di un mese non dicono come si sta
/// adesso.
bool sempreAlMassimo(
  List<RisultatoEsercizio> risultati,
  Set<String> corpoLibero, {
  required DateTime il,
  DateTime? dopo,
}) {
  final meseFa = DateTime(il.year, il.month, il.day - 28);
  final recenti = [
    for (final x in risultati)
      if (!x.data.isAfter(il) &&
          x.data.isAfter(meseFa) &&
          (dopo == null || x.data.isAfter(dopo)))
        x,
  ];
  final date = {for (final x in recenti) x.data}.toList()..sort();
  if (date.length < 3) return false;
  final da = date[date.length - 3];
  final contati = [
    for (final x in recenti)
      if (!x.data.isBefore(da) &&
          corpoLibero.contains(x.esercizio) &&
          !x.aTempo)
        x,
  ];
  final superati = contati.where((x) => x.esito == EsitoEsercizio.superato);
  // Con uno o due esercizi a corpo libero per seduta è troppo poco per dirlo.
  return contati.length >= 6 && superati.length * 4 >= contati.length * 3;
}
