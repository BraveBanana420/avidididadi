import 'dart:convert';
import 'dart:io';

import 'package:allenamenti_app/agente_esterno.dart';
import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/assistente.dart';
import 'package:allenamenti_app/brick.dart';
import 'package:allenamenti_app/brick_agente.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/screens/schede_proposte.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codice = 'AVD-K7Q2XM';
  final oggi = soloData(DateTime.now());
  final domani = DateTime(oggi.year, oggi.month, oggi.day + 1);

  String blocco(Object json) =>
      '<avidididadi codice="$codice">\n${jsonEncode(json)}\n</avidididadi>';

  Map<String, Object?> rulliECorsa({String nome = 'Rulli e corsa'}) => {
    'nome': nome,
    'data': isoData(domani),
    'motivo': 'Prepara il duathlon',
    'parti': [
      {
        'sport': 'Bici',
        'indoor': true,
        'passi': [
          {'fase': 'riscaldamento', 'nome': 'Agile', 'minuti': 7.5},
          {
            'fase': 'principale',
            'nome': 'Ritmo gara',
            'ripeti': 3,
            'minuti': 10,
            'intensita': '80-85%',
            'recupero_s': 180,
          },
        ],
      },
      {'sport': 'Corsa', 'minuti': 20},
    ],
  };

  List<PropostaBrick> leggi(Object brick) => leggiRispostaAgente(
    blocco({
      'brick': [brick],
    }),
    codice,
  ).brick!;

  group('messaggi', () {
    test('conversazione nuova, dati aggiornati e coach: il formato c\'è', () {
      final nuovo = messaggioInizialeAgente(
        codice: codice,
        contesto: 'X',
        oggi: oggi,
      );
      final dati = datiAgente(codice: codice, contesto: 'X', oggi: oggi);
      for (final m in [
        nuovo,
        dati,
        istruzioniAgente(codice),
        istruzioniAssistente('X'),
      ]) {
        // Una volta sola: il messaggio nuovo ha già le istruzioni.
        expect('Per un BRICK'.allMatches(m), hasLength(1));
        expect(m, contains('"parti"'));
      }
      // Nei dati il codice da usare è scritto anche nel formato.
      expect(dati, contains('<avidididadi codice="$codice">'));
    });

    test('l\'esempio del formato è leggibile dall\'app', () {
      final testo = formatoBrick(
        '<avidididadi codice="$codice">',
        '</avidididadi>',
      ).replaceAll('AAAA-MM-GG', isoData(domani));
      final b = leggiRispostaAgente(testo, codice).brick!;
      expect(b, hasLength(2));
      expect(b.first.data, domani);
      expect(b.last.data, isNull);
      expect(b.last.brick.parti.last.libera, isTrue);
    });

    test('nei dati ci sono i brick fatti, con i cambi, e quelli previsti', () {
      final t = DateTime(oggi.year, oggi.month, oggi.day - 2, 9);
      final b = leggi(rulliECorsa()).single.brick;
      final righe = righeBrickAssistente(
        oggi: DateTime.now(),
        salvati: [Brick(id: 'b1', nome: b.nome, parti: b.parti)],
        previsti: [(data: domani, idBrick: 'b1')],
        fatti: [
          BrickFatto(
            id: 'f',
            idBrick: 'b1',
            nome: b.nome,
            tappe: [
              TappaFatta(
                idSessione: 'a',
                sport: 'Bici',
                inizio: t,
                fine: t.add(const Duration(minutes: 60)),
              ),
              TappaFatta(
                idSessione: 'b',
                sport: 'Corsa',
                inizio: t.add(const Duration(minutes: 63)),
                fine: t.add(const Duration(minutes: 93)),
                cambio: const Duration(minutes: 3, seconds: 5),
              ),
            ],
          ),
        ],
      ).join('\n');
      expect(righe, contains('Bici 60:00, T1 3:05, Corsa 30:00'));
      expect(righe, contains('${isoData(domani)} '));
      expect(righe, contains('Corsa 20 min'));
      expect(
        righeBrickAssistente(
          oggi: oggi,
          salvati: const [],
          previsti: const [],
          fatti: const [],
        ),
        isEmpty,
      );
    });
  });

  group('lettura', () {
    test('passi, indoor e minuti arrivano al player', () {
      final p = leggi(rulliECorsa()).single;
      final [bici, corsa] = p.brick.parti;
      expect(p.motivo, 'Prepara il duathlon');
      expect(bici.alChiuso, isTrue);
      expect(bici.usaGps, isFalse);
      expect(bici.passi.first.durataMin, '7,5');
      expect(bici.passi.last.serie, '3');
      expect(bici.passi.last.intensita, '80-85%');
      expect(bici.passi.last.recuperoS, '180');
      expect(corsa.passi.single.durataMin, '20');
      expect(corsa.usaGps, isTrue);
    });

    test('la chat del coach lo legge, anche senza i segni attorno', () {
      final j = jsonEncode({
        'brick': [rulliECorsa()],
      });
      expect(leggiProposta('Ecco <proposta>$j</proposta>').proposta!.brick, [
        isA<PropostaBrick>(),
      ]);
      expect(leggiProposta('Ecco\n```json\n$j\n```').proposta!.brick, [
        isA<PropostaBrick>(),
      ]);
    });

    test('insieme alle sedute da togliere è una risposta con due parti', () {
      final r = leggiRispostaAgente(
        blocco({
          'modifiche': [
            {'azione': 'rimuovi', 'data': isoData(domani), 'sport': 'Bici'},
          ],
          'brick': [rulliECorsa()],
        }),
        codice,
      );
      expect(r.parti, 2);
    });

    test('quello che non va si rifiuta con un messaggio', () {
      Map<String, Object?> con(List<Object?> parti) => {
        'nome': 'X',
        'parti': parti,
      };
      const corsa = {'sport': 'Corsa'};
      for (final b in [
        con([corsa]),
        con(List.filled(partiMaxBrick + 1, corsa)),
        con([
          corsa,
          {'sport': 'Scacchi'},
        ]),
        con([
          corsa,
          {'sport': 'Bici', 'minuti': 900},
        ]),
        con([
          corsa,
          {'sport': 'Bici', 'passi': <Object>[]},
        ]),
        con([
          corsa,
          {
            'sport': 'Bici',
            'esercizi': [
              {'nome': 'Squat'},
            ],
          },
        ]),
        con([corsa, 'Bici']),
        {...rulliECorsa(), 'data': 'domani'},
      ]) {
        expect(() => leggi(b), throwsFormatException, reason: '$b');
      }
    });
  });

  test('stesso nome: si aggiorna quello salvato; nella stessa risposta no', () {
    const vecchio = Brick(id: 'mio', nome: 'rulli e corsa');
    final a = leggi(rulliECorsa()).single;
    final diverso = PropostaBrick(
      Brick(id: '', nome: a.brick.nome, parti: a.brick.parti.reversed.toList()),
    );
    final ids = [
      for (final (b, _) in brickDaSalvare([a, a, diverso], [vecchio], oggi))
        b.id,
    ];
    expect(ids.take(2), ['mio', 'mio']);
    expect(ids.last, isNot('mio'));
  });

  testWidgets('anteprima e salvataggio, anche nel calendario', (t) async {
    final dati = Directory.systemTemp.createTempSync('brick_agente');
    addTearDown(() => dati.deleteSync(recursive: true));
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dati.path,
    );
    final stato = AppState()
      ..piano = [
        PianoRiga(data: domani, fascia: 'Sera', sport: 'Bici', tipo: 'Uscita'),
      ];
    final proposte = leggi(rulliECorsa());
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ListenableBuilder(
              listenable: stato,
              builder: (_, _) => SchedaBrick(state: stato, proposte: proposte),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Brick · Rulli e corsa'), findsOneWidget);
    expect(find.textContaining('Ritmo gara'), findsOneWidget);
    // La bici separata di domani non si tocca, ma si dice.
    expect(find.textContaining('restano in calendario anche'), findsOneWidget);
    await t.runAsync(() async {
      await t.tap(find.text('Salva e metti nel calendario'));
      for (var i = 0; i < 100 && !stato.rispostaApplicata; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await t.pump();
    expect(find.text('Salvato.'), findsOneWidget);
    expect(stato.brickPrevistiIl(domani).single.nome, 'Rulli e corsa');
    expect(stato.piano, hasLength(1));
    expect(stato.contestoAssistente, contains('"Rulli e corsa"'));
    await t.pump(const Duration(seconds: 6));
  });
}
