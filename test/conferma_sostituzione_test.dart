import 'dart:io';

import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/assistente.dart';
import 'package:allenamenti_app/brick.dart';
import 'package:allenamenti_app/brick_agente.dart';
import 'package:allenamenti_app/circuito.dart';
import 'package:allenamenti_app/circuito_agente.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/scheda.dart';
import 'package:allenamenti_app/screens/brick_screen.dart';
import 'package:allenamenti_app/screens/calendar_screen.dart';
import 'package:allenamenti_app/screens/circuito_screen.dart';
import 'package:allenamenti_app/screens/schede_proposte.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'finta_animazione.dart';

// L'assistente non sostituisce brick e circuiti salvati senza una conferma, e
// dal calendario si tolgono solo da "Cambia gli allenamenti".

Circuito _circuito(String id, String nome, String ripetizioni) => Circuito(
  id: id,
  nome: nome,
  esercizi: comeCircuito(
    [EsercizioScheda(nome: 'Piegamenti', ripetizioni: ripetizioni)],
    numero: 1,
    giri: 3,
    recuperoS: 15,
    recuperoGiriS: 60,
  ),
);

Brick _brick(String id, String nome, int minuti) => Brick(
  id: id,
  nome: nome,
  parti: [
    ParteBrick(sport: 'Bici', tipo: 'Uscita', nome: '', durataMin: minuti),
    const ParteBrick(sport: 'Corsa', tipo: 'Lento', nome: '', durataMin: 20),
  ],
);

