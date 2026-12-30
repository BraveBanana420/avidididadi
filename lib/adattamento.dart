import 'dart:math' as math;

import 'feedback.dart';
import 'models.dart';
import 'l10n/lingua.dart';

/// Adattamento delle sedute di corsa, nuoto e bici ai feedback: com'è andata
/// davvero (fatica rispetto all'attesa, passo rispetto al target) decide il
/// volume e l'intensità delle sedute future. La progressione parte da qui.

/// Una seduta in programma rispetto a quello che è stato fatto quel giorno.
enum StatoSeduta { svolta, sostituita, nonSvolta }

/// Oltre questa differenza di durata o distanza l'attività fatta non è la
/// seduta in programma, ma un'altra al suo posto.
const scartoSostituita = 0.4;

/// Vero se il tipo (o il nome di un passo) è un lungo. "Allunghi" contiene
/// "lung", ma non è un lungo.
bool tipoLungo(String tipo) {
  final t = tipo.toLowerCase();
  return t.contains('lung') && !t.contains('allungh');
}

/// [lungo]: la seduta in programma è un lungo, e allora farlo più lungo del
/// previsto è sempre il lungo (conta solo se è stato molto più corto).
StatoSeduta statoSeduta({
  required PianoRiga previsto,
  required List<Sessione> fatte,
  int metriPrevisti = 0,
  bool lungo = false,
}) {
  final stesse = fatte
      .where(
        (s) => s.data == previsto.data && stessoSport(s.sport, previsto.sport),
      )
      .toList();
  if (stesse.isEmpty) return StatoSeduta.nonSvolta;
  final s = stesse.first;
  bool diversa(double fatto, double atteso) =>
      atteso > 0 &&
      fatto > 0 &&
      (lungo ? atteso - fatto : (fatto - atteso).abs()) / atteso >
          scartoSostituita;
  if (diversa(s.durataMin.toDouble(), previsto.durataMin.toDouble()) ||
      diversa(s.distanzaKm * 1000, metriPrevisti.toDouble())) {
    return StatoSeduta.sostituita;
  }
  return StatoSeduta.svolta;
}

const _tipiNoti = [
  'test',
  'ftp',
  'lento',
  'lungo',
  'fartlek',
  'tempo',
  'ripetute',
  'ritmo gara',
  'allunghi',
  'tecnica',
  'soglia',
  'intervalli',
];

/// Fatica attesa (1-10) per quello che è stato fatto davvero: il tipo
/// dell'attività se si conosce, altrimenti quello in programma se è stato
/// fatto quello, altrimenti una seduta aerobica.
int faticaAttesa({
  Sessione? attivita,
  PianoRiga? previsto,
  StatoSeduta stato = StatoSeduta.svolta,
}) {
  final reale = (attivita?.tipo ?? '').toLowerCase();
  if (_tipiNoti.any(reale.contains)) return faticaPrevista(reale);
  if (stato == StatoSeduta.svolta && previsto != null) {
    return faticaPrevista(previsto.tipo);
  }
  return 4;
}

/// Risposte rapide sul passo della parte principale.
const esitiPasso = {'tenuto': 0.0, 'lento': 0.07, 'molto_lento': 0.15};

Map<String, String> get nomiEsitiPasso => {
  'tenuto': l10n.tenuto,
  'lento': l10n.poPiuLento,
  'molto_lento': l10n.moltoPiuLento,
};

/// Di quanto il passo eseguito è stato più lento del target (+0,10 = 10%).
/// Null se non si sa.
double? scartoPasso(FeedbackSessione f, int? target) {
  if (f.passoS > 0 && target != null && target > 0) {
    return f.passoS / target - 1;
  }
  return esitiPasso[f.esitoPasso];
}

enum EsitoSeduta { pesante, ok, facile }

/// Pesante: fatica di 2 o più sopra l'attesa, passo oltre il 5% più lento,
/// non completata o dolore. Facile: fatica di 2 o più sotto e target tenuto.
EsitoSeduta valutaSeduta({
  required FeedbackSessione f,
  required int atteso,
  double? scarto,
}) {
  if (!f.completata ||
      f.dolore ||
      f.fatica >= atteso + 2 ||
      (scarto != null && scarto > 0.05)) {
    return EsitoSeduta.pesante;
  }
  if (f.fatica <= atteso - 2 && (scarto == null || scarto <= 0.0)) {
    return EsitoSeduta.facile;
  }
  return EsitoSeduta.ok;
}

