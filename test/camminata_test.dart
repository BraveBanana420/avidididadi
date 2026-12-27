import 'dart:io';

import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/assistente.dart';
import 'package:allenamenti_app/attivita.dart';
import 'package:allenamenti_app/benvenuto.dart';
import 'package:allenamenti_app/esecuzione.dart';
import 'package:allenamenti_app/generatore_endurance.dart';
import 'package:allenamenti_app/glossario.dart';
import 'package:allenamenti_app/l10n/lingua.dart';
import 'package:allenamenti_app/l10n/vocabolario.dart';
import 'package:allenamenti_app/models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _lunedi = DateTime(2026, 12, 28);

/// Lunedì, mercoledì e sabato, dal giorno [da] in poi.
List<PianoRiga> _piano(String sport, {DateTime? da, int minuti = 30}) => [
  for (var w = -1; w < 8; w++)
    for (final g in [0, 2, 5])
      if (DateTime(2026, 12, 28 + 7 * w + g) case final d
          when !d.isBefore(da ?? _lunedi))
        PianoRiga(data: d, fascia: 'Mattina', sport: sport, durataMin: minuti),
];

PianoEndurance _genera(
  String sport, {
  List<PianoRiga>? piano,
  DateTime? inizio,
  DateTime? da,
  List<Sessione> storico = const [],
  bool principiante = true,
}) => generaPianoEndurance(
  piano: piano ?? _piano(sport),
  storico: storico,
  sport: {sport},
  inizio: inizio ?? _lunedi,
  da: da ?? _lunedi,
  principiante: principiante,
);

/// Tipi e minuti delle sedute della settimana [w].
List<(String, int)> _settimana(PianoEndurance p, String sport, int w) => [
  for (final g in [0, 2, 5])
    if (DateTime(2026, 12, 28 + 7 * w + g) case final d
        when p.tipi.containsKey((d, sport)))
      (
        p.tipi[(d, sport)]!,
        p.passi
            .firstWhere(
              (x) => x.id == '${prefissoEndurance(sport)}${isoData(d)}',
            )
            .durataTot,
      ),
];

Sessione _fatta(DateTime d, String sport, int minuti) => Sessione(
  id: 'x-${isoData(d)}',
  data: d,
  sport: sport,
  tipo: '',
  durataMin: minuti,
  fonte: 'app',
);

