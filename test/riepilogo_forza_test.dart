import 'dart:convert';
import 'dart:io';

import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/circuito.dart';
import 'package:allenamenti_app/esercizi.dart';
import 'package:allenamenti_app/intervalli.dart';
import 'package:allenamenti_app/l10n/lingua.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/registro_forza.dart';
import 'package:allenamenti_app/riepilogo_condiviso.dart';
import 'package:allenamenti_app/riepilogo_forza.dart';
import 'package:allenamenti_app/scheda.dart';
import 'package:allenamenti_app/sincronizzazione.dart';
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

  test('circuito tutto a tempo, anche con un nome fuori dal catalogo', () {
    final r = riepilogoForza(const {}, [
      tratto('Squat del viaggio 1/2', 40),
      tratto('Squat del viaggio 2/2', 40),
      tratto('${id('Plank').nome} 1/2', 30),
      tratto('${id('Plank').nome} 2/2', 30),
      tratto('Gatto e mucca', 30, fase: 'mobilità'),
    ], catalogo);
    expect(r.esercizi.map((e) => (e.nome, e.secondi)), [
      ('Squat del viaggio', 80),
      (id('Plank').nome, 60),
    ]);
  });

  test('senza più dati valgono gli esercizi del circuito', () {
    const previsti = [
      EsercizioScheda(esercizio: 'Pushups', nome: 'P', serie: 4, circuito: 1),
      EsercizioScheda(
        esercizio: 'Pistol_Squat',
        nome: 'Pistol',
        serie: 4,
        ripetizioni: '5 per lato',
        circuito: 1,
      ),
      EsercizioScheda(
        esercizio: 'Plank',
        nome: 'Plank',
        serie: 4,
        ripetizioni: '30 s',
        circuito: 1,
      ),
      EsercizioScheda(nome: 'Marcia', fase: 'riscaldamento'),
    ];
    // Le serie del riscaldamento non bastano: è mobilità.
    final r = riepilogoForza(
      serie([
        ('Ankle_Circles', [10], 0),
      ]),
      const [],
      catalogo,
      previsti: previsti,
    );
    expect(r.ripetizioni, 40 + 40);
    expect(r.esercizi, hasLength(3));
    expect(r.esercizi.last.secondi, 120);
    // Con le serie vere i previsti non contano.
    final vero = riepilogoForza(
      serie([
        ('Pushups', [7], 0),
      ]),
      const [],
      catalogo,
      previsti: previsti,
    );
    expect(vero.ripetizioni, 7);
  });

  test('la copia dell\'orologio ritrova la seduta e il circuito dell\'app', () {
    final app = Sessione(
      id: 'app-2026-12-31-forza-1932',
      data: giorno,
      inizio: DateTime(2026, 12, 31, 19, 32),
      fine: DateTime(2026, 12, 31, 20, 7),
      sport: 'Forza',
      tipo: 'Circuito',
      fonte: fonteApp,
      note: 'Circuito busto viaggio',
    );
    final copia = Sessione(
      id: 'icu-i1',
      data: giorno,
      inizio: DateTime(2026, 12, 31, 19, 32),
      sport: 'Forza',
    );
    final state = AppState()
      ..storicoCsv = [app]
      ..circuiti = const [
        Circuito(
          id: 'c',
          nome: 'Circuito busto viaggio',
          esercizi: [EsercizioScheda(esercizio: 'Pushups', nome: 'P')],
        ),
      ];
    expect(state.forzaApp(copia)?.id, app.id);
    expect(state.eserciziCircuitoDi(copia), hasLength(1));
  });

  test('una seduta ripresa tiene i tempi dei blocchi', () {
    final t = trattiDaTempi({
      2: const Duration(seconds: 40),
      0: const Duration(seconds: 30),
    }, giorno);
    expect(t.map((x) => (x.blocco, x.secondi)), [(0, 30), (2, 40)]);
    expect(t.last.inizio, giorno.add(const Duration(seconds: 30)));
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