/// Il risultato degli esiti di uno sport: moltiplicatore del volume, passi di
/// intensità e, dopo due sedute pesanti di fila, settimana di scarico.
class Adattamento {
  final double volume;
  final int intensita;
  final DateTime? scaricoFino;
  const Adattamento({this.volume = 1, this.intensita = 0, this.scaricoFino});
}

const volumeMin = 0.6, volumeMax = 1.4;

/// Applica gli esiti in ordine di data. Pesante: volume -12,5% e intensità
/// non sopra lo zero. Nella norma: una sola variabile alla volta (+5% volume
/// oppure un passo di intensità, alternati in automatico). Facile: +7,5% o un
/// passo di intensità. [modo]: 'durata', 'intensita' o 'auto'.
Adattamento adatta(
  List<(DateTime, EsitoSeduta)> esiti, {
  String modo = 'auto',
}) {
  var volume = 1.0;
  var k = 0;
  var prossimaVolume = true;
  var pesantiDiFila = 0;
  DateTime? scarico;
  final ordinati = [...esiti]..sort((a, b) => a.$1.compareTo(b.$1));
  for (final (data, e) in ordinati) {
    final suVolume = switch (modo) {
      'durata' => true,
      'intensita' => false,
      _ => prossimaVolume,
    };
    switch (e) {
      case EsitoSeduta.pesante:
        volume *= 0.875;
        k = math.min(k, 0);
        pesantiDiFila++;
        if (pesantiDiFila >= 2) {
          scarico = soloData(data).add(const Duration(days: 7));
          pesantiDiFila = 0;
        }
      case EsitoSeduta.ok:
        if (suVolume) {
          volume *= 1.05;
        } else {
          k++;
        }
        prossimaVolume = !suVolume;
        pesantiDiFila = 0;
      case EsitoSeduta.facile:
        if (suVolume) {
          volume *= 1.075;
        } else {
          k++;
        }
        prossimaVolume = !suVolume;
        pesantiDiFila = 0;
    }
    volume = volume.clamp(volumeMin, volumeMax).toDouble();
    k = k.clamp(-3, 2);
  }
  return Adattamento(volume: volume, intensita: k, scaricoFino: scarico);
}

/// Passo target di una seduta di nuoto (secondi per 100 m) dai suoi step:
/// "passo 1:58/100 m" nella parte principale.
int? passoTargetDi(List<WorkoutStep> passi) {
  for (final p in passi.where((p) => p.fase == 'principale')) {
    final m = RegExp(r'(\d{1,2}):(\d{2})\s*/100').firstMatch(p.intensita);
    if (m != null) return int.parse(m[1]!) * 60 + int.parse(m[2]!);
  }
  return null;
}

/// Secondi di recupero previsti in una seduta (serie × recupero).
int recuperoPrevisto(List<WorkoutStep> passi) => passi.fold(0, (t, p) {
  final r = int.tryParse(p.recuperoS.trim()) ?? 0;
  final n = int.tryParse(p.serie.trim()) ?? 1;
  return t + r * math.max(1, n);
});

/// Un passo di nuoto credibile, in secondi per 100 m.
bool passoCredibile(num s) => s >= 60 && s <= 300;

/// Passo eseguito nella parte principale di una nuotata, in secondi per
/// 100 m: quello scritto nel feedback, oppure il target corretto dalla
/// risposta rapida, oppure una stima dal tempo in acqua (tolti i recuperi
/// previsti). Null se non si può dire.
int? passoEseguito({
  required Sessione s,
  FeedbackSessione? f,
  int? target,
  int recuperoS = 0,
}) {
  if (f != null && f.passoS > 0 && passoCredibile(f.passoS)) return f.passoS;
  final scarto = f == null ? null : esitiPasso[f.esitoPasso];
  if (scarto != null && target != null) {
    final v = (target * (1 + scarto)).round();
    if (passoCredibile(v)) return v;
  }
  final metri = s.distanzaKm * 1000;
  if (metri < 300 || s.durataMin <= 0) return null;
  final secondi = s.durataMin * 60 - recuperoS;
  // Senza recuperi noti si toglie il 15%, le pause tipiche in piscina.
  final inMovimento = recuperoS > 0 ? secondi : s.durataMin * 60 * 0.85;
  final v = (inMovimento / (metri / 100)).round();
  return passoCredibile(v) ? v : null;
}

