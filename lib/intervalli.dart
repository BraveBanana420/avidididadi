import 'csv.dart';
import 'esecuzione.dart';
import 'fit.dart';
import 'models.dart';
import 'potenza.dart';
import 'serie_sessione.dart';
import 'l10n/lingua.dart';

// Gli intervalli di un'attività: ogni tratto di lavoro o di recupero con
// metri, tempo, battito e watt. Dall'orologio (intervals.icu) sono i giri
// segnati col tasto o dall'allenamento sull'orologio, e se combaciano con i
// passi della seduta in programma prendono i loro nomi; dalle sedute
// registrate con l'app sono i blocchi del player, già con nome e sezione.

/// Un tratto dell'attività: lavoro o recupero.
class IntervalloFatto {
  final bool recupero;
  final int inizioS; // secondi dall'inizio dell'attività
  final int secondi;
  final double metri; // 0 se non misurati (recuperi a bordo vasca)
  final int fcMedia; // 0 se manca
  final String nome; // dal passo in programma, se combacia
  final int wattMedi; // 0 se mancano
  final int previstoS; // durata prevista dal passo; 0 se non si sa
  final String fase; // sezione della seduta, se già nota (sedute dell'app)

  /// I watt da tenere previsti dal blocco (sedute di bici dell'app); null se
  /// il blocco non li chiedeva o la seduta è di prima.
  final (int, int)? wattPrevisti;

  /// Il passo dell'allenamento sull'orologio (vedi [GiroFit.passo]).
  final int? passo;
  const IntervalloFatto({
    required this.recupero,
    required this.inizioS,
    required this.secondi,
    this.metri = 0,
    this.fcMedia = 0,
    this.nome = '',
    this.wattMedi = 0,
    this.previstoS = 0,
    this.fase = '',
    this.wattPrevisti,
    this.passo,
  });

  IntervalloFatto copia({
    bool? recupero,
    int? secondi,
    double? metri,
    String? nome,
    int? previstoS,
  }) => IntervalloFatto(
    recupero: recupero ?? this.recupero,
    inizioS: inizioS,
    secondi: secondi ?? this.secondi,
    metri: metri ?? this.metri,
    fcMedia: fcMedia,
    nome: nome ?? this.nome,
    wattMedi: wattMedi,
    previstoS: previstoS ?? this.previstoS,
    fase: fase,
    wattPrevisti: wattPrevisti,
    passo: passo,
  );

  IntervalloFatto conNome(String n) => copia(nome: n);
}

num _n(Object? v) => v is num ? v : 0;

/// Dalla risposta di intervals.icu (`/activity/{id}/intervals`). Gli
/// intervalli senza tempo si saltano.
List<IntervalloFatto> intervalliDaIcu(Object? risposta) {
  final lista = risposta is Map ? risposta['icu_intervals'] : null;
  if (lista is! List) return const [];
  return [
    for (final x in lista)
      if (x is Map && _n(x['elapsed_time'] ?? x['moving_time']) > 0)
        IntervalloFatto(
          recupero: '${x['type']}'.toUpperCase() == 'RECOVERY',
          inizioS: _n(x['start_time']).round(),
          secondi: _n(x['elapsed_time'] ?? x['moving_time']).round(),
          metri: _n(x['distance']).toDouble(),
          fcMedia: _n(x['average_heartrate']).round(),
          wattMedi: _n(x['average_watts']).round(),
        ),
  ];
}

/// Per tenerli sul telefono: una riga per intervallo. Le colonne nuove stanno
/// in fondo (le righe vecchie ne hanno 5) e il nome è l'ultima, perché può
/// contenere virgole. I watt previsti, se ci sono, vanno prima del nome come
/// "@da-a", e il passo dell'orologio come "#n": le righe senza restano come
/// prima.
String intervalliCsv(List<IntervalloFatto> l) => [
  for (final i in l)
    [
      i.recupero ? 'r' : 'l',
      i.inizioS,
      i.secondi,
      i.metri.round(),
      i.fcMedia,
      i.wattMedi,
      i.previstoS,
      i.fase.replaceAll(RegExp(r'[,\n\r]'), ' '),
      if (i.wattPrevisti case (final da, final a)) '@$da-$a',
      if (i.passo case final p?) '#$p',
      i.nome.replaceAll(RegExp(r'[\n\r]'), ' '),
    ].join(','),
].join('\n');

final _wattPrevisti = RegExp(r'^@(\d+)-(\d+)$');

