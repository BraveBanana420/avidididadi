import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/brick.dart';
import 'package:allenamenti_app/circuito.dart';
import 'package:allenamenti_app/generatore_forza.dart';
import 'package:allenamenti_app/csv.dart';
import 'package:allenamenti_app/esecuzione.dart';
import 'package:allenamenti_app/esercizi.dart';
import 'package:allenamenti_app/l10n/lingua.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/scheda.dart';
import 'package:allenamenti_app/screens/catalogo_screen.dart';
import 'package:allenamenti_app/screens/circuito_screen.dart';
import 'package:allenamenti_app/screens/schede_screen.dart';
import 'package:allenamenti_app/screens/sezioni_seduta.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// HIIT a corpo libero: 3 giri, 15 s tra gli esercizi e 60 s tra i giri.
final _hiit = comeCircuito(
  const [
    EsercizioScheda(nome: 'Star jump', ripetizioni: '30 s'),
    EsercizioScheda(nome: 'Piegamenti', ripetizioni: '10'),
    EsercizioScheda(nome: 'Plank', ripetizioni: '40 s'),
  ],
  numero: 1,
  giri: 3,
  recuperoS: 15,
  recuperoGiriS: 60,
);

final _catalogo = [
  for (final j
      in jsonDecode(File('assets/esercizi.json').readAsStringSync()) as List)
    Esercizio.da(j as Map<String, dynamic>),
];

const _plank = EsercizioScheda(
  nome: 'Riscaldamento',
  serie: 2,
  ripetizioni: '30 s',
  recuperoS: 20,
);

List<Blocco> _blocchi(List<EsercizioScheda> e) =>
    blocchiDa(passiCircuito('HIIT', e));

Tabella _tab(List<String> h, List<List<String>> r) =>
    Tabella.da(toCsv([h, ...r]))!;