double _mediana(List<int> v) {
  final s = [...v]..sort();
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m].toDouble() : (s[m - 1] + s[m]) / 2;
}

/// Passo di riferimento: mediana delle ultime 3 nuotate con un passo noto.
int? passoRiferimento(List<int> ultimiPassi) {
  final v = ultimiPassi.take(3).toList();
  return v.isEmpty ? null : _mediana(v).round();
}

/// Il target non è mai più veloce del 3% rispetto al riferimento.
int targetNuoto(int riferimento, {required bool soglia, int k = 0}) {
  final minimo = riferimento * 0.97;
  final base = soglia ? 0.97 : 1.0;
  final v = riferimento * (base - 0.01 * k);
  return math.max(minimo, v).round();
}

// ---------------------------------------------------------------------------
// Riepilogo delle modifiche davvero applicate a una seduta

final _metriNome = RegExp(r'(\d+)\s*m$');
final _passoTesto = RegExp(r'\d{1,2}:\d{2}/100 m');

String _quantita(WorkoutStep p) {
  final q = p.distanzaM.isNotEmpty
      ? '${p.distanzaM} m'
      : p.durataMin.isNotEmpty
      ? '${p.durataMin} min'
      : '';
  return p.serie.isNotEmpty && q.isNotEmpty ? '${p.serie}×$q' : q;
}

/// Le differenze tra la stessa seduta prima e dopo il ricalcolo, in parole:
/// "principale 3×200 m invece di 4×200 m", "passo 2:45/100 m invece di 1:58/100 m".
List<String> cambiSeduta(List<WorkoutStep> prima, List<WorkoutStep> dopo) {
  final out = <String>[];
  WorkoutStep? principale(List<WorkoutStep> l) =>
      l.where((p) => p.fase == 'principale').firstOrNull;
  final a = principale(prima), b = principale(dopo);
  // Gli ultimi minuti più svelti di una seduta continua.
  int finale(List<WorkoutStep> l) =>
      int.tryParse(
        l.where((p) => p.fase == 'principale').skip(1).firstOrNull?.durataMin ??
            '',
      ) ??
      0;
  final conFinale = finale(prima) > 0 || finale(dopo) > 0;
  final durataCambia =
      prima.isNotEmpty &&
      dopo.isNotEmpty &&
      dopo.first.durataTot > 0 &&
      prima.first.durataTot != dopo.first.durataTot;
  if (a != null && b != null) {
    // Per una seduta continua bastano la durata e il finale: "40 minuti invece
    // di 45" sembrerebbe un passo indietro, quando i 5 che mancano sono svelti.
    final continua = a.serie.isEmpty && b.serie.isEmpty;
    if (conFinale) {
      if (finale(prima) != finale(dopo)) {
        out.add(
          finale(dopo) == 0
              ? l10n.senzaFinaleSvelto
              : l10n.finaleSvelto(finale(dopo)),
        );
      }
    } else if (_quantita(a) != _quantita(b) && !(continua && durataCambia)) {
      out.add(l10n.principaleInvece(_quantita(b), _quantita(a)));
    }
    final pa = _passoTesto.firstMatch(a.intensita)?[0];
    final pb = _passoTesto.firstMatch(b.intensita)?[0];
    if (pa != null && pb != null && pa != pb) {
      out.add(l10n.passoInvece(pb, pa));
    } else if (pa == null &&
        a.intensita != b.intensita &&
        b.intensita.isNotEmpty) {
      out.add(l10n.intensitaInvece(b.intensita, a.intensita));
    }
  }
  if (prima.isNotEmpty && dopo.isNotEmpty) {
    final ma = _metriNome.firstMatch(prima.first.nome)?[1];
    final mb = _metriNome.firstMatch(dopo.first.nome)?[1];
    if (ma != null && mb != null && ma != mb) {
      out.add(l10n.totaleMInveceM(mb, ma));
    } else if (ma == null &&
        prima.first.durataTot != dopo.first.durataTot &&
        dopo.first.durataTot > 0) {
      out.add(
        l10n.durataMinInvece(dopo.first.durataTot, prima.first.durataTot),
      );
    }
  }
  return out;
}

