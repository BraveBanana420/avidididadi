import 'dart:convert';
import 'dart:io';

import 'package:allenamenti_app/esercizi.dart';
import 'package:allenamenti_app/intervalli.dart';
import 'package:allenamenti_app/l10n/lingua.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/registro_forza.dart';
import 'package:allenamenti_app/riepilogo_condiviso.dart';
import 'package:allenamenti_app/riepilogo_forza.dart';
import 'package:flutter_test/flutter_test.dart';

/// Il riepilogo della forza nell'immagine da condividere, con il catalogo vero.
void main() {
  final catalogo = [
    for (final j
        in jsonDecode(File('assets/esercizi.json').readAsStringSync()) as List)
      Esercizio.da(j as Map<String, dynamic>),
  ];
  Esercizio id(String x) => catalogo.firstWhere((e) => e.id == x);
  final giorno = DateTime(2026, 12, 31);

  Map<String, List<SerieFatta>> serie(List<(String, List<int>, double)> l) => {
    for (final (x, rip, kg) in l)
      id(x).nome: [
        for (final (k, r) in rip.indexed)
          SerieFatta(
            data: giorno,
            esercizio: x,
            nome: id(x).nome,
            serie: k + 1,
            ripetizioni: r,
            kg: kg,
          ),
      ],
  };
  IntervalloFatto tratto(String nome, int s, {String fase = 'principale'}) =>
      IntervalloFatto(
        recupero: false,
        inizioS: 0,
        secondi: s,
        previstoS: s,
        nome: nome,
        fase: fase,
      );

  test('circuito a corpo libero: totale e i tre più duri', () {
    final r = riepilogoForza(
      serie([
        ('Ankle_Circles', [10], 0), // riscaldamento: non conta
        ('Bodyweight_Squat', [40, 40, 40, 40], 0),
        ('Pushups', [15, 15, 12, 10], 0),
        ('Pullups', [6, 5, 5, 4], 0),
        ('Pistol_Squat', [5, 5], 0), // per lato: vale doppio
      ]),
      [
        tratto('${id('Plank').nome} 1/2', 40),
        tratto('${id('Plank').nome} 2/2', 40),
        tratto(id('Wall_Sit').nome, 30, fase: 'riscaldamento'),
      ],
      catalogo,
    );
    expect(id('Pistol_Squat').lati, isTrue);
    expect(r.ripetizioni, 160 + 52 + 20 + 20);
    expect(r.esercizi.map((e) => e.esercizio!.id), [
      'Bodyweight_Squat',
      'Pushups',
      'Pullups',
      'Pistol_Squat',
      'Plank',
    ]);
    expect(r.esercizi[3].serie, '2 × 5 per lato');
    expect(r.esercizi.last.secondi, 80);
    final duri = r.piuDuri();
    expect(duri, hasLength(3));
    expect(duri.map((e) => e.esercizio!.id).toSet(), {
      'Pistol_Squat',
      'Pullups',
      'Pushups',
    });
  });

  test('un esercizio solo di riscaldamento non conta, anche se è di forza', () {
    final s = serie([
      ('Bodyweight_Squat', [10], 0),
      ('Pushups', [12, 12], 0),
    ]);
    final r = riepilogoForza(s, [
      tratto(id('Bodyweight_Squat').nome, 20, fase: 'riscaldamento'),
      tratto('${id('Pushups').nome} 1/2', 30),
    ], catalogo);
    expect(r.ripetizioni, 24);
  });

  test('un esercizio scritto a mano, fuori dal catalogo, conta lo stesso', () {
    final r = riepilogoForza(
      {
        'Tiro del sacco': [
          SerieFatta(
            data: giorno,
            esercizio: '',
            nome: 'Tiro del sacco',
            serie: 1,
            ripetizioni: 8,
            kg: 20,
          ),
        ],
      },
      const [],
      catalogo,
    );
    expect(r.ripetizioni, 8);
    expect(r.piuDuri().single.nome, 'Tiro del sacco');
  });

  test('il poster a corpo libero ha in grande le ripetizioni', () {
    final s = Sessione(id: 'f', data: giorno, sport: 'Forza', durataMin: 35);
    final libero = posterDi(s, ripetizioni: 232);
    expect((libero.grande, libero.sotto), ('232', l10n.ripetizioniInTutto));
    expect(libero.numeri.map((n) => n.$1), isNot(contains(l10n.ripetizioni)));
    // Con i pesi restano i kg, e le ripetizioni vanno sotto.
    final pesi = posterDi(s, ripetizioni: 90, kgTotali: 4520);
    expect(pesi.grande, '4520');
    expect(pesi.numeri.map((n) => n.$1), contains(l10n.ripetizioni));
  });
}
