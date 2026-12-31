import 'dart:convert';

import 'package:allenamenti_app/animazioni_esercizi.dart';
import 'package:allenamenti_app/csv.dart';
import 'package:allenamenti_app/esercizi.dart';
import 'package:allenamenti_app/forza_agente.dart';
import 'package:allenamenti_app/l10n/lingua.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/registro_forza.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('conteggio degli esercizi: singolare e plurale', () {
    expect(quantiEsercizi(1), '1 esercizio');
    expect(quantiEsercizi(6), '6 esercizi');
    expect(quantiEsercizi(0), '0 esercizi');
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  test('gli affondi camminati salvati diventano affondi in avanti', () async {
    const vecchio = 'Bodyweight_Walking_Lunge';
    Tabella tabella(List<String> h) =>
        Tabella({for (final (i, c) in h.indexed) c: i}, const []);
    final catalogo = await caricaEsercizi();
    expect(catalogo.any((e) => e.id == vecchio), isFalse);
    final nuovo = esercizioDelCatalogo(catalogo, vecchio)!;
    expect(nuovo.corpoLibero, isTrue);
    expect(esercizioAttuale(vecchio, ''), (nuovo.id, nuovo.nomeIt));

    final passo = WorkoutStep.da(
      tabella(['id_workout', 'descrizione', 'id_esercizio', 'serie']),
      ['f1', 'Affondi camminati', vecchio, '3'],
    )!;
    expect((passo.esercizio, passo.descrizione), (nuovo.id, nuovo.nomeIt));
    expect(passo.serie, '3');

    final serie = SerieFatta.da(tabella(serieHeader), [
      '2026-12-01',
      vecchio,
      'Affondi camminati',
      '1',
      '12',
      '',
      '',
    ])!;
    expect((serie.chiave, serie.nome), (nuovo.id, nuovo.nomeIt));
  });

  group('ordine alfabetico', () {
    Esercizio chiamato(String it, String el) => Esercizio.da({
      'id': it,
      'nome': it,
      'nome_en': it,
      'nome_el': el,
      'tipo': 'forza',
      'schema': 'core',
      'livello': 'base',
      'attrezzi': <dynamic>[],
      'muscoli': <dynamic>[],
      'muscoli_secondari': <dynamic>[],
      'istruzioni': <dynamic>[],
      'istruzioni_en': <dynamic>[],
      'immagini': <dynamic>[],
    });
    tearDown(() => usaLingua('it'));

    test('maiuscole e accenti non contano', () {
      final l = [
        chiamato('Squat', 'Κάθισμα'),
        chiamato('È un ponte', 'Άρση'),
        chiamato('affondi', 'Ώθηση'),
        chiamato('Farfalla', 'Βάδισμα'),
      ];
      expect(inOrdineAlfabetico(l).map((e) => e.nome), [
        'affondi',
        'È un ponte',
        'Farfalla',
        'Squat',
      ]);
      usaLingua('el');
      expect(inOrdineAlfabetico(l).map((e) => e.nome), [
        'Άρση',
        'Βάδισμα',
        'Κάθισμα',
        'Ώθηση',
      ]);
    });
  });

  group('leggiPesi', () {
    test('lista con virgole e spazi', () {
      expect(leggiPesi('8, 12, 16'), [8, 12, 16]);
      expect(leggiPesi('16 8 12'), [8, 12, 16]);
      expect(leggiPesi('8;12'), [8, 12]);
    });

    test('lista con virgole senza spazi', () {
      expect(leggiPesi('8,12,16'), [8, 12, 16]);
    });

    test('decimali con virgola o punto', () {
      expect(leggiPesi('2,5'), [2.5]);
      expect(leggiPesi('1.25, 2,5, 5'), [1.25, 2.5, 5]);
    });

    test('intervallo dei manubri regolabili a passi di 2 kg', () {
      expect(leggiPesi('2-10'), [2, 4, 6, 8, 10]);
      expect(leggiPesi('3-8'), [3, 5, 7, 8]);
    });

    test('testo senza numeri', () {
      expect(leggiPesi(''), isEmpty);
      expect(leggiPesi('niente'), isEmpty);
    });
  });

  group('catalogo', () {
    late List<Esercizio> esercizi;
    setUpAll(() async => esercizi = await caricaEsercizi());

    test('si carica ed è coerente con attrezzi, schemi e muscoli', () {
      expect(esercizi.length, greaterThan(100));
      final chiavi = attrezzi.map((a) => a.chiave).toSet();
      for (final e in esercizi) {
        expect(nomiSchemi, contains(e.schema), reason: e.id);
        expect(e.istruzioni, isNotEmpty, reason: e.id);
        // Quelli nuovi non hanno foto: hanno l'animazione.
        expect(
          e.immagini.isNotEmpty || avatarEsercizi.containsKey(e.id),
          isTrue,
          reason: e.id,
        );
        for (final g in e.attrezzi) {
          expect(chiavi, containsAll(g), reason: e.id);
        }
        for (final m in [...e.muscoli, ...e.muscoliSecondari]) {
          expect(nomiMuscoli, contains(m), reason: e.id);
        }
      }
      expect(esercizi.map((e) => e.id).toSet().length, esercizi.length);
    });

    test('ogni esercizio di forza ha la difficoltà da 1 a 10', () async {
      final catalogo = jsonDecode(
        await rootBundle.loadString('assets/esercizi.json'),
      ) as List;
      for (final e in catalogo.cast<Map<String, dynamic>>()) {
        if (e['tipo'] == 'forza') {
          expect(e['difficolta'], inInclusiveRange(1, 10), reason: e['id']);
        } else {
          expect(e['difficolta'], isNull, reason: e['id']);
        }
      }
      // Un catalogo scaricato con un voto sbagliato: vale il livello.
      final e = {...catalogo.first as Map<String, dynamic>};
      expect(Esercizio.da({...e, 'difficolta': 40}).difficolta, 4);
      expect(Esercizio.da({...e}..remove('difficolta')).difficolta, 4);
    });

    test('chi dice di cambiare lato è segnato come esercizio per lato', () {
      final cambio = RegExp(
        r"cambia (lato|gamba|braccio|piede)|ripeti (dall'altro lato|con l'altro braccio)",
      );
      for (final e in esercizi) {
        if (cambio.hasMatch(e.istruzioniIt.join(' '))) {
          expect(e.lati, isTrue, reason: e.id);
        }
      }
      // Alternati a ogni ripetizione: non si dividono in due lati.
      final perId = {for (final e in esercizi) e.id: e};
      for (final id in ['Dead_Bug', 'Dumbbell_Lunges', 'Spinal_Stretch']) {
        expect(perId[id]!.lati, isFalse, reason: id);
      }
    });

    test('fattibilità in base all\'attrezzatura', () {
      Esercizio trova(String id) => esercizi.firstWhere((e) => e.id == id);
      expect(trova('Pushups').fattibile({}), isTrue);
      expect(
        trova('Dumbbell_Bench_Press').fattibile({
          'manubri': [10],
        }),
        isFalse,
      );
      expect(
        trova('Dumbbell_Bench_Press').fattibile({
          'manubri': [10],
          'panca': [],
        }),
        isTrue,
      );
      // Goblet squat: basta uno tra kettlebell, manubri o dischi.
      expect(
        trova('Goblet_Squat').fattibile({
          'dischi': [10],
        }),
        isTrue,
      );
      expect(trova('Goblet_Squat').fattibile({'elastici': []}), isFalse);
    });
  });
}