void main() {
  late Directory dati;
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    dati = Directory.systemTemp.createTempSync('conferma_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dati.path,
        );
  });
  tearDown(() => dati.deleteSync(recursive: true));

  Future<AppState> salvati(WidgetTester t) async {
    final s = AppState();
    await t.runAsync(() async {
      await s.salvaCircuito(_circuito('c1', 'HIIT', '10'));
      await s.salvaBrick(_brick('b1', 'Duathlon', 30));
    });
    return s;
  }

  Future<void> mostra(WidgetTester t, Widget w) => t.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: w)),
    ),
  );

  /// Tocca [testo]. Con [salva] aspetta l'avviso, che arriva quando tutti i
  /// file sono scritti: il disco può essere lento e la cartella si cancella a
  /// fine test.
  Future<void> tocca(WidgetTester t, String testo, {bool salva = false}) async {
    await t.tap(find.text(testo));
    await t.pump();
    if (salva) {
      await disco(t, finche: find.byType(SnackBar));
      expect(find.byType(SnackBar), findsOneWidget);
    }
    await t.pumpAndSettle();
  }

  final circuiti = [PropostaCircuito(_circuito('', 'hiit', '20'))];
  final brick = [PropostaBrick(_brick('', 'Duathlon', 45))];
  String ripetizioni(AppState s) =>
      s.circuiti.single.esercizi.single.ripetizioni;

  testWidgets('circuito: Annulla non cambia niente, Sostituisci sì', (t) async {
    final s = await salvati(t);
    final m = MessaggioChat(false, '', circuiti: circuiti);
    await mostra(t, SchedaCircuiti(state: s, proposte: circuiti, messaggio: m));
    await tocca(t, 'Salva');
    expect(find.text('Sostituire HIIT?'), findsOneWidget);
    await tocca(t, 'Annulla');
    expect((ripetizioni(s), m.applicata), ('10', false));
    await tocca(t, 'Salva');
    await tocca(t, 'Sostituisci', salva: true);
    expect((ripetizioni(s), m.applicata), ('20', true));
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('brick: Annulla non cambia niente, Sostituisci sì', (t) async {
    final s = await salvati(t);
    final m = MessaggioChat(false, '', brick: brick);
    await mostra(t, SchedaBrick(state: s, proposte: brick, messaggio: m));
    await tocca(t, 'Salva');
    expect(find.text('Sostituire Duathlon?'), findsOneWidget);
    await tocca(t, 'Annulla');
    expect(s.brick.single.parti.first.durataMin, 30);
    await tocca(t, 'Salva');
    await tocca(t, 'Sostituisci', salva: true);
    expect(s.brick.single.parti.first.durataMin, 45);
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('"Applica tutto" chiede una volta sola, per tutti e due', (
    t,
  ) async {
    final s = await salvati(t);
    final m = MessaggioChat(false, '', brick: brick, circuiti: circuiti);
    await mostra(
      t,
      SchedaApplicaTutto(
        state: s,
        risposta: RispostaAgente(brick: brick, circuiti: circuiti),
        messaggio: m,
      ),
    );
    await tocca(t, 'Applica tutto');
    expect(find.text('Sostituire Duathlon, HIIT?'), findsOneWidget);
    await tocca(t, 'Annulla');
    expect((ripetizioni(s), s.brick.single.parti.first.durataMin), ('10', 30));
    await tocca(t, 'Applica tutto');
    await tocca(t, 'Sostituisci', salva: true);
    expect((ripetizioni(s), s.brick.single.parti.first.durataMin), ('20', 45));
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('nome nuovo: si salva senza domande', (t) async {
    final s = await salvati(t);
    final p = [PropostaCircuito(_circuito('', 'Nuovo', '5'))];
    final m = MessaggioChat(false, '', circuiti: p);
    await mostra(t, SchedaCircuiti(state: s, proposte: p, messaggio: m));
    await tocca(t, 'Salva', salva: true);
    expect(s.circuiti, hasLength(2));
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('il circuito del giorno sta in grande, come la forza', (t) async {
    final s = await salvati(t);
    final oggi = soloData(DateTime.now());
    await t.runAsync(() => s.programmaCircuito('c1', oggi));
    Widget scheda(List<PianoRiga> previsti) => SingleChildScrollView(
      child: SchedaGiorno(
        state: s,
        giorno: oggi,
        fatti: const [],
        previsti: previsti,
        onModifica: () {},
      ),
    );
    await mostra(t, scheda(const []));
    expect(find.byType(HeroCircuito), findsOneWidget);
    expect(find.byType(RigaCircuitoPrevisto), findsNothing);
    expect(find.text('Inizia'), findsOneWidget);
    expect(find.textContaining('minuti · Giri fissi · 3 giri'), findsOneWidget);
    // AMRAP ed EMOM: il tipo accanto al tempo, anche se il nome non lo dice.
    for (final (modo, testo) in [
      (ModoCircuito.amrap, 'minuti · AMRAP 12 min'),
      (ModoCircuito.emom, 'minuti · EMOM 3 min'),
    ]) {
      final c = Circuito(
        id: 'x',
        nome: 'Tabata',
        esercizi: comeCircuito(
          _circuito('', '', '10').esercizi,
          numero: 1,
          giri: 3,
          recuperoS: 0,
          recuperoGiriS: 0,
          modo: modo,
          minuti: 12,
        ),
      );
      await mostra(t, HeroCircuito(state: s, circuito: c, etichetta: 'Oggi'));
      expect(find.textContaining(testo), findsOneWidget);
    }
    // Con una seduta del piano: in grande c'è quella, uno solo.
    await mostra(
      t,
      scheda([PianoRiga(data: oggi, fascia: 'Mattina', sport: 'Corsa')]),
    );
    expect(find.byType(HeroCircuito), findsNothing);
    expect(find.byType(RigaCircuitoPrevisto), findsOneWidget);
    expect(find.textContaining('Giri fissi'), findsOneWidget);
  });

  testWidgets('il giorno non si ripete nel riquadro sotto il titolo', (
    t,
  ) async {
    final s = await salvati(t);
    final oggi = soloData(DateTime.now());
    final giorno = DateTime(oggi.year, oggi.month, oggi.day + 1);
    await t.runAsync(() => s.programmaCircuito('c1', giorno));
    Widget scheda(DateTime g, List<PianoRiga> previsti) => SchedaGiorno(
      state: s,
      giorno: g,
      fatti: const [],
      previsti: previsti,
      onModifica: () {},
      onOggi: g == oggi ? null : () {},
    );
    PianoRiga corsa(DateTime g) =>
        PianoRiga(data: g, fascia: 'Mattina', sport: 'Corsa');
    // Un altro giorno: il titolo dice quando, il riquadro solo il momento.
    await mostra(t, scheda(giorno, [corsa(giorno)]));
    expect(find.text('Domani'), findsOneWidget);
    expect(find.text('MATTINA'), findsOneWidget);
    expect(find.textContaining('DOMANI'), findsNothing);
    // Il circuito non ha un momento: nessuna riga.
    await mostra(t, scheda(giorno, const []));
    expect(find.byType(HeroCircuito), findsOneWidget);
    expect(find.text('Domani'), findsOneWidget);
    expect(find.textContaining('DOMANI'), findsNothing);
    // Oggi il titolo non c'è: il giorno resta nel riquadro.
    await mostra(t, scheda(oggi, [corsa(oggi)]));
    expect(find.text('OGGI · MATTINA'), findsOneWidget);
  });

  testWidgets('nel giorno c\'è il tasto per iniziare ma non la X', (t) async {
    final s = await salvati(t);
    final oggi = soloData(DateTime.now());
    final ieri = DateTime(oggi.year, oggi.month, oggi.day - 1);
    Widget righe(DateTime g) => Column(
      children: [
        RigaCircuitoPrevisto(state: s, circuito: s.circuiti.single, giorno: g),
        RigaBrickPrevisto(state: s, brick: s.brick.single, giorno: g),
      ],
    );
    await mostra(t, righe(oggi));
    expect(find.byIcon(Icons.play_arrow_rounded), findsNWidgets(2));
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    await mostra(t, righe(ieri));
    expect(find.byType(IconButton), findsNothing);
  });
}
