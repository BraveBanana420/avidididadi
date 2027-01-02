import 'dart:convert';

import 'carico.dart';
import 'csv.dart';
import 'feedback.dart';
import 'intervalli.dart';
import 'allenamento_agente.dart';
import 'allenamento_arrampicata.dart';
import 'brick_agente.dart';
import 'circuito_agente.dart';
import 'esercizi.dart';
import 'forza_agente.dart';
import 'modifica_sessione.dart';
import 'models.dart';
import 'obiettivo.dart';
import 'recupero.dart';
import 'test_soglia.dart';
import 'l10n/lingua.dart';

/// Assistente facoltativo: un modello linguistico scelto dall'utente (Claude,
/// GPT, Gemini o Ollama sul proprio PC) legge un riassunto degli allenamenti
/// e può proporre modifiche al piano, che si applicano solo dopo l'approvazione.

enum Fornitore { claude, openai, gemini, ollama }

Map<Fornitore, String> get nomiFornitori => {
  Fornitore.claude: 'Claude (Anthropic)',
  Fornitore.openai: 'GPT (OpenAI)',
  Fornitore.gemini: 'Gemini (Google)',
  Fornitore.ollama: l10n.ollamaSulTuoPc,
};

const modelliPredefiniti = {
  Fornitore.claude: 'claude-sonnet-5-5',
  Fornitore.openai: 'gpt-5-mini',
  Fornitore.gemini: 'gemini-2.5-flash',
  Fornitore.ollama: 'llama3.1',
};

Map<Fornitore, String> get descrizioniFornitori => {
  Fornitore.claude: l10n.serveChiaveApiConsole,
  Fornitore.openai: l10n.serveChiaveApiPlatform,
  Fornitore.gemini: l10n.serveChiaveApiAistudio,
  Fornitore.ollama: l10n.gratisPrivatoModelloGira,
};

bool serveChiave(Fornitore f) => f != Fornitore.ollama;

enum StatoConnessione { daVerificare, inVerifica, connesso, errore }

const configAssistenteHeader = ['chiave', 'valore'];

/// Impostazioni dell'assistente (la chiave API no: sta nell'archivio sicuro).
class ConfigAssistente {
  Fornitore fornitore = Fornitore.gemini;
  Map<Fornitore, String> modelli = {};
  String urlOllama = 'http://192.168.1.10:11434';
  Set<Fornitore> consensi = {}; // fornitori a cui l'utente ha detto sì
  bool datiPersonali = false; // età, sesso, peso nel riassunto
  // Assistente nell'app dell'utente (Claude, ChatGPT…), senza chiave API.
  bool esterno = false;
  String appEsterna = '';
  String codiceEsterno = ''; // lega le risposte a questo telefono
  DateTime? ultimoInvioEsterno;

  String get modello => (modelli[fornitore] ?? '').isEmpty
      ? modelliPredefiniti[fornitore]!
      : modelli[fornitore]!;

  bool get consenso => consensi.contains(fornitore);

  List<List<String>> toRows() => [
    ['fornitore', fornitore.name],
    for (final e in modelli.entries) ['modello_${e.key.name}', e.value],
    ['url_ollama', urlOllama],
    ['consensi', consensi.map((f) => f.name).join(',')],
    ['dati_personali', datiPersonali ? 'si' : 'no'],
    ['esterno', esterno ? 'si' : ''],
    ['app_esterna', appEsterna],
    ['codice_esterno', codiceEsterno],
    ['ultimo_invio_esterno', ultimoInvioEsterno?.toIso8601String() ?? ''],
  ];

  static ConfigAssistente da(Tabella? t) {
    final c = ConfigAssistente();
    if (t == null) return c;
    final m = {for (final r in t.righe) t.v(r, 'chiave'): t.v(r, 'valore')};
    Fornitore? perNome(String n) =>
        Fornitore.values.where((f) => f.name == n).firstOrNull;
    c.fornitore = perNome(m['fornitore'] ?? '') ?? c.fornitore;
    for (final f in Fornitore.values) {
      final v = m['modello_${f.name}'] ?? '';
      if (v.isNotEmpty) c.modelli[f] = v;
    }
    if ((m['url_ollama'] ?? '').isNotEmpty) c.urlOllama = m['url_ollama']!;
    c.consensi = {
      for (final n in (m['consensi'] ?? '').split(',')) ?perNome(n.trim()),
    };
    c.datiPersonali = m['dati_personali'] == 'si';
    c.appEsterna = m['app_esterna'] ?? '';
    c.codiceEsterno = m['codice_esterno'] ?? '';
    // Collegato solo se c'è anche il codice.
    c.esterno = m['esterno'] == 'si' && c.codiceEsterno.isNotEmpty;
    c.ultimoInvioEsterno = DateTime.tryParse(m['ultimo_invio_esterno'] ?? '');
    return c;
  }
}

class MessaggioChat {
  final bool utente;
  final String testo;
  // Solo nelle risposte dell'assistente: quello che propone.
  final List<Modifica>? proposta;
  final PianoAgente? piano;
  final List<AllenamentoAgente>? allenamenti;
  final List<PropostaArrampicata>? arrampicata;
  final PropostaForza? forza;
  final List<PropostaBrick>? brick;
  final List<PropostaCircuito>? circuiti;
  final String motivo;
  final String? errore; // la proposta c'era ma non si legge
  bool applicata = false;
  MessaggioChat(
    this.utente,
    this.testo, {
    this.proposta,
    this.piano,
    this.allenamenti,
    this.arrampicata,
    this.forza,
    this.brick,
    this.circuiti,
    this.motivo = '',
    this.errore,
  });
}

// ---------------------------------------------------------------------------
// Riassunto dei dati inviati