List<IntervalloFatto> intervalliDaCsv(String testo) => [
  for (final riga in testo.split('\n'))
    if (riga.trimRight().split(',') case final c when c.length >= 5) _daRiga(c),
];

final _passoOrologio = RegExp(r'^#(\d+)$');

IntervalloFatto _daRiga(List<String> c) {
  var nome = 8; // dove comincia il nome, dopo i campi facoltativi
  RegExpMatch? facoltativo(RegExp r) {
    final m = c.length > nome + 1 ? r.firstMatch(c[nome]) : null;
    if (m != null) nome++;
    return m;
  }

  final w = facoltativo(_wattPrevisti);
  final p = facoltativo(_passoOrologio);
  return IntervalloFatto(
    recupero: c[0] == 'r',
    inizioS: int.tryParse(c[1]) ?? 0,
    secondi: int.tryParse(c[2]) ?? 0,
    metri: double.tryParse(c[3]) ?? 0,
    fcMedia: int.tryParse(c[4]) ?? 0,
    wattMedi: c.length > 5 ? int.tryParse(c[5]) ?? 0 : 0,
    previstoS: c.length > 6 ? int.tryParse(c[6]) ?? 0 : 0,
    fase: c.length > 7 ? c[7] : '',
    wattPrevisti: w == null ? null : (int.parse(w[1]!), int.parse(w[2]!)),
    passo: p == null ? null : int.parse(p[1]!),
    nome: c.length > 8 ? c.sublist(nome).join(',') : '',
  );
}

/// I passi in programma, una voce per ogni ripetizione: (nome, metri).
/// "4 × 50 m Gambe" diventa quattro voci "Gambe 1/4"… da 50 m.
List<(String, double)> ripetizioniDelPiano(List<WorkoutStep> passi) {
  final ordinati = [...passi]..sort((a, b) => a.ordine.compareTo(b.ordine));
  return [
    for (final p in ordinati)
      if ((double.tryParse(p.distanzaM.trim()) ?? 0) > 0)
        for (
          var k = 1, n = (int.tryParse(p.serie.trim()) ?? 1).clamp(1, 100);
          k <= n;
          k++
        )
          (
            n > 1 ? '${p.descrizione} $k/$n' : p.descrizione,
            double.parse(p.distanzaM.trim()),
          ),
  ];
}

/// Dà agli intervalli di lavoro i nomi dei passi in programma, in ordine,
/// finché i metri combaciano (anche un passo fatto in più tratti: 200 m
/// segnati come 2 × 100). Al primo che non torna ci si ferma: meglio nessun
/// nome che un nome sbagliato.
List<IntervalloFatto> conNomiDelPiano(
  List<IntervalloFatto> fatti,
  List<WorkoutStep> passi,
) {
  final previste = ripetizioniDelPiano(passi);
  if (previste.isEmpty) return fatti;
  final out = <IntervalloFatto>[];
  var j = 0; // ripetizione prevista a cui si è arrivati
  var mancano = previste.first.$2; // metri che le restano
  var perso = false;
  for (final f in fatti) {
    if (f.recupero || perso || j >= previste.length || f.metri <= 0) {
      out.add(f);
      continue;
    }
    if (f.metri > mancano + 1) {
      perso = true;
      out.add(f);
      continue;
    }
    out.add(f.conNome(previste[j].$1));
    mancano -= f.metri;
    if (mancano <= 1) {
      j++;
      if (j < previste.length) mancano = previste[j].$2;
    }
  }
  return out;
}

String _minSec(num secondi) {
  final s = secondi.round();
  return '${s ~/ 60}:${two(s % 60)}';
}

/// Il passo di un tratto come lo vuole lo sport: "2:46/100 m" nel nuoto,
/// "24,3 km/h" in bici, "5:42/km" negli altri. Vuoto se mancano i metri.
String passoIntervallo(IntervalloFatto i, String sport) {
  if (i.metri <= 0 || i.secondi <= 0) return '';
  if (stessoSport(sport, 'Nuoto')) {
    return '${_minSec(i.secondi / i.metri * 100)}/100 m';
  }
  if (stessoSport(sport, 'Bici')) {
    final kmh = (i.metri / i.secondi * 3.6).toStringAsFixed(1);
    return '${kmh.replaceAll('.', ',')} km/h';
  }
  return '${_minSec(i.secondi / i.metri * 1000)}/km';
}

