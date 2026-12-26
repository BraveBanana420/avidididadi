import 'dart:convert';
import 'dart:io';

import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/brick.dart';
import 'package:allenamenti_app/csv.dart';
import 'package:allenamenti_app/in_corso.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/percorso.dart';
import 'package:allenamenti_app/potenza.dart';
import 'package:allenamenti_app/scheda.dart';
import 'package:allenamenti_app/screens/brick_in_corso_screen.dart';
import 'package:allenamenti_app/screens/brick_screen.dart';
import 'package:allenamenti_app/screens/calendar_screen.dart';
import 'package:allenamenti_app/sincronizzazione.dart';
import 'package:allenamenti_app/storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _rulli = ParteBrick(
  sport: 'Bici',
  tipo: 'Uscita libera',
  nome: 'Uscita in bici',
  alChiuso: true,
);
const _corsa = ParteBrick(
  sport: 'Corsa',
  tipo: 'Corsa libera',
  nome: 'Corsa libera',
);
const _corpoLibero = ParteBrick(
  sport: 'Forza',
  tipo: 'Forza libera',
  nome: 'Forza',
  esercizi: [
    EsercizioScheda(nome: 'Squat', serie: 2, ripetizioni: '15', recuperoS: 30),
    EsercizioScheda(nome: 'Plank', serie: 1, ripetizioni: '45 s'),
  ],
);
const _brick = Brick(
  id: 'b1',
  nome: 'Domenica, "duro"',
  parti: [_rulli, _corsa],
);

Tabella _tab(List<String> h, List<List<String>> r) =>
    Tabella.da(toCsv([h, ...r]))!;