String _gg(DateTime d) =>
    '${isoData(d)} ${giorniSettimana[d.weekday - 1].substring(0, 3).toLowerCase()}';

/// Riassunto compatto dei dati di allenamento da inviare al modello. Niente
/// nome, foto o identificativi; età, sesso e peso solo se [personali] non è null.
String contestoAllenamento({
  required DateTime oggi,
  String? personali,
  Obiettivo? gara,
  required Zone zone,
  int? ftp,
  int? passoCritico,
  required List<Sessione> sessioni,
  required List<PianoRiga> piano,
  required List<FeedbackSessione> feedback,
  required List<GiornoRecupero> recupero,
  Set<String> sportGenerati = const {},
  Set<String> attivita = const {},
  Map<String, List<IntervalloFatto>> blocchi = const {},
  List<PotenzaMigliore> potenze = const [],
  List<SedutaNuoto> nuotate = const [],
  List<String> forza = const [],
  List<String> brick = const [],
  List<String> circuiti = const [],
}) {
  final o = soloData(oggi);
  final b = StringBuffer()..writeln('Oggi: ${_gg(o)}');
  if (personali != null && personali.isNotEmpty) {
    b.writeln('Atleta: $personali');
  }
  if (gara == null) {
    b.writeln('Gara obiettivo: nessuna');
  } else {
    b.writeln(
      'Gara obiettivo: ${gara.nome} il ${isoData(gara.data)} '
      '(tra ${gara.settimaneMancanti(o)} settimane, fase ${nomiFasi[gara.fase(o)]})',
    );
  }
  b.writeln(
    'FC max ${zone.fcMax}${zone.fcMaxStimata ? ' (stimata)' : ''}'
    '${zone.fcRiposo > 0 ? ', FC a riposo ${zone.fcRiposo}' : ''}. Zone: '
    '${[for (var z = 1; z <= 5; z++) 'Z$z ${zone.zona(z).$1}-${zone.zona(z).$2}'].join(', ')}',
  );
  if (ftp != null) {
    b.writeln('FTP bici: $ftp W (zone di potenza di Coggan in % dell\'FTP)');
  }
  if (passoCritico != null) {
    b.writeln('Passo critico nuoto: ${fmtPasso100(passoCritico)}');
  }
  if (attivita.isNotEmpty) {
    b.writeln(
      'Attività scelte dall\'atleta: ${attivita.join(', ')}. Proponi solo '
      'queste, salvo che chieda altro.',
    );
  }
  if (sportGenerati.isNotEmpty) {
    b.writeln('Sedute generate dall\'app: ${sportGenerati.join(', ')}, Forza');
  }

  int? rpe(Sessione s) {
    for (final f in feedback) {
      if (f.di(s.data, s.sport)) return f.fatica;
    }
    return null;
  }

  final perGiorno = caricoPerGiorno(sessioni, zone, rpeDi: rpe);
  final acwr = rapportoAcutoCronico(perGiorno, o);
  if (acwr != null) {
    b.writeln(
      'Carico ultimi 7 giorni / media 4 settimane: ${acwr.toStringAsFixed(2)} '
      '(${descrizioniCarico[statoCarico(acwr)]})',
    );
  }

  final recenti =
      sessioni
          .where((s) => !s.data.isAfter(o) && o.difference(s.data).inDays < 28)
          .toList()
        ..sort((a, b) => a.data.compareTo(b.data));
  b.writeln('\nSessioni svolte (ultime 4 settimane):');
  if (recenti.isEmpty) b.writeln('- nessuna');
  for (final s in recenti.skip(recenti.length > 40 ? recenti.length - 40 : 0)) {
    final f = feedback.where((x) => x.di(s.data, s.sport)).firstOrNull;
    final n = nuotate.where((x) => x.idSessione == s.id).firstOrNull;
    b.writeln(
      [
        '- ${_gg(s.data)} ${s.sport}',
        if (s.tipo.isNotEmpty) s.tipo,
        '${s.durataMin} min',
        if (s.distanzaKm > 0) '${fmtNum(s.distanzaKm)} km',
        if (s.fcMedia > 0) 'FC media ${s.fcMedia}',
        if (s.fcMax > 0) 'FC max ${s.fcMax}',
        if (s.potenzaMedia > 0) '${s.potenzaMedia} W medi',
        // Corsa e camminata in passi al minuto, come nell'app: l'orologio ne
        // conta uno su due.
        if (siCammina(s.sport))
          ?_passiAlMinuto(s)
        else if (s.cadenzaMedia > 0)
          'cadenza ${s.cadenzaMedia} rpm',
        if (n != null && n.vasche > 0)
          '${n.vasche} vasche da ${n.lunghezzaM} m',
        if (n != null && n.passo100S > 0)
          'passo medio ${fmtPasso100(n.passo100S)}',
        if (n != null && n.stile.isNotEmpty) n.stile.toLowerCase(),
        if (f != null) 'fatica ${f.fatica}/10',
        if (f != null && !f.completata) 'non completata',
        if (f != null && f.dolore) 'DOLORE',
        if (f != null && f.note.isNotEmpty) 'note: "${f.note}"',
      ].join(', '),
    );
    final p = potenze.where((x) => x.idSessione == s.id).firstOrNull;
    final l = blocchi[s.id] ?? const <IntervalloFatto>[];
    if (o.difference(s.data).inDays < giorniBlocchiContesto) {
      for (final r in righeBlocchi(l, potenza: p, sport: s.sport)) {
        b.writeln('  $r');
      }
    }
  }

  final rec = recupero
      .where((g) => !g.data.isAfter(o) && o.difference(g.data).inDays < 7)
      .toList();
  if (rec.isNotEmpty) {
    b.writeln('\nRecupero (ultimi 7 giorni):');
    for (final g in rec) {
      b.writeln(
        [
          '- ${_gg(g.data)}',
          if (g.sonnoMin > 0) 'sonno ${g.sonnoMin ~/ 60}h${g.sonnoMin % 60}',
          if (g.fcRiposo > 0) 'FC riposo ${g.fcRiposo}',
          if (g.hrv > 0) 'HRV ${g.hrv.round()} ms',
        ].join(', '),
      );
    }
  }

  final prossimi =
      piano
          .where((r) => !r.data.isBefore(o) && r.data.difference(o).inDays < 14)
          .toList()
        ..sort((a, b) => a.data.compareTo(b.data));
  b.writeln('\nPiano dei prossimi 14 giorni:');
  if (prossimi.isEmpty) b.writeln('- nessuna seduta');
  for (final r in prossimi) {
    b.writeln(
      [
        '- ${_gg(r.data)} ${r.sport}',
        if (r.tipo.isNotEmpty) r.tipo,
        '${r.durataMin} min',
        r.fascia.toLowerCase(),
        // Senza, sembra un altro allenamento da aggiungere a quello svolto.
        if (r.data == o &&
            recenti.any((s) => s.data == o && stessoSport(s.sport, r.sport)))
          'GIÀ FATTA: è tra le sessioni svolte, non contarla due volte',
      ].join(', '),
    );
  }
  if (brick.isNotEmpty) {
    b.writeln('\nBrick (più sport di fila in un allenamento solo):');
    for (final r in brick) {
      b.writeln(r);
    }
  }
  if (circuiti.isNotEmpty) {
    b.writeln('\nCircuiti (più esercizi di fila da ripetere):');
    for (final r in circuiti) {
      b.writeln(r);
    }
  }
  if (forza.isNotEmpty) {
    b.writeln('\nForza:');
    for (final r in forza) {
      b.writeln(r);
    }
  }
  return b.toString().trim();
}