/// Il tempo fatto e, se si è staccato di più di 10 secondi da quello
/// previsto (un blocco da 8 minuti chiuso dopo 2), anche quello:
/// "2:00 (previsti 8:00)".
String _tempoConPrevisto(IntervalloFatto i) =>
    i.previstoS > 0 && (i.secondi - i.previstoS).abs() > 10
    ? l10n.previsti(_minSec(i.secondi), _minSec(i.previstoS))
    : _minSec(i.secondi);

/// "200 m · 5:32 · 2:46/100 m · FC 109"; i recuperi "Recupero 0:52". In bici
/// anche i watt medi: "· 210 W".
String rigaIntervallo(IntervalloFatto i, String sport) {
  if (i.recupero) return l10n.recupero(_tempoConPrevisto(i));
  final metri = i.metri >= 1000 && !stessoSport(sport, 'Nuoto')
      ? '${(i.metri / 1000).toStringAsFixed(2).replaceAll('.', ',')} km'
      : '${i.metri.round()} m';
  return [
    if (i.metri > 0) metri,
    _tempoConPrevisto(i),
    passoIntervallo(i, sport),
    if (i.wattMedi > 0) '${i.wattMedi} W',
    if (i.fcMedia > 0) l10n.fc(i.fcMedia),
  ].where((x) => x.isNotEmpty).join(' · ');
}

/// I giri dell'orologio come tratti: il lavoro o il recupero lo decide poi
/// l'abbinamento con la seduta; senza, valgono i giri di riposo segnati
/// dall'allenamento sull'orologio.
List<IntervalloFatto> intervalliDaGiri(List<GiroFit> giri) => [
  for (final g in giri)
    IntervalloFatto(
      recupero: g.riposo,
      inizioS: g.inizio.difference(giri.first.inizio).inSeconds,
      secondi: g.secondi,
      metri: g.metri,
      fcMedia: g.fcMedia,
      wattMedi: g.wattMedi,
      passo: g.passo,
    ),
];

/// File con i giri letti dal file originale dell'orologio (corsa, bici), col
/// passo dell'allenamento. Se è vuoto il file originale non aveva giri: non si
/// riscarica.
String fileGiri(String idSessione) =>
    'giri_passi_${idSessione.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}.csv';

/// Le copie di prima, senza il passo: valgono finché non si riscarica il file.
String fileGiriVecchio(String idSessione) =>
    'giri_${idSessione.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}.csv';

/// File in cui restano gli intervalli di un'attività, già letti.
String fileIntervalli(String idSessione) =>
    'intervalli_${idSessione.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}.csv';

// Intervalli corretti a mano: il nome sbagliato (una ripetuta al posto del
// defaticamento), un tratto in più o in meno. Valgono al posto di quelli
// letti dall'orologio, finché non si torna agli originali.

const intervalliModificatiHeader = [
  'sessione',
  'ordine',
  'recupero',
  'secondi',
  'metri',
  'fc',
  'nome',
  'watt',
  'previsto',
  'fase',
];

/// Le righe di una sessione per intervalli_modificati.csv.
List<List<String>> righeIntervalli(
  String idSessione,
  List<IntervalloFatto> l,
) => [
  for (final (n, i) in l.indexed)
    [
      idSessione,
      '${n + 1}',
      i.recupero ? '1' : '0',
      '${i.secondi}',
      '${i.metri.round()}',
      '${i.fcMedia}',
      i.nome,
      '${i.wattMedi}',
      '${i.previstoS}',
      i.fase,
    ],
];

/// Dal CSV: per ogni sessione i suoi intervalli, in ordine.
Map<String, List<IntervalloFatto>> intervalliModificatiDa(Tabella t) {
  final righe = <String, List<(int, IntervalloFatto)>>{};
  for (final r in t.righe) {
    final id = t.v(r, 'sessione');
    final secondi = int.tryParse(t.v(r, 'secondi')) ?? 0;
    if (id.isEmpty || secondi <= 0) continue;
    (righe[id] ??= []).add((
      int.tryParse(t.v(r, 'ordine')) ?? 0,
      IntervalloFatto(
        recupero: t.v(r, 'recupero') == '1',
        inizioS: 0,
        secondi: secondi,
        metri: double.tryParse(t.v(r, 'metri')) ?? 0,
        fcMedia: int.tryParse(t.v(r, 'fc')) ?? 0,
        nome: t.v(r, 'nome'),
        wattMedi: int.tryParse(t.v(r, 'watt')) ?? 0,
        previstoS: int.tryParse(t.v(r, 'previsto')) ?? 0,
        fase: t.v(r, 'fase'),
      ),
    ));
  }
  return {
    for (final e in righe.entries)
      e.key: [
        for (final x in e.value..sort((a, b) => a.$1.compareTo(b.$1))) x.$2,
      ],
  };
}