void main() {
  late Directory dati;
  var posizioneAccesa = true;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    dati = Directory.systemTemp.createTempSync('brick');
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dati.path,
    );
    for (final c in const [
      'avidididadi/avvio',
      'plugins.it_nomads.com/flutter_secure_storage',
      'flutter.baseflow.com/geolocator_updates',
      'flutter.baseflow.com/geolocator_updates_android',
    ]) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    for (final c in const [
      'flutter.baseflow.com/geolocator_android',
      'flutter.baseflow.com/geolocator',
    ]) {
      m.setMockMethodCallHandler(
        MethodChannel(c),
        (x) async => switch (x.method) {
          'isLocationServiceEnabled' => posizioneAccesa,
          'checkPermission' || 'requestPermission' => 3,
          _ => null,
        },
      );
    }
  });
  setUp(() {
    for (final f in dati.listSync()) {
      f.deleteSync(recursive: true);
    }
  });
  tearDownAll(() => dati.deleteSync(recursive: true));

  group('dati', () {
    test('un brick si salva e si rilegge, con gli esercizi', () {
      const b = [
        _brick,
        Brick(id: 'b2', nome: 'Casa', parti: [_corpoLibero, _corsa]),
      ];
      final letti = brickDa(
        _tab(brickHeader, righeBrick(b)),
        _tab(schedeEserciziHeader, righeEserciziBrick(b)),
      );
      expect(letti.map((x) => x.nome), ['Domenica, "duro"', 'Casa']);
      expect(letti[0].parti.first.alChiuso, isTrue);
      expect(letti[0].parti.first.usaGps, isFalse);
      expect(letti[0].parti.last.usaGps, isTrue);
      final casa = letti[1].parti.first;
      expect(casa.esercizi.map((e) => e.nome), ['Squat', 'Plank']);
      expect(casa.passi.first.serie, '2');
      expect(casa.libera, isFalse);
      expect(letti[1].parti.last.libera, isTrue);
    });

    test('nel nome gli sport hanno la maiuscola, anche se già salvato', () {
      expect(
        nomeConSport('Brick Natale: bici + corsa'),
        'Brick Natale: Bici + Corsa',
      );
      expect(nomeConSport('mobilità/nuoto'), 'Mobilità/Nuoto');
      expect(nomeConSport('Il corsaro, percorsa'), 'Il corsaro, percorsa');
      const b = Brick(id: 'x', nome: 'bici e corsa', parti: [_rulli, _corsa]);
      final letto = brickDa(_tab(brickHeader, righeBrick([b])), null).single;
      expect(letto.nome, 'Bici e Corsa');
    });

    test('i file nuovi entrano nel backup', () {
      final ok = RegExp(r'^[a-z0-9_]+\.csv$');
      final id = idTappa(DateTime(2026, 12, 24, 9, 5), 'Mobilità', 2);
      expect(ok.hasMatch(filePercorsoSessione(id)), isTrue);
      expect(ok.hasMatch(fileSerieSessione(id)), isTrue);
    });

    test('corsa, bici, corsa: le due corse hanno id diversi', () {
      final t = DateTime(2026, 12, 24, 9);
      expect(idTappa(t, 'Corsa', 1), isNot(idTappa(t, 'Corsa', 3)));
      expect(diBrick(idTappa(t, 'Corsa', 3)), isTrue);
      expect(diBrick('app-2026-12-24-corsa-0900'), isFalse);
    });

    test('totale: le parti più i cambi, e la rilettura dal CSV', () {
      final t = DateTime(2026, 12, 24, 9);
      final f = brickFattoDa(_brick, [
        TappaFatta(
          idSessione: 'a',
          sport: 'Bici',
          inizio: t,
          fine: t.add(const Duration(minutes: 60)),
        ),
        TappaFatta(
          idSessione: 'b',
          sport: 'Corsa',
          inizio: t.add(const Duration(minutes: 63)),
          fine: t.add(const Duration(minutes: 93)),
          cambio: const Duration(minutes: 3),
        ),
      ]);
      expect(f.totale, const Duration(minutes: 93));
      final letto = brickFattiDa(_tab(brickFattiHeader, righeBrickFatti([f])))
          .single;
      expect(letto.totale, f.totale);
      expect(letto.tempoCambi, const Duration(minutes: 3));
      expect(letto.nome, f.nome);
    });

    test("la sessione dell'orologio prende il posto di quella dell'app", () {
      final t = DateTime(2026, 12, 24, 9);
      final tappa = TappaFatta(
        idSessione: idTappa(t, 'Corsa', 2),
        sport: 'Corsa',
        inizio: t,
        fine: t.add(const Duration(minutes: 30)),
      );
      Sessione s(String id, int ora) => Sessione(
        id: id,
        data: soloData(t),
        sport: 'Corsa',
        inizio: DateTime(2026, 12, 24, ora),
        fine: DateTime(2026, 12, 24, ora, 30),
      );
      // Una corsa della sera, fuori dal brick, non c'entra.
      expect(sessioneDiTappa(tappa, [s('hc-sera', 19)]), isNull);
      expect(
        sessioneDiTappa(tappa, [s('hc-sera', 19), s('hc-1', 9)])?.id,
        'hc-1',
      );
    });

    test('il brick in corso si riprende dal cambio', () {
      final fine = DateTime(2026, 12, 24, 10);
      final b = BrickInCorso(
        brick: _brick,
        indice: 1,
        inCambio: true,
        fineUltima: fine,
        fatte: [
          TappaFatta(
            idSessione: 'a',
            sport: 'Bici',
            inizio: fine.subtract(const Duration(hours: 1)),
            fine: fine,
          ),
        ],
        salvato: fine,
      );
      final r = BrickInCorso.daJson(
        jsonDecode(jsonEncode(b.toJson())) as Map<String, dynamic>,
      )!;
      expect(r.inCambio, isTrue);
      expect(r.fineUltima, fine);
      expect(r.brick.nome, _brick.nome);
      expect(r.fatte.single.tempo, const Duration(hours: 1));
      expect(BrickInCorso.daJson({'indice': 1}), isNull);
    });

    test('un passo del piano diventa un esercizio del brick', () {
      final p = const ParteBrick(
        sport: 'Corsa',
        tipo: '',
        nome: 'Corsa',
        durataMin: 20,
      ).passi.single;
      expect(esercizioDaPasso(p, 'Corsa').durataMin, '20');
      expect(esercizioDaPasso(p, 'Forza').ripetizioni, '1200 s');
    });
  });

  /// Tempo vero (file) e finto (schermo).
  Future<void> assesta(WidgetTester t, [int giri = 15]) async {
    for (var i = 0; i < giri; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await t.pump(const Duration(milliseconds: 60));
    }
  }

  /// Aspetta che [vero] lo diventi: i salvataggi vanno su disco, e su una
  /// macchina lenta un tempo fisso non basta.
  Future<void> attendi(WidgetTester t, bool Function() vero) async {
    for (var i = 0; i < 300 && !vero(); i++) {
      await assesta(t, 1);
    }
    expect(vero(), isTrue, reason: 'non è successo in tempo');
  }

  bool esiste(String nome) => File('${dati.path}/$nome').existsSync();

  Future<AppState> apri(
    WidgetTester t,
    Brick b, {
    BrickInCorso? ripresa,
    AllenamentoInCorso? parte,
  }) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final stato = AppState();
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () =>
                  avviaBrick(c, stato, b, ripresa: ripresa, parte: parte),
              child: const Text('via'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('via'));
    await assesta(t);
    return stato;
  }

  testWidgets('rulli, T1 e corsa: un allenamento solo', (t) async {
    final stato = await apri(t, _brick);
    expect(find.text('Parte 1 di 2 · poi Corsa'), findsOneWidget);
    await t.tap(find.text('Inizia'));
    await assesta(t);
    await attendi(t, () => esiste('brick_in_corso.json'));

    await t.tap(find.text('Vai al T1'));
    // Un doppio tocco non salta il cambio: "Parti" si accende dopo un attimo.
    await t.pump();
    await t.tap(find.text('Parti: Corsa'));
    await attendi(
      t,
      () => stato.sessioni.isNotEmpty && !esiste('in_corso.json'),
    );
    expect(find.text('T1'), findsOneWidget);
    expect(
      find.text('Cerco il segnale GPS… meglio all\'aperto'),
      findsOneWidget,
    );
    expect(allenamentoAperto.value, isTrue);
    expect(stato.sessioni.single.sport, 'Bici');
    // La parte finita non si propone di nuovo; il brick sì, dal cambio.
    expect(File('${dati.path}/in_corso.json').existsSync(), isFalse);
    final salvato = await t.runAsync(leggiBrickInCorso);
    expect(salvato!.inCambio, isTrue);
    expect(salvato.fatte, hasLength(1));

    await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
    await assesta(t);
    await t.tap(find.text('Parti: Corsa'));
    // Il doppio tocco su "Parti" non chiude la corsa appena iniziata.
    await t.pump();
    await t.tap(find.text('Finisci'));
    await assesta(t);
    // Si corre subito, senza altri preparativi.
    expect(find.text('Parti quando vuoi'), findsNothing);
    expect(find.text('Parte 2 di 2'), findsOneWidget);
    expect(find.byTooltip('Pausa'), findsOneWidget);

    await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
    await t.tap(find.text('Finisci'));
    await attendi(
      t,
      () => find.text('Allenamento completato!').evaluate().isNotEmpty,
    );
    final f = stato.brickFatti.single;
    expect(f.tappe.map((x) => x.sport), ['Bici', 'Corsa']);
    expect(f.tappe.last.cambio.inSeconds, greaterThanOrEqualTo(1));
    expect(stato.sessioniDelBrick(f), hasLength(2));
    expect(File('${dati.path}/brick_in_corso.json').existsSync(), isFalse);
    expect(File('${dati.path}/in_corso.json').existsSync(), isFalse);
    expect(allenamentoAperto.value, isFalse);
    expect(stato.alChiuso(stato.sessioniDelBrick(f).first), isTrue);

    await t.tap(find.text('Fatto'));
    await assesta(t);
    await attendi(t, () => find.text('via').evaluate().isNotEmpty);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('nel T1 si sceglie se la corsa è al chiuso o all\'aperto', (
    t,
  ) async {
    // Il caso da salvare: corsa segnata per sbaglio sul tapis roulant.
    final stato = await apri(
      t,
      Brick(
        id: 'b3',
        nome: 'X',
        parti: [_rulli, _corsa.copyWith(alChiuso: true)],
      ),
    );
    await t.tap(find.text('Inizia'));
    await assesta(t);
    await t.tap(find.text('Vai al T1'));
    await assesta(t, 60);
    final gps = find.textContaining('Cerco il segnale GPS');
    expect(gps, findsNothing);
    await t.tap(find.byType(Switch));
    await assesta(t);
    expect(gps, findsOneWidget);
    var salvato = await t.runAsync(leggiBrickInCorso);
    for (var i = 0; i < 300 && salvato!.brick.parti.last.alChiuso; i++) {
      await assesta(t, 1);
      salvato = await t.runAsync(leggiBrickInCorso);
    }
    expect(salvato!.brick.parti.last.alChiuso, isFalse);
    // Avanti e indietro: si spegne e si riaccende.
    await t.tap(find.byType(Switch));
    await assesta(t);
    expect(gps, findsNothing);
    await t.tap(find.byType(Switch));
    await assesta(t);
    await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
    await assesta(t);
    await t.tap(find.text('Parti: Corsa'));
    await assesta(t);
    expect(gps, findsOneWidget);
    expect(stato.sessioni, hasLength(1));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('posizione spenta: lo si sa prima di partire', (t) async {
    posizioneAccesa = false;
    addTearDown(() => posizioneAccesa = true);
    await apri(t, _brick);
    expect(find.textContaining('Per Corsa serve il GPS'), findsOneWidget);
    expect(find.text('Inizia'), findsOneWidget); // si può partire lo stesso
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('dal corpo libero si passa alla corsa anche a metà', (t) async {
    final stato = await apri(
      t,
      const Brick(id: 'b2', nome: 'Casa', parti: [_corpoLibero, _corsa]),
    );
    await t.tap(find.text('Inizia subito'));
    await assesta(t);
    await t.tap(find.text('Vai al T1'));
    await assesta(t);
    expect(find.text('Finire qui questa parte?'), findsOneWidget);
    await t.tap(find.text('Vai al T1').last);
    await assesta(t);
    expect(find.text('Parti: Corsa'), findsOneWidget);
    await attendi(t, () => stato.sessioni.isNotEmpty);
    expect(stato.sessioni.single.sport, 'Forza');

    // Fermandosi qui resta una sessione normale, non un brick.
    await t.tap(find.text('Termina qui'));
    await assesta(t);
    await t.tap(find.text('Termina qui').last);
    await attendi(t, () => !esiste('brick_in_corso.json'));
    expect(stato.brickFatti, isEmpty);
    expect(stato.sessioni, hasLength(1));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('riaperta nel T1: il cambio conta da quando era iniziato', (
    t,
  ) async {
    final fine = DateTime.now().subtract(const Duration(minutes: 4));
    await apri(
      t,
      _brick,
      ripresa: BrickInCorso(
        brick: _brick,
        indice: 1,
        inCambio: true,
        fineUltima: fine,
        fatte: [
          TappaFatta(
            idSessione: 'a',
            sport: 'Bici',
            inizio: fine.subtract(const Duration(hours: 1)),
            fine: fine,
          ),
        ],
        salvato: fine,
      ),
    );
    expect(find.textContaining('4:0'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('scheda del giorno: il brick è una riga, il resto è a parte', (
    t,
  ) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final stato = AppState();
    final oggi = soloData(DateTime.now());
    Sessione s(String sport, int ora, String id) => Sessione(
      id: id,
      data: oggi,
      sport: sport,
      tipo: sport,
      durataMin: 30,
      inizio: oggi.add(Duration(hours: ora)),
      fine: oggi.add(Duration(hours: ora, minutes: 30)),
      fonte: fonteApp,
    );
    final bici = s('Bici', 9, 'app-x-bici-0900-b1');
    final corsa = s('Corsa', 10, 'app-x-corsa-1000-b2');
    // Nuoto la sera: stesso giorno, ma non fa parte del brick.
    final nuoto = s('Nuoto', 19, 'app-x-nuoto-1900');
    await t.runAsync(() async {
      for (final x in [bici, corsa, nuoto]) {
        await stato.registraSvolta(x);
      }
      await stato.registraBrickFatto(
        brickFattoDa(_brick, [
          for (final x in [bici, corsa])
            TappaFatta(
              idSessione: x.id,
              sport: x.sport,
              inizio: x.inizio!,
              fine: x.fine!,
            ),
        ]),
      );
    });
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SchedaGiorno(
            state: stato,
            giorno: oggi,
            fatti: stato.sessioni,
            previsti: const [],
            onModifica: () {},
          ),
        ),
      ),
    );
    expect(find.byType(RigaBrickFatto), findsOneWidget);
    expect(find.text('Bici → Corsa · 1:00:00'), findsOneWidget);
    expect(find.textContaining('Nuoto'), findsOneWidget);

    await t.runAsync(() => stato.eliminaBrickFatto(stato.brickFatti.single));
    expect(stato.sessioni.map((x) => x.sport), ['Nuoto']);
    expect(stato.brickFatti, isEmpty);
  });

  testWidgets('si crea un brick e resta tra quelli salvati', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final stato = AppState();
    await t.pumpWidget(MaterialApp(home: BrickScreen(state: stato)));
    await t.tap(find.text('Crea un brick'));
    await assesta(t);
    for (final sport in ['Forza', 'Corsa libera']) {
      await t.tap(find.text('Aggiungi uno sport'));
      await assesta(t);
      await t.tap(find.text(sport).last);
      await assesta(t);
    }
    expect(find.text('↓ T1'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Salva'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await t.tap(find.text('Salva'));
    await assesta(t);
    await attendi(t, () => stato.brick.isNotEmpty);
    expect(stato.brick.single.parti.map((p) => p.sport), ['Forza', 'Corsa']);
    expect(find.text('Forza → Corsa'), findsWidgets);

    // In programma oggi, e sparisce dal giorno una volta tolto.
    final oggi = DateTime.now();
    await t.runAsync(() => stato.programmaBrick(stato.brick.single.id, oggi));
    expect(stato.brickPrevistiIl(oggi), hasLength(1));
    await t.runAsync(() => stato.togliBrickDal(stato.brick.single.id, oggi));
    expect(stato.brickPrevistiIl(oggi), isEmpty);
  });

  testWidgets('da "Cambia gli allenamenti" si toglie tutto, anche ieri', (
    t,
  ) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    final stato = AppState();
    final oggi = soloData(DateTime.now());
    final ieri = DateTime(oggi.year, oggi.month, oggi.day - 1);
    await t.runAsync(() async {
      await stato.salvaBrick(_brick);
      await stato.programmaBrick(_brick.id, ieri);
      await stato.programmaBrick(_brick.id, oggi);
      await stato.salvaGiorno(ieri, [
        PianoRiga(data: ieri, fascia: 'Mattina', sport: 'Nuoto', tipo: 'Lento'),
      ]);
    });
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: c,
                isScrollControlled: true,
                builder: (_) => GiornoSheet(state: stato, data: ieri),
              ),
              child: const Text('apri'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('apri'));
    await assesta(t);
    expect(find.text(_brick.nome), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await t.tap(find.byTooltip('Rimuovi').first);
      await assesta(t);
    }
    // Finché non si salva non cambia niente.
    expect(stato.brickPrevistiIl(ieri), hasLength(1));
    await t.tap(find.text('Salva'));
    await attendi(t, () => stato.brickPrevistiIl(ieri).isEmpty);
    expect(stato.piano.where((r) => r.data == ieri), isEmpty);
    expect(stato.brickPrevistiIl(oggi), hasLength(1)); // solo quel giorno
    await assesta(t); // il file si scrive subito dopo
    Tabella? salvati;
    await t.runAsync(() async {
      salvati = await Storage.readTabella('brick_piano.csv');
    });
    expect(brickPianoDa(salvati).map((p) => p.data), [oggi]);
    await t.pump(const Duration(seconds: 6));
  });
}
