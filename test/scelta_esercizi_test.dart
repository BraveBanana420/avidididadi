import 'package:allenamenti_app/csv.dart';
import 'package:allenamenti_app/esecuzione.dart';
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
    int minuti = 45,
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
            durataMin: minuti,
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

  group('sempre al massimo', () {
    const libero = {'A', 'B'};
    RisultatoEsercizio r(
      int giorno,
      String id, {
      EsitoEsercizio esito = EsitoEsercizio.superato,
      bool aTempo = false,
    }) => RisultatoEsercizio(_giorno(0, giorno), id, 15, esito, aTempo: aTempo);
    bool prova(List<RisultatoEsercizio> x, {int il = 10, DateTime? dopo}) =>
        sempreAlMassimo(x, libero, il: _giorno(0, il), dopo: dopo);
    final tre = [
      for (final g in [2, 4, 6])
        for (final id in ['A', 'B']) r(g, id),
    ];

    test('tre sedute con tre quarti al massimo', () {
      expect(prova(tre), isTrue);
      expect(prova(tre.take(4).toList()), isFalse); // due sedute sole
      const giusto = EsitoEsercizio.giusto;
      // Cinque su sei bastano, quattro su sei no.
      expect(prova([...tre.take(5), r(6, 'B', esito: giusto)]), isTrue);
      expect(
        prova([
          ...tre.take(4),
          for (final id in ['A', 'B']) r(6, id, esito: giusto),
        ]),
        isFalse,
      );
    });

    test('pesi e tenute non contano, le sedute vecchie neanche', () {
      expect(prova([...tre.take(5), r(6, 'Bilanciere')]), isFalse);
      expect(prova([...tre.take(5), r(6, 'B', aTempo: true)]), isFalse);
      expect(prova(tre, il: 40), isFalse);
      expect(prova(tre, il: 5), isFalse); // un feedback dato in ritardo
      expect(prova(tre, dopo: _giorno(0, 2)), isFalse);
    });
  });

  group('esercizi ormai facili', () {
    RisultatoEsercizio fatto(String id, double media, {int giorno = 0}) =>
        RisultatoEsercizio(
          _giorno(0, giorno),
          id,
          media,
          EsitoEsercizio.superato,
        );
    List<String> squat(
      List<Esercizio> catalogo,
      List<RisultatoEsercizio> risultati, {
      int settimane = 1,
      List<int> giorni = const [0, 2, 4],
    }) => [
      for (final x in genera(
        esercizi: catalogo,
        settimane: settimane,
        giorni: giorni,
        livello: 'intermedio',
        risultati: risultati,
      ))
        if (x.fase == 'principale' && x.esercizio.startsWith('S')) x.esercizio,
    ];

    test('da venti ripetizioni si passa a uno più duro, senza salti', () {
      final catalogo = [
        _finto('S4', 'squat', 4),
        _finto('S7', 'squat', 7),
        _finto('S10', 'squat', 10),
        // Senza un affondo il suo posto lo prenderebbe un altro squat.
        _finto('Affondo', 'affondo', 4),
      ];
      expect(squat(catalogo, [fatto('S4', 19)]), everyElement('S4'));
      expect(squat(catalogo, [fatto('S4', 20)]), everyElement('S7'));
      // Il solo più duro è troppo lontano: resta quello facile.
      expect(
        squat([catalogo[0], catalogo[2], catalogo[3]], [fatto('S4', 25)]),
        everyElement('S4'),
      );
    });

    test('senza uno più duro torna una volta a settimana', () {
      final altri = [
        for (final s in [
          'spinta_orizzontale',
          'cerniera',
          'core',
          'affondo',
          'spinta_verticale',
          'polpacci',
          'braccia',
          'spalle',
        ])
          for (var i = 0; i < 6; i++)
            _finto('${s}_$i', s, 4, muscoli: ['petto']),
      ];
      final catalogo = [_finto('S4', 'squat', 4), ...altri];
      expect(squat(catalogo, []).length, greaterThan(1));
      expect(squat(catalogo, [fatto('S4', 25)]), ['S4']);
    });

    test('se la seduta resta corta l\'esercizio facile c\'è comunque', () {
      final catalogo = [_finto('S4', 'squat', 4), _finto('C4', 'core', 4)];
      expect(
        squat(catalogo, [fatto('S4', 25)]).length,
        squat(catalogo, []).length,
      );
    });
  });

  group('gli esercizi facili rimasti diventano un circuito', () {
    // Due facili (squat e core) senza niente di più duro, due normali.
    final catalogo = [
      _finto('S4', 'squat', 4),
      _finto('C4', 'core', 4),
      _finto('P4', 'spinta_orizzontale', 4),
      _finto('H4', 'cerniera', 4),
    ];
    RisultatoEsercizio fatto(String id, double media) =>
        RisultatoEsercizio(_giorno(0, 0), id, media, EsitoEsercizio.superato);
    List<WorkoutStep> seduta(
      List<RisultatoEsercizio> risultati, {
      String livello = 'intermedio',
      int settimana = 1,
    }) {
      final id = '$prefissoForza${isoData(_giorno(settimana, 0))}';
      return [
        for (final x in genera(
          esercizi: catalogo,
          settimane: 4,
          giorni: const [0],
          livello: livello,
          da: _giorno(0, 1),
          risultati: risultati,
        ))
          if (x.id == id) x,
      ];
    }

    final facili = [fatto('S4', 25), fatto('C4', 30)];
    List<WorkoutStep> centro(List<WorkoutStep> p) => [
      for (final x in p)
        if (x.fase == 'principale') x,
    ];

    test('vanno in fondo, con poco recupero e un giro in più', () {
      final passi = seduta(facili), prima = centro(seduta(const []));
      final p = centro(passi);
      expect(prima.every((x) => x.circuito == 0), isTrue);
      expect(p.map((x) => x.esercizio).toSet(), {'S4', 'C4', 'P4', 'H4'});
      expect(p.map((x) => x.circuito), [0, 0, 1, 1]);
      expect(p.skip(2).map((x) => x.esercizio).toSet(), {'S4', 'C4'});
      final c = p.last;
      expect(int.parse(c.serie), int.parse(prima.first.serie) + 1);
      expect((c.recuperoS, c.recuperoGiriS), ('15', 60));
      // Chi fa già quattro serie resta a quattro giri.
      expect(centro(seduta(facili, livello: 'avanzato')).last.serie, '4');
      // Le ripetizioni restano ferme, anche se ne fa trenta.
      expect(c.ripetizioni, '20-25');
      // Stesso ordine da capo a fine seduta: niente buchi né doppioni.
      expect(passi.map((x) => x.ordine), [
        for (var i = 1; i <= passi.length; i++) i,
      ]);
      // In allenamento si alternano: S4, C4, S4, C4...
      final giri = [
        for (final b in blocchiDa(passi))
          if (b.tipo == TipoBlocco.lavoro && {'S4', 'C4'}.contains(b.esercizio))
            b.esercizio,
      ];
      expect(giri.length, 2 * int.parse(c.serie));
      expect(giri[0], isNot(giri[1]));
      expect(giri[0], giri[2]);
    });

    test('non con uno solo, né per chi comincia', () {
      bool circuito(List<WorkoutStep> p) => p.any((x) => x.circuito > 0);
      expect(circuito(seduta(facili)), isTrue);
      expect(circuito(seduta([facili.first])), isFalse);
      expect(circuito(seduta(facili, livello: 'principiante')), isFalse);
    });

    test('nella settimana di scarico niente giro in più', () {
      final c = centro(seduta(facili, settimana: 3)).last;
      expect(c.circuito, 1);
      expect(
        int.parse(c.serie),
        lessThan(int.parse(centro(seduta(facili)).last.serie)),
      );
    });

    test('le serie del circuito si ritrovano nei risultati', () {
      final passi = seduta(facili);
      final r = risultatiEsercizi([
        for (var g = 1; g <= 3; g++)
          SerieFatta(
            data: _giorno(1, 0),
            esercizio: 'S4',
            nome: 'S4',
            serie: g,
            ripetizioni: 25,
          ),
      ], passi).single;
      expect((r.media, r.esito), (25, EsitoEsercizio.superato));
    });
  });

  test('Ali: avanzato con sei sedute brevi, più esercizi e due serie', () {
    ({int serie, int esercizi}) seduta(List<int> giorni) {
      final p = genera(
        esercizi: catalogo,
        settimane: 2,
        giorni: giorni,
        minuti: 30,
        livello: 'avanzato',
      ).where((x) => x.fase == 'principale').toList();
      return (
        serie: int.parse(p.first.serie),
        esercizi: p.length ~/ {for (final x in p) x.id}.length,
      );
    }

    final sei = seduta([0, 1, 2, 3, 4, 5]), tre = seduta([0, 2, 4]);
    expect(sei.serie, 2);
    expect(tre.serie, 3);
    expect(sei.esercizi, greaterThan(tre.esercizi));
  });
}