/// I nomi dei passi in programma, senza doppioni: da proporre quando si
/// corregge il nome di un tratto.
List<String> nomiDeiPassi(List<WorkoutStep> passi) {
  final ordinati = [...passi]..sort((a, b) => a.ordine.compareTo(b.ordine));
  final visti = <String>{};
  return [
    for (final p in ordinati)
      if (p.descrizione.trim().isNotEmpty && visti.add(p.descrizione.trim()))
        p.descrizione.trim(),
  ];
}

/// "Gambe 2/4" → "Gambe": il nome del passo senza il numero di ripetizione.
String _nomeDelPasso(String nome) =>
    nome.trim().replaceFirst(RegExp(r'\s+\d+/\d+$'), '');

/// La sezione della seduta prevista (riscaldamento, principale…) di ogni
/// tratto, dal nome del passo che porta: così il riepilogo si divide come
/// l'allenamento in programma. Si cerca prima il nome completo della
/// ripetizione ("Stile libero 1/2"), poi quello del passo (i nomi scritti a
/// mano), andando avanti nell'ordine: con due passi dallo stesso nome vale
/// quello che viene dopo. I recuperi stanno nella sezione del tratto prima; i
/// tratti senza nome (fuori programma) restano senza: ''.
List<String> fasiDegliIntervalli(
  List<IntervalloFatto> intervalli,
  List<WorkoutStep> passi,
) {
  final ordinati = [...passi]..sort((a, b) => a.ordine.compareTo(b.ordine));
  // Una voce per ripetizione, come in ripetizioniDelPiano: (completo, passo, fase).
  final voci = [
    for (final p in ordinati)
      for (
        var k = 1, n = (int.tryParse(p.serie.trim()) ?? 1).clamp(1, 100);
        k <= n;
        k++
      )
        (
          n > 1 ? '${p.descrizione.trim()} $k/$n' : p.descrizione.trim(),
          p.descrizione.trim(),
          p.fase.trim(),
        ),
  ];
  var da = 0; // voce a cui si è arrivati
  var ultima = '';
  int? cerca(bool Function((String, String, String)) uguale, int inizio) {
    for (var k = inizio; k < voci.length; k++) {
      if (uguale(voci[k])) return k;
    }
    return null;
  }

  String fase(IntervalloFatto i) {
    final nome = i.nome.trim();
    final passo = _nomeDelPasso(nome);
    bool completo((String, String, String) v) => v.$1 == nome;
    bool delPasso((String, String, String) v) => v.$2 == passo;
    final k =
        cerca(completo, da) ??
        cerca(delPasso, da) ??
        cerca(completo, 0) ??
        cerca(delPasso, 0);
    if (k == null) return '';
    da = k;
    return voci[k].$3;
  }

  return [
    for (final i in intervalli)
      if (i.fase.isNotEmpty)
        ultima = i.fase
      else if (i.recupero)
        ultima
      else
        ultima = i.nome.trim().isEmpty ? '' : fase(i),
  ];
}

/// Un tratto previsto della seduta, per l'abbinamento a tempo.
typedef _Tratto = ({
  String nome,
  bool recupero,
  int secondi, // 0 se si misura a metri
  double metri, // 0 se si misura a tempo
  bool facoltativo, // il recupero dopo l'ultima ripetizione
});

/// Corsa, bici, camminata: i tratti previsti, uno per ripetizione e uno per
/// ogni recupero, come i blocchi del player ("6 × 3 min, rec 2 min").
List<_Tratto> _trattiDelPiano(List<WorkoutStep> passi) {
  final ordinati = [...passi]..sort((a, b) => a.ordine.compareTo(b.ordine));
  final out = <_Tratto>[];
  for (final p in ordinati) {
    final min = double.tryParse(p.durataMin.replaceAll(',', '.')) ?? 0;
    final secondi = (min * 60).round();
    final metri = double.tryParse(p.distanzaM.trim()) ?? 0;
    if (secondi <= 0 && metri <= 0) continue;
    final n = (int.tryParse(p.serie.trim()) ?? 1).clamp(1, 100);
    final rec = int.tryParse(p.recuperoS.trim()) ?? 0;
    for (var k = 1; k <= n; k++) {
      out.add((
        nome: n > 1 ? '${p.descrizione.trim()} $k/$n' : p.descrizione.trim(),
        recupero: false,
        secondi: metri > 0 ? 0 : secondi,
        metri: metri,
        facoltativo: false,
      ));
      // Come nel player: anche dopo l'ultima ripetizione, se c'è un altro
      // passo; quello però può mancare (si riparte subito).
      if (rec > 0 && !(k == n && p == ordinati.last)) {
        out.add((
          nome: '',
          recupero: true,
          secondi: rec,
          metri: 0,
          facoltativo: k == n,
        ));
      }
    }
  }
  return out;
}

