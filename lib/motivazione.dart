import 'carico.dart';
import 'models.dart';
import 'registro_forza.dart';
import 'riepilogo_condiviso.dart';
import 'l10n/lingua.dart';
import 'l10n/vocabolario.dart';

// Motivazione leggera in Oggi: settimane di fila, traguardi e record.
// Solo numeri veri dello storico: niente punti, livelli o medaglie.
// Per ogni occasione c'è un gruppo di frasi: se ne sceglie una a caso, ma
// sempre la stessa per lo stesso fatto nello stesso giorno (niente frasi che
// cambiano a ogni tocco).

enum TipoSpinta { fila, traguardo, record }

/// Una riga di incoraggiamento: il tipo decide l'icona.
class Spinta {
  final TipoSpinta tipo;
  final String testo;
  const Spinta(this.tipo, this.testo);
}

/// Numeri di allenamenti che meritano una riga.
const traguardiAllenamenti = [1, 5, 10, 25, 50, 100, 150, 200, 300, 500, 1000];

/// Settimane di fila che meritano una festa: queste, poi ogni 50 dopo le 100.
const traguardiSettimane = [5, 10, 20, 30, 40, 52, 75, 100];

/// [n] settimane di fila sono un traguardo?
bool traguardoSettimane(int n) =>
    traguardiSettimane.contains(n) || (n > 100 && n % 50 == 0);

/// Ogni quanti mesi si ricorda che un personal trainer sa fare di più.
const mesiInvitoTrainer = 3;

/// Gli allenamenti fatti negli ultimi [mesiInvitoTrainer] mesi da citare nel
/// promemoria del personal trainer; 0 = la prima volta, a chi comincia; null =
/// niente promemoria. Dopo la prima volta solo a chi si allena davvero: almeno
/// una volta a settimana in media, e anche nelle ultime due.
int? invitoTrainer({
  required Iterable<Sessione> sessioni,
  required DateTime oggi,
  required DateTime? prossimo,
}) {
  final o = soloData(oggi);
  if (prossimo != null && o.isBefore(prossimo)) return null;
  final da = DateTime(o.year, o.month - mesiInvitoTrainer, o.day);
  final recenti = [
    for (final s in sessioni)
      if (!soloData(s.data).isBefore(da)) soloData(s.data),
  ];
  final costante =
      recenti.length >= 13 &&
      recenti.any((d) => !d.isBefore(DateTime(o.year, o.month, o.day - 14)));
  if (costante) return recenti.length;
  return prossimo == null ? 0 : null;
}

/// Un traguardo o un record resta in vista per questi giorni dopo la seduta.
const _giorniInVista = 2;

/// Numero fisso per un testo (FNV-1a a 32 bit): `String.hashCode` può
/// cambiare da un avvio all'altro, questo no.
int _impronta(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return h;
}

/// Una frase del gruppo, scelta "a caso" da [chiave]: il fatto e il giorno.
/// Cambia con un fatto nuovo o il giorno dopo, non a ogni ridisegno.
String scegliFrase(List<String> gruppo, String chiave) =>
    gruppo[_impronta(chiave) % gruppo.length];

DateTime _settimanaPrima(DateTime lunedi) =>
    DateTime(lunedi.year, lunedi.month, lunedi.day - 7);

/// Settimane di fila (da lunedì a domenica) con almeno un allenamento. La
/// settimana in corso non interrompe la fila finché non è finita.
int settimaneDiFila(Iterable<Sessione> sessioni, DateTime oggi) {
  final piene = {for (final s in sessioni) lunediDi(soloData(s.data))};
  var l = lunediDi(soloData(oggi));
  if (!piene.contains(l)) l = _settimanaPrima(l);
  var n = 0;
  while (piene.contains(l)) {
    n++;
    l = _settimanaPrima(l);
  }
  return n;
}

/// Questa settimana c'è già almeno un allenamento?
bool settimanaFatta(Iterable<Sessione> sessioni, DateTime oggi) {
  final l = lunediDi(soloData(oggi));
  return sessioni.any((s) => lunediDi(soloData(s.data)) == l);
}

bool _recente(DateTime giorno, DateTime oggi) {
  final g = soloData(oggi).difference(soloData(giorno)).inDays;
  return g >= 0 && g <= _giorniInVista;
}

Sessione _ultima(List<Sessione> sessioni) =>
    sessioni.reduce((a, b) => b.data.isAfter(a.data) ? b : a);

/// Il traguardo appena toccato (es. 50 allenamenti), o null.
int? traguardoRecente(List<Sessione> sessioni, DateTime oggi) {
  if (!traguardiAllenamenti.contains(sessioni.length)) return null;
  return _recente(_ultima(sessioni).data, oggi) ? sessioni.length : null;
}

/// Gli sport con la distanza più lunga da festeggiare.
const sportDistanza = ['Corsa', 'Bici', 'Nuoto', 'Camminata'];

