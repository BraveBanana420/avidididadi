import 'csv.dart';
import 'generatore_endurance.dart';
import 'models.dart';
import 'l10n/lingua.dart';

const feedbackHeader = [
  'data',
  'fatica',
  'completata',
  'dolore',
  'note',
  'sport',
  // Colonne aggiunte: l'attività davvero svolta e il passo della principale.
  'id_sessione',
  'passo_s',
  'esito_passo',
];

/// Feedback rapido a fine sessione, per ogni sport.
class FeedbackSessione {
  final DateTime data;
  final String sport; // le righe vecchie, senza sport, sono di forza
  final int fatica; // 1-10
  final bool completata; // tutte le serie fatte
  final bool dolore; // dolore o fastidio
  final String note;
  final String idSessione; // l'attività svolta (es. hc-…), vuoto se non c'è
  final int passoS; // passo della principale (s/100 m nel nuoto), 0 = non detto
  final String esitoPasso; // tenuto, lento, molto_lento o vuoto
  const FeedbackSessione({
    required this.data,
    required this.fatica,
    this.sport = 'Forza',
    this.completata = true,
    this.dolore = false,
    this.note = '',
    this.idSessione = '',
    this.passoS = 0,
    this.esitoPasso = '',
  });

  List<String> toRow() => [
    isoData(data),
    '$fatica',
    completata ? 'si' : 'no',
    dolore ? 'si' : 'no',
    note,
    sport,
    idSessione,
    passoS > 0 ? '$passoS' : '',
    esitoPasso,
  ];

  bool di(DateTime giorno, String s) =>
      data == soloData(giorno) && stessoSport(sport, s);

  static FeedbackSessione? da(Tabella t, List<String> r) {
    final d = parseData(t.v(r, 'data'));
    final f = numero(t.v(r, 'fatica')).round();
    if (d == null || f < 1 || f > 10) return null;
    return FeedbackSessione(
      data: d,
      fatica: f,
      sport: t.v(r, 'sport').isEmpty ? 'Forza' : normSport(t.v(r, 'sport')),
      completata: t.v(r, 'completata') != 'no',
      dolore: t.v(r, 'dolore') == 'si',
      note: t.v(r, 'note'),
      idSessione: t.v(r, 'id_sessione'),
      passoS: int.tryParse(t.v(r, 'passo_s')) ?? 0,
      esitoPasso: t.v(r, 'esito_passo'),
    );
  }
}

/// Com'è andata rispetto alla fatica prevista dall'obiettivo.
enum Esito { facile, giusto, duro }

Esito esito(FeedbackSessione f, int fatica) {
  if (!f.completata || f.dolore || f.fatica >= fatica + 2) return Esito.duro;
  if (f.fatica <= fatica - 2) return Esito.facile;
  return Esito.giusto;
}

/// Giorni minimi tra un livello e quello dopo.
const _giorniLivello = 28;

/// Dopo un dolore o una seduta non finita, per due settimane non si sale.
const _giorniProblema = 14;

/// Da quando si contano i giorni per salire di livello. I profili vecchi non
/// hanno la data del [cambio]: vale il primo feedback di forza, altrimenti si
/// potrebbe salire già alla terza seduta.
DateTime? partenzaLivello(DateTime? cambio, List<FeedbackSessione> storico) {
  if (cambio != null || storico.isEmpty) return cambio;
  final primo = storico
      .map((f) => f.data)
      .reduce((a, b) => b.isBefore(a) ? b : a);
  // Il giorno prima: così conta anche quel feedback.
  return DateTime(primo.year, primo.month, primo.day - 1);
}

const _ordineLivelli = ['principiante', 'intermedio', 'avanzato'];

/// Quanto si spostano i carichi rispetto al piano di partenza: da -3 a +5 passi.
const regolazioneMin = -3, regolazioneMax = 5;

