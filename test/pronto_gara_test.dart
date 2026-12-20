import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/obiettivo.dart';
import 'package:allenamenti_app/pronto_gara.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Domenica 20 dicembre 2026, triathlon olimpico il 15 maggio 2027.
  final oggi = DateTime(2026, 12, 20);
  final olimpico = Obiettivo(
    sport: 'Triathlon',
    gara: 'olimpico',
    data: DateTime(2027, 5, 15),
  );
  var n = 0;
  DateTime fa(int giorni) => DateTime(oggi.year, oggi.month, oggi.day - giorni);
  Sessione s(int giorni, String sport, double km, int min) => Sessione(
    id: 's${n++}',
    data: fa(giorni),
    sport: sport,
    distanzaKm: km,
    durataMin: min,
  );

  // Un inverno di preparazione: nuoto, bici e corsa ogni settimana.
  final inverno = [
    s(3, 'Nuoto', 1.2, 35),
    s(10, 'Nuoto', 1.0, 30),
    s(5, 'Bici', 35, 75),
    s(12, 'Bici', 28, 60),
    s(2, 'Corsa', 8, 44),
    s(9, 'Corsa', 6, 34),
    s(60, 'Corsa', 15, 90), // troppo vecchia: non conta
  ];

  group('indicatori', () {
    test('triathlon: la seduta più lunga di ogni sport', () {
      final p = prontoGara(olimpico, inverno, const [], oggi)!;
      expect([for (final v in p.voci) v.sport], ['Nuoto', 'Bici', 'Corsa']);
      expect([for (final v in p.voci) v.fatto], [1.2, 35, 8]);
      expect([for (final v in p.voci) v.serve], [1.5, 50, 12]);
      expect(p.quota, closeTo((0.8 + 0.7 + 8 / 12) / 3, 1e-9));
    });

    test('oltre quello che serve non conta di più', () {
      final p = prontoGara(
        olimpico,
        [s(1, 'Nuoto', 2.5, 60), s(2, 'Bici', 80, 180), s(3, 'Corsa', 15, 85)],
        const [],
        oggi,
      )!;
      expect(p.quota, 1.0);
    });

    test('mezza maratona: lungo e km a settimana', () {
      final mezza = Obiettivo(
        sport: 'Corsa',
        gara: 'mezza',
        data: DateTime(2027, 3, 21),
      );
      final p = prontoGara(
        mezza,
        [
          for (var w = 0; w < 4; w++) ...[
            s(1 + 7 * w, 'Corsa', 9, 50),
            s(4 + 7 * w, 'Corsa', 6, 33),
            s(6 + 7 * w, 'Corsa', 15, 88),
          ],
        ],
        const [],
        oggi,
      )!;
      expect(p.voci.map((v) => v.tipo), [
        TipoVoceGara.lungo,
        TipoVoceGara.volume,
      ]);
      expect(p.voci.first.fatto, 15);
      expect(p.voci.last.fatto, 30); // 9 + 6 + 15 a settimana
    });

    test('gara passata: niente', () {
      final vecchia = Obiettivo(
        sport: 'Corsa',
        gara: '10k',
        data: DateTime(2026, 10, 4),
      );
      expect(prontoGara(vecchia, inverno, const [], oggi), isNull);
    });
  });

  group('dove conviene essere', () {
    test('a cinque mesi dalla gara basta il 30%', () {
      expect(quotaAttesa(olimpico, oggi), 0.3);
    });

    test('allo scarico si è pronti', () {
      expect(quotaAttesa(olimpico, DateTime(2027, 5, 1)), 1.0);
    });

    test('a metà marzo circa due terzi', () {
      // 9 settimane alla gara, 7 al picco.
      expect(
        quotaAttesa(olimpico, DateTime(2027, 3, 13)),
        closeTo(1 - 7 / 24, 1e-9),
      );
    });

    test('andamento rispetto alla tacca', () {
      ProntoGara p(double q) => ProntoGara(
        voci: const [],
        quota: q,
        attesa: 0.5,
        previsto: const TempoPrevisto(null, {}),
      );
      expect(p(0.4).andamento, Andamento.indietro);
      expect(p(0.47).andamento, Andamento.inLinea);
      expect(p(0.7).andamento, Andamento.avanti);
    });
  });

  group('tempo previsto', () {
    test('Riegel: 10 km da 5 km in 25 minuti', () {
      expect(riegel(25 * 60, 5, 10), closeTo(3127, 1));
    });

    test('triathlon: frazioni, corsa da stanchi e cambi', () {
      final t = tempoPrevisto(olimpico, inverno, oggi, passoCritico: 110);
      final nuoto = (1.5 * 10 * 113).round();
      final bici = riegel(75 * 60, 35, 40).round();
      final corsa = (riegel(44 * 60, 8, 10).round() * 1.05).round();
      expect(t.frazioni, {'Nuoto': nuoto, 'Bici': bici, 'Corsa': corsa});
      expect(t.totale, nuoto + bici + corsa + 4 * 60);
      expect(fmtTempoGara(t.totale!), '2:57:10');
    });

    test('senza passo critico il nuoto si stima dalle nuotate', () {
      final t = tempoPrevisto(olimpico, inverno, oggi);
      // La nuotata migliore: 1,2 km in 35 minuti.
      expect(t.frazioni['Nuoto'], riegel(35 * 60, 1.2, 1.5).round());
    });

    test('manca la bici: niente totale, ma le altre frazioni sì', () {
      final t = tempoPrevisto(olimpico, [
        for (final x in inverno)
          if (x.sport != 'Bici') x,
      ], oggi);
      expect(t.totale, isNull);
      expect(t.frazioni.keys, ['Nuoto', 'Corsa']);
    });

    test('una corsetta di 2 km non basta per stimare la maratona', () {
      final m = Obiettivo(
        sport: 'Corsa',
        gara: 'maratona',
        data: DateTime(2027, 4, 11),
      );
      expect(tempoPrevisto(m, [s(1, 'Corsa', 8, 44)], oggi).totale, isNull);
      expect(tempoPrevisto(m, [s(1, 'Corsa', 12, 66)], oggi).totale, isNotNull);
    });

    test('formato', () {
      expect(fmtTempoGara(48 * 60 + 30), '48:30');
      expect(fmtTempoGara(2 * 3600 + 41 * 60 + 5), '2:41:05');
    });
  });

  test('costanza: fatte e saltate delle ultime 4 settimane', () {
    // Lunedì 14 dicembre: la settimana prima va dal 7 al 13.
    PianoRiga r(DateTime d, String sport) =>
        PianoRiga(data: d, fascia: '', sport: sport, durataMin: 45);
    final piano = [
      r(DateTime(2026, 12, 8), 'Corsa'),
      r(DateTime(2026, 12, 10), 'Bici'),
      r(DateTime(2026, 12, 12), 'Nuoto'),
      r(DateTime(2026, 12, 19), 'Corsa'), // questa settimana: non conta
    ];
    final fatte = [
      Sessione(id: 'a', data: DateTime(2026, 12, 8), sport: 'Corsa'),
      Sessione(id: 'b', data: DateTime(2026, 12, 10), sport: 'Bici'),
    ];
    final p = prontoGara(olimpico, fatte, piano, oggi)!;
    expect((p.fatte, p.previste), (2, 3));
  });
}