/// Le frasi per la distanza più lunga di uno sport, con la distanza in [d].
List<String> frasiDistanza(String sport, String d) => switch (sport) {
  'Corsa' => [
    '${l10n.tuaCorsaPiuLunga}: $d',
    l10n.msCorsa2(d),
    l10n.msCorsa3(d),
    l10n.msCorsa4(d),
  ],
  'Bici' => [
    '${l10n.tuaUscitaBiciPiu}: $d',
    l10n.msBici2(d),
    l10n.msBici3(d),
    l10n.msBici4(d),
  ],
  'Nuoto' => [
    '${l10n.tuaNuotataPiuLunga}: $d',
    l10n.msNuoto2(d),
    l10n.msNuoto3(d),
    l10n.msNuoto4(d),
  ],
  _ => [
    '${l10n.tuaCamminataPiuLunga}: $d',
    l10n.msCamminata2(d),
    l10n.msCamminata3(d),
    l10n.msCamminata4(d),
  ],
};

/// La seduta più lunga di sempre in uno sport, se è di questi giorni.
/// Servono almeno tre sedute: con una o due ogni uscita sarebbe un record.
Sessione? sedutaRecord(List<Sessione> sessioni, DateTime oggi) {
  for (final sport in sportDistanza) {
    final mie = [
      for (final s in sessioni)
        if (stessoSport(s.sport, sport) && s.distanzaKm > 0) s,
    ];
    if (mie.length < 3) continue;
    final migliore = mie.reduce((a, b) => b.distanzaKm > a.distanzaKm ? b : a);
    final pari = mie.where((s) => s.distanzaKm == migliore.distanzaKm).length;
    if (pari == 1 && _recente(migliore.data, oggi)) return migliore;
  }
  return null;
}

/// La frase per la distanza più lunga di questi giorni, o null.
String? distanzaRecord(List<Sessione> sessioni, DateTime oggi) {
  final s = sedutaRecord(sessioni, oggi);
  if (s == null) return null;
  final sport = sportDistanza.firstWhere((x) => stessoSport(s.sport, x));
  final d = fmtDistanza(sport, s.distanzaKm);
  return scegliFrase(
    frasiDistanza(sport, d),
    'km $sport ${s.distanzaKm} ${isoData(soloData(oggi))}',
  );
}

/// Il record di forza di questi giorni, "Squat 60 kg (prima 55 kg)".
String? forzaRecord(List<SerieFatta> serie, DateTime oggi) {
  final d = soloData(oggi);
  for (var g = 0; g <= _giorniInVista; g++) {
    final r = recordDelGiorno(serie, DateTime(d.year, d.month, d.day - g));
    if (r != null) return r;
  }
  return null;
}

List<String> _frasiTraguardo(int n, String sport) => n == 1
    ? [l10n.primoAllenamentoFatto, l10n.msPrimo2, l10n.msPrimo3]
    : [
        l10n.haiFattoAllenamenti(n),
        l10n.msAllenamenti2(n),
        l10n.msAllenamenti3(n),
        l10n.msAllenamentiSport(n, sport),
      ];

List<String> _frasiFila(int n) => n == 52
    ? [l10n.msFilaAnno1, l10n.msFilaAnno2]
    : [
        l10n.msFilaTraguardo1(n),
        l10n.msFilaTraguardo2(n),
        l10n.msFilaTraguardo3(n),
      ];

/// Le righe da mostrare in Oggi, dalla più importante. Vuoto se non c'è
/// niente da festeggiare: meglio il silenzio di una frase vuota.
List<Spinta> spinte({
  required List<Sessione> sessioni,
  required List<SerieFatta> serie,
  required DateTime oggi,
}) {
  final out = <Spinta>[];
  final giorno = isoData(soloData(oggi));
  final n = traguardoRecente(sessioni, oggi);
  if (n != null) {
    final sport = mostra(_ultima(sessioni).sport).toLowerCase();
    out.add(
      Spinta(
        TipoSpinta.traguardo,
        scegliFrase(_frasiTraguardo(n, sport), 'allenamenti $n $giorno'),
      ),
    );
  }
  final forza = forzaRecord(serie, oggi);
  if (forza != null) {
    out.add(
      Spinta(
        TipoSpinta.record,
        scegliFrase([
          l10n.record(forza),
          l10n.msForza2(forza),
          l10n.msForza3(forza),
          l10n.msForza4(forza),
        ], 'forza $forza $giorno'),
      ),
    );
  }
  final km = distanzaRecord(sessioni, oggi);
  if (km != null) out.add(Spinta(TipoSpinta.record, km));
  final fila = settimaneDiFila(sessioni, oggi);
  final fatta = settimanaFatta(sessioni, oggi);
  if (fatta && traguardoSettimane(fila)) {
    // La settimana che ha toccato il traguardo: festa, al posto della fila.
    out.add(
      Spinta(
        TipoSpinta.traguardo,
        scegliFrase(_frasiFila(fila), 'fila $fila $giorno'),
      ),
    );
  } else if (fila >= 2) {
    out.add(
      Spinta(
        TipoSpinta.fila,
        // Un invito, non un ordine: niente scadenze né "devi".
        fatta
            ? l10n.settimaneFilaGrande(fila)
            : l10n.settimaneFilaVai(fila, fila + 1),
      ),
    );
  }
  return out;
}
