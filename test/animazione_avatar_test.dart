import 'dart:io';

import 'package:allenamenti_app/animazione_avatar.dart';
import 'package:allenamenti_app/animazioni_esercizi.dart';
import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/catalogo_nuovo.dart';
import 'package:allenamenti_app/esercizi.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/pulse.dart';
import 'package:allenamenti_app/screens/esecuzione_screen.dart';
import 'package:allenamenti_app/scarica_animazioni.dart';
import 'package:allenamenti_app/immagini.dart';
import 'package:allenamenti_app/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'finta_animazione.dart';

/// Una WebView finta: annota i comandi e fa arrivare i messaggi della pagina.
class _FintaPiattaforma extends WebViewPlatform {
  final create = <_FintoController>[];

  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) {
    final c = _FintoController(params);
    create.add(c);
    return c;
  }

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) => _FintoWidget(params);

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => _FintoDelegate(params);
}

class _FintoController extends PlatformWebViewController {
  _FintoController(super.params) : super.implementation();
  final comandi = <String>[];
  late JavaScriptChannelParams canale;
  late _FintoDelegate delegato;

  void messaggio(String m) =>
      canale.onMessageReceived(JavaScriptMessage(message: m));

  @override
  Future<void> setJavaScriptMode(JavaScriptMode javaScriptMode) async {}
  @override
  Future<void> setBackgroundColor(Color color) async {}
  @override
  Future<void> addJavaScriptChannel(JavaScriptChannelParams p) async =>
      canale = p;
  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate handler,
  ) async => delegato = handler as _FintoDelegate;
  @override
  Future<void> loadFile(String percorso) async {
    comandi.add(percorso);
    delegato.finita?.call(percorso);
  }

  @override
  Future<void> loadRequest(LoadRequestParams params) async =>
      comandi.add('${params.uri}');
  @override
  Future<void> runJavaScript(String javaScript) async =>
      comandi.add(javaScript);
}

class _FintoDelegate extends PlatformNavigationDelegate {
  _FintoDelegate(super.params) : super.implementation();
  PageEventCallback? finita;
  @override
  Future<void> setOnPageFinished(PageEventCallback onPageFinished) async =>
      finita = onPageFinished;
}

class _FintoWidget extends PlatformWebViewWidget {
  _FintoWidget(super.params) : super.implementation();
  @override
  Widget build(BuildContext context) => const SizedBox.expand(key: Key('3d'));
}

