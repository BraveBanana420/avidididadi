import 'csv.dart';
import 'generatore_endurance.dart';
import 'l10n/lingua.dart';
import 'models.dart';
import 'scheda.dart';

// Una scheda in un file, da mandare con WhatsApp o un'altra app e aprire in
// Avidididadi su un altro telefono. È un CSV con una riga per esercizio; nelle
// prime colonne ci sono i dati della scheda, uguali in ogni riga. Non c'è
// niente di chi la manda: solo la scheda.

/// Oltre non è una scheda (arriva da un'altra app, meglio non fidarsi).
const maxByteScheda = 500 * 1024;

const _versione = '1';
const _id = 'condivisa';
const _testata = ['avidididadi', 'nome_scheda', 'sport', 'durata_giorni'];

/// Il file di [s]. Le date non ci sono: chi lo riceve parte da quando vuole,
/// per gli stessi giorni.
String csvScheda(Scheda s) => toCsv([
  [..._testata, ...schedeEserciziHeader],
  for (final r in righeEserciziSchede([s]))
    [_versione, s.nome, s.sport, '${s.durataGiorni ?? ''}', _id, ...r.skip(1)],
]);

/// "scheda-gambe-e-busto.csv": solo lettere e cifre, va bene per ogni app.
String nomeFileScheda(String nome) {
  final n = nome
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  final corto = n.length > 40 ? n.substring(0, 40) : n;
  return 'scheda${corto.isEmpty ? '' : '-$corto'}.csv';
}

/// La scheda scritta in [testo], da oggi, con un [id] nuovo: non tocca quelle
/// che ci sono già. [FormatException] se il file non è una scheda.
Scheda schedaDaCsv(String testo, {required String id, required DateTime oggi}) {
  final t = Tabella.da(testo);
  if (t == null || t.righe.isEmpty || !t.ha(['avidididadi', 'giorno'])) {
    throw FormatException(l10n.fileNonScheda);
  }
  final prima = t.righe.first;
  final sport = normSport(t.v(prima, 'sport'));
  if (sport != 'Forza' && !sportEndurance.contains(sport)) {
    throw FormatException(l10n.fileNonScheda);
  }
  final giorni =
      schedeDa(
            Tabella.da(
              toCsv([
                schedeHeader,
                [_id, '', isoData(oggi), '', '', sport],
              ]),
            ),
            t,
          ).first.giorni
          .take(14)
          .map(
            (g) => g.copyWith(
              nome: _corto(g.nome, 100),
              esercizi: [
                for (final e in g.esercizi.take(100)) _ripulito(e, sport),
              ],
            ),
          )
          .toList();
  if (giorni.every((g) => g.esercizi.isEmpty)) {
    throw FormatException(l10n.fileNonScheda);
  }
  final durata = int.tryParse(t.v(prima, 'durata_giorni'));
  final inizio = soloData(oggi);
  return Scheda(
    id: id,
    nome: _corto(t.v(prima, 'nome_scheda'), 100),
    sport: sport,
    inizio: inizio,
    fine: durata == null || durata < 1
        ? null
        : DateTime(
            inizio.year,
            inizio.month,
            inizio.day + durata.clamp(1, 730) - 1,
          ),
    giorni: giorni,
  );
}

String _corto(String t, int max) => t.length > max ? t.substring(0, max) : t;

/// Numeri fuori misura (file rovinato o scritto male) riportati a valori
/// possibili: un passo di un milione di minuti bloccherebbe l'allenamento.
EsercizioScheda _ripulito(EsercizioScheda e, String sport) {
  String entro(String testo, double max) {
    final v = double.tryParse(testo.replaceAll(',', '.'));
    return v == null || v <= 0 || v > max ? '' : testo;
  }

  final durata = entro(e.durataMin, 1440);
  final distanza = entro(e.distanzaM, 1000000);
  final resistenza = sport != 'Forza';
  return e.copyWith(
    nome: _corto(e.nome, 200),
    ripetizioni: _corto(e.ripetizioni, 40),
    note: _corto(e.note, 2000),
    recuperoS: e.recuperoS.clamp(0, 3600),
    recuperoGiriS: e.recuperoGiriS.clamp(0, 3600),
    minutiCircuito: e.minutiCircuito.clamp(0, 240),
    circuito: e.circuito.clamp(0, 100),
    kg: [
      for (final k in e.kg.take(50))
        if (k <= 1000) k,
    ],
    fase: e.contorno ? e.fase : 'principale',
    // Un passo di corsa, bici o nuoto senza misura vale 10 minuti.
    durataMin: resistenza && durata.isEmpty && distanza.isEmpty ? '10' : durata,
    distanzaM: distanza,
    intensita: _corto(e.intensita, 60),
    obiettivo2: _corto(e.obiettivo2, 60),
  );
}