/// Quanto vale un giro per il tratto previsto: metri se il passo è a
/// distanza, secondi se è a tempo.
double _quanto(IntervalloFatto f, _Tratto t) =>
    t.metri > 0 ? f.metri : f.secondi.toDouble();

double _intero(_Tratto t) => t.metri > 0 ? t.metri : t.secondi.toDouble();

/// Margine: 15 secondi o il 10% a tempo, 20 metri o il 5% a distanza.
double _margine(_Tratto t) => t.metri > 0
    ? (t.metri * 0.05 < 20 ? 20 : t.metri * 0.05)
    : (t.secondi * 0.1 < 15 ? 15 : t.secondi * 0.1);

/// Corsa, bici e camminata dall'orologio (allenamento ricostruito sul Garmin):
/// ogni giro prende il nome del tratto previsto, in ordine. Un passo può
/// essere fatto di più giri (il giro automatico di 1 km spezza i passi
/// lunghi): si sommano finché non arrivano alla durata prevista e nel
/// riepilogo diventano una riga sola, col tempo previsto del passo. Un passo
/// chiuso prima (25 minuti diventati 20) finisce lì e il giro dopo passa al
/// passo seguente; il recupero dopo l'ultima ripetizione si può saltare. Se
/// un giro non torna la corsa non seguiva la seduta (giri automatici di una
/// corsa libera) e non si dà nessun nome: meglio nessuno che uno sbagliato.
/// Finire prima della seduta invece va bene.
///
/// Se i giri dicono a quale passo dell'allenamento appartengono si usa quello
/// ([_conPassiOrologio]); il conto dei tempi serve per tutti gli altri.
List<IntervalloFatto> conNomiATempo(
  List<IntervalloFatto> fatti,
  List<WorkoutStep> passi,
) {
  final previsti = _trattiDelPiano(passi);
  if (previsti.isEmpty) return fatti;
  if (_conPassiOrologio(fatti, previsti) case final l?) return l;
  final out = <IntervalloFatto>[];
  final pezzi = <IntervalloFatto>[]; // giri del tratto in corso
  var j = 0; // tratto previsto a cui si è arrivati
  var resto = _intero(previsti.first); // quanto gli manca
  // Chiude il tratto in corso: i suoi giri diventano una riga sola.
  void chiudi() {
    if (pezzi.isNotEmpty) out.add(_unisci(pezzi, previsti[j]));
    pezzi.clear();
  }

  void prossimo() {
    chiudi();
    j++;
    if (j < previsti.length) resto = _intero(previsti[j]);
  }

  for (final (k, f) in fatti.indexed) {
    while (j < previsti.length) {
      final t = previsti[j];
      if (_quanto(f, t) <= resto + _margine(t)) break; // ci sta
      // Non ci sta: il tratto era già cominciato (chiuso prima del previsto)
      // o è il recupero facoltativo? Allora si passa al prossimo.
      if (resto < _intero(t) || t.facoltativo) {
        prossimo();
      } else {
        return fatti;
      }
    }
    if (j >= previsti.length) {
      out.add(f);
      continue;
    }
    final t = previsti[j];
    pezzi.add(f);
    resto -= _quanto(f, t);
    if (resto <= _margine(t) &&
        !_continua(fatti, k + 1, t, resto, previsti.elementAtOrNull(j + 1))) {
      prossimo();
    }
  }
  if (j < previsti.length) chiudi(); // finito prima della seduta
  return out;
}

/// Scarto entro cui un passo è finito proprio dove previsto.
double _preciso(_Tratto t) => t.metri > 0 ? 20 : 15;

/// Vero se i giri da [k] in poi arrivano proprio a [quanto] del tratto [t].
bool _arrivaA(List<IntervalloFatto> fatti, int k, _Tratto t, double quanto) {
  var somma = 0.0;
  for (var i = k; i < fatti.length && somma < quanto; i++) {
    somma += _quanto(fatti[i], t);
    if ((somma - quanto).abs() <= _preciso(t)) return true;
  }
  return false;
}