/// Nuova regolazione dopo l'ultimo feedback di [storico] (in ordine di data).
/// [dalCambio]: solo i feedback dopo l'ultimo cambio di livello contano per il livello.
/// [alMassimo]: le ripetizioni fatte dicono che gli esercizi sono ormai facili
/// (`sempreAlMassimo`), anche se i voti sono nella norma.
({int regolazione, String livello, String messaggio}) regola({
  required List<FeedbackSessione> storico,
  required int faticaObiettivo,
  required int regolazione,
  required String livello,
  DateTime? dalCambio,
  bool alMassimo = false,
}) {
  final ultimo = storico.last;
  final e = esito(ultimo, faticaObiettivo);
  var r = regolazione;
  var l = livello;
  final msg = <String>[];
  switch (e) {
    case Esito.facile:
      r++;
      msg.add(l10n.beneDallaProssimaSessione);
    case Esito.duro:
      r--;
      msg.add(
        ultimo.dolore
            ? l10n.haiSegnalatoDoloreAlleggerisco
            : l10n.alleggeriscoPoProssimeSessioni,
      );
    case Esito.giusto:
      // Una giornata storta non pesa per sempre: due sedute giuste di fila
      // recuperano un passo perso.
      if (r < 0 &&
          storico.length >= 2 &&
          esito(storico[storico.length - 2], faticaObiettivo) == Esito.giusto) {
        r++;
      }
      msg.add(l10n.caricoGiustoSiContinua);
  }

  // Tre sessioni di fila nello stesso verso cambiano il livello.
  final recenti = storico
      .where((f) => dalCambio == null || f.data.isAfter(dalCambio))
      .toList();
  if (recenti.length >= 3) {
    final ultimi = recenti
        .sublist(recenti.length - 3)
        .map((f) => esito(f, faticaObiettivo));
    final i = _ordineLivelli.indexOf(l);
    bool negliUltimi(
      int giorni,
      bool Function(FeedbackSessione) cosa,
    ) => storico.any(
      (f) =>
          cosa(f) &&
          // Arrotondato: con l'ora legale un giorno può avere un'ora in meno.
          (ultimo.data.difference(f.data).inHours / 24).round() < giorni,
    );
    final pronto =
        ultimi.every((x) => x == Esito.facile) ||
        // Chi fatica o si fa male non sale, anche se le ripetizioni ci sono.
        (alMassimo &&
            !negliUltimi(
              _giorniLivello,
              (f) => esito(f, faticaObiettivo) == Esito.duro,
            ));
    if (pronto &&
        !negliUltimi(_giorniProblema, (f) => f.dolore || !f.completata) &&
        i >= 0 &&
        i < _ordineLivelli.length - 1 &&
        // Un livello al mese al massimo: chi vota sempre "facile" non diventa
        // avanzato in tre settimane.
        (dalCambio == null ||
            ultimo.data.difference(dalCambio).inDays >= _giorniLivello)) {
      l = _ordineLivelli[i + 1];
      r = 0;
      msg.add(l10n.tiAlleniMeglioQuanto(l));
    } else if (ultimi.every((x) => x == Esito.duro) && i > 0) {
      l = _ordineLivelli[i - 1];
      r = 0;
      msg.add(l10n.passoAlLivelloPiu(l));
    }
  }
  return (
    regolazione: r.clamp(regolazioneMin, regolazioneMax).toInt(),
    livello: l,
    messaggio: msg.join(' '),
  );
}

/// Fatica attesa per un tipo di seduta di corsa, nuoto o bici.
int faticaPrevista(String tipo) {
  final t = tipo.toLowerCase();
  if (t.contains('test') || t.contains('ftp')) return 9; // test al massimo
  if (t.contains('ripetute')) return 8;
  if (t.contains('fartlek') ||
      t.contains('tempo') ||
      t.contains('soglia') ||
      t.contains('intervalli') ||
      t.contains('ritmo gara')) {
    return 7;
  }
  return 4; // lento, lungo, tecnica, uscita, allunghi
}

/// Volume di corsa, nuoto e bici: da -3 a +3 passi del 5%.
const regolazioneEnduranceMin = -3, regolazioneEnduranceMax = 3;

/// Nuova regolazione di uno sport di resistenza dopo un feedback.
({int regolazione, String messaggio}) regolaEndurance(
  FeedbackSessione f,
  String tipo,
  int regolazione, {
  String modo = progressioneAuto,
}) {
  final e = esito(f, faticaPrevista(tipo));
  final r = switch (e) {
    Esito.facile => regolazione + 1,
    Esito.duro => regolazione - 1,
    Esito.giusto => regolazione,
  }.clamp(regolazioneEnduranceMin, regolazioneEnduranceMax).toInt();
  final sport = f.sport.toLowerCase();
  // Cambia la durata o l'intensità, secondo il modo scelto per lo sport.
  final suIntensita =
      dividiProgressione(r, modo).$2 !=
      dividiProgressione(regolazione, modo).$2;
  final messaggio = switch (e) {
    _ when f.dolore => l10n.haiSegnalatoDoloreAlleggerisco2(sport),
    Esito.facile when r == regolazione => l10n.beneSeduteSonoGia(sport),
    Esito.facile when suIntensita => l10n.beneAumentoPoIntensita(sport),
    Esito.facile => l10n.beneAllungoPoProssime(sport),
    Esito.duro when suIntensita => l10n.rendoPoMenoIntense(sport),
    Esito.duro => l10n.accorcioPoProssimeSedute(sport),
    Esito.giusto => l10n.faticaGiustaSiContinua,
  };
  return (regolazione: r, messaggio: messaggio);
}