/// Per quanti giorni indietro si mandano i blocchi delle sedute.
const giorniBlocchiContesto = 14;

/// Più blocchi di così non si mandano (una rampa ne ha al massimo 32).
const _maxBlocchi = 40;

/// Un blocco è completato se è durato quanto previsto (3 s di margine).
bool bloccoCompletato(IntervalloFatto i) =>
    i.previstoS <= 0 || i.secondi >= i.previstoS - 3;

/// Le righe con i blocchi di una seduta (gradini, ripetute, recuperi) e,
/// per i test dell'FTP, il risultato: così l'assistente vede in quale
/// gradino o ripetuta si è arrivati e con quanti watt.
List<String> righeBlocchi(
  List<IntervalloFatto> blocchi, {
  PotenzaMigliore? potenza,
  String sport = '',
}) {
  final righe = <String>[];
  final p = potenza;
  if (p != null && p.test.isNotEmpty) {
    final f = p.ftp;
    righe.add(
      [
        p.test == 'rampa' ? 'Test FTP a rampa' : 'Test FTP 20 minuti',
        'miglior minuto ${p.w1} W',
        if (p.w20 > 0) 'migliori 20 minuti ${p.w20} W',
        if (f != null) 'FTP che ne risulta $f W',
      ].join(', '),
    );
  }
  if (blocchi.isEmpty) return righe;
  final lavoro = [
    for (final i in blocchi)
      if (!i.recupero && i.wattMedi > 0 && bloccoCompletato(i)) i,
  ];
  if (p != null && p.test == 'rampa' && lavoro.isNotEmpty) {
    final gradini = lavoro.where((i) => i.fase == 'principale').toList();
    final tra = gradini.isEmpty ? lavoro : gradini;
    final alto = tra.reduce((a, b) => b.wattMedi > a.wattMedi ? b : a);
    final ultimo = tra.last;
    righe.add(
      'Blocco completato con i watt medi più alti: '
      '${alto.nome.isEmpty ? 'n. ${blocchi.indexOf(alto) + 1}' : alto.nome} '
      '(${alto.wattMedi} W); ultimo completato: '
      '${ultimo.nome.isEmpty ? 'n. ${blocchi.indexOf(ultimo) + 1}' : ultimo.nome} '
      '(${ultimo.wattMedi} W)',
    );
  }
  righe.add(
    'Blocchi (durata fatta/prevista, metri, passo, watt medi/previsti, '
    'FC media). Sono le parti della seduta qui sopra, già comprese nei suoi '
    'km e minuti: non sommarle al totale.',
  );
  final mostrati = blocchi.take(_maxBlocchi).toList();
  for (var n = 0; n < mostrati.length; n++) {
    final i = mostrati[n];
    final w = i.wattPrevisti;
    righe.add(
      [
        '${n + 1}. ${i.recupero
            ? 'recupero'
            : i.nome.isEmpty
            ? 'blocco'
            : i.nome}',
        if (i.fase.isNotEmpty) i.fase,
        '${_mmss(i.secondi)}${i.previstoS > 0 ? '/${_mmss(i.previstoS)}' : ''}',
        if (i.previstoS > 0 && !bloccoCompletato(i)) 'NON completato',
        if (i.metri > 0) '${i.metri.round()} m',
        if (!i.recupero && sport.isNotEmpty)
          ?_vuotoNull(passoIntervallo(i, sport)),
        if (i.wattMedi > 0)
          '${i.wattMedi} W'
              '${w == null
                  ? ''
                  : w.$1 == w.$2
                  ? ' (previsti ${w.$1})'
                  : ' (previsti ${w.$1}-${w.$2})'}',
        if (i.fcMedia > 0) 'FC ${i.fcMedia}',
      ].join(', '),
    );
  }
  if (blocchi.length > mostrati.length) {
    righe.add('… altri ${blocchi.length - mostrati.length} blocchi');
  }
  return righe;
}

