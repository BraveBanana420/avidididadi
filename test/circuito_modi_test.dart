import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:allenamenti_app/agente_esterno.dart';
import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/assistente.dart';
import 'package:allenamenti_app/circuito.dart';
import 'package:allenamenti_app/circuito_agente.dart';
import 'package:allenamenti_app/csv.dart';
import 'package:allenamenti_app/esecuzione.dart';
import 'package:allenamenti_app/esercizi.dart';
import 'package:allenamenti_app/forza_agente.dart';
import 'package:allenamenti_app/l10n/lingua.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/scheda.dart';
import 'package:allenamenti_app/screens/esecuzione_screen.dart';
import 'package:allenamenti_app/screens/schede_proposte.dart';
import 'package:allenamenti_app/voce.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// AMRAP, EMOM, circuiti in calendario e circuiti dell'assistente.

const _base = [
  EsercizioScheda(nome: 'Piegamenti', ripetizioni: '10'),
  EsercizioScheda(nome: 'Squat', ripetizioni: '15', kg: [20]),
  EsercizioScheda(nome: 'Plank', ripetizioni: '40 s'),
];

List<EsercizioScheda> _con(
  ModoCircuito modo, {
  int giri = 4,
  int minuti = 12,
  int fine = 0,
}) => comeCircuito(
  _base,
  numero: 1,
  giri: giri,
  recuperoS: 15,
  recuperoGiriS: fine,
  modo: modo,
  minuti: minuti,
);

final _amrap = _con(ModoCircuito.amrap);
final _emom = _con(ModoCircuito.emom);

Tabella _tab(List<String> h, List<List<String>> r) =>
    Tabella.da(toCsv([h, ...r]))!;

String _json(List<EsercizioScheda> e) =>
    toCsv(righeEserciziCircuiti([Circuito(id: 'x', nome: 'x', esercizi: e)]));