/// Al tratto [t] manca poco ([resto] è nel margine): è stato chiuso un po'
/// prima o va ancora avanti? In un passo lungo il margine è di minuti (5 su
/// 50) e ci sta un giro intero: se i giri dopo arrivano proprio alla fine
/// prevista sono ancora suoi, a meno che non siano il passo [dopo].
bool _continua(
  List<IntervalloFatto> fatti,
  int k,
  _Tratto t,
  double resto,
  _Tratto? dopo,
) =>
    resto > _preciso(t) &&
    _arrivaA(fatti, k, t, resto) &&
    (dopo == null || !_arrivaA(fatti, k, dopo, _intero(dopo)));

/// L'abbinamento dai passi scritti dall'orologio: i giri di fila con lo stesso
/// passo sono un tratto solo, anche se il giro automatico li ha spezzati, e i
/// tratti seguono in ordine quelli della seduta. Null se i giri non hanno il
/// passo o se l'allenamento sull'orologio era fatto in un altro modo.
List<IntervalloFatto>? _conPassiOrologio(
  List<IntervalloFatto> fatti,
  List<_Tratto> previsti,
) {
  final gruppi = <List<IntervalloFatto>>[];
  final fuori = <IntervalloFatto>[]; // corsi dopo la fine dell'allenamento
  for (final f in fatti) {
    if (f.passo == null) {
      fuori.add(f);
    } else if (fuori.isNotEmpty) {
      return null; // un buco in mezzo: non si sa dov'era
    } else if (gruppi.isNotEmpty && gruppi.last.first.passo == f.passo) {
      gruppi.last.add(f);
    } else {
      gruppi.add([f]);
    }
  }
  if (gruppi.length < 2) return null;
  // Certi orologi non segnano i recuperi: allora conta solo l'ordine.
  final segnati = gruppi.any((g) => g.first.recupero);
  final out = <IntervalloFatto>[];
  var j = 0;
  for (final g in gruppi) {
    bool torna(_Tratto t) {
      if (segnati && g.first.recupero != t.recupero) return false;
      // Più corto va bene (chiuso col tasto), molto più lungo è un altro passo.
      final quanto = g.fold(0.0, (s, f) => s + _quanto(f, t));
      return quanto <= _intero(t) * 1.5 + _margine(t);
    }

    while (j < previsti.length &&
        previsti[j].facoltativo &&
        !torna(previsti[j])) {
      j++;
    }
    if (j >= previsti.length || !torna(previsti[j])) return null;
    out.add(_unisci(g, previsti[j]));
    j++;
  }
  return [...out, ...fuori];
}

/// I giri di un tratto (spezzato dal giro automatico di 1 km) in una riga
/// sola: tempi e metri sommati, battito e watt medi pesati sul tempo.
IntervalloFatto _unisci(List<IntervalloFatto> giri, _Tratto t) {
  var secondi = 0, fc = 0, conFc = 0, watt = 0, conWatt = 0;
  var metri = 0.0;
  for (final g in giri) {
    secondi += g.secondi;
    metri += g.metri;
    if (g.fcMedia > 0) {
      fc += g.fcMedia * g.secondi;
      conFc += g.secondi;
    }
    if (g.wattMedi > 0) {
      watt += g.wattMedi * g.secondi;
      conWatt += g.secondi;
    }
  }
  return IntervalloFatto(
    recupero: t.recupero,
    inizioS: giri.first.inizioS,
    secondi: secondi,
    metri: metri,
    fcMedia: conFc == 0 ? 0 : (fc / conFc).round(),
    wattMedi: conWatt == 0 ? 0 : (watt / conWatt).round(),
    nome: t.nome,
    previstoS: t.secondi,
  );
}

/// I nomi dei passi in programma, come li si abbina nello sport: a metri nel
/// nuoto (anche un passo in più tratti), a tempo o distanza negli altri.
List<IntervalloFatto> abbinaAlPiano(
  String sport,
  List<IntervalloFatto> fatti,
  List<WorkoutStep> passi,
) => stessoSport(sport, 'Nuoto')
    ? conNomiDelPiano(fatti, passi)
    : conNomiATempo(fatti, passi);

/// Un blocco del player com'è andato: quando è iniziato e finito, quanto è
/// durato davvero (senza le pause) e i metri fatti.
typedef TrattoApp = ({
  int blocco,
  DateTime inizio,
  DateTime fine,
  int secondi,
  double metri,
});