void main() {
  late _FintaPiattaforma web;
  late Directory cartella;
  setUp(() {
    WebViewPlatform.instance = web = _FintaPiattaforma();
    cartella = cartellaConAnimazioni(['Bodyweight_Squat', 'Leg_Extensions']);
  });
  tearDown(() => cartella.deleteSync(recursive: true));

  final freccia = find.byIcon(Icons.threesixty_rounded);
  final vista = find.byKey(const Key('3d'));
  double opacita(WidgetTester t) =>
      t.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;

  Future<void> mostra(
    WidgetTester t, {
    String id = 'Bodyweight_Squat',
    bool con3d = true,
    bool specchio = false,
    ThemeData? tema,
  }) async {
    await t.pumpWidget(
      MaterialApp(
        theme: tema,
        home: Scaffold(
          body: ListView(
            children: [
              AnimazioneEsercizio(
                id: id,
                immagini: const [],
                con3d: con3d,
                specchio: specchio,
              ),
              const SizedBox(height: 3000),
            ],
          ),
        ),
      ),
    );
    // Pronta da girare, o da scaricare.
    await disco(
      t,
      finche: con3d
          ? find.byWidgetPredicate(
              (w) =>
                  w is Icon &&
                  (w.icon == Icons.threesixty_rounded ||
                      w.icon == Icons.download_rounded),
            )
          : null,
    );
  }

  Future<void> apri(WidgetTester t) async {
    await t.tap(freccia);
    await t.pump();
    await t.pump();
  }

  testWidgets('il 3D nasce al tocco, copre il video da pronto e si chiude', (
    t,
  ) async {
    await mostra(t);
    expect(web.create, isEmpty);
    expect(vista, findsNothing);
    expect(t.getSize(find.byType(IconButton)).shortestSide, greaterThan(43));

    await apri(t);
    final c = web.create.single;
    expect(c.comandi, [
      '${cartella.path}/animazioni/avatar3d.html',
      "apri('squat','muscoli')",
    ]);
    expect(vista, findsOneWidget);
    expect(opacita(t), 1);

    c.messaggio('pronto');
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(opacita(t), 0);

    // Il suggerimento sparisce al primo tocco sulla figura, e non torna più.
    await disco(t, finche: find.text('Trascina per girare'));
    await t.pump();
    expect(find.text('Trascina per girare'), findsOneWidget);
    await t.tap(vista, warnIfMissed: false);
    await t.pump();
    expect(find.text('Trascina per girare'), findsNothing);
    await disco(t);
    expect(File('${cartella.path}/vista3d.txt').existsSync(), isTrue);

    await t.tap(freccia);
    await t.pump();
    expect(vista, findsNothing);
    expect(opacita(t), 1);
    expect(c.comandi.last, 'about:blank');
    expect(freccia, findsOneWidget);
    await t.pump(const Duration(seconds: 20));
    expect(freccia, findsOneWidget);
  });

  testWidgets('per l\'altro lato si specchiano video e 3D, non i tasti', (
    t,
  ) async {
    await mostra(t, specchio: true);
    bool girato(Finder f) => t
        .widgetList<Transform>(
          find.ancestor(of: f, matching: find.byType(Transform)),
        )
        .any((w) => w.transform.entry(0, 0) == -1);
    expect(girato(find.byType(Image)), isTrue);
    expect(girato(freccia), isFalse);

    await apri(t);
    expect(web.create.single.comandi.last, "apri('squat','muscoli',true)");
    expect(girato(vista), isFalse);

    // Cambia lato a 3D aperto: si torna al video giusto.
    await mostra(t);
    expect(vista, findsNothing);
    expect(girato(find.byType(Image)), isFalse);
  });

  testWidgets(
    'in allenamento il 3D si apre lì, senza finestre, sul lato giusto',
    (t) async {
      cartella.deleteSync(recursive: true);
      cartella = cartellaConAnimazioni(['Triceps_Stretch']);
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 2.625;
      addTearDown(t.view.reset);
      final state = AppState()
        ..esercizi = [
          Esercizio.da({
            'id': 'Triceps_Stretch',
            'nome': 'Allungamento dei tricipiti',
            'nome_en': 'Triceps Stretch',
            'tipo': 'mobilita',
            'schema': 'mobilita',
            'livello': 'principiante',
            'lati': true,
            'attrezzi': <String>[],
            'muscoli': ['triceps'],
            'muscoli_secondari': <String>[],
            'istruzioni': <String>[],
            'immagini': <String>[],
          }),
        ];
      await t.pumpWidget(
        MaterialApp(
          home: EsecuzioneScreen(
            state: state,
            sport: 'Forza',
            tipo: '',
            nome: 'Prova',
            passi: const [
              WorkoutStep(
                id: 'prova',
                sport: 'Forza',
                nome: 'Prova',
                durataTot: 1,
                ordine: 1,
                fase: 'principale',
                descrizione: 'Allungamento dei tricipiti',
                serie: '1',
                ripetizioni: '30 s per lato',
                distanzaM: '',
                durataMin: '',
                intensita: '',
                recuperoS: '',
                note: '',
                esercizio: 'Triceps_Stretch',
              ),
            ],
          ),
        ),
      );
      await t.pump();
      await t.tap(find.text('Inizia subito'));
      await disco(t, finche: freccia);
      await t.pump(const Duration(seconds: 1));

      // Il video mostra il sinistro: per il destro si specchia.
      expect(find.text('Lato destro'), findsOneWidget);
      await apri(t);
      expect(find.byType(AlertDialog), findsNothing);
      expect(vista, findsOneWidget);
      expect(
        web.create.single.comandi.last,
        "apri('tricipiti','muscoli',true)",
      );

      // Cambia lato, poi il sinistro: com'è.
      for (var k = 0; k < 2; k++) {
        await t.tap(find.byType(PulsantePrincipale));
        await t.pump(const Duration(milliseconds: 500));
      }
      expect(find.text('Lato sinistro'), findsOneWidget);
      expect(vista, findsNothing);
      await disco(t, finche: freccia);
      await t.pump(const Duration(seconds: 1)); // finita l'entrata
      await apri(t);
      expect(web.create.last.comandi.last, "apri('tricipiti','muscoli')");
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    },
  );

  testWidgets('se il 3D dà errore resta il video, senza freccia', (t) async {
    await mostra(t);
    await apri(t);
    web.create.single.messaggio('errore: WebGL2 non disponibile');
    await t.pump();
    expect(vista, findsNothing);
    expect(find.byType(Image), findsOneWidget);
    expect(opacita(t), 1);
    expect(find.byType(IconButton), findsNothing);
  });

  testWidgets('se il 3D non risponde mai si torna al video', (t) async {
    await mostra(t);
    await apri(t);
    await t.pump(attesaAvatar3d);
    await t.pump();
    expect(vista, findsNothing);
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(IconButton), findsNothing);
  });

  testWidgets('in pausa in secondo piano e fuori dallo schermo', (t) async {
    await mostra(t);
    await apri(t);
    final c = web.create.single;
    c.messaggio('pronto');
    await t.pump(const Duration(seconds: 1));

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(c.comandi.last, isNot('pausa(true)'));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(c.comandi.last, 'pausa(true)');
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(c.comandi.last, 'pausa(false)');

    final p = t.state<ScrollableState>(find.byType(Scrollable).first).position;
    final altezza = t.getSize(find.byType(AnimazioneAvatar)).height;
    p.jumpTo(altezza + 20);
    await t.pump();
    expect(c.comandi.last, 'pausa(true)');
    p.jumpTo(0);
    await t.pump();
    expect(c.comandi.last, 'pausa(false)');
  });

  testWidgets('niente freccia nelle anteprime, ma sulle macchine sì', (
    t,
  ) async {
    await mostra(t, con3d: false);
    expect(find.byType(AnimazioneAvatar), findsOneWidget);
    expect(find.byType(IconButton), findsNothing);
    await mostra(t, id: 'Leg_Extensions');
    expect(find.byType(AnimazioneAvatar), findsOneWidget);
    expect(find.byType(IconButton), findsOneWidget);
  });

  testWidgets('senza rete resta l\'immagine ferma e si può riprovare', (
    t,
  ) async {
    // Nei test ogni richiesta di rete torna un errore.
    await mostra(t, id: 'Plank');
    expect(find.byType(Image), findsOneWidget);
    expect(freccia, findsNothing);
    final riprova = find.byIcon(Icons.download_rounded);
    expect(riprova, findsOneWidget);

    // Arrivata nel frattempo: al tocco si vede e si può girare.
    final plank = avatarEsercizi['Plank']!;
    File('${cartella.path}/animazioni/fatte/${plank.chiave}.txt')
        .writeAsStringSync(pacchettiAnimazioni[plank.chiave]!.$1);
    await t.tap(riprova);
    await disco(t, finche: freccia);
    expect(riprova, findsNothing);
    expect(freccia, findsOneWidget);
  });

  testWidgets('tolta dal Profilo si torna all\'immagine ferma', (t) async {
    await mostra(t);
    expect(freccia, findsOneWidget);
    await t.runAsync(cancellaAnimazioni);
    await t.pump();
    expect(freccia, findsNothing);
    expect(find.byIcon(Icons.download_rounded), findsOneWidget);
  });

  testWidgets('lo sfondo resta chiaro nei quattro temi', (t) async {
    for (final b in Brightness.values) {
      for (final n in [false, true]) {
        await mostra(t, tema: creaTema(b, neon: n));
        await t.pump(const Duration(seconds: 1));
        final d = t.widget<DecoratedBox>(
          find
              .descendant(
                of: find.byType(AnimazioneAvatar),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        expect((d.decoration as BoxDecoration).color, sfondoAvatar);
      }
    }
  });
}
