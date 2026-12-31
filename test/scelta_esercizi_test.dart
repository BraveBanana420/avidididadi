import 'package:allenamenti_app/csv.dart';
import 'package:allenamenti_app/esercizi.dart';
import 'package:allenamenti_app/esercizi_nuovi.dart';
import 'package:allenamenti_app/generatore_forza.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/registro_forza.dart';
import 'package:flutter_test/flutter_test.dart';

/// Come il piano di forza sceglie gli esercizi con il voto da 1 a 10, anche
/// quando ne arrivano di nuovi.

final _lunedi = DateTime(2027, 1, 4);
DateTime _giorno(int w, int g) => DateTime(2027, 1, 4 + 7 * w + g);

Esercizio _finto(
  String id,
  String schema,
  int difficolta, {
  List<String> muscoli = const ['quadriceps'],
  List<List<String>> attrezzi = const [],
}) => Esercizio.da({
  'id': id,
  'nome': id,
  'nome_en': id,
  'tipo': 'forza',
  'schema': schema,
  'livello': 'principiante',
  'difficolta': difficolta,
  'attrezzi': attrezzi,
  'muscoli': muscoli,
  'muscoli_secondari': <String>[],
  'istruzioni': <String>[],
  'immagini': <String>[],
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<Esercizio> catalogo;
  setUpAll(() async => catalogo = await caricaEsercizi());

  List<WorkoutStep> genera({
    required List<Esercizio> esercizi,
    DateTime? da,
    int settimane = 12,
    List<int> giorni = const [0, 2, 4],
    String livello = 'principiante',
    Attrezzatura attrezzi = const {},
    Map<String, DateTime> arrivi = const {},
    List<RisultatoEsercizio> risultati = const [],
    List<WorkoutStep> precedenti = const [],
  }) => generaPianoForza(
    piano: [
      for (var w = 0; w < settimane; w++)
        for (final g in giorni)
          PianoRiga(
            data: _giorno(w, g),
            fascia: 'Mattina',
            sport: 'Forza',
            durataMin: 45,
          ),
    ],
    esercizi: esercizi,
    attrezzatura: attrezzi,
    obiettivo: 'generale',
    livello: livello,
    inizio: _lunedi,
    da: da ?? _lunedi,
    arrivi: arrivi,
    risultati: risultati,
    precedenti: precedenti,
  ).passi;

  List<String> del(List<WorkoutStep> p, DateTime d) => [
    for (final x in p)
      if (x.id == '$prefissoForza${isoData(d)}' && x.fase == 'principale')
        x.esercizio,
  ];

  test('per quattro settimane gli esercizi non cambiano', () {
    for (final attrezzi in <Attrezzatura>[
      const {},
      const {
        'manubri': [4, 6, 8, 10],
        'elastici': [],
      },
    ]) {
      final p = genera(esercizi: catalogo, attrezzi: attrezzi);
      for (final b in [0, 4, 8]) {
        for (final g in [0, 2, 4]) {
          for (final w in [1, 2]) {
            expect(del(p, _giorno(b + w, g)), del(p, _giorno(b, g)));
          }
        }
      }
      // E non dipendono dal giorno in cui si rifà il piano.
      for (final da in [_giorno(1, 2), _giorno(2, 4), _giorno(5, 1)]) {
        final dopo = genera(
          esercizi: catalogo,
          attrezzi: attrezzi,
          da: da,
          precedenti: p,
        );
        expect(
          dopo.first.id.compareTo('$prefissoForza${isoData(da)}') >= 0,
          isTrue,
        );
        final blocco = da.isBefore(_giorno(4, 0)) ? 3 : 7;
        for (final g in [0, 2, 4]) {
          expect(del(dopo, _giorno(blocco, g)), del(p, _giorno(blocco, g)));
        }
      }
    }
  });

  test('ogni mese la seduta dello stesso giorno è diversa', () {
    for (final attrezzi in <Attrezzatura>[
      const {},
      const {'bilanciere': []},
    ]) {
      final p = genera(esercizi: catalogo, attrezzi: attrezzi, settimane: 32);
      for (var b = 0; b < 28; b += 4) {
        for (final g in [0, 2, 4]) {
          expect(
            del(p, _giorno(b + 4, g)),
            isNot(del(p, _giorno(b, g))),
            reason: 'settimana $b, giorno $g',
          );
        }
      }
    }
  });

  test('un esercizio nuovo entra da solo, dal blocco dopo', () {
    final nuovo = _finto('Nuovo_Squat', 'squat', 2);
    final con = [...catalogo, nuovo];
    final arrivi = {'Nuovo_Squat': _giorno(1, 3)};
    final prima = genera(esercizi: catalogo, da: _giorno(1, 3));
    final dopo = genera(esercizi: con, da: _giorno(1, 3), arrivi: arrivi);
    for (final (w, g) in [(1, 4), (2, 0), (2, 2), (3, 4)]) {
      expect(del(dopo, _giorno(w, g)), del(prima, _giorno(w, g)));
    }
    final poi = {
      for (var w = 4; w < 12; w++)
        for (final g in [0, 2, 4]) ...del(dopo, _giorno(w, g)),
    };
    expect(poi, contains('Nuovo_Squat'));
    // Uno troppo difficile per lui no, anche se il livello direbbe di sì.
    final duro = genera(
      esercizi: [...catalogo, _finto('Duro', 'squat', 9)],
      settimane: 8,
    );
    expect(duro.map((x) => x.esercizio), isNot(contains('Duro')));
  });

  test('se il movimento non ha altro, il nuovo si usa subito', () {
    final p = genera(
      esercizi: [_finto('Solo_Lui', 'squat', 2)],
      arrivi: {'Solo_Lui': _giorno(0, 3)},
    );
    expect(del(p, _giorno(0, 0)), contains('Solo_Lui'));
  });

  test('a pari difficoltà vince chi allena i muscoli rimasti indietro', () {
    // Lo squat allena sempre il davanti delle gambe.
    for (final giro in [true, false]) {
      final davanti = _finto('Davanti', 'cerniera', 2);
      final dietro = _finto('Dietro', 'cerniera', 2, muscoli: ['hamstring']);
      final p = genera(
        esercizi: [
          _finto('Squat', 'squat', 2),
          if (giro) ...[davanti, dietro] else ...[dietro, davanti],
        ],
      );
      expect(del(p, _giorno(0, 0)), ['Squat', 'Dietro']);
    }
  });

  test('con la sbarra chi comincia non trova le trazioni', () {
    const sbarra = {'sbarra': <double>[]};
    Set<String> usati(
      String livello, [
      List<RisultatoEsercizio> r = const [],
    ]) => genera(
      esercizi: catalogo,
      attrezzi: sbarra,
      livello: livello,
      settimane: 24,
      risultati: r,
    ).map((x) => x.esercizio).toSet();
    final inizio = usati('principiante');
    expect(inizio, isNot(contains('Pullups')));
    expect(inizio, isNot(contains('Chin-Up')));
    expect(inizio, contains('Inverted_Row'));
    expect(usati('avanzato'), contains('Pullups'));
  });

  test('trazioni non riuscite: per due mesi si fa altro', () {
    final p = genera(
      esercizi: catalogo,
      attrezzi: const {'sbarra': []},
      livello: 'avanzato',
      da: _giorno(1, 0),
      risultati: [
        RisultatoEsercizio(
          _giorno(0, 2),
          'Pullups',
          2,
          EsitoEsercizio.insufficiente,
        ),
      ],
    );
    final primi = {
      for (var w = 1; w < 8; w++)
        for (final g in [0, 2, 4]) ...del(p, _giorno(w, g)),
    };
    expect(primi, isNot(contains('Pullups')));
  });

  test('la data di arrivo resta anche dopo aver aperto l\'esercizio', () {
    final oggi = DateTime(2027, 2, 1);
    final righe = eserciziVistiRighe({'A': null, 'B': oggi}, {'A': oggi});
    final t = Tabella.da(
      '${[eserciziVistiHeader, ...righe].map((r) => r.join(',')).join('\n')}\n',
    );
    expect(eserciziVistiDa(t), {'A': null, 'B': oggi});
    expect(arriviDa(t), {'A': oggi, 'B': oggi});
    // I file scritti dalla versione di prima.
    final vecchio = Tabella.da('id,nuovo_dal\nA,\nB,2027-02-01\n');
    expect(arriviDa(vecchio), {'B': oggi});
    expect(arriviDa(null), isEmpty);
  });
}
