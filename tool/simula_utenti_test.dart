// Persone finte che seguono il piano per 12 settimane: fanno quello che
// riescono, votano la fatica, saltano sedute, hanno dolore. Serve a vedere se
// l'algoritmo cresce, si adatta e non si ripete. Si lancia a mano:
//   flutter test tool/simula_utenti_test.dart --dart-define=GRUPPO=1
// Con SETTIMANE=26 si vedono sei mesi invece di tre.
// Ogni gruppo ha persone e abitudini diverse; senza GRUPPO si provano tutti.
import 'dart:math' as math;

import 'package:allenamenti_app/adattamento.dart';
import 'package:allenamenti_app/benvenuto.dart';
import 'package:allenamenti_app/circuito.dart';
import 'package:allenamenti_app/esercizi.dart';
import 'package:allenamenti_app/feedback.dart';
import 'package:allenamenti_app/generatore_endurance.dart';
import 'package:allenamenti_app/generatore_forza.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/registro_forza.dart';
import 'package:flutter_test/flutter_test.dart';

final _lunedi = DateTime(2027, 1, 4);
const _settimane = int.fromEnvironment('SETTIMANE', defaultValue: 12);

class _Persona {
  final String nome;
  final List<String> sport;
  final int giorni;
  final int minuti;
  final String livello;
  final Attrezzatura attrezzi;

  /// Ripetizioni massime in un esercizio di difficoltà 2 (piegamenti a terra).
  final double forza;

  /// Minuti di corsa continua che riesce a fare tranquillamente.
  final double fiato;
  final bool Function(int giorno) salta;
  final bool Function(int giorno) dolore;
  final bool subito; // "Inizia oggi"
  final bool vota; // lascia il feedback dopo ogni seduta

  /// Quanto esagera (o minimizza) quando vota la fatica.
  final int umore;
  const _Persona(
    this.nome, {
    this.sport = const ['Corsa', 'Forza'],
    this.giorni = 4,
    this.minuti = 30,
    this.livello = 'principiante',
    this.attrezzi = const {},
    this.forza = 8,
    this.fiato = 2,
    this.salta = _mai,
    this.dolore = _mai,
    this.subito = false,
    this.vota = true,
    this.umore = 0,
  });
}

bool _mai(int _) => false;