String? _passiAlMinuto(Sessione s) =>
    cadenza(s) == null ? null : 'cadenza ${cadenza(s)} passi al minuto';

String? _vuotoNull(String s) => s.isEmpty ? null : s;

String _mmss(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

/// In che lingua deve rispondere il coach: quella dell'app.
String get linguaRisposta => switch (codiceLingua) {
  'en' => 'inglese (in English)$_valoriJson',
  'el' => 'greco (in Greek, στα ελληνικά)$_valoriJson',
  _ => 'italiano',
};

/// Nei blocchi JSON restano in italiano solo i valori che l'app rilegge
/// (sport, tipo, fascia, fase, intensità); i nomi e le note si vedono così
/// come sono, quindi vanno nella lingua dell'utente.
const _valoriJson =
    ', lasciando in italiano nei blocchi JSON i valori di "sport", "tipo", '
    '"fascia", "fase" e "intensita" ma scrivendo nella stessa lingua della '
    'risposta "nome", "motivo" e "note"';

/// Istruzioni di sistema: ruolo, sicurezza e formato delle proposte.
String istruzioniAssistente(String contesto) =>
    '''Sei l'allenatore personale dell'utente nell'app Avidididadi (corsa, nuoto, bici, forza).
Rispondi in $linguaRisposta, in modo breve e concreto, basandoti sui dati qui sotto.
Non fare diagnosi mediche: in caso di dolore che continua, consiglia di fermarsi e sentire un medico.

Se proponi di cambiare il piano, un piano nuovo o un allenamento preciso, aggiungi IN FONDO alla risposta un blocco così (solo JSON valido dentro):
${formatoProposte('<proposta>', '</proposta>')}
L'utente vedrà la proposta e deciderà se applicarla.
Se non serve cambiare il piano, non aggiungere il blocco.

DATI DELL'UTENTE
$contesto''';

// ---------------------------------------------------------------------------
// Proposte di modifica

/// Settimane massime di un piano nuovo.
const settimaneMaxPiano = 16;

/// I formati delle proposte, uguali per il coach con la chiave API e per
/// l'assistente nella sua app: cambiare sedute, un piano nuovo, allenamenti
/// passo per passo. [apri] e [chiudi] sono i segni attorno al JSON.
String formatoProposte(String apri, String chiudi) =>
    '''Metti TUTTO quello che cambi in UN SOLO blocco: le chiavi "modifiche", "piano", "allenamenti", "arrampicata", "forza", "brick" e "circuiti" possono stare insieme nello stesso JSON. Per esempio togliere una seduta, allungarne un'altra e mettere un allenamento preciso è un blocco solo, così l'utente copia una volta sola.
```
$apri
{"modifiche": [
  {"azione": "cambia", "data": "AAAA-MM-GG", "sport": "Corsa", "durata_min": 40, "tipo": "Lento", "motivo": "..."},
  {"azione": "sposta", "data": "AAAA-MM-GG", "sport": "Forza", "nuova_data": "AAAA-MM-GG", "motivo": "..."},
  {"azione": "scambia", "data": "AAAA-MM-GG", "sport": "Corsa", "nuova_data": "AAAA-MM-GG", "con_sport": "Bici", "motivo": "..."},
  {"azione": "rimuovi", "data": "AAAA-MM-GG", "sport": "Bici", "motivo": "..."},
  {"azione": "aggiungi", "data": "AAAA-MM-GG", "sport": "Nuoto", "durata_min": 45, "tipo": "Tecnica", "fascia": "Mattina", "motivo": "..."}
],
 "allenamenti": [ ...come sotto... ]}
$chiudi
```
Le azioni: "cambia" cambia durata (per allungare o accorciare), tipo o fascia di una seduta; "sposta" la porta in un giorno libero per quello sport; "scambia" inverte due sedute: quella di "sport" in "data" va in "nuova_data" e quella di "con_sport" (se manca, lo stesso sport) in "nuova_data" va in "data"; "rimuovi" la toglie; "aggiungi" ne mette una nuova. Per sostituire una seduta con uno sport diverso usa "rimuovi" e "aggiungi"; per sostituirla con un allenamento preciso dello stesso sport basta "allenamenti". L'app applica in ordine: piano nuovo, poi modifiche, poi allenamenti, brick e circuiti.
Per un piano nuovo, che sostituisce il calendario da quella data in poi (al massimo $settimaneMaxPiano settimane), usa:
```
$apri
{"piano": {"da": "AAAA-MM-GG", "motivo": "...", "sedute": [
  {"data": "AAAA-MM-GG", "sport": "Corsa", "tipo": "Lento", "durata_min": 40, "fascia": "Mattina"},
  {"data": "AAAA-MM-GG", "sport": "Forza", "durata_min": 45, "fascia": "Sera"}
]}}
$chiudi
```
Per un allenamento preciso di corsa, bici o nuoto con i passi scelti da te (per esempio delle ripetute in watt per il rullo), usa:
```
$apri
{"allenamenti": [
  {"data": "AAAA-MM-GG", "sport": "Bici", "tipo": "Intervalli", "nome": "VO2max 5x4", "fascia": "Sera", "motivo": "...", "passi": [
    {"fase": "riscaldamento", "nome": "Pedalata agile", "minuti": 10, "intensita": "55-65%"},
    {"fase": "principale", "nome": "Ripetute", "ripeti": 5, "minuti": 4, "intensita": "106-112%", "secondario": "85-90 rpm", "recupero_s": 180},
    {"fase": "defaticamento", "nome": "Sciolto", "minuti": 10, "intensita": "zona 1"}
  ]}
]}
$chiudi
```
"durata_min" (facoltativa) è la durata totale, utile se ci sono passi a distanza. Nei passi: "minuti" (oppure "metri"), "ripeti" e "recupero_s" (secondi tra una ripetizione e l'altra) se si ripete. "intensita": in bici una % dell'FTP ("88-94%"), dei watt ("200-220 W") o una zona ("zona 2"); i recuperi in bici sono al 45-55% se non dici altro. Nella corsa una zona o un passo ("passo 5:00/km"); nel nuoto un passo ("passo 1:50/100 m"). "secondario" (facoltativo) è il secondo obiettivo del passo: in bici la cadenza ("85-90 rpm"), altrimenti quello che serve. L'allenamento prende il posto della seduta dello stesso sport in quel giorno; con un rullo smart l'app gli manda i watt di ogni passo. Al massimo 40 passi e 5 ore.
${formatoArrampicata(apri, chiudi)}
${formatoForza(apri, chiudi)}
${formatoBrick(apri, chiudi)}
${formatoCircuiti(apri, chiudi)}
$regoleEsercizi
Regole: solo date da oggi in poi; sport tra Corsa, Camminata, Nuoto, Bici, Forza e Mobilità; tipi di corsa: Lento, Lungo, Fartlek, Tempo run, Ripetute, Ritmo gara, Allunghi, Test FTP; camminata: Passeggiata, Passo svelto, Camminata lunga; nuoto: Tecnica, Soglia, Test (passo critico: 400 e 200 m al massimo); bici: Uscita, Intervalli, Uscita lunga, Test FTP (i passi del test li prepara l'app: non più di uno ogni 4 settimane, meglio dopo una settimana leggera, al posto di una seduta dura); fasce: Mattina, Pranzo, Pomeriggio, Sera; durata tra 10 e 300 minuti.
Ogni settimana (da lunedì) almeno un giorno di riposo; i minuti di una settimana al massimo il 10% in più della settimana più impegnativa fino a quel momento. Con {"piano"} i passi delle sedute li prepara l'app da tipo e durata; se vuoi passi precisi, per esempio con i passi gara della persona, manda quelle sedute con {"allenamenti"}.''';

/// Quello che l'app ha trovato nella risposta dell'agente.
class RispostaAgente {
  final List<Modifica>? modifiche;
  final PianoAgente? piano;
  final List<AllenamentoAgente>? allenamenti;
  final List<PropostaArrampicata>? arrampicata;
  final PropostaForza? forza;
  final List<PropostaBrick>? brick;
  final List<PropostaCircuito>? circuiti;
  final String motivo; // perché l'assistente propone gli allenamenti
  const RispostaAgente({
    this.modifiche,
    this.piano,
    this.allenamenti,
    this.arrampicata,
    this.forza,
    this.brick,
    this.circuiti,
    this.motivo = '',
  });

  /// Quante cose diverse propone (modifiche, piano, allenamenti, arrampicata,
  /// scheda di forza, brick, circuiti): con più di una si applicano tutte insieme.
  int get parti => [
    modifiche,
    piano,
    allenamenti,
    arrampicata,
    forza,
    brick,
    circuiti,
  ].where((x) => x != null).length;
}

/// Una risposta con più blocchi diventa una proposta sola: le liste si
/// sommano, del piano nuovo vale l'ultimo. Così basta un copia-incolla.
RispostaAgente unisciRisposte(List<RispostaAgente> risposte) {
  List<T>? somma<T>(Iterable<List<T>?> liste) {
    final tutte = [for (final l in liste) ?l].expand((l) => l).toList();
    return tutte.isEmpty ? null : tutte;
  }

  final motivi = {
    for (final r in risposte)
      if (r.motivo.isNotEmpty) r.motivo,
  };
  return RispostaAgente(
    modifiche: somma(risposte.map((r) => r.modifiche)),
    piano: risposte.map((r) => r.piano).nonNulls.lastOrNull,
    allenamenti: somma(risposte.map((r) => r.allenamenti)),
    arrampicata: somma(risposte.map((r) => r.arrampicata)),
    forza: risposte.map((r) => r.forza).nonNulls.lastOrNull,
    brick: somma(risposte.map((r) => r.brick)),
    circuiti: somma(risposte.map((r) => r.circuiti)),
    motivo: motivi.join(' '),
  );
}

/// Un piano nuovo proposto dall'agente, ancora da controllare.
class PianoAgente {
  final DateTime da;
  final String motivo;
  final List<Map<String, dynamic>> sedute;
  const PianoAgente(this.da, this.motivo, this.sedute);
}

/// Le proposte in un blocco JSON: modifiche, piano nuovo, allenamenti e
/// arrampicata, scheda di forza, anche più d'una insieme. Con il [catalogo]
/// gli esercizi della scheda di forza devono essere dell'app. Lancia
/// [FormatException] con un messaggio semplice se non va bene.
RispostaAgente rispostaDaJson(
  Map<dynamic, dynamic> j, {
  List<Esercizio> catalogo = const [],
}) {
  final arrampicata = j['arrampicata'];
  final forza = j['forza'];
  final brick = j['brick'];
  final circuiti = j['circuiti'];
  final allenamenti = j['allenamenti'];
  final piano = j['piano'];
  final listaModifiche = j['modifiche'];

  List<AllenamentoAgente>? lista;
  var motivo = '';
  if (allenamenti is List) {
    lista = [
      for (final a in allenamenti)
        if (a is Map) allenamentoDa(Map<String, dynamic>.from(a)),
    ];
    if (lista.isEmpty) {
      throw FormatException(l10n.nelBloccoNonCi2);
    }
    motivo = {
      for (final a in allenamenti)
        if (a is Map && '${a['motivo'] ?? ''}'.trim().isNotEmpty)
          '${a['motivo']}'.trim(),
    }.join(' ');
  }

  PianoAgente? pianoNuovo;
  if (piano is Map) {
    final da = parseData('${piano['da'] ?? ''}');
    final sedute = piano['sedute'];
    if (da == null || sedute is! List) {
      throw FormatException(l10n.nelPianoMancanoData);
    }
    pianoNuovo = PianoAgente(
      da,
      '${piano['motivo'] ?? j['motivo'] ?? ''}'.trim(),
      [
        for (final s in sedute)
          if (s is Map) Map<String, dynamic>.from(s),
      ],
    );
  }

  final modifiche = [
    if (listaModifiche is List)
      for (final x in listaModifiche)
        if (x is Map) ?Modifica.da(Map<String, dynamic>.from(x)),
  ];
  final conModifiche = listaModifiche is List && listaModifiche.isNotEmpty;
  if (conModifiche && modifiche.isEmpty) {
    throw FormatException(l10n.nelBloccoNonCi3);
  }

  final r = RispostaAgente(
    modifiche: modifiche.isEmpty ? null : modifiche,
    piano: pianoNuovo,
    allenamenti: lista,
    arrampicata: arrampicata is List
        ? proposteArrampicata(arrampicata, DateTime.now())
        : null,
    forza: forza is Map
        ? propostaForzaDa(forza, oggi: DateTime.now(), catalogo: catalogo)
        : null,
    brick: brick is List && brick.isNotEmpty
        ? proposteBrickDa(brick, DateTime.now(), catalogo: catalogo)
        : null,
    circuiti: circuiti is List && circuiti.isNotEmpty
        ? proposteCircuitiDa(circuiti, catalogo: catalogo)
        : null,
    motivo: motivo,
  );
  if (r.parti == 0) throw FormatException(l10n.nelBloccoNonCi3);
  return r;
}

enum Azione { cambia, sposta, scambia, rimuovi, aggiungi }

class Modifica {
  final Azione azione;
  final DateTime data;
  final String sport;
  final DateTime? nuovaData;

  /// Con "scambia": lo sport della seduta di [nuovaData] (vuoto = lo stesso).
  final String conSport;
  final int? durataMin;
  final String tipo;
  final String fascia;
  final String motivo;
  const Modifica({
    required this.azione,
    required this.data,
    required this.sport,
    this.nuovaData,
    this.conSport = '',
    this.durataMin,
    this.tipo = '',
    this.fascia = '',
    this.motivo = '',
  });

  static Modifica? da(Map<String, dynamic> m) {
    final azione = Azione.values
        .where((a) => a.name == '${m['azione']}'.toLowerCase().trim())
        .firstOrNull;
    final data = parseData('${m['data'] ?? ''}');
    final sport = normSport('${m['sport'] ?? ''}');
    if (azione == null || data == null || sport.isEmpty) return null;
    final durata = m['durata_min'];
    return Modifica(
      azione: azione,
      data: data,
      sport: sport,
      nuovaData: parseData('${m['nuova_data'] ?? ''}'),
      conSport: normSport('${m['con_sport'] ?? ''}'),
      durataMin: durata is num ? durata.round() : int.tryParse('$durata'),
      tipo: '${m['tipo'] ?? ''}'.trim(),
      fascia: '${m['fascia'] ?? ''}'.trim(),
      motivo: '${m['motivo'] ?? ''}'.trim(),
    );
  }
}

final _blocco = RegExp(r'<proposta>([\s\S]*?)</proposta>');
final _json = RegExp(
  r'```(?:json)?\s*(\{[\s\S]*?"(?:modifiche|piano|allenamenti|arrampicata|forza|brick|circuiti)"[\s\S]*\})\s*```',
);

/// Separa il testo della risposta dalle proposte: modifiche, piano nuovo,
/// allenamenti. Se l'assistente ne scrive più blocchi si uniscono in una
/// proposta sola. [errore] dice perché un blocco c'era ma non si legge.
({String testo, RispostaAgente? proposta, String? errore}) leggiProposta(
  String risposta, {
  List<Esercizio> catalogo = const [],
}) {
  var blocchi = _blocco.allMatches(risposta).toList();
  if (blocchi.isEmpty) blocchi = [?_json.firstMatch(risposta)];
  if (blocchi.isEmpty) {
    return (testo: risposta.trim(), proposta: null, errore: null);
  }
  var testo = risposta;
  for (final m in blocchi.reversed) {
    testo = testo.replaceRange(m.start, m.end, '');
  }
  testo = testo.trim();
  try {
    final lette = [
      for (final m in blocchi)
        rispostaDaJson(jsonBlocco(m.group(1)!), catalogo: catalogo),
    ];
    return (testo: testo, proposta: unisciRisposte(lette), errore: null);
  } on FormatException catch (e) {
    return (testo: testo, proposta: null, errore: e.message);
  }
}

/// Il JSON dentro un blocco (senza i segni ``` attorno). Lancia
/// [FormatException] con un messaggio semplice se non si legge.
Map<dynamic, dynamic> jsonBlocco(String interno) {
  final Object? j;
  try {
    j = jsonDecode(interno.replaceAll(RegExp(r'```[a-zA-Z]*'), '').trim());
  } on FormatException {
    throw FormatException(l10n.propostaNonLeggibileChiedi);
  }
  if (j is! Map) throw FormatException(l10n.propostaNonLeggibileChiedi);
  return j;
}

/// Solo le modifiche alle sedute (null se non ce ne sono).
(String, List<Modifica>?) estraiProposta(String risposta) {
  final r = leggiProposta(risposta);
  return (r.testo, r.proposta?.modifiche);
}

const _sportPiano = {
  'Corsa',
  'Camminata',
  'Nuoto',
  'Bici',
  'Forza',
  'Mobilità',
};

/// Esito dei controlli: le modifiche accettate, quelle scartate con il
/// motivo e il piano che risulterebbe.
class EsitoProposta {
  final List<Modifica> accettate;
  final List<(Modifica, String)> scartate;
  final List<PianoRiga> piano;

  /// Modifiche accettate che tolgono i passi importati di una seduta (un
  /// "cambia" con un tipo diverso): la scheda lo dice prima di applicare.
  final List<(Modifica, String)> avvisi;
  const EsitoProposta(
    this.accettate,
    this.scartate,
    this.piano, {
    this.avvisi = const [],
  });
}

PianoRiga _copia(
  PianoRiga r, {
  DateTime? data,
  int? durata,
  String? tipo,
  String? fascia,
  String? note,
  String? origine,
}) => r.copia(
  data: data,
  durataMin: durata,
  tipo: tipo,
  fascia: fascia,
  note: note,
  origine: origine,
);

/// Le righe toccate dall'assistente lo dicono nelle note: così il generatore
/// rispetta tipo e durata scelti.
const notaAssistente = 'Assistente';

bool rigaDaAssistente(PianoRiga r) => r.note.startsWith(notaAssistente);

String _nota(Modifica m) =>
    m.motivo.isEmpty ? notaAssistente : '$notaAssistente: ${m.motivo}';

/// Applica una modifica; restituisce il motivo se non si può applicare.
String? _applica(List<PianoRiga> p, Modifica m, DateTime oggi) {
  if (!_sportPiano.contains(m.sport)) return l10n.sportNonPrevisto2(m.sport);
  if (m.data.isBefore(oggi)) return l10n.dataGiaPassata;
  final d = m.durataMin;
  if (d != null && (d < 10 || d > 300)) return l10n.durataNonSensataMin(d);
  final i = p.indexWhere(
    (r) => r.data == m.data && stessoSport(r.sport, m.sport),
  );
  switch (m.azione) {
    case Azione.aggiungi:
      if (i >= 0) return l10n.cGiaSedutaQuel(m.sport);
      if (d == null) return l10n.mancaDurata;
      p.add(
        PianoRiga(
          data: m.data,
          fascia: fasce.contains(m.fascia) ? m.fascia : 'Mattina',
          sport: m.sport,
          tipo: m.tipo,
          durataMin: d,
          note: _nota(m),
        ),
      );
    case Azione.cambia:
      if (i < 0) return l10n.quelGiornoNonC(m.sport);
      // I passi importati restano, a meno che cambi il tipo: allora la
      // seduta torna a quelli preparati dall'app.
      p[i] = _copia(
        p[i],
        durata: d,
        tipo: m.tipo.isEmpty ? null : m.tipo,
        fascia: fasce.contains(m.fascia) ? m.fascia : null,
        note: _nota(m),
        origine: perdePassiImportati(p[i], m) ? '' : null,
      );
    case Azione.sposta:
      if (i < 0) return l10n.quelGiornoNonC(m.sport);
      final n = m.nuovaData;
      if (n == null || n.isBefore(oggi)) return l10n.nuovaDataMancanteO;
      if (p.any((r) => r.data == n && stessoSport(r.sport, m.sport))) {
        return l10n.cGiaSedutaGiorno(m.sport);
      }
      p[i] = _copia(p[i], data: n, note: _nota(m));
    case Azione.scambia:
      if (i < 0) return l10n.quelGiornoNonC(m.sport);
      final n = m.nuovaData;
      if (n == null || n.isBefore(oggi) || n == m.data) {
        return l10n.nuovaDataMancanteO;
      }
      final altro = m.conSport.isEmpty ? m.sport : m.conSport;
      final j = p.indexWhere((r) => r.data == n && stessoSport(r.sport, altro));
      if (j < 0) return l10n.quelGiornoNonC(altro);
      // Se gli sport sono diversi, nessuno dei due deve trovare il suo doppione.
      if (!stessoSport(altro, m.sport) &&
          (p.any((r) => r.data == n && stessoSport(r.sport, m.sport)) ||
              p.any((r) => r.data == m.data && stessoSport(r.sport, altro)))) {
        return l10n.cGiaSedutaGiorno(m.sport);
      }
      final a = p[i], b = p[j];
      p[i] = _copia(a, data: n, note: _nota(m));
      p[j] = _copia(b, data: m.data, note: _nota(m));
    case Azione.rimuovi:
      if (i < 0) return l10n.quelGiornoNonC(m.sport);
      p.removeAt(i);
  }
  return null;
}

/// Un "cambia" con un tipo diverso su una seduta con i passi importati:
/// quei passi non vanno più bene e la seduta torna a quelli dell'app.
bool perdePassiImportati(PianoRiga r, Modifica m) =>
    m.azione == Azione.cambia &&
    r.importata &&
    m.tipo.isNotEmpty &&
    m.tipo.toLowerCase() != r.tipo.toLowerCase();

/// I passi importati dopo le modifiche accettate: con "sposta" e "scambia"
/// seguono la seduta al giorno nuovo (l'id contiene data e sport), con
/// "rimuovi" e con un "cambia" che cambia tipo si tolgono. [prima] è il piano
/// prima delle modifiche.
List<WorkoutStep> passiDopoModifiche(
  List<WorkoutStep> passi,
  List<PianoRiga> prima,
  List<Modifica> accettate,
) {
  var p = [...passi];
  var piano = [...prima];
  final oggi = DateTime(2000);
  for (final m in accettate) {
    final da = idAllenamentoAgente(m.data, m.sport);
    final riga = piano
        .where((r) => r.data == m.data && stessoSport(r.sport, m.sport))
        .firstOrNull;
    switch (m.azione) {
      case Azione.sposta:
        final a = idAllenamentoAgente(m.nuovaData!, m.sport);
        p = [
          for (final w in p.where((w) => w.id != a))
            w.id == da ? w.conId(a) : w,
        ];
      case Azione.scambia:
        final altro = m.conSport.isEmpty ? m.sport : m.conSport;
        final b = idAllenamentoAgente(m.nuovaData!, altro);
        final aNuovo = idAllenamentoAgente(m.nuovaData!, m.sport);
        final bNuovo = idAllenamentoAgente(m.data, altro);
        p = [
          for (final w in p)
            w.id == da
                ? w.conId(aNuovo)
                : w.id == b
                ? w.conId(bNuovo)
                : w,
        ];
      case Azione.rimuovi:
        p = [...p.where((w) => w.id != da)];
      case Azione.cambia:
        if (riga != null && perdePassiImportati(riga, m)) {
          p = [...p.where((w) => w.id != da)];
        }
      case Azione.aggiungi:
        // Una seduta nuova parte con i passi dell'app, non con quelli
        // importati rimasti da una seduta tolta prima.
        p = [...p.where((w) => w.id != da)];
    }
    _applica(piano, m, oggi);
  }
  return p;
}

/// Settimane toccate da una modifica (lunedì).
Set<DateTime> _settimane(Modifica m) => {
  lunediDi(m.data),
  if (m.nuovaData != null) lunediDi(m.nuovaData!),
};

int _minuti(List<PianoRiga> p, DateTime lunedi) => p
    .where((r) => lunediDi(r.data) == lunedi && !stessoSport(r.sport, 'Riposo'))
    .fold(0, (t, r) => t + r.durataMin);

bool _haRiposo(List<PianoRiga> p, DateTime lunedi) {
  final attivi = {
    for (final r in p)
      if (lunediDi(r.data) == lunedi && !stessoSport(r.sport, 'Riposo')) r.data,
  };
  return attivi.length < 7;
}

/// Controlla e applica la proposta su una copia del piano. Una modifica che fa
/// crescere i minuti di una settimana oltre il 10% o toglie l'ultimo giorno di
/// riposo viene scartata.
EsitoProposta valutaProposta(
  List<PianoRiga> piano,
  List<Modifica> modifiche,
  DateTime oggi,
) {
  final o = soloData(oggi);
  final accettate = <Modifica>[];
  final scartate = <(Modifica, String)>[];
  final avvisi = <(Modifica, String)>[];
  var p = [...piano];
  for (final m in modifiche) {
    final prova = [...p];
    final prima = p
        .where((r) => r.data == m.data && stessoSport(r.sport, m.sport))
        .firstOrNull;
    final errore = _applica(prova, m, o);
    if (errore != null) {
      scartate.add((m, errore));
      continue;
    }
    String? limite;
    for (final w in _settimane(m)) {
      final prima = _minuti(piano, w);
      final dopo = _minuti(prova, w);
      if (dopo > prima && dopo > (prima * 1.1).round()) {
        limite = l10n.settimanaPasserebbeMinutiOltre(prima, dopo);
      } else if (_haRiposo(piano, w) && !_haRiposo(prova, w)) {
        limite = l10n.settimanaResterebbeSenzaGiorno;
      }
    }
    if (limite != null) {
      scartate.add((m, limite));
      continue;
    }
    p = prova;
    accettate.add(m);
    if (prima != null && perdePassiImportati(prima, m)) {
      avvisi.add((m, l10n.passiPersonalizzatiSostituiti(prima.tipo, m.tipo)));
    }
  }
  p.sort((a, b) {
    final c = a.data.compareTo(b.data);
    return c != 0
        ? c
        : fasce.indexOf(a.fascia).compareTo(fasce.indexOf(b.fascia));
  });
  return EsitoProposta(accettate, scartate, p, avvisi: avvisi);
}

String _giorno(DateTime d) =>
    '${giorniSettimana[d.weekday - 1].substring(0, 3)} ${d.day}/${d.month}';

String _seduta(PianoRiga r) =>
    [if (r.tipo.isNotEmpty) r.tipo, '${r.durataMin} min'].join(' ');

/// "Prima → dopo" di una modifica, rispetto al piano attuale.
String descriviModifica(Modifica m, List<PianoRiga> piano) {
  final r = piano
      .where((x) => x.data == m.data && stessoSport(x.sport, m.sport))
      .firstOrNull;
  final dove = '${_giorno(m.data)} ${m.sport}';
  return switch (m.azione) {
    Azione.aggiungi => l10n.nuovaSeduta(
      dove,
      [if (m.tipo.isNotEmpty) m.tipo, '${m.durataMin} min'].join(' '),
    ),
    Azione.rimuovi => l10n.tolta(dove, r == null ? '' : ' (${_seduta(r)})'),
    Azione.sposta =>
      '$dove → ${m.nuovaData == null ? '?' : _giorno(m.nuovaData!)}',
    Azione.scambia =>
      '$dove ⇄ ${m.nuovaData == null ? '?' : _giorno(m.nuovaData!)} '
          '${m.conSport.isEmpty ? m.sport : m.conSport}',
    Azione.cambia =>
      '$dove: ${r == null ? '?' : _seduta(r)} → '
          '${[if (m.tipo.isNotEmpty) m.tipo else if (r != null && r.tipo.isNotEmpty) r.tipo, '${m.durataMin ?? r?.durataMin ?? 0} min'].join(' ')}',
  };
}
