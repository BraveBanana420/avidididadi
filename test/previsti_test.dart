import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/brick.dart';
import 'package:allenamenti_app/circuito.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/scheda.dart';
import 'package:allenamenti_app/screens/calendar_screen.dart';
import 'package:allenamenti_app/screens/circuito_screen.dart';
import 'package:allenamenti_app/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _circuito = Circuito(
  id: 'c1',
  nome: 'HIIT breve',
  esercizi: [
    EsercizioScheda(nome: 'Plank', serie: 3, ripetizioni: '30 s', circuito: 1),
    EsercizioScheda(nome: 'Squat', serie: 3, ripetizioni: '12', circuito: 1),
  ],
);
const _brick = Brick(
  id: 'b1',
  nome: 'Bici e poi corsa',
  parti: [
    ParteBrick(sport: 'Bici', tipo: '', nome: 'Bici'),
    ParteBrick(sport: 'Corsa', tipo: '', nome: 'Corsa'),
  ],
);

PianoRiga _riga(DateTime d, String sport, [String tipo = '']) =>
    PianoRiga(data: d, fascia: 'Sera', sport: sport, tipo: tipo, durataMin: 40);

Sessione _fatta(String id, DateTime d, String sport) =>
    Sessione(id: id, data: d, sport: sport, durataMin: 40);