final _gruppi = [
  [
    const _Persona('Sam: mai allenato, debole'),
    const _Persona(
      'Leo: principiante già in forma',
      subito: true,
      giorni: 3,
      forza: 28,
      fiato: 15,
    ),
    _Persona('Ugo: salta una seduta su tre', salta: (g) => g % 3 == 2),
    _Persona('Eva: ferma due settimane', salta: (g) => g >= 28 && g < 42),
    _Persona(
      'Tea: dolore alla terza settimana',
      dolore: (g) => g >= 14 && g < 21,
    ),
    const _Persona('Ivo: non lascia mai un voto', vota: false),
    const _Persona(
      'Mia: ogni tanto, manubri ed elastici',
      sport: ['Forza'],
      giorni: 3,
      minuti: 45,
      livello: 'intermedio',
      attrezzi: {
        'manubri': [2, 4, 6, 8, 10],
        'elastici': [],
      },
      forza: 14,
    ),
    const _Persona(
      'Ada: solo corsa, 5 giorni',
      sport: ['Corsa'],
      giorni: 5,
      livello: 'intermedio',
      minuti: 45,
      fiato: 30,
    ),
    const _Persona(
      'Pia: molto debole, 20 minuti',
      minuti: 20,
      giorni: 2,
      sport: ['Forza'],
      forza: 3,
    ),
    const _Persona(
      'Gea: cammina e nuota',
      sport: ['Camminata', 'Nuoto'],
      giorni: 4,
    ),
    const _Persona('Rio: bici', sport: ['Bici'], giorni: 3, minuti: 45),
  ],
  [
    _Persona(
      'Nina: debole, 20 minuti, salta la seconda settimana',
      sport: const ['Camminata', 'Forza'],
      minuti: 20,
      forza: 3.5,
      salta: (g) => g >= 7 && g < 14,
    ),
    const _Persona(
      'Omar: ex corridore, corsa e bici',
      sport: ['Corsa', 'Bici'],
      minuti: 45,
      livello: 'intermedio',
      fiato: 20,
    ),
    const _Persona(
      'Zoe: sei giorni, un\'ora, tre sport',
      sport: ['Corsa', 'Forza', 'Bici'],
      giorni: 6,
      minuti: 60,
      livello: 'intermedio',
      forza: 16,
      fiato: 25,
    ),
    const _Persona(
      'Kim: forza una volta a settimana',
      sport: ['Forza'],
      giorni: 1,
      minuti: 45,
      forza: 9,
    ),
    const _Persona(
      'Max: avanzato, quattro giorni con i pesi',
      sport: ['Forza'],
      minuti: 60,
      livello: 'avanzato',
      attrezzi: {
        'manubri': [5, 10, 15, 20],
        'bilanciere': [],
      },
      forza: 30,
    ),
    const _Persona(
      'Lia: per lei è tutto durissimo',
      minuti: 20,
      umore: 3,
      forza: 7,
    ),
    _Persona(
      'Dan: si allena solo nel fine settimana',
      salta: (g) => g % 7 < 5,
      forza: 10,
      fiato: 4,
    ),
    _Persona(
      'Pat: solo corsa, dolore una volta al mese',
      sport: const ['Corsa'],
      giorni: 3,
      minuti: 45,
      dolore: (g) => g % 28 == 14,
    ),
    const _Persona(
      'Raf: nuoto, sa già nuotare',
      sport: ['Nuoto'],
      giorni: 3,
      minuti: 45,
      livello: 'intermedio',
    ),
  ],
  [
    const _Persona(
      'Kim: ogni tanto, corre e nuota, vota poco',
      sport: ['Corsa', 'Nuoto'],
      giorni: 3,
      minuti: 45,
      livello: 'intermedio',
      fiato: 15,
      vota: false,
    ),
    const _Persona(
      'Max: manubri, tre giorni',
      sport: ['Forza'],
      giorni: 3,
      minuti: 45,
      livello: 'intermedio',
      attrezzi: {
        'manubri': [2, 4, 6, 8, 10, 12, 15],
      },
      forza: 13,
    ),
    _Persona(
      'Ida: over 60, cammina e forza, lunghi stop',
      sport: const ['Camminata', 'Forza'],
      giorni: 5,
      minuti: 30,
      forza: 4,
      salta: (g) => g >= 21 && g < 49,
    ),
    const _Persona(
      'Ben: kettlebell e corsa, dice sempre che è facile',
      minuti: 45,
      attrezzi: {
        'kettlebell': [8, 12, 16],
      },
      umore: -4,
      forza: 11,
      fiato: 4,
    ),
    _Persona('Luz: due volte al mese', salta: (g) => g % 14 > 6, fiato: 3),
    const _Persona(
      'Teo: avanzato, corre sei giorni un\'ora',
      sport: ['Corsa'],
      giorni: 6,
      minuti: 60,
      livello: 'avanzato',
      fiato: 50,
    ),
    const _Persona(
      'Ali: forza tutti i giorni, corpo libero',
      sport: ['Forza'],
      giorni: 6,
      forza: 20,
      livello: 'intermedio',
    ),
    _Persona(
      'Noa: bici, sempre stanca nei giorni di scarico',
      sport: const ['Bici', 'Forza'],
      giorni: 4,
      minuti: 60,
      dolore: (g) => g ~/ 7 % 4 == 3,
    ),
  ],
  [
    _Persona(
      'Zoe: 45 minuti da zero, salta la seconda settimana, poi dolore',
      minuti: 45,
      forza: 6,
      salta: (g) => g >= 7 && g < 14,
      dolore: (g) => g == 16,
    ),
    _Persona(
      'Ugo: cammina, corre e forza, voti a caso',
      sport: const ['Camminata', 'Corsa', 'Forza'],
      giorni: 5,
      livello: 'intermedio',
      forza: 12,
      fiato: 8,
      salta: (g) => g % 11 == 5,
    ),
    const _Persona(
      'Meg: venti minuti di forza con i manubri',
      sport: ['Forza'],
      giorni: 3,
      minuti: 20,
      attrezzi: {
        'manubri': [2, 4, 6, 8, 10],
      },
      forza: 8,
    ),
    const _Persona(
      'Eli: solo quindici minuti, due sport',
      minuti: 15,
      giorni: 3,
      forza: 6,
    ),
    const _Persona(
      'Gio: solo bilanciere, principiante forte',
      sport: ['Forza'],
      giorni: 3,
      minuti: 60,
      attrezzi: {'bilanciere': []},
      forza: 18,
    ),
    _Persona(
      'Vera: ha smesso a metà e ricomincia dopo un mese',
      sport: const ['Corsa'],
      giorni: 3,
      salta: (g) => g >= 35 && g < 63,
      fiato: 3,
    ),
    const _Persona(
      'Leo2: molto in forma ma dice principiante, 60 minuti',
      sport: ['Corsa', 'Bici'],
      minuti: 60,
      fiato: 45,
    ),
    const _Persona(
      'Fio: nuota da zero quattro volte, sempre pesante',
      sport: ['Nuoto'],
      umore: 3,
    ),
    _Persona(
      'Ric: forza e corsa, un giorno sì e tre no',
      forza: 10,
      fiato: 5,
      salta: (g) => g % 4 != 0,
    ),
  ],
];