void main() {
  late Directory dati;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    dati = Directory.systemTemp.createTempSync('circuito');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dati.path,
        );
  });
  tearDownAll(() => dati.deleteSync(recursive: true));
  tearDown(() => usaLingua('it'));

  test('un giro di tutti gli esercizi, poi il giro dopo', () {
    final b = _blocchi(_hiit);
    final lavoro = b.where((x) => x.tipo == TipoBlocco.lavoro).toList();
    expect(lavoro.map((x) => (x.titolo, x.serie)), [
      for (var g = 1; g <= 3; g++) ...[
        ('Star jump', g),
        ('Piegamenti', g),
        ('Plank', g),
      ],
    ]);
    // Recupero breve tra gli esercizi, lungo tra i giri, niente alla fine.
    expect(
      b.where((x) => x.tipo == TipoBlocco.recupero).map((x) => x.secondi),
      [15, 15, 60, 15, 15, 60, 15, 15],
    );
    expect(b.last.tipo, TipoBlocco.lavoro);
    expect(
      _hiit.first.riassuntoCompleto,
      '30 s (circuito 1: 3 giri, recupero 15 s, 60 s tra i giri)',
    );
    expect(b.first.dettaglio, 'Giro 1 di 3 · 30 s');
    expect(b[1].dettaglio, '');
    expect(b[5].dettaglio, 'Poi giro 2 di 3');
    expect(lavoro.map((x) => x.aTempo).take(3), [true, false, true]);
  });

  test('tra esercizi normali: recupero anche dopo l\'ultimo giro', () {
    final b = _blocchi([_plank, ..._hiit, _plank]);
    expect(b.map((x) => x.passo).toSet(), {0, 1, 2, 3, 4});
    final fine = b.lastIndexWhere((x) => x.titolo == 'Plank');
    expect((b[fine + 1].secondi, b[fine + 1].dettaglio), (60, ''));
    expect(b[fine + 2].dettaglio, 'Serie 1 di 2 · 30 s');
  });

  test('due circuiti di fila restano separati, senza recuperi non ci sono', () {
    final altro = comeCircuito(
      const [
        EsercizioScheda(nome: 'Squat', ripetizioni: '15'),
        EsercizioScheda(nome: 'Affondi', ripetizioni: '20 s per lato'),
      ],
      numero: 2,
      giri: 2,
      recuperoS: 0,
      recuperoGiriS: 0,
    );
    expect(circuitoNuovo(_hiit), 2);
    final tutti = [..._hiit, ...altro];
    expect(gruppiCircuito(tutti, (e) => e.circuito).map((g) => g.length), [
      3,
      2,
    ]);
    final b = _blocchi(altro);
    expect(b.where((x) => x.tipo == TipoBlocco.recupero && !x.cambioLato), []);
    expect(b.where((x) => x.tipo == TipoBlocco.lavoro).map((x) => x.titolo), [
      'Squat',
      'Affondi',
      'Affondi',
      'Squat',
      'Affondi',
      'Affondi',
    ]);
  });

  test('barra in alto: un esercizio è fatto solo dopo l\'ultimo giro', () {
    final b = _blocchi(_hiit);
    const da = StatoPasso.daFare;
    const in_ = StatoPasso.iniziato;
    const ok = StatoPasso.fatto;
    expect(statoPassi(b, -1), [da, da, da]);
    expect(statoPassi(b, 0), [in_, da, da]);
    expect(statoPassi(b, 6), [in_, in_, in_]); // secondo giro
    expect(statoPassi(b, b.length - 1), [ok, ok, in_]);
    // Senza circuiti come prima: fatti quelli prima, a metà quello in corso.
    final n = _blocchi([_plank, _plank, _plank]);
    final secondo = n.indexWhere((x) => x.passo == 1);
    expect(statoPassi(n, secondo - 1), [in_, da, da]);
    expect(statoPassi(n, secondo), [ok, in_, da]);
  });

  test('durata: i tempi sono esatti, le ripetizioni si stimano', () {
    final tabata = comeCircuito(
      [for (final e in _hiit) e.copyWith(ripetizioni: '20 s')],
      numero: 1,
      giri: 8,
      recuperoS: 10,
      recuperoGiriS: 10,
    );
    // 24 lavori da 20 s e 23 recuperi da 10 s.
    expect(durataStimata(passiCircuito('', tabata)).inSeconds, 710);
    int uno(String rip) => durataStimata(
      passiCircuito('', [
        EsercizioScheda(nome: 'x', serie: 1, ripetizioni: rip),
      ]),
    ).inSeconds;
    expect((uno('40'), uno('12'), uno('12 per lato')), (120, 36, 72));
  });

  group('quanto farne', () {
    test('si legge e si riscrive uguale', () {
      for (final x in ['40', '12 per lato', '30 s', '30 s per lato']) {
        expect(scriviQuanto(quantoDa(x)), x);
      }
      expect(quantoDa('8-10').numero, 8);
    });

    test('di base ripetizioni; secondi per le tenute; per lato da solo', () {
      final perId = {for (final e in _catalogo) e.id: e};
      expect(quantoIniziale(perId['Bodyweight_Squat']), '12');
      expect(quantoIniziale(perId['Mountain_Climbers']), '12');
      expect(quantoIniziale(perId['Single_Leg_Glute_Bridge']), '12 per lato');
      expect(quantoIniziale(perId['Plank']), '30 s');
      expect(quantoIniziale(perId['Side_Bridge']), '30 s per lato');
      expect(quantoIniziale(perId['Knee_Side_Plank']), '30 s per lato');
      expect(quantoIniziale(perId['Dolphin_Hold']), '30 s');
      expect(quantoIniziale(perId['Worlds_Greatest_Stretch']), '30 s per lato');
      expect(quantoIniziale(null), '12');
    });
  });

  test('da solo ha riscaldamento e defaticamento, dentro una scheda no', () {
    final esercizi = comeCircuito(
      const [
        EsercizioScheda(
          esercizio: 'Bodyweight_Squat',
          nome: 'Squat a corpo libero',
          ripetizioni: '40',
        ),
        EsercizioScheda(
          esercizio: 'Single_Leg_Glute_Bridge',
          nome: 'Ponte glutei su una gamba',
          ripetizioni: '12 per lato',
        ),
      ],
      numero: 1,
      giri: 3,
      recuperoS: 15,
      recuperoGiriS: 60,
    );
    final p = passiCircuitoInteri(
      Circuito(id: 'c1', nome: 'Gambe', esercizi: esercizi),
      catalogo: _catalogo,
      attrezzatura: const {},
    );
    expect(p.map((x) => x.fase), [
      ...List.filled(4, 'riscaldamento'),
      ...List.filled(2, 'principale'),
      ...List.filled(4, 'mobilità'),
    ]);
    expect(p.map((x) => x.ordine), [for (var i = 1; i <= 10; i++) i]);
    // Si scalda con l'affondo con apertura, a ripetizioni; alla fine solo
    // allungamenti da fermi.
    expect(
      p.singleWhere((x) => x.esercizio == 'Lunge_And_Reach').ripetizioni,
      '5 per lato',
    );
    expect(p.skip(6).every((x) => aTenuta(x.esercizio)), true);
    expect(idCircuitoDi(p), 'c1');
    final b = blocchiDa(p);
    // Un respiro prima del primo giro e prima degli allungamenti.
    final primo = b.indexWhere((x) => x.passo == 4);
    expect(
      (b[primo - 1].tipo, b[primo - 1].secondi),
      (TipoBlocco.recupero, 20),
    );
    expect(b[primo].dettaglio, 'Giro 1 di 3 · 40 ripetizioni');
    final fine = b.indexWhere((x) => x.passo == 6);
    expect(b[fine - 1].secondi, 60);
    expect(statoPassi(b, -1), hasLength(10));
    expect(sezioniDi(p), [
      (tipo: TipoSezione.riscaldamento, primo: 0, quanti: 4),
      (tipo: TipoSezione.circuito, primo: 4, quanti: 2),
      (tipo: TipoSezione.defaticamento, primo: 6, quanti: 4),
    ]);
    // Un pezzo solo, o parti mescolate: niente sezioni.
    expect(sezioniDi(passiCircuito('Gambe', esercizi)), isEmpty);
    expect(
      sezioniDi([
        for (final (i, x) in [p[0], p[6], p[4]].indexed)
          x.conId('x', ordine: i),
      ]),
      isEmpty,
    );
    expect(passiCircuito('Gambe', esercizi), hasLength(2));
  });

  test('CSV: circuiti, schede e brick si rileggono uguali', () {
    final c = circuitiDa(
      _tab(
        circuitiHeader,
        righeCircuiti([Circuito(id: 'c1', nome: 'A, "b"', esercizi: _hiit)]),
      ),
      _tab(
        schedeEserciziHeader,
        righeEserciziCircuiti([
          Circuito(id: 'c1', nome: 'A, "b"', esercizi: _hiit),
        ]),
      ),
    ).single;
    expect(c.nome, 'A, "b"');
    expect(
      c.esercizi.map((e) => (e.nome, e.circuito, e.serie, e.recuperoGiriS)),
      [('Star jump', 1, 3, 60), ('Piegamenti', 1, 3, 60), ('Plank', 1, 3, 60)],
    );
    // Il passo del piano, e di nuovo esercizio (copia in un brick).
    final passo = passiCircuito('x', c.esercizi).first;
    final t = _tab(workoutHeader, [passo.toRow()]);
    final riletto = WorkoutStep.da(t, t.righe.single)!;
    expect((riletto.circuito, riletto.recuperoGiriS), (1, 60));
    final e = esercizioDaPasso(riletto, 'Forza');
    expect((e.circuito, e.recuperoGiriS, e.serie), (1, 60, 3));
  });

  test('le righe salvate prima dei circuiti restano esercizi normali', () {
    final t = _tab(workoutHeader.sublist(0, workoutHeader.length - 2), [
      passiCircuito('x', [_plank]).first.toRow().sublist(0, 17),
    ]);
    expect(WorkoutStep.da(t, t.righe.single)!.circuito, 0);
    final s = schedeDa(
      _tab(
        ['id', 'nome', 'inizio'],
        [
          ['s', 'Vecchia', '2026-11-02'],
        ],
      ),
      _tab(
        ['scheda', 'giorno', 'ordine', 'nome', 'serie', 'recupero_s'],
        [
          ['s', 'Busto', '1', 'Squat', '4', '90'],
        ],
      ),
    ).single;
    final e = s.giorni.single.esercizi.single;
    expect((e.circuito, e.serie, e.recuperoGiriS), (0, 4, 0));
  });

  testWidgets('editor: ripetizioni, secondi e per lato con pochi tocchi', (
    t,
  ) async {
    t.view.physicalSize = const Size(1080, 4500);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final state = AppState()..esercizi = _catalogo;
    await t.pumpWidget(
      MaterialApp(
        home: EditorCircuitoScreen(
          state: state,
          circuito: Circuito(
            id: 'c1',
            nome: 'HIIT',
            esercizi: comeCircuito(
              const [
                EsercizioScheda(
                  esercizio: 'Bodyweight_Squat',
                  nome: 'Squat a corpo libero',
                  ripetizioni: '45 s',
                ),
                EsercizioScheda(
                  esercizio: 'Single_Leg_Glute_Bridge',
                  nome: 'Ponte glutei su una gamba',
                  ripetizioni: '45 s',
                ),
              ],
              numero: 1,
              giri: 3,
              recuperoS: 15,
              recuperoGiriS: 60,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Riscaldamento'), findsOneWidget);
    expect(find.text('Defaticamento'), findsOneWidget);
    expect(find.textContaining('45/15'), findsNothing);
    await t.tap(find.byTooltip('Giri: più'));
    await t.pump();

    await t.tap(find.text('Squat a corpo libero'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ripetizioni'));
    await t.pump();
    await t.enterText(find.byType(TextField).at(1), '40');
    await t.tap(find.text('Fatto'));
    await t.pumpAndSettle();

    // Un lato alla volta: "per lato" è già acceso.
    await t.tap(find.text('Ponte glutei su una gamba'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ripetizioni'));
    await t.pump();
    await t.tap(find.text('Fatto'));
    await t.pumpAndSettle();

    await t.runAsync(() async {
      // Avvisa quando ha finito di scrivere: rileggere prima rovinerebbe il
      // salvataggio a metà.
      final salvato = Completer<void>();
      void fatto() => salvato.isCompleted ? null : salvato.complete();
      state.addListener(fatto);
      await t.tap(find.text('Salva'));
      await salvato.future.timeout(const Duration(seconds: 20));
      state.removeListener(fatto);
    });
    await t.pumpAndSettle();
    await t.runAsync(() async {
      final altra = AppState();
      await altra.load();
      expect(
        altra.circuiti.single.esercizi.map((e) => (e.serie, e.ripetizioni)),
        [(4, '40'), (4, '12 per lato')],
      );
    });
  });

  testWidgets('sessione: tre sezioni con le figure, che si chiudono', (
    t,
  ) async {
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: SessioneCircuitoScreen(
          state: AppState()..esercizi = _catalogo,
          circuito: Circuito(
            id: 'c1',
            nome: 'Gambe',
            esercizi: comeCircuito(
              const [
                EsercizioScheda(
                  esercizio: 'Bodyweight_Squat',
                  nome: 'Squat a corpo libero',
                  ripetizioni: '40',
                ),
                EsercizioScheda(nome: 'Mio esercizio', ripetizioni: '30 s'),
              ],
              numero: 1,
              giri: 3,
              recuperoS: 15,
              recuperoGiriS: 60,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Riscaldamento'), findsOneWidget);
    expect(find.text('Defaticamento'), findsOneWidget);
    expect(find.text('40×'), findsOneWidget);
    expect(find.text('30 s'), findsOneWidget);
    expect(find.byType(FiguraEsercizio), findsNWidgets(4 + 2 + 4));
    await t.tap(find.text('Riscaldamento'));
    await t.pumpAndSettle();
    expect(find.byType(FiguraEsercizio), findsNWidgets(2 + 4));
    // Dalla figura si apre l'esercizio con l'animazione.
    await t.tap(find.byType(FiguraEsercizio).first);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(EsercizioScreen), findsOneWidget);
  });

  testWidgets('in una scheda il circuito è una riga sola e si sposta intero', (
    t,
  ) async {
    var elenco = [_plank, ..._hiit];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (_, aggiorna) => ElencoEsercizi(
                state: AppState(),
                sport: 'Forza',
                esercizi: elenco,
                cambia: (e) => aggiorna(() => elenco = e),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(find.textContaining('3 giri · 3 esercizi'), findsOneWidget);
    await t.tap(find.byType(PopupMenuButton<String>).last);
    await t.pumpAndSettle();
    await t.tap(find.text('Sposta su'));
    await t.pumpAndSettle();
    expect(elenco.map((e) => e.nome), [
      'Star jump',
      'Piegamenti',
      'Plank',
      'Riscaldamento',
    ]);
    // Si apre, si cambiano i giri e torna al suo posto.
    await t.tap(find.textContaining('3 giri'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Giri: meno'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Fatto'), 200);
    await t.tap(find.text('Fatto'));
    await t.pumpAndSettle();
    expect(elenco.map((e) => e.serie), [2, 2, 2, 2]);
    expect(elenco.last.circuito, 0);
  });
}
