import 'models.dart';
import 'motivazione.dart';

// I conti dei Progressi nella versione semplice: pochi numeri che il
// telefono misura da solo (quante volte, quanti km, quanto tempo) e qualche
// record. Niente carico, zone o fatica.

/// Il periodo dei totali: questo mese, quest'anno o da sempre.
enum PeriodoSemplice { mese, anno, sempre }

/// Allenamenti, km e ore di un periodo.
typedef TotaliSemplici = ({int allenamenti, double km, double ore});

/// Il primo giorno del periodo (null = da sempre).
DateTime? inizioPeriodo(PeriodoSemplice p, DateTime oggi) => switch (p) {
  PeriodoSemplice.mese => DateTime(oggi.year, oggi.month),
  PeriodoSemplice.anno => DateTime(oggi.year),
  PeriodoSemplice.sempre => null,
};

/// I totali di [sessioni] nel periodo, fino a oggi compreso.
TotaliSemplici totaliSemplici(
  Iterable<Sessione> sessioni,
  PeriodoSemplice p,
  DateTime oggi,
) {
  final da = inizioPeriodo(p, oggi);
  final fine = soloData(oggi).add(const Duration(days: 1));
  var n = 0;
  var km = 0.0;
  var minuti = 0;
  for (final s in sessioni) {
    if (da != null && s.data.isBefore(da)) continue;
    if (!s.data.isBefore(fine)) continue;
    n++;
    km += s.distanzaKm;
    minuti += s.durataMin;
  }
  return (allenamenti: n, km: km, ore: minuti / 60);
}

/// I record da mostrare: ognuno c'è solo se ci sono i dati.
class RecordSemplici {
  /// La corsa più lunga, in km.
  final double? corsaPiuLunga;

  /// Il passo medio migliore in una corsa di almeno 5 km, in secondi al km.
  final int? passoMigliore;

  /// L'allenamento più lungo, in minuti, e il suo sport.
  final (int, String)? allenamentoPiuLungo;

  /// Settimane di fila con almeno un allenamento.
  final int settimaneDiFila;

  const RecordSemplici({
    this.corsaPiuLunga,
    this.passoMigliore,
    this.allenamentoPiuLungo,
    this.settimaneDiFila = 0,
  });
}

/// Il passo al km di una corsa, se i numeri sono credibili (tra 2:30 e
/// 15:00 al km: fuori è un errore del GPS o dei dati).
int? _passo(Sessione s) {
  if (s.distanzaKm <= 0 || s.durataMin <= 0) return null;
  final p = (s.durataMin * 60 / s.distanzaKm).round();
  return p >= 150 && p <= 900 ? p : null;
}

RecordSemplici recordSemplici(List<Sessione> sessioni, DateTime oggi) {
  double? lunga;
  int? passo;
  (int, String)? piuLungo;
  for (final s in sessioni) {
    if (stessoSport(s.sport, 'Corsa') && _passo(s) != null) {
      if (lunga == null || s.distanzaKm > lunga) lunga = s.distanzaKm;
      if (s.distanzaKm >= 5) {
        final p = _passo(s)!;
        if (passo == null || p < passo) passo = p;
      }
    }
    if (s.durataMin > 0 && (piuLungo == null || s.durataMin > piuLungo.$1)) {
      piuLungo = (s.durataMin, s.sport);
    }
  }
  return RecordSemplici(
    corsaPiuLunga: lunga,
    passoMigliore: passo,
    allenamentoPiuLungo: piuLungo,
    settimaneDiFila: settimaneDiFila(sessioni, oggi),
  );
}

/// "5:31": un passo in secondi al km.
String fmtPassoKm(int secondi) =>
    '${secondi ~/ 60}:${(secondi % 60).toString().padLeft(2, '0')}';
