import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/progressi_semplici.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final oggi = DateTime(2026, 12, 1); // martedì
  Sessione s(
    String id,
    DateTime d,
    String sport,
    int min, [
    double km = 0,
  ]) => Sessione(id: id, data: d, sport: sport, durataMin: min, distanzaKm: km);

  // Un principiante: corse corte, una camminata lunga, un po' di palestra.
  final sessioni = [
    s('a', DateTime(2025, 6, 10), 'Corsa', 25, 3.2),
    s('b', DateTime(2026, 3, 4), 'Corsa', 33, 5.1),
    s('c', DateTime(2026, 11, 17), 'Camminata', 95, 7.4),
    s('d', DateTime(2026, 11, 24), 'Forza', 40),
    s('e', DateTime(2026, 11, 26), 'Corsa', 30, 4.62),
    s('f', DateTime(2026, 12, 1), 'Corsa', 39, 6.1),
    // Un GPS impazzito: 6 km in 10 minuti non è una corsa vera.
    s('g', DateTime(2026, 12, 1), 'Corsa', 10, 6),
  ];

  group('totali del periodo', () {
    test('questo mese conta solo da dicembre', () {
      final t = totaliSemplici(sessioni, PeriodoSemplice.mese, oggi);
      expect(t.allenamenti, 2);
      expect(t.km, closeTo(12.1, 0.01));
      expect(t.ore, closeTo(49 / 60, 0.001));
    });

    test('quest\'anno lascia fuori il 2025', () {
      final t = totaliSemplici(sessioni, PeriodoSemplice.anno, oggi);
      expect(t.allenamenti, 6);
    });

    test('da sempre conta tutto', () {
      final t = totaliSemplici(sessioni, PeriodoSemplice.sempre, oggi);
      expect(t.allenamenti, 7);
    });

    test('il futuro non conta', () {
      final t = totaliSemplici([
        ...sessioni,
        s('x', DateTime(2026, 12, 3), 'Corsa', 30, 5),
      ], PeriodoSemplice.mese, oggi);
      expect(t.allenamenti, 2);
    });
  });

  group('record', () {
    final r = recordSemplici(sessioni, oggi);

    test('corsa più lunga senza la corsa sbagliata del GPS', () {
      expect(r.corsaPiuLunga, 6.1);
    });

    test('passo migliore solo sulle corse di almeno 5 km', () {
      // 33 min su 5,1 km = 6:28 /km; 39 min su 6,1 km = 6:24 /km.
      expect(fmtPassoKm(r.passoMigliore!), '6:24');
    });

    test('allenamento più lungo con il suo sport', () {
      expect(r.allenamentoPiuLungo, (95, 'Camminata'));
    });

    test('settimane di fila', () {
      // Settimane del 16, 23 e 30 novembre: tre di fila.
      expect(r.settimaneDiFila, 3);
    });

    test('senza corse non c\'è il record di corsa', () {
      final r = recordSemplici([s('d', oggi, 'Forza', 40)], oggi);
      expect(r.corsaPiuLunga, isNull);
      expect(r.passoMigliore, isNull);
      expect(r.allenamentoPiuLungo, (40, 'Forza'));
    });
  });
}