/// I tratti dai soli tempi dei blocchi, uno dopo l'altro: per una seduta
/// interrotta e ripresa, dove gli orari veri di prima non ci sono più.
List<TrattoApp> trattiDaTempi(Map<int, Duration> tempi, DateTime partenza) {
  var inizio = partenza;
  return [
    for (final k in tempi.keys.toList()..sort())
      () {
        final da = inizio;
        inizio = inizio.add(tempi[k]!);
        return (
          blocco: k,
          inizio: da,
          fine: inizio,
          secondi: tempi[k]!.inSeconds,
          metri: 0.0,
        );
      }(),
  ];
}

/// La media dei valori tra [da] e [a]; 0 se non ce ne sono.
int _mediaTra(List<Campione> serie, DateTime da, DateTime a) {
  var somma = 0.0;
  var n = 0;
  for (final c in serie) {
    if (c.t.isBefore(da) || !c.t.isBefore(a)) continue;
    somma += c.v;
    n++;
  }
  return n == 0 ? 0 : (somma / n).round();
}

/// Sedute registrate con l'app: ogni blocco fatto diventa un tratto, con il
/// nome, la sezione e il tempo previsto del passo, e battito e watt medi
/// presi dalle serie al secondo. Così nel riepilogo si vede anche un blocco
/// da 8 minuti chiuso dopo 2.
List<IntervalloFatto> intervalliDaTratti(
  List<Blocco> blocchi,
  List<TrattoApp> tratti, {
  List<Campione> fc = const [],
  List<Campione> potenza = const [],
  ZonePotenza? zone,
}) {
  if (tratti.isEmpty) return const [];
  final partenza = tratti.first.inizio;
  // Quante ripetizioni ha ogni passo, per "Ripetuta 2/6".
  final ripetizioni = <int, int>{};
  for (final b in blocchi) {
    if (b.tipo == TipoBlocco.lavoro) {
      ripetizioni[b.passo] = (ripetizioni[b.passo] ?? 0) + 1;
    }
  }
  return [
    for (final t in tratti)
      if (t.blocco >= 0 && t.blocco < blocchi.length && t.secondi > 0)
        () {
          final b = blocchi[t.blocco];
          final recupero = b.tipo == TipoBlocco.recupero;
          final n = ripetizioni[b.passo] ?? 1;
          return IntervalloFatto(
            recupero: recupero,
            inizioS: t.inizio.difference(partenza).inSeconds,
            secondi: t.secondi,
            // In piscina non c'è il GPS: un blocco a distanza chiuso con
            // "Fatto" vale i metri previsti, così si vede il passo.
            metri: t.metri > 0 || b.secondi != null ? t.metri : b.metri ?? 0,
            fcMedia: _mediaTra(fc, t.inizio, t.fine),
            wattMedi: _mediaTra(potenza, t.inizio, t.fine),
            previstoS: b.secondi ?? 0,
            fase: b.fase,
            wattPrevisti: zone == null
                ? null
                : rangeWatt(b.intensita, zone, recupero: recupero),
            nome: recupero
                ? ''
                : n > 1
                ? '${b.titolo} ${b.serie}/$n'
                : b.titolo,
          );
        }(),
  ];
}

/// I tratti registrati con l'app prima che si salvassero i metri dei blocchi
/// a distanza (nuoto): si riprendono dalla seduta prevista, abbinando in
/// ordine lavoro con lavoro (stesso nome) e recupero con recupero. Se un
/// tratto ha già i metri, la lista resta com'è.
List<IntervalloFatto> conMetriPrevisti(
  List<IntervalloFatto> fatti,
  List<Blocco> blocchi,
) {
  if (fatti.any((i) => i.metri > 0) || blocchi.isEmpty) return fatti;
  var k = 0;
  return [
    for (final i in fatti)
      () {
        for (var j = k; j < blocchi.length; j++) {
          final b = blocchi[j];
          final rec = b.tipo == TipoBlocco.recupero;
          if (rec != i.recupero) continue;
          if (!rec && i.nome.isNotEmpty && !i.nome.startsWith(b.titolo)) {
            continue;
          }
          k = j + 1;
          final m = b.secondi == null ? b.metri : null;
          return m == null ? i : i.copia(metri: m);
        }
        return i;
      }(),
  ];
}

