import 'dart:math' as math;

import 'package:allenamenti_app/generatore_endurance.dart';
import 'package:allenamenti_app/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Il piano di chi si allena da mesi: la durata non può più salire, ma le
/// sedute devono continuare a cambiare, e non crescere mai oltre il tempo
/// scelto, nemmeno dopo anni.

final _inizio = DateTime(2026, 12, 28);

DateTime _giorno(int settimana, int g) =>
    DateTime(_inizio.year, _inizio.month, _inizio.day + 7 * settimana + g);

int _metri(List<WorkoutStep> passi) => passi.fold(
  0,
  (t, p) => t + (int.tryParse(p.distanzaM) ?? 0) * (int.tryParse(p.serie) ?? 1),
);

/// Il blocco che allena, es. "6x3 zona 4 60".
String _seduta(String tipo, List<WorkoutStep> passi) {
  final p = passi.firstWhere((p) => p.fase == 'principale');
  return '$tipo ${p.serie}x${p.distanzaM}${p.durataMin} '
      '${p.intensita} ${p.recuperoS}';
}

/// Le sedute (tipo e passi) di ogni settimana, rifacendo il piano ogni lunedì
/// con quello che si è fatto davvero, come fa l'app.
List<List<(String, List<WorkoutStep>)>> _vivi(
  String sport,
  int settimane, {
  int minuti = 45,
  int? passo,
  bool principiante = false,
  int vasca = 25,
  bool Function(int settimana)? salta,
}) {
  final storico = <Sessione>[];
  final out = <List<(String, List<WorkoutStep>)>>[];
  for (var w = 0; w < settimane; w++) {
    final p = generaPianoEndurance(
      piano: [
        for (var v = 0; v < settimane; v++)
          if (v - w < 2 && w - v < 6)
            for (final g in [0, 2, 5])
              PianoRiga(
                data: _giorno(v, g),
                fascia: 'Mattina',
                sport: sport,
                durataMin: minuti,
              ),
      ],
      storico: storico,
      sport: {sport},
      inizio: _inizio,
      da: _giorno(w, 0),
      passoCritico: passo,
      principiante: principiante,
      vascaM: vasca,
    );
    final sedute = <(String, List<WorkoutStep>)>[];
    for (final g in [0, 2, 5]) {
      final giorno = _giorno(w, g);
      final passi = p.passi
          .where((x) => x.id == '${prefissoEndurance(sport)}${isoData(giorno)}')
          .toList();
      final tipo = p.tipi[(giorno, sport)] ?? '';
      sedute.add((tipo, passi));
      if (salta?.call(w) ?? false) continue;
      storico.add(
        Sessione(
          id: '$giorno',
          data: giorno,
          sport: sport,
          tipo: tipo,
          durataMin: passi.first.durataTot,
          distanzaKm: _metri(passi) / 1000,
        ),
      );
    }
    out.add(sedute);
  }
  return out;
}

void main() {
  test('nuoto: in tre anni i metri stanno sempre nel tempo scelto', () {
    for (final minuti in [30, 45, 60]) {
      for (final passo in [null, 95, 130, 180]) {
        for (final principiante in [false, true]) {
          final chi = "$minuti' passo $passo principiante $principiante";
          final anni = _vivi(
            'Nuoto',
            156,
            minuti: minuti,
            passo: passo,
            principiante: principiante,
          );
          final perSettimana = [
            for (final s in anni)
              s.map((x) => _metri(x.$2)).reduce((a, b) => a + b),
          ];
          final p = passo ?? (principiante ? 170 : 130);
          for (final (w, sedute) in anni.indexed) {
            for (final (_, passi) in sedute) {
              final secondi = passi.fold(0.0, (t, x) {
                final n = int.tryParse(x.serie) ?? 1;
                return t +
                    n * int.parse(x.distanzaM) * p / 100 +
                    (n - 1) * (int.tryParse(x.recuperoS) ?? 0);
              });
              // Seicento metri sono il minimo, anche per chi va piano.
              if (_metri(passi) > 650) {
                expect(
                  secondi / 60,
                  lessThanOrEqualTo(minuti * 1.2),
                  reason: '$chi, settimana ${w + 1}',
                );
              }
            }
          }
          // E non si sgonfiano: il terzo anno vale almeno quanto il quinto mese.
          int anno(int da) =>
              perSettimana.sublist(da, da + 12).reduce((a, b) => a + b);
          expect(anno(144), greaterThanOrEqualTo(anno(12) * 0.95), reason: chi);
        }
      }
    }
  });

  test('dopo mesi le sedute continuano a cambiare', () {
    for (final (sport, passo) in [
      ('Corsa', null),
      ('Bici', null),
      ('Nuoto', 120),
    ]) {
      final piano = _vivi(sport, 48, passo: passo);
      for (var w = 12; w + 8 <= 48; w += 4) {
        Set<String> blocco(int da) => {
          for (var i = da; i < da + 3; i++)
            for (final (t, p) in piano[i])
              if (!{
                'Lento',
                'Uscita',
                'Tecnica',
                'Lungo',
                'Uscita lunga',
              }.contains(t))
                _seduta(t, p),
        };
        final ora = blocco(w), dopo = blocco(w + 4);
        expect(ora, isNotEmpty, reason: '$sport, settimana ${w + 1}');
        expect(
          ora.intersection(dopo),
          isEmpty,
          reason: '$sport, settimana ${w + 1}: $ora',
        );
      }
    }
  });

  test('le sedute durano sempre quanto deve, anche dopo un anno', () {
    for (final sport in ['Corsa', 'Bici', 'Camminata']) {
      for (final minuti in [20, 30, 45, 60, 90]) {
        for (final (w, sedute) in _vivi(sport, 60, minuti: minuti).indexed) {
          for (final (tipo, passi) in sedute) {
            var s = 0.0;
            for (final x in passi) {
              final n = int.tryParse(x.serie) ?? 1;
              s +=
                  n * (double.tryParse(x.durataMin) ?? 0) * 60 +
                  (n - 1) * (int.tryParse(x.recuperoS) ?? 0);
            }
            expect(
              s / 60,
              closeTo(passi.first.durataTot, math.max(6, minuti * 0.15)),
              reason: "$sport $minuti' settimana ${w + 1}: $tipo",
            );
          }
        }
      }
    }
  });

  test('un mese fermi: si riparte dalle sedute di prima', () {
    final fermo = _vivi('Corsa', 24, salta: (w) => w >= 14 && w < 19);
    bool dura(int w) => fermo[w].any((x) => x.$1 == 'Ripetute');
    expect([for (var w = 19; w < 23; w++) dura(w)], everyElement(isFalse));
  });

  test('i metri sono vasche intere della piscina di chi nuota', () {
    for (final vasca in [20, 25, 33, 50]) {
      for (final principiante in [false, true]) {
        for (final sedute in _vivi(
          'Nuoto',
          40,
          vasca: vasca,
          principiante: principiante,
        )) {
          for (final (_, passi) in sedute) {
            for (final p in passi) {
              expect(int.parse(p.distanzaM) % vasca, 0, reason: 'da $vasca m');
            }
            expect(passi.first.nome, endsWith('${_metri(passi)} m'));
          }
        }
      }
    }
  });
}