DateTime _g(int n) => DateTime(_lunedi.year, _lunedi.month, _lunedi.day + n);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('$_settimane settimane', () async {
    final catalogo = await caricaEsercizi();
    final perId = {for (final e in catalogo) e.id: e};
    final out = StringBuffer();
    const gruppo = int.fromEnvironment('GRUPPO', defaultValue: -1);
    for (final (i, persone) in _gruppi.indexed) {
      if (gruppo >= 0 && gruppo != i) continue;
      for (final p in persone) {
        _simula(p, catalogo, perId, out);
      }
    }
    // ignore: avoid_print
    print(out);
  });
}

void _simula(
  _Persona p,
  List<Esercizio> catalogo,
  Map<String, Esercizio> perId,
  StringBuffer out,
) {
  final slot = settimanaDa(
    sport: p.sport,
    giorni: p.giorni,
    minuti: p.minuti,
    feriali: p.subito,
  );
  var piano = [
    for (var i = 0; i < _settimane * 7; i++)
      for (final s in slot)
        if (s.giorno == _g(i).weekday)
          PianoRiga(
            data: _g(i),
            fascia: s.fascia,
            sport: s.sport,
            durataMin: s.durataMin,
          ),
  ];
  var forza = p.forza, fiato = p.fiato;
  var regolazione = 0, livello = p.livello;
  // Come nell'app: creando il piano si scrive il giorno prima.
  DateTime? cambioLivello = _g(-1);
  final storico = <Sessione>[];
  final esiti = <String, List<(DateTime, EsitoSeduta)>>{};
  final voti = <FeedbackSessione>[];
  final serie = <SerieFatta>[];
  final passati = <WorkoutStep>[];
  final usati = <String>{}, allungamenti = <String>{};
  final sedute = <String, int>{};
  var troppo = 0, facili = 0, provati = 0, inCircuito = 0;
  // Quelli facili fatti con le serie normali: in circuito il recupero breve li
  // rende più faticosi, ma quanto non si può misurare qui.
  var faciliNormali = 0;
  final attivi = p.sport.toSet().intersection(sportEndurance.toSet());
  out.writeln('\n## ${p.nome}');
  for (var w = 0; w < _settimane; w++) {
    final riga = <String>[];
    for (var i = 7 * w; i < 7 * w + 7; i++) {
      final oggi = _g(i);
      final daFare = piano.where((r) => r.data == oggi).toList();
      if (daFare.isEmpty) continue;
      if (p.salta(i)) {
        riga.add('-');
        continue;
      }
      final r = daFare.first;
      if (r.sport == 'Forza') {
        final passi = generaPianoForza(
          piano: piano,
          esercizi: catalogo,
          attrezzatura: p.attrezzi,
          obiettivo: 'generale',
          livello: livello,
          inizio: _lunedi,
          da: oggi,
          regolazione: regolazione,
          risultati: risultatiEsercizi(serie, passati),
          precedenti: passati,
        ).passi.where((x) => x.id == '$prefissoForza${isoData(oggi)}').toList();
        passati.addAll(passi);
        final principali = passi.where((x) => x.fase == 'principale').toList();
        allungamenti.addAll(
          passi.where((x) => x.fase == 'mobilità').map((x) => x.esercizio),
        );
        final firma = principali.map((x) => x.esercizio).join(',');
        sedute[firma] = (sedute[firma] ?? 0) + 1;
        var sforzo = 0.0;
        var completa = true;
        final quanti = <String>[];
        for (final x in principali) {
          final e = perId[x.esercizio]!;
          usati.add(e.id);
          final n = int.parse(x.serie);
          final minimo = int.parse(RegExp(r'\d+').stringMatch(x.ripetizioni)!);
          final massimo = ripetizioniPreviste(x.ripetizioni)?.$2;
          final capace = aTenuta(e.id)
              ? forza *
                    5 *
                    math.pow(1.6, (3 - e.difficolta) / 2) // plank = 3
              : e.corpoLibero
              ? forza * math.pow(1.6, 2 - e.difficolta / 2)
              : minimo * 1.25;
          final fatte = math.min(capace.floor(), massimo ?? minimo);
          provati++;
          if (fatte < minimo * 0.8) {
            troppo++;
            completa = false;
          }
          if (x.circuito > 0) inCircuito++;
          if (capace > (massimo ?? minimo) * 1.6) {
            facili++;
            if (x.circuito == 0) faciliNormali++;
          }
          sforzo += math.min(1.15, minimo * 1.15 / capace);
          for (var k = 1; k <= n; k++) {
            serie.add(
              SerieFatta(
                data: oggi,
                esercizio: e.id,
                nome: e.nome,
                serie: k,
                ripetizioni: aTenuta(e.id) ? 0 : fatte,
                secondi: aTenuta(e.id) ? fatte : 0,
              ),
            );
          }
          if (e.schema.startsWith('spinta')) {
            quanti.add('${e.id}:$n×${x.ripetizioni}→$fatte');
          }
        }
        final fatica = ((sforzo / principali.length * 9).round() + p.umore)
            .clamp(1, 10);
        final min = (durataStimata(passi).inSeconds / 60).round();
        riga.add('F$min\'/${principali.length}es ${quanti.join(' ')} v$fatica');
        storico.add(
          Sessione(id: '$oggi', data: oggi, sport: 'Forza', durataMin: min),
        );
        if (p.vota) {
          voti.add(
            FeedbackSessione(
              data: oggi,
              fatica: fatica,
              completata: completa,
              dolore: p.dolore(i),
            ),
          );
          final n = regola(
            storico: voti,
            faticaObiettivo: 7,
            regolazione: regolazione,
            livello: livello,
            dalCambio: cambioLivello,
            alMassimo: sempreAlMassimo(
              risultatiEsercizi(serie, passati),
              {
                for (final e in catalogo)
                  if (e.corpoLibero) e.id,
              },
              il: oggi,
              dopo: cambioLivello,
            ),
          );
          if (n.livello != livello) {
            riga.add('[$livello→${n.livello}]');
            cambioLivello = oggi;
          }
          regolazione = n.regolazione;
          livello = n.livello;
        }
        forza *= 1.012;
        continue;
      }
      final g = generaPianoEndurance(
        piano: piano,
        storico: storico,
        sport: attivi,
        inizio: _lunedi,
        da: oggi,
        esiti: esiti,
        principiante: p.livello == 'principiante',
        lungo: !p.subito,
      );
      final passi = g.passi
          .where((x) => x.id == '${prefissoEndurance(r.sport)}${isoData(oggi)}')
          .toList();
      final tipo = g.tipi[(oggi, r.sport)] ?? '';
      final x = passi.firstWhere((x) => x.fase == 'principale');
      final d = passi.first.durataTot;
      final tratto = double.tryParse(x.durataMin) ?? d.toDouble();
      final atteso = faticaPrevista(tipo);
      var fatica = (atteso + p.umore).clamp(1, 10).toInt();
      if (r.sport == 'Corsa') {
        fatica = (atteso + p.umore + 2 * math.log(tratto / fiato) / math.ln2)
            .round()
            .clamp(1, 10);
        fiato = math.min(60, fiato * 1.07);
      }
      final quota = x.distanzaM.isNotEmpty ? '${x.distanzaM}m' : x.durataMin;
      riga.add(
        '${tipo.isEmpty ? r.sport : tipo} $d\' '
        '${x.serie.isEmpty ? '' : '${x.serie}×'}$quota v$fatica',
      );
      storico.add(
        Sessione(
          id: '$oggi',
          data: oggi,
          sport: r.sport,
          tipo: tipo,
          durataMin: d - 1,
          distanzaKm: r.sport == 'Nuoto' ? metriDi(passi) / 1000 : 0,
        ),
      );
      if (p.vota) {
        final f = FeedbackSessione(
          data: oggi,
          sport: r.sport,
          fatica: fatica,
          dolore: p.dolore(i),
        );
        (esiti[r.sport] ??= []).add((oggi, valutaSeduta(f: f, atteso: atteso)));
      }
    }
    out.writeln('${'${w + 1}'.padLeft(2)}  ${riga.join(' | ')}');
  }
  if (provati > 0) {
    final ripetuta = sedute.values.reduce(math.max);
    out.writeln(
      '   esercizi diversi ${usati.length}, allungamenti ${allungamenti.length}, '
      'troppo difficili ${100 * troppo ~/ provati}%, '
      'troppo facili ${100 * facili ~/ provati}%, '
      'stessa seduta al massimo $ripetuta volte, '
      'in circuito ${100 * inCircuito ~/ provati}%, '
      'facili fuori dal circuito ${100 * faciliNormali ~/ provati}%',
    );
  }
}