/// I tratti di una seduta come si mostrano (e si mandano all'assistente):
/// quelli corretti a mano ([aMano]) valgono su tutto; quelli dell'app hanno
/// già nome e sezione; quelli dell'orologio (Garmin, via intervals.icu)
/// prendono i nomi della seduta prevista. Corsa e bici dall'orologio senza
/// struttura (un lungo, giri da 1 km) non dicono niente più dei totali: vuoto.
List<IntervalloFatto> trattiDaMostrare(
  String sport,
  List<IntervalloFatto> letti,
  List<WorkoutStep> passi, {
  List<IntervalloFatto>? aMano,
}) {
  if (aMano != null) return aMano;
  if (letti.where((i) => !i.recupero).length < 2) return const [];
  final nuoto = stessoSport(sport, 'Nuoto');
  final dallApp = letti.any((i) => i.fase.isNotEmpty);
  if (!nuoto && !dallApp && !sedutaStrutturata(passi)) return const [];
  final abbinati = dallApp ? letti : abbinaAlPiano(sport, letti, passi);
  if (nuoto) return abbinati;
  final lista = conFuoriProgrammaUniti(abbinati);
  if (!dallApp && !lista.any((i) => i.nome.isNotEmpty)) return const [];
  return lista;
}

/// Vero se la seduta in programma ha una struttura (ripetute, più passi):
/// solo allora in corsa e bici i tratti dicono qualcosa di più dei totali.
/// Un lungo, un lento o un'uscita continua sono un passo solo.
bool sedutaStrutturata(List<WorkoutStep> passi) =>
    _trattiDelPiano(passi).where((t) => !t.recupero).length >= 2;

/// Sotto questa durata un tratto in coda è solo il tempo di fermare l'orologio.
const secondiCodaBreve = 10;

/// Toglie dalla fine i tratti senza nome di pochi secondi ("4 m · 0:00"):
/// nascono tra l'ultimo giro e lo stop, e nella lista sono solo rumore.
/// Senza nessun tratto con un nome la lista resta com'è.
List<IntervalloFatto> senzaCodaBreve(List<IntervalloFatto> lista) {
  if (!lista.any((i) => i.nome.isNotEmpty)) return lista;
  var fine = lista.length;
  while (fine > 0 &&
      lista[fine - 1].nome.isEmpty &&
      lista[fine - 1].secondi < secondiCodaBreve) {
    fine--;
  }
  return fine == lista.length ? lista : lista.sublist(0, fine);
}

/// I tratti senza nome dopo l'ultimo abbinato alla seduta (i chilometri in
/// più a fine allenamento) diventano una riga sola, con le somme: tanti giri
/// da 1 km "fuori programma" non dicono niente. Se non c'è nessun nome, o
/// il tratto in più è uno solo, la lista resta com'è.
List<IntervalloFatto> conFuoriProgrammaUniti(List<IntervalloFatto> lista) {
  lista = senzaCodaBreve(lista);
  final ultimo = lista.lastIndexWhere((i) => i.nome.isNotEmpty);
  if (ultimo < 0) return lista;
  final coda = lista.sublist(ultimo + 1);
  if (coda.where((i) => !i.recupero).length < 2) return lista;
  return [
    ...lista.take(ultimo + 1),
    _unisci(coda, (
      nome: '',
      recupero: false,
      secondi: 0,
      metri: 0,
      facoltativo: false,
    )),
  ];
}

/// Nuoto: il passo medio dei soli tratti nuotati (secondi ai 100 m), senza
/// le pause a bordo vasca. Null se i metri non bastano per dirlo.
int? passoNuotatoDaTratti(List<IntervalloFatto> tratti) {
  var metri = 0.0, secondi = 0;
  for (final i in tratti) {
    if (i.recupero || i.metri <= 0 || i.secondi <= 0) continue;
    metri += i.metri;
    secondi += i.secondi;
  }
  return metri < 25 ? null : (secondi / metri * 100).round();
}

/// La velocità nel tempo (un campione al secondo) ricostruita dai tratti,
/// uno dopo l'altro: per i grafici quando i tratti sono corretti a mano e la
/// velocità dell'orologio (con i suoi errori) non vale più. Pause a zero.
List<Campione> velocitaDaTratti(List<IntervalloFatto> tratti, DateTime inizio) {
  final out = <Campione>[];
  var t = tratti.isEmpty ? 0 : tratti.first.inizioS;
  for (final i in tratti) {
    final v = i.recupero || i.metri <= 0 || i.secondi <= 0
        ? 0.0
        : i.metri / i.secondi;
    for (var k = 0; k < i.secondi; k++) {
      out.add(Campione(inizio.add(Duration(seconds: t + k)), v));
    }
    t += i.secondi;
  }
  return out;
}