/// La frase sull'esito del feedback, dai numeri veri.
String fraseEsito({
  required EsitoSeduta esito,
  required int fatica,
  required int atteso,
  double? scarto,
  bool scarico = false,
  bool dolore = false,
  bool completata = true,
  required String sport,
}) {
  final s = sport.toLowerCase();
  final parti = <String>[
    switch (esito) {
      // Il motivo vero: la fatica può anche essere stata quella attesa.
      EsitoSeduta.pesante when dolore => l10n.doloreAlleggerisco(s),
      EsitoSeduta.pesante when !completata && fatica < atteso + 2 =>
        l10n.nonCompletataAlleggerisco(s),
      EsitoSeduta.pesante =>
        scarto != null && scarto > 0.05
            ? l10n.passoPiuLentoTarget(
                (scarto * 100).round(),
                fatica,
                atteso,
                s,
              )
            : l10n.faticaSopraAttesaAlleggerisco(fatica, atteso, s),
      EsitoSeduta.ok => l10n.faticaLineaAttesaProgressione(fatica, atteso),
      EsitoSeduta.facile => l10n.faticaSottoAttesaPiccola(fatica, atteso),
    },
    if (scarico) l10n.dueSedutePesantiFila(s),
  ];
  return parti.join(' ');
}

/// Cosa cambia nelle prossime sedute, in parole: la prima, e se resta com'è
/// anche la prima dopo che cambia davvero. Ogni seduta è (giorno, passi prima,
/// passi dopo il ricalcolo), in ordine di data.
String cambiProssime(
  List<(DateTime, List<WorkoutStep>, List<WorkoutStep>)> sedute, {
  bool facile = false,
}) {
  String giorno(DateTime d) =>
      '${giorniSettimana[d.weekday - 1].toLowerCase()} ${d.day}/${d.month}';
  final (data, prima, dopo) = sedute.first;
  final cambi = cambiSeduta(prima, dopo);
  if (cambi.isNotEmpty) {
    return l10n.prossimaSeduta(giorno(data), cambi.join(', '));
  }
  final ferma = l10n.prossimaSeduta(giorno(data), l10n.restaUguale);
  for (final (d, a, b) in sedute.skip(1)) {
    // Più in là di due settimane cambierà ancora: non serve dirlo adesso.
    if (d.difference(data).inDays > 14) break;
    final c = cambiSeduta(a, b);
    if (c.isNotEmpty) {
      return '$ferma ${l10n.poiCambia(giorno(d), c.join(', '))}';
    }
  }
  // È andata facile ma non cambia niente: per questa settimana basta così.
  return facile ? '$ferma ${l10n.giaCresciuto}' : ferma;
}

/// Gli esercizi di [oggi] che la prossima volta avranno numeri diversi, in
/// parole: al massimo due, con il giorno.
String cambiForza(
  List<WorkoutStep> oggi,
  List<(DateTime, List<WorkoutStep>)> prossime,
) {
  final out = <String>[];
  for (final a in oggi.where((p) => p.fase == 'principale')) {
    if (a.esercizio.isEmpty || out.length == 2) continue;
    for (final (d, passi) in prossime) {
      final b = passi
          // Lo stesso esercizio può esserci anche nel riscaldamento.
          .where((p) => p.fase == 'principale' && p.esercizio == a.esercizio)
          .firstOrNull;
      if (b == null) continue;
      if (b.ripetizioni != a.ripetizioni) {
        out.add(
          l10n.prossimaVoltaEsercizio(
            a.descrizione,
            '${giorniSettimana[d.weekday - 1].toLowerCase()} ${d.day}/${d.month}',
            b.ripetizioni,
            a.ripetizioni,
          ),
        );
      }
      break;
    }
  }
  return out.join('\n');
}

/// Metri previsti in una seduta (serie × distanza).
double metriDi(List<WorkoutStep> passi) => passi.fold(0.0, (t, p) {
  final m = double.tryParse(p.distanzaM.trim()) ?? 0;
  final n = int.tryParse(p.serie.trim()) ?? 1;
  return t + m * math.max(1, n);
});