void main() {
  tearDown(() => usaLingua('it'));

  group('camminata nel piano', () {
    test('si sceglie come gli altri sport', () {
      expect(attivitaDaScegliere, contains('Camminata'));
      expect(sportBenvenuto.keys, contains('Camminata'));
      expect(sportDeiMenu({'Camminata'}), ['Camminata', 'Riposo']);
      expect(sportBenvenuto.keys.toSet(), attivitaDaScegliere.toSet());
    });

    test('principiante: un mese facile, poi il passo svelto', () {
      final p = _genera('Camminata');
      expect(_settimana(p, 'Camminata', 0), [
        ('Passeggiata', 30),
        ('Passeggiata', 30),
        ('Camminata lunga', 30),
      ]);
      expect(_settimana(p, 'Camminata', 2).last, ('Camminata lunga', 35));
      expect(_settimana(p, 'Camminata', 3).first.$2, 25); // più leggera
      expect(_settimana(p, 'Camminata', 4)[1].$1, 'Passo svelto');
      expect(p.passi.any((x) => x.descrizione.contains('Corsa')), isFalse);
    });

    test('i passi del passo svelto durano quanto la seduta', () {
      for (final minuti in [20, 30, 45, 60]) {
        final p = _genera(
          'Camminata',
          piano: _piano('Camminata', minuti: minuti),
          principiante: false,
        );
        final id = 'camminata_2026-12-30';
        final passi = p.passi.where((x) => x.id == id).toList();
        expect(p.tipi[(DateTime(2026, 12, 30), 'Camminata')], 'Passo svelto');
        final s = blocchiDa(passi).fold(0, (t, b) => t + (b.secondi ?? 0));
        expect(s / 60, closeTo(minuti, 5), reason: '$minuti min');
      }
    });

    test('un\'escursione lunga non diventa la seduta della settimana', () {
      final p = _genera(
        'Camminata',
        storico: [_fatta(DateTime(2026, 12, 20), 'Camminata', 300)],
      );
      expect(_settimana(p, 'Camminata', 1).last.$2, lessThanOrEqualTo(120));
    });

    test('due passi sotto casa non accorciano il piano', () {
      final p = _genera(
        'Camminata',
        storico: [_fatta(DateTime(2026, 12, 23), 'Camminata', 10)],
      );
      expect(_settimana(p, 'Camminata', 0).map((x) => x.$2), [30, 30, 30]);
    });

    test('ogni tipo ha una spiegazione e si traduce', () {
      for (final t in ['Passeggiata', 'Passo svelto', 'Camminata lunga']) {
        expect(spiegaSeduta('Camminata', t), isNotNull, reason: t);
      }
      usaLingua('en');
      expect(mostra('Passo svelto'), 'Brisk walk');
      expect(mostraTesto('Camminata a passo svelto'), 'Brisk walk');
      expect(mostraTesto('Passo svelto · 30 min'), 'Brisk walk · 30 min');
    });

    test('l\'assistente può spostarla', () {
      final r = estraiProposta(
        '```json\n{"modifiche": [{"azione": "sposta", '
        '"data": "2026-12-28", "sport": "Camminata", '
        '"nuova_data": "2026-12-29", "motivo": "x"}]}\n```',
      );
      final e = valutaProposta(_piano('Camminata'), r.$2!, _lunedi);
      expect(e.scartate, isEmpty);
    });
  });

  group('inizio dei blocchi', () {
    test('fino a giovedì conta questa settimana, poi da lunedì', () {
      expect(inizioBlocchi(DateTime(2026, 12, 21)), DateTime(2026, 12, 21));
      expect(inizioBlocchi(DateTime(2026, 12, 24)), DateTime(2026, 12, 24));
      for (final g in [25, 26, 27]) {
        expect(inizioBlocchi(DateTime(2026, 12, g)), _lunedi, reason: '$g');
      }
    });

    test('chi comincia di domenica ha 4 settimane di corsa e camminata', () {
      final domenica = DateTime(2026, 12, 27);
      final p = _genera('Corsa', inizio: inizioBlocchi(domenica), da: domenica);
      for (var w = 0; w < 4; w++) {
        for (final (tipo, _) in _settimana(p, 'Corsa', w)) {
          expect(tipo, isIn(['Lento', 'Lungo']), reason: 'settimana $w');
        }
      }
      expect(_settimana(p, 'Corsa', 2).first.$2, 30);
      expect(_settimana(p, 'Corsa', 3).first.$2, 25); // la leggera è la quarta
      expect(_settimana(p, 'Corsa', 4)[1].$1, 'Fartlek');
    });

    test('la prima settimana incompleta non accorcia le successive', () {
      // Comincia di sabato: una seduta, poi da lunedì la settimana intera.
      final sabato = DateTime(2026, 12, 26);
      final piano = _piano('Corsa', da: sabato);
      for (final (da, storico) in [
        (sabato, <Sessione>[]),
        (_lunedi, [_fatta(sabato, 'Corsa', 30)]),
      ]) {
        final p = _genera(
          'Corsa',
          piano: piano,
          inizio: inizioBlocchi(sabato),
          da: da,
          storico: storico,
        );
        expect(_settimana(p, 'Corsa', 0).map((x) => x.$2), [
          30,
          30,
          30,
        ], reason: '$da');
      }
    });

    test('a metà settimana contano anche le sedute già fatte', () {
      final p = _genera(
        'Corsa',
        da: DateTime(2027, 1, 6),
        storico: [
          for (final g in [28, 30, 33, 35])
            _fatta(DateTime(2026, 12, g), 'Corsa', 30),
        ],
      );
      expect(_settimana(p, 'Corsa', 2).first.$2, 30);
    });
  });

  group('configurazione guidata', () {
    late Directory dati;
    TestWidgetsFlutterBinding.ensureInitialized();
    setUp(() {
      dati = Directory.systemTemp.createTempSync('camminata');
      final m =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      m.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => dati.path,
      );
      m.setMockMethodCallHandler(
        const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
        (_) async => null,
      );
    });
    tearDown(() => dati.deleteSync(recursive: true));

    Future<AppState> configura(List<String> sport, String livello) async {
      final s = AppState();
      await s.configuraDaZero(
        nome: 'Marco',
        sport: sport,
        giorni: 3,
        minuti: 30,
        livello: livello,
      );
      return s;
    }

    test(
      'senza forza il livello si salva e il piano parte camminando',
      () async {
        final s = await configura(['Corsa'], 'principiante');
        expect(s.profilo.livello, 'principiante');
        expect(
          File('${dati.path}/profilo.csv').readAsStringSync(),
          contains('principiante'),
        );
        final r = s.piano.first;
        expect(
          s.passiSeduta(r.data, r.sport, r.tipo).single.descrizione,
          contains('camminata'),
        );
      },
    );

    test('corsa e camminata: tutte le sedute hanno i loro passi', () async {
      final s = await configura(['Corsa', 'Camminata'], 'principiante');
      expect(s.piano.map((r) => r.sport).toSet(), {'Corsa', 'Camminata'});
      for (final r in s.piano) {
        final passi = s.passiSeduta(r.data, r.sport, r.tipo);
        expect(passi, isNotEmpty, reason: '${r.data} ${r.sport}');
        expect(passi.first.sport, r.sport);
      }
    });
  });
}
