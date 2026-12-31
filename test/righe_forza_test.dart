import 'package:allenamenti_app/circuito.dart';
import 'package:allenamenti_app/esecuzione.dart';
import 'package:allenamenti_app/intervalli.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/registro_forza.dart';
import 'package:allenamenti_app/riepilogo_forza.dart';
import 'package:allenamenti_app/righe_forza.dart';
import 'package:allenamenti_app/scheda.dart';
import 'package:flutter_test/flutter_test.dart';

/// Il circuito vero del 31 dicembre: finito con la freccia, quindi con tutti i
/// tempi e nessuna ripetizione scritta.
void main() {
  final giorno = DateTime(2026, 12, 31);
  IntervalloFatto t(
    String nome,
    int s, {
    String fase = 'principale',
    int previsto = 0,
  }) => IntervalloFatto(
    recupero: nome.isEmpty,
    inizioS: 0,
    secondi: s,
    previstoS: previsto,
    nome: nome,
    fase: fase,
  );
  WorkoutStep passo(
    String nome,
    String rip, {
    String fase = 'principale',
    String serie = '2',
  }) => WorkoutStep(
    id: 'circuito-1',
    sport: 'Forza',
    nome: 'Circuito busto viaggio 4 giri',
    durataTot: 0,
    ordine: 1,
    fase: fase,
    descrizione: nome,
    serie: serie,
    ripetizioni: rip,
    distanzaM: '',
    durataMin: '',
    intensita: '',
    recuperoS: '',
    note: '',
  );
  final tratti = [
    t('Circonduzioni delle braccia', 21, fase: 'riscaldamento'),
    t('Piegamenti sulle braccia 1/2', 47),
    t('', 10, previsto: 10),
    t('Dead bug 1/2', 51),
    t('', 60, previsto: 60),
    t('Piegamenti sulle braccia 2/2', 45),
    t('', 10, previsto: 10),
    t('Dead bug 2/2', 4), // saltato davvero
    t('Allungamento della spalla 1/2', 30, fase: 'mobilità', previsto: 30),
    t('', 5, fase: 'mobilità', previsto: 5),
    t('Allungamento della spalla 1/2', 30, fase: 'mobilità', previsto: 30),
  ];
  final passi = [
    passo('Circonduzioni delle braccia', '15', fase: 'riscaldamento'),
    passo('Piegamenti sulle braccia', '20'),
    passo('Dead bug', '12 per lato'),
    passo('Allungamento della spalla', '30 s per lato', fase: 'mobilità'),
  ];

  test('le ripetizioni perse tornano dal programma, i saltati no', () {
    final s = serieConMancanti(const {}, tratti, passi, giorno);
    expect(s['Piegamenti sulle braccia']!.map((x) => x.ripetizioni), [20, 20]);
    expect(s['Dead bug']!.map((x) => x.ripetizioni), [12]);
    expect(s.containsKey('Allungamento della spalla'), isFalse);
  });

  test('quelle scritte valgono più del programma', () {
    final s = serieConMancanti(
      {
        'Piegamenti sulle braccia': [
          SerieFatta(
            data: giorno,
            esercizio: 'Pushups',
            nome: 'Piegamenti sulle braccia',
            serie: 1,
            ripetizioni: 17,
          ),
        ],
      },
      tratti,
      passi,
      giorno,
    );
    expect(s['Piegamenti sulle braccia']!.map((x) => x.ripetizioni), [17, 20]);
  });

  test('il giro una volta sola, le ripetizioni accanto al nome', () {
    final r = righeForza(
      tratti,
      serieConMancanti(const {}, tratti, passi, giorno),
      perLato: {'Dead bug'},
    );
    expect(r.map((x) => x.giro).where((g) => g.isNotEmpty), [
      'Serie 1 di 2',
      'Serie 2 di 2',
    ]);
    expect(r[1].giro, 'Serie 1 di 2');
    expect(r[0].titolo, 'Circonduzioni delle braccia x15');
    expect(r[1].titolo, 'Piegamenti sulle braccia x20');
    expect(r[3].titolo, 'Dead bug x12 per lato');
    expect(r[7].titolo, 'Dead bug');
    expect(r[8].titolo, 'Allungamento della spalla · Lato destro');
    expect(r[10].titolo, 'Allungamento della spalla · Lato sinistro');
  });

  test('nelle serie di fila il numero resta accanto al nome', () {
    final fila = [t('Squat 1/2', 40), t('', 60), t('Squat 2/2', 40)];
    final r = righeForza(
      fila,
      serieConMancanti(const {}, fila, [passo('Squat', '8-10')], giorno),
    );
    expect(r.every((x) => x.giro.isEmpty), isTrue);
    expect(r[0].titolo, 'Squat 1/2 x8');
    expect(r[2].titolo, 'Squat 2/2 x8');
  });

  test('il circuito del 31 dicembre: 488 ripetizioni', () {
    const quante = {
      'Piegamenti sulle braccia': 15,
      'Superman con trazione': 15,
      'Piegamenti a presa stretta': 10,
      'Alzate a W a pancia in giù': 12,
      'Dead bug': 20,
      'Plank con tocco delle spalle': 20,
      'Mountain climber': 30,
    };
    final fatti = [
      for (var g = 1; g <= 4; g++)
        for (final nome in quante.keys) t('$nome $g/4', 14 + g),
    ];
    final serie = serieConMancanti(const {}, fatti, [
      for (final e in quante.entries) passo(e.key, '${e.value}', serie: '4'),
    ], giorno);
    final r = riepilogoForza(serie, fatti, const []);
    expect(r.ripetizioni, 488);
    expect(r.esercizi, hasLength(7));
    final righe = righeForza(fatti, serie);
    expect(righe.first, (
      giro: 'Serie 1 di 4',
      titolo: 'Piegamenti sulle braccia x15',
    ));
    expect(righe.where((x) => x.giro.isNotEmpty), hasLength(4));
  });

  test('defaticamento per lato: nessun titolo di serie', () {
    IntervalloFatto a(String nome) =>
        t(nome, 30, fase: 'defaticamento', previsto: 30);
    final r = righeForza([
      a('Allungamento della spalla 1/2'),
      a('Allungamento della spalla 1/2'),
      a('Allungamento dei tricipiti 1/2'),
      a('Allungamento dei tricipiti 1/2'),
      a('Cobra'),
    ], const {});
    expect(r.every((x) => x.giro.isEmpty), isTrue);
    expect(r.map((x) => x.titolo), [
      'Allungamento della spalla · Lato destro',
      'Allungamento della spalla · Lato sinistro',
      'Allungamento dei tricipiti · Lato destro',
      'Allungamento dei tricipiti · Lato sinistro',
      'Cobra',
    ]);
  });

  // Dai blocchi veri dell'allenamento: due giri con un esercizio per lato.
  test('circuito con un esercizio per lato: un titolo per giro', () {
    EsercizioScheda e(String nome, String rip) => EsercizioScheda(
      esercizio: '',
      nome: nome,
      serie: 2,
      ripetizioni: rip,
      recuperoS: 10,
      circuito: 1,
      recuperoGiriS: 60,
    );
    final blocchi = blocchiDa(
      passiCircuito('A', [
        e('Squat', '20'),
        e('Plank laterale', '30 s per lato'),
        e('Mountain climber', '30'),
      ], id: 'c'),
    );
    final fatti = intervalliDaTratti(
      blocchi,
      trattiDaTempi({
        for (var k = 0; k < blocchi.length; k++) k: const Duration(seconds: 30),
      }, giorno),
    );
    final r = righeForza(fatti, const {});
    expect(r.map((x) => x.giro).where((g) => g.isNotEmpty), [
      'Serie 1 di 2',
      'Serie 2 di 2',
    ]);
    expect(r.map((x) => x.titolo).where((x) => x.startsWith('Plank')), [
      'Plank laterale · Lato destro',
      'Plank laterale · Lato sinistro',
      'Plank laterale · Lato destro',
      'Plank laterale · Lato sinistro',
    ]);
  });
}