BrickFatto _brickFatto(DateTime d) => BrickFatto(
  id: 'f1',
  idBrick: 'b1',
  nome: 'Bici e poi corsa',
  tappe: [
    for (final (i, s) in ['Bici', 'Corsa'].indexed)
      TappaFatta(
        idSessione: 'b-$s',
        sport: s,
        inizio: d.add(Duration(hours: 9 + i)),
        fine: d.add(Duration(hours: 9 + i, minutes: 40)),
      ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('la settimana', () {
    // La settimana dal 28 dicembre 2026, vista mercoledì 30.
    final lunedi = DateTime(2026, 12, 28), oggi = DateTime(2026, 12, 30);
    DateTime g(int n) => DateTime(2026, 12, 28 + n);

    test('non è completa con un circuito e una corsa ancora da fare', () {
      final s = AppState()
        ..piano = [
          _riga(g(0), 'Corsa'),
          _riga(g(2), 'Corsa'),
          _riga(g(5), 'Corsa', 'Lungo'),
        ]
        ..circuiti = [_circuito]
        ..circuitiPiano = [(data: g(3), idCircuito: 'c1', fatto: false)]
        ..sessioni = [
          _fatta('1', g(0), 'Corsa'),
          _fatta('2', g(1), 'Forza'), // fuori dal piano
          _fatta('3', g(2), 'Corsa'),
        ];
      var a = s.avanzamento(lunedi, oggi);
      expect((a.fatte, a.previste, a.completata), (3, 5, false));

      s.circuitiPiano = [(data: g(3), idCircuito: 'c1', fatto: true)];
      s.sessioni = [
        ...s.sessioni,
        _fatta('4', g(3), 'Forza'),
        _fatta('5', g(5), 'Corsa'),
      ];
      a = s.avanzamento(lunedi, g(6));
      expect((a.fatte, a.previste, a.completata), (5, 5, true));
    });

    test('un circuito fatto non copre una corsa saltata', () {
      final s = AppState()
        ..piano = [_riga(g(0), 'Corsa')]
        ..circuiti = [_circuito]
        ..circuitiPiano = [(data: g(1), idCircuito: 'c1', fatto: true)]
        ..sessioni = [_fatta('1', g(1), 'Forza')];
      final a = s.avanzamento(lunedi, oggi);
      expect((a.fatte, a.previste, a.completata), (1, 2, false));
      expect(a.saltate, [(g(0), 'Corsa')]);
    });

    test('un brick vale un allenamento, non uno per sport', () {
      final s = AppState()
        ..brick = [_brick]
        ..brickPiano = [(data: g(1), idBrick: 'b1')]
        ..brickFatti = [_brickFatto(g(1))]
        ..sessioni = [
          _fatta('b-Bici', g(1), 'Bici'),
          _fatta('b-Corsa', g(1), 'Corsa'),
        ];
      final a = s.avanzamento(lunedi, oggi);
      expect((a.fatte, a.previste, a.completata), (1, 1, true));
    });

    test('un circuito passato e non fatto è saltato', () {
      final s = AppState()
        ..circuiti = [_circuito]
        ..circuitiPiano = [(data: g(0), idCircuito: 'c1', fatto: false)];
      final a = s.avanzamento(lunedi, oggi);
      expect((a.fatte, a.previste), (0, 1));
      expect(a.saltate, [(g(0), 'HIIT breve')]);
    });

    test('senza niente in programma non è una settimana completa', () {
      final s = AppState()..sessioni = [_fatta('1', g(0), 'Corsa')];
      final a = s.avanzamento(lunedi, oggi);
      expect((a.fatte, a.previste, a.completata), (1, 0, false));
    });
  });

  test('ogni sport del piano è previsto, tranne riposo e quelli fatti', () {
    final d = DateTime(2026, 12, 31);
    const sport = [
      'Forza',
      'Corsa',
      'Camminata',
      'Nuoto',
      'Bici',
      'Mobilità',
      'Arrampicata',
      'Attività libera',
    ];
    final s = AppState()
      ..piano = [
        for (final x in [...sport, 'Riposo']) _riga(d, x),
      ]
      ..sessioni = [_fatta('1', d, 'Nuoto')];
    expect(s.previstiIl(d).expand((p) => p.sport), [
      for (final x in sport)
        if (x != 'Nuoto') x,
    ]);
  });

  test('gli esercizi in arrivo comprendono circuiti e brick', () {
    final d = soloData(DateTime.now());
    const e = EsercizioScheda(esercizio: 'plank', nome: 'Plank');
    const f = EsercizioScheda(esercizio: 'squat', nome: 'Squat');
    final s = AppState()
      ..circuiti = [
        const Circuito(id: 'c', nome: 'C', esercizi: [e]),
      ]
      ..circuitiPiano = [(data: d, idCircuito: 'c', fatto: false)]
      ..brick = [
        const Brick(
          id: 'b',
          nome: 'B',
          parti: [
            ParteBrick(sport: 'Forza', tipo: '', nome: 'Forza', esercizi: [f]),
            ParteBrick(sport: 'Corsa', tipo: '', nome: 'Corsa'),
          ],
        ),
      ]
      ..brickPiano = [(data: d, idBrick: 'b')];
    expect(s.eserciziInArrivo(2), containsAll(['plank', 'squat']));
  });

  testWidgets('Prossimi: circuiti, brick e arrampicata in ordine di data', (
    t,
  ) async {
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 2.6;
    addTearDown(t.view.reset);
    final o = soloData(DateTime.now());
    DateTime tra(int n) => DateTime(o.year, o.month, o.day + n);
    final s = AppState()
      ..piano = [
        _riga(tra(3), 'Arrampicata'),
        _riga(tra(4), 'Corsa', 'Lento'),
        _riga(tra(5), 'Corsa', 'Lungo'),
      ]
      ..circuiti = [_circuito]
      ..circuitiPiano = [(data: tra(1), idCircuito: 'c1', fatto: false)]
      ..brick = [_brick]
      ..brickPiano = [(data: tra(2), idBrick: 'b1')];
    await t.pumpWidget(
      MaterialApp(
        theme: creaTema(Brightness.dark),
        home: Scaffold(body: CalendarScreen(state: s)),
      ),
    );
    await t.pump(const Duration(seconds: 1));
    final righe = [
      'Forza: HIIT breve',
      'Bici e poi corsa',
      'Arrampicata',
      'Corsa: Lento',
    ].map((x) => t.getTopLeft(find.text(x)).dy).toList();
    expect(righe, [...righe]..sort());
    expect(find.text('Corsa: Lungo'), findsNothing); // solo i primi quattro

    await t.tap(find.text('Forza: HIIT breve'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(SessioneCircuitoScreen), findsOneWidget);
  });
}