void main() {
  late Directory cartella;
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    cartella = Directory.systemTemp.createTempSync('circuito_modi_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (c) async => cartella.path,
        );
  });
  tearDownAll(() => cartella.deleteSync(recursive: true));
  setUp(() {
    for (final f in cartella.listSync(recursive: true).whereType<File>()) {
      f.deleteSync();
    }
  });

  group('blocchi', () {
    test('AMRAP: un blocco solo che copre tutti gli esercizi', () {
      final b = blocchiDa(passiCircuito('A', _amrap)).single;
      expect((b.secondi, b.passo, b.ultimoPasso), (720, 0, 2));
      expect(b.dettaglio, contains('Piegamenti 10 ripetizioni'));
      expect(statoPassi([b], -1).length, 3);
      expect(statoPassi([b], 0).toSet().length, 1);
      expect(
        durataStimata(passiCircuito('', _amrap)),
        const Duration(minutes: 12),
      );
    });

    test('EMOM: un minuto per esercizio, senza recuperi', () {
      final b = blocchiDa(passiCircuito('E', _emom));
      expect(b.length, 12);
      expect(b.every((x) => x.secondi == 60 && x.emom), isTrue);
      expect(b[3].titolo, 'Piegamenti');
      expect(b[3].dettaglio, 'Minuto 4 di 12 · 10 ripetizioni');
      // I 40 s di lavoro restano scritti: il timer mostra il minuto.
      expect(dettaglioBreve(b[2]), 'Minuto 3 di 12 · 40 s');
      expect(
        durataStimata(passiCircuito('', _emom)),
        const Duration(minutes: 12),
      );
    });

    test('in una scheda si recupera solo se dopo c\'è altro', () {
      final amrap = _con(ModoCircuito.amrap, fine: 90);
      final b = blocchiDa(
        passiCircuito('S', [...amrap, _base.first.copyWith(serie: 1)]),
      );
      expect(b.map((x) => x.secondi), [720, 90, null]);
      expect(b.last.passo, 3);
      expect(blocchiDa(passiCircuito('S', amrap)), hasLength(1));
    });

    test('la voce dice minuti ed esercizi, nella sua lingua', () {
      addTearDown(() => linguaVoceScelta.value = 'app');
      final a = blocchiDa(passiCircuito('A', _amrap)).single;
      expect(fraseBlocco(a), contains('12 minuti'));
      expect(fraseBlocco(a), contains('Squat 15 ripetizioni'));
      linguaVoceScelta.value = 'en';
      final e = blocchiDa(passiCircuito('E', _emom)).first;
      expect(fraseBlocco(e), contains('Minute 1 of 12. 10 reps'));
    });

    test('AMRAP: serie segnate per ogni giro, non quelle a tempo', () {
      final b = blocchiDa(passiCircuito('A', _amrap)).single;
      final s = serieAmrap(b, 5, DateTime(2026, 12, 28));
      expect(s.length, 10);
      expect(s.where((x) => x.nome == 'Squat').map((x) => x.kg).toSet(), {20});
      expect(serieAmrap(b, 0, DateTime(2026)), isEmpty);
    });
  });

  test('modo e minuti restano nei CSV; le righe vecchie sono a giri', () {
    for (final e in [_amrap, _emom]) {
      final c = circuitiDa(
        _tab(circuitiHeader, [
          ['c', 'Prova'],
        ]),
        _tab(
          schedeEserciziHeader,
          righeEserciziCircuiti([Circuito(id: 'c', nome: 'x', esercizi: e)]),
        ),
      ).single;
      expect(_json(c.esercizi), _json(e));
      final passi = [
        for (final p in passiCircuito('x', e))
          WorkoutStep.da(_tab(workoutHeader, [p.toRow()]), p.toRow())!,
      ];
      expect(blocchiDa(passi).length, blocchiDa(passiCircuito('x', e)).length);
    }
    expect(ModoCircuito.da(''), ModoCircuito.giri);
  });

  testWidgets('calendario: in programma, poi fatto, e si toglie con lui', (
    t,
  ) async {
    await t.runAsync(() async {
      final oggi = soloData(DateTime.now());
      final s = AppState();
      await s.salvaCircuito(Circuito(id: 'c1', nome: 'A', esercizi: _amrap));
      await s.programmaCircuito('c1', oggi);
      await s.programmaCircuito('c1', oggi);
      final domani = DateTime(oggi.year, oggi.month, oggi.day + 1);
      await s.programmaCircuito('c1', domani);
      expect(s.circuitiPrevistiIl(oggi), hasLength(1));
      await s.segnaCircuitoFatto('c1', oggi);
      final altra = AppState();
      await altra.load();
      expect(altra.circuitiPrevistiIl(oggi), isEmpty);
      expect(altra.circuitiPrevistiIl(domani).single.nome, 'A');
      await altra.eliminaCircuito('c1');
      expect(altra.circuitiPiano, isEmpty);
    });
  });

  testWidgets('AMRAP in allenamento: i giri si contano e si salvano', (
    t,
  ) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final state = AppState();
    await t.runAsync(() async {
      await state.salvaCircuito(
        Circuito(id: 'c1', nome: 'A', esercizi: _amrap),
      );
      await state.programmaCircuito('c1', DateTime.now());
    });
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(
      MaterialApp(navigatorKey: nav, home: const Text('casa')),
    );
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => EsecuzioneScreen(
          state: state,
          nome: 'A',
          sport: 'Forza',
          tipo: sceltaCircuito,
          passi: passiCircuito('A', _amrap, id: 'c1'),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Inizia subito'));
    await t.pump(const Duration(seconds: 1));
    for (var g = 0; g < 3; g++) {
      await t.tap(find.text('Giro fatto'));
      await t.pump();
    }
    await t.tap(find.byTooltip('Togli un giro'));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Giro fatto'), findsOneWidget); // non è andato avanti
    await t.tap(find.byTooltip('Salta'));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('2 giri'), findsOneWidget);
    await t.runAsync(() async {
      final salva = find.text('Chiudi');
      await t.ensureVisible(salva);
      await t.tap(salva);
      // Finché la schermata non si chiude da sola: il salvataggio è finito.
      for (var k = 0; k < 200 && nav.currentState!.canPop(); k++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await t.pump();
      }
    });
    expect(nav.currentState!.canPop(), isFalse);
    final fatta = state.sessioni.single;
    expect((fatta.sport, fatta.tipo), ('Forza', sceltaCircuito));
    // In più rispetto alla forza del piano: non ne prende il posto.
    expect(fatta.id, isNot('app-${isoData(fatta.data)}-forza'));
    expect(state.serieFatte.length, 4); // 2 giri × 2 esercizi a ripetizioni
    expect(state.circuitiPrevistiIl(DateTime.now()), isEmpty);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('avanti con la freccia: le ripetizioni fatte restano', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final state = AppState();
    final prima = state.serieFatte.length;
    const esercizi = [
      EsercizioScheda(
        esercizio: 'Pushups',
        nome: 'Piegamenti sulle braccia',
        serie: 2,
        ripetizioni: '20',
        recuperoS: 0,
        circuito: 1,
      ),
    ];
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(
      MaterialApp(navigatorKey: nav, home: const Text('casa')),
    );
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => EsecuzioneScreen(
          state: state,
          nome: 'B',
          sport: 'Forza',
          tipo: sceltaCircuito,
          passi: passiCircuito('B', esercizi, id: 'c2'),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Inizia subito'));
    await t.pump();
    expect(find.text('Fatto'), findsNothing);
    expect(find.byTooltip('Salta'), findsNothing);
    // Il cronometro è quello vero: sei secondi di esercizio.
    await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 6)));
    await t.tap(find.text('Avanti'));
    await t.pump(const Duration(seconds: 1));
    // Il secondo giro si lascia subito: quello è saltato davvero.
    if (find.text('Salta recupero').evaluate().isNotEmpty) {
      await t.tap(find.text('Salta recupero'));
      await t.pump(const Duration(seconds: 1));
    }
    await t.tap(find.text('Avanti'));
    await t.pump(const Duration(seconds: 2));
    await t.runAsync(() async {
      final salva = find.text('Chiudi');
      await t.ensureVisible(salva);
      await t.tap(salva);
      for (var k = 0; k < 200 && nav.currentState!.canPop(); k++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await t.pump();
      }
    });
    expect(prima, 0);
    expect(state.serieFatte.map((s) => (s.serie, s.ripetizioni)), [(1, 20)]);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  group('assistente', () {
    final domani = DateTime.now().add(const Duration(days: 1));

    test('gli esempi del formato si leggono', () {
      final catalogo = [
        for (final j in jsonDecode(
          File('assets/esercizi.json').readAsStringSync(),
        ) as List)
          Esercizio.da(j as Map<String, dynamic>),
      ];
      final testo = formatoCircuiti(
        '<proposta>',
        '</proposta>',
      ).replaceAll('AAAA-MM-GG', isoData(domani));
      final r = leggiProposta(testo, catalogo: catalogo);
      expect(r.errore, isNull);
      final c = r.proposta!.circuiti!;
      expect(c.map((p) => p.circuito.esercizi.first.modoCircuito), [
        ModoCircuito.giri,
        ModoCircuito.amrap,
        ModoCircuito.emom,
      ]);
      expect(c.first.data, soloData(domani));
      expect(c[1].circuito.esercizi.single.minutiCircuito, 12);
      expect(c.first.circuito.riscaldamento, hasLength(2));
      expect(c.first.circuito.defaticamento, hasLength(2));
      expect(c[1].circuito.riscaldamento, isEmpty);
      // Anche quello delle schede di forza.
      final f = leggiProposta(
        formatoForza(
          '<proposta>',
          '</proposta>',
        ).replaceAll('AAAA-MM-GG', isoData(domani)),
        catalogo: catalogo,
      );
      expect(f.errore, isNull);
      for (final s in f.proposta!.forza!.fasi) {
        expect(s.giorni.single.esercizi.map((e) => e.fase), [
          'riscaldamento',
          'principale',
          'principale',
          'defaticamento',
        ]);
      }
    });

    Map<String, Object> circuito(Map<String, Object> extra) => {
      'esercizi': [
        {'nome': 'Burpees', 'ripetizioni': '10'},
        {'nome': 'Plank', 'ripetizioni': '30 s'},
      ],
      ...extra,
    };

    const contorno = {
      'riscaldamento': [
        {'nome': 'Marcia', 'ripetizioni': '60 s'},
        {'nome': 'Slanci', 'ripetizioni': '8 per lato'},
      ],
      'defaticamento': [
        {'nome': 'Allungamento', 'ripetizioni': '30 s per lato'},
      ],
    };

    test('riscaldamento e defaticamento: i suoi, o quelli dell\'app', () {
      final catalogo = [
        for (final j in jsonDecode(
          File('assets/esercizi.json').readAsStringSync(),
        ) as List)
          Esercizio.da(j as Map<String, dynamic>),
      ];
      List<String> passi(Map<String, Object> extra) {
        final c = proposteCircuitiDa([circuito(extra)]).single.circuito;
        // Passa dai CSV, come quando si salva.
        final riletto = circuitiDa(
          _tab(circuitiHeader, righeCircuiti([c.copyWith(id: 'c')])),
          _tab(
            schedeEserciziHeader,
            righeEserciziCircuiti([c.copyWith(id: 'c')]),
          ),
        ).single;
        final p = passiCircuitoInteri(
          riletto,
          catalogo: catalogo,
          attrezzatura: const {},
        );
        expect(sezioniDi(p).map((s) => s.tipo), [
          TipoSezione.riscaldamento,
          TipoSezione.circuito,
          TipoSezione.defaticamento,
        ]);
        expect(idCircuitoDi(p), 'c');
        // Un respiro prima del primo giro, chiunque l'abbia scritto.
        expect(p.lastWhere((x) => x.fase == 'riscaldamento').recuperoS, '20');
        return [
          for (final x in p)
            if (x.fase != 'principale') x.descrizione,
        ];
      }

      expect(passi(contorno), ['Marcia', 'Slanci', 'Allungamento']);
      final solo = passi({'riscaldamento': contorno['riscaldamento']!});
      expect(solo.take(2), ['Marcia', 'Slanci']);
      expect(solo, hasLength(2 + 4));
      expect(passi({}), hasLength(4 + 4));
      expect(passi({'riscaldamento': <Object>[]}), hasLength(4 + 4));
    });

    test('nelle schede e nei brick diventano sezioni', () {
      final attese = [
        TipoSezione.riscaldamento,
        TipoSezione.esercizi,
        TipoSezione.defaticamento,
      ];
      final seduta = {
        ...contorno,
        'esercizi': [
          {'nome': 'Squat', 'serie': 4, 'ripetizioni': '8'},
        ],
      };
      final g = propostaForzaDa({
        'fasi': [
          {
            'settimane': 1,
            'giorni': [
              {
                'giorni_settimana': [1],
                ...seduta,
              },
            ],
          },
        ],
      }, oggi: DateTime.now()).fasi.single.giorni.single;
      expect(
        sezioniDi(passiScheda(g, DateTime.now(), 45)).map((s) => s.tipo),
        attese,
      );
      expect(g.esercizi.first.serie, 1);
      expect(g.esercizi.first.riassuntoCompleto, '60 s (riscaldamento)');
      final brick = rispostaDaJson({
        'brick': [
          {
            'nome': 'Forza e Corsa',
            'parti': [
              {'sport': 'Forza', ...seduta},
              {'sport': 'Corsa', 'minuti': 20},
            ],
          },
        ],
      }).brick!.single.brick;
      expect(sezioniDi(brick.parti.first.passi).map((s) => s.tipo), attese);
      // Un esercizio aggiunto a mano non finisce dopo gli allungamenti.
      expect(
        primaDelDefaticamento(g.esercizi, const [
          EsercizioScheda(nome: 'Nuovo'),
        ]).map((e) => e.nome),
        ['Marcia', 'Slanci', 'Squat', 'Nuovo', 'Allungamento'],
      );
    });

    test('scritti dentro un circuito di una scheda, vanno attorno', () {
      final e = eserciziForzaDa(
        [
          {'circuito': circuito(contorno)},
        ],
        '',
        const [],
      );
      expect(e.map((x) => x.circuito), [0, 0, 1, 1, 0]);
      expect(e.last.fase, 'defaticamento');
    });

    test('i suoi si vedono nei dati e contano per dire se è uguale', () {
      final con = proposteCircuitiDa([
        circuito({'nome': 'A', ...contorno}),
        circuito({'nome': 'A'}),
      ]);
      final d = circuitiDaSalvare(con, const [], DateTime.now());
      expect(d.first.$1.id, isNot(d.last.$1.id));
      expect(d.first.$1.riscaldamento, hasLength(2));
      final righe = righeCircuitiAssistente(
        oggi: DateTime.now(),
        salvati: [d.first.$1, d.last.$1],
        previsti: const [],
      );
      expect(righe[1], contains('riscaldamento: Marcia 60 s; Slanci'));
      expect(righe[2], contains("riscaldamento: dell'app"));
    });

    testWidgets('anteprima: si vedono i suoi, e cosa mette l\'app', (t) async {
      final p = proposteCircuitiDa([
        circuito({'nome': 'A', 'riscaldamento': contorno['riscaldamento']!}),
      ]);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SchedaCircuiti(state: AppState(), proposte: p),
            ),
          ),
        ),
      );
      expect(find.text('• Marcia: 60 s (riscaldamento)'), findsOneWidget);
      expect(find.text("Defaticamento: lo mette l'app."), findsOneWidget);
      expect(find.text("Riscaldamento: lo mette l'app."), findsNothing);
    });

    test('un circuito dentro un brick, accanto a esercizi normali', () {
      final r = rispostaDaJson({
        'brick': [
          {
            'nome': 'Corsa e circuito',
            'parti': [
              {'sport': 'Corsa', 'minuti': 20},
              {
                'sport': 'Forza',
                'esercizi': [
                  {'nome': 'Squat', 'serie': 3, 'ripetizioni': '8'},
                  {
                    'circuito': circuito({'giri': 5, 'recupero_s': 20}),
                  },
                  {
                    'circuito': circuito({'modo': 'emom', 'minuti': 10}),
                  },
                ],
              },
            ],
          },
        ],
      });
      final e = r.brick!.single.brick.parti.last.esercizi;
      expect(e.map((x) => x.circuito), [0, 1, 1, 2, 2]);
      expect((e[1].serie, e[1].recuperoS, e[1].recuperoGiriS), (5, 20, 60));
      expect((e[3].serie, e[3].modoCircuito), (5, ModoCircuito.emom));
    });

    test('le regole degli esercizi vanno in ogni messaggio', () {
      final oggi = DateTime(2026, 12, 28);
      for (final m in [
        messaggioInizialeAgente(codice: 'AVD-1', contesto: '', oggi: oggi),
        datiAgente(codice: 'AVD-1', contesto: '', oggi: oggi),
        istruzioniAgente('AVD-1'),
        istruzioniAssistente(''),
      ]) {
        expect('REGOLE PER GLI ESERCIZI'.allMatches(m), hasLength(1));
        expect(m, contains('mai il totale'));
        expect(m, contains('sono solo esempi'));
        expect(m, contains('e li scegli tu'));
        expect(m, contains('HIIT e Tabata sono stili, non modi'));
        expect(m, isNot(contains('non metterli tu')));
      }
      final righe = righeForzaAssistente(
        oggi: oggi,
        catalogo: [
          for (final j in jsonDecode(
            File('assets/esercizi.json').readAsStringSync(),
          ) as List)
            Esercizio.da(j as Map<String, dynamic>),
        ],
        attrezzatura: const {},
        serie: const [],
      ).join('\n');
      expect(
        righe,
        matches(RegExp(r'- Single_Leg_Glute_Bridge: .*, per lato\n')),
      );
      expect(
        righe,
        matches(RegExp(r'- Bodyweight_Squat: [^\n]*(?<!per lato)\n')),
      );
      // Gli allungamenti stanno nel loro elenco, a tempo, non nel riscaldamento.
      final [prima, dopo] = righe.split('Allungamenti per il defaticamento');
      expect(dopo, startsWith(', sempre a tempo'));
      expect(prima, contains('- Arm_Circles: '));
      for (final id in ['Childs_Pose', 'Worlds_Greatest_Stretch']) {
        expect(dopo, contains('- $id: '));
        expect(prima, isNot(contains('- $id: ')));
      }
    });

    test('un allungamento scritto a ripetizioni torna a tempo', () {
      final catalogo = [
        for (final j in jsonDecode(
          File('assets/esercizi.json').readAsStringSync(),
        ) as List)
          Esercizio.da(j as Map<String, dynamic>),
      ];
      String letto(String id, Object? rip) => esercizioForzaDa(
        {'esercizio': id, 'ripetizioni': rip},
        '',
        catalogo,
      ).ripetizioni;
      expect(letto('Worlds_Greatest_Stretch', '10 per lato'), '30 s per lato');
      expect(letto('Worlds_Greatest_Stretch', 5), '30 s per lato');
      expect(
        letto('Worlds_Greatest_Stretch', '45 s per lato'),
        '45 s per lato',
      );
      expect(letto('Childs_Pose', null), '60 s');
      expect(letto('Arm_Circles', '15'), '15');
      expect(letto('Pushups', '8-10'), '8-10');
    });

    test('valori sbagliati: un messaggio, non un circuito a caso', () {
      for (final x in [
        {'giri': 0},
        {'giri': 99},
        {'modo': 'amrap'}, // senza minuti
        {'modo': 'tabata'},
        {'esercizi': <Object>[]},
        {'data': 'domani'},
        {'riscaldamento': 'corri'},
        {
          'defaticamento': [
            {'circuito': <String, Object>{}},
          ],
        },
      ]) {
        expect(
          () => proposteCircuitiDa([circuito(x)]),
          throwsFormatException,
          reason: jsonEncode(x),
        );
      }
    });

    test('stesso nome: aggiorna quello salvato; nei dati si leggono', () {
      final salvato = Circuito(id: 'c1', nome: 'HIIT', esercizi: _amrap);
      final p = proposteCircuitiDa([
        circuito({'nome': 'hiit'}),
        circuito({'nome': 'Nuovo'}),
      ]);
      final d = circuitiDaSalvare(p, [salvato], DateTime.now());
      expect(d.first.$1.id, 'c1');
      expect(d.last.$1.id, isNot('c1'));
      final righe = righeCircuitiAssistente(
        oggi: DateTime.now(),
        salvati: [salvato],
        previsti: [(data: soloData(domani), idCircuito: 'c1', fatto: false)],
      );
      expect(righe.join('\n'), contains('"HIIT": AMRAP 12 min'));
      expect(righe[1], contains(isoData(domani)));
    });

    testWidgets('anteprima: un tocco e va tra i salvati e nel calendario', (
      t,
    ) async {
      final state = AppState();
      final p = proposteCircuitiDa([
        circuito({'nome': 'HIIT', 'giri': 4, 'data': isoData(domani)}),
      ]);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SchedaCircuiti(
                state: state,
                proposte: p,
                messaggio: MessaggioChat(false, '', circuiti: p),
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('4 giri'), findsOneWidget);
      await t.runAsync(() async {
        // Avvisa dopo aver scritto il calendario: finire prima lascerebbe un
        // salvataggio a metà.
        final salvato = Completer<void>();
        void fatto() {
          if (state.circuitiPiano.isNotEmpty && !salvato.isCompleted) {
            salvato.complete();
          }
        }

        state.addListener(fatto);
        await t.tap(find.byType(FilledButton));
        await salvato.future.timeout(const Duration(seconds: 20));
        state.removeListener(fatto);
      });
      await t.pump(const Duration(seconds: 1));
      expect(state.circuitiPrevistiIl(domani).single.nome, 'HIIT');
      await t.pump(const Duration(seconds: 10));
    });
  });
}
