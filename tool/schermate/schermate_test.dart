// Fotografa le schermate dell'app, con dati di esempio, nelle 4 combinazioni
// di tema. Serve a controllare la grafica senza telefono:
//
//   flutter test tool/schermate/schermate_test.dart
//
// Le immagini finiscono in build/schermate/<tema>/. In inglese:
//   flutter test tool/schermate/schermate_test.dart --dart-define=LINGUA=en
// (immagini in build/schermate_en/<tema>/). Non è un test vero: sta
// fuori da test/ per non rallentare `flutter test`.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:allenamenti_app/aggiornamento.dart';
import 'package:allenamenti_app/allenamento_agente.dart';
import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/attivita_libera.dart';
import 'package:allenamenti_app/avvisi.dart';
import 'package:allenamenti_app/battito.dart';
import 'package:allenamenti_app/feedback.dart';
import 'package:allenamenti_app/intro_avvio.dart';
import 'package:allenamenti_app/l10n/lingua.dart';
import 'package:allenamenti_app/main.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/profilo.dart';
import 'package:allenamenti_app/recupero.dart';
import 'package:allenamenti_app/screens/aggiornamento_dialog.dart';
import 'package:allenamenti_app/screens/esecuzione_screen.dart';
import 'package:allenamenti_app/screens/privacy_screen.dart';
import 'package:allenamenti_app/screens/tour.dart';
import 'package:allenamenti_app/sensori_bici.dart';
import 'package:allenamenti_app/storage.dart';
import 'package:allenamenti_app/registro_forza.dart';
import 'package:allenamenti_app/screens/condividi_screen.dart';
import 'package:allenamenti_app/circuito.dart';
import 'package:allenamenti_app/esecuzione.dart';
import 'package:allenamenti_app/intervalli.dart';
import 'package:allenamenti_app/scheda.dart';
import 'package:allenamenti_app/sincronizzazione.dart';
import 'package:allenamenti_app/screens/workout_screen.dart';
import 'package:allenamenti_app/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _cornice = GlobalKey();
const _lingua = String.fromEnvironment('LINGUA', defaultValue: 'it');
final _uscita = Directory(
  '${_lingua == 'it' ? 'build/schermate' : 'build/schermate_$_lingua'}'
  '${const bool.fromEnvironment('SEMPLICE') ? '_semplice' : ''}',
);

/// I caratteri veri (nei test, senza questo, il testo è fatto di rettangoli).
Future<void> _caricaCaratteri() async {
  final elenco =
      json.decode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final f in elenco.cast<Map<String, dynamic>>()) {
    final c = FontLoader(f['family'] as String);
    for (final a in (f['fonts'] as List).cast<Map<String, dynamic>>()) {
      c.addFont(rootBundle.load(a['asset'] as String));
    }
    await c.load();
  }
}

/// Otto settimane di allenamenti, recupero e peso di una persona che fa un
/// po' di tutto: abbastanza per riempire Oggi, Progressi e i grafici.
Future<void> _preparaDati() async {
  final s = AppState();
  await s.load();
  await s.accettaTermini(versioneTermini);
  await s.configuraDaZero(
    nome: 'Giulia',
    sport: ['Forza', 'Corsa', 'Nuoto', 'Bici', 'Mobilità'],
    giorni: 5,
    minuti: 45,
    livello: 'intermedio',
    // Versione completa, oppure semplice con --dart-define=SEMPLICE=true.
    avanzata: !const bool.fromEnvironment('SEMPLICE'),
  );
  final oggi = soloData(DateTime.now());
  DateTime g(int fa) => oggi.subtract(Duration(days: fa));
  // Un triathlon olimpico fra cinque mesi, con un tempo obiettivo.
  s.profilo
    ..garaSport = 'Triathlon'
    ..garaTipo = 'olimpico'
    ..garaData = DateTime(oggi.year, oggi.month, oggi.day + 146)
    ..garaTempoMin = 165;
  await s.salvaProfilo();
  await s.chiudiInvitoTrainer(); // niente inviti nelle immagini
  // (giorni fa, sport, tipo, minuti, km, battito, fatica)
  const fatte = [
    (0, 'Corsa', 'Lungo', 95, 16.4, 146, 6.0), // fa scattare un consiglio
    (1, 'Forza', 'Full body', 48, 0.0, 118, 6.0),
    (2, 'Bici', 'Fondo', 75, 31.4, 136, 5.0),
    (4, 'Nuoto', 'Tecnica', 40, 1.6, 128, 4.0),
    (5, 'Corsa', 'Ripetute', 46, 8.2, 158, 8.0),
    (6, 'Mobilità', '', 20, 0.0, 0, 2.0),
    (8, 'Forza', 'Full body', 50, 0.0, 121, 6.0),
    (9, 'Corsa', 'Lungo', 78, 13.5, 148, 6.0),
    (11, 'Bici', 'Soglia', 60, 26.0, 149, 7.0),
    (12, 'Nuoto', 'Fondo', 45, 1.9, 131, 5.0),
    (14, 'Camminata', '', 65, 5.8, 104, 2.0),
    (15, 'Forza', 'Full body', 47, 0.0, 119, 5.0),
    (16, 'Corsa', 'Lento', 40, 6.6, 144, 4.0),
    (18, 'Arrampicata', 'Blocchi', 90, 0.0, 122, 6.0),
    (19, 'Bici', 'Fondo', 95, 40.2, 134, 5.0),
    (22, 'Corsa', 'Ritmo gara', 50, 9.0, 155, 7.0),
    (23, 'Forza', 'Full body', 45, 0.0, 117, 6.0),
    (25, 'Nuoto', 'Tecnica', 38, 1.5, 126, 3.0),
    (26, 'Corsa', 'Lungo', 72, 12.2, 147, 6.0),
    (29, 'Bici', 'Fondo', 80, 33.0, 133, 5.0),
    (30, 'Forza', 'Full body', 44, 0.0, 116, 5.0),
    (33, 'Corsa', 'Lento', 38, 6.1, 143, 4.0),
    (36, 'Nuoto', 'Fondo', 42, 1.7, 129, 5.0),
    (37, 'Forza', 'Full body', 46, 0.0, 118, 6.0),
    (40, 'Corsa', 'Ripetute', 44, 7.6, 157, 8.0),
    (43, 'Bici', 'Fondo', 70, 28.5, 132, 4.0),
    (47, 'Corsa', 'Lento', 36, 5.7, 141, 3.0),
    (50, 'Forza', 'Full body', 42, 0.0, 115, 5.0),
    (54, 'Corsa', 'Lungo', 65, 10.8, 146, 6.0),
  ];
  await Storage.write('sessioni.csv', sessioniHeader, [
    for (final (i, f) in fatte.indexed)
      Sessione(
        id: 'prova-$i',
        data: g(f.$1),
        sport: f.$2,
        tipo: f.$3,
        durataMin: f.$4,
        distanzaKm: f.$5,
        fcMedia: f.$6,
        rpe: f.$7,
        fonte: 'manuale',
        inizio: g(f.$1).add(const Duration(hours: 7, minutes: 30)),
        fine: g(f.$1).add(Duration(hours: 7, minutes: 30 + f.$4)),
        fcMax: f.$6 == 0 ? 0 : f.$6 + 18,
        calorieAttive: f.$4 * 8.5,
      ).toRow(),
  ]);
  await Storage.write('recupero.csv', recuperoHeader, [
    for (var i = 0; i < 40; i++)
      GiornoRecupero(
        g(i),
        fcRiposo: 51 + (i * 7) % 5,
        hrv: 58 + ((i * 11) % 13).toDouble(),
        sonnoMin: 400 + (i * 37) % 80,
      ).toRow(),
  ]);
  await Storage.write('feedback.csv', feedbackHeader, [
    for (final f in fatte.skip(1).take(12))
      FeedbackSessione(
        data: g(f.$1),
        sport: f.$2,
        fatica: f.$7.round(),
      ).toRow(),
  ]);
  await Storage.write('misure.csv', misureHeader, [
    for (var i = 8; i >= 0; i--)
      Misura(g(i * 7), {
        'peso_kg': 61.5 + i * 0.25,
        'braccio_cm': 28 - i * 0.1,
        'petto_cm': 88 - i * 0.15,
        'vita_cm': 70 + i * 0.3,
        'fianchi_cm': 94 + i * 0.2,
        'coscia_cm': 54 - i * 0.1,
      }).toRow(),
  ]);
}

/// Fa passare un po' di tempo vero (i file) e finto (le animazioni).
Future<void> _assesta(WidgetTester t, [int giri = 12]) async {
  for (var i = 0; i < giri; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _foto(WidgetTester t, String cartella, String nome) async {
  final r = t.renderObject<RenderRepaintBoundary>(find.byKey(_cornice));
  await t.runAsync(() async {
    final img = await r.toImage(pixelRatio: 2);
    final b = await img.toByteData(format: ui.ImageByteFormat.png);
    final f = File('${_uscita.path}/$cartella/$nome.png');
    f.parent.createSync(recursive: true);
    f.writeAsBytesSync(b!.buffer.asUint8List());
    img.dispose();
  });
}

Future<void> _scorri(WidgetTester t, [double quanto = 560]) async {
  await t.dragFrom(const Offset(180, 620), Offset(0, -quanto));
  await _assesta(t, 4);
}

/// Dalla sezione [sezione] tocca [riga], fotografa la pagina che si apre
/// ([pagine] schermate, scorrendo) e torna indietro.
Future<void> _apri(
  WidgetTester t,
  String cartella,
  int sezione,
  Finder riga,
  String nome, {
  int pagine = 1,
  bool torna = true,
}) async {
  await t.tap(find.byKey(ChiaviTour.voci[sezione]));
  await _assesta(t);
  // Le liste costruiscono solo le righe in vista: si riparte dalla cima e si
  // scende finché la riga compare.
  for (final l in t.stateList<ScrollableState>(find.byType(Scrollable))) {
    if (l.position.axis == Axis.vertical) l.position.jumpTo(0);
  }
  await _assesta(t, 3);
  for (var i = 0; i < 14 && riga.hitTestable().evaluate().isEmpty; i++) {
    await _scorri(t, 260);
  }
  if (riga.hitTestable().evaluate().isEmpty) {
    debugPrint('$nome: riga non trovata');
    return;
  }
  await t.tap(riga.hitTestable().first, warnIfMissed: false);
  await _assesta(t, 25);
  for (var i = 0; i < pagine; i++) {
    await _foto(t, cartella, i == 0 ? nome : '${nome}_$i');
    if (i < pagine - 1) await _scorri(t);
  }
  final navigatore = t.state<NavigatorState>(find.byType(Navigator).first);
  if (torna && navigatore.canPop()) {
    navigatore.pop();
    await _assesta(t);
  }
}

void main() {
  late Directory dati;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dati = Directory.systemTemp.createTempSync('schermate');
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dati.path,
    );
    for (final c in const [
      'avidididadi/avvio',
      'plugins.it_nomads.com/flutter_secure_storage',
      'flutter_health',
      'flutter.baseflow.com/geolocator_updates',
      'flutter.baseflow.com/geolocator_updates_android',
      'flutter.baseflow.com/geolocator_service_updates',
      'flutter.baseflow.com/geolocator_service_updates_android',
    ]) {
      m.setMockMethodCallHandler(MethodChannel(c), (_) async => null);
    }
    // La versione in fondo al Profilo.
    m.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/package_info'),
      (_) async => {
        'appName': 'Avidididadi',
        'packageName': 'it.avidididadi.app',
        'version': '1.1.0',
        'buildNumber': '36',
      },
    );
    // Il GPS finto: acceso e con il permesso, ma senza posizioni.
    for (final c in const [
      'flutter.baseflow.com/geolocator_android',
      'flutter.baseflow.com/geolocator',
    ]) {
      m.setMockMethodCallHandler(
        MethodChannel(c),
        (chiamata) async => switch (chiamata.method) {
          'isLocationServiceEnabled' => true,
          'checkPermission' || 'requestPermission' => 3,
          _ => null,
        },
      );
    }
    await _caricaCaratteri();
    // Lingua già scelta: niente pagina della lingua all'avvio.
    usaLingua(_lingua);
    await _preparaDati();
  });

  tearDownAll(() => dati.deleteSync(recursive: true));

  for (final (nome, scuro, conNeon) in const [
    ('scuro_rosso', true, false),
    ('chiaro_rosso', false, false),
    ('scuro_neon', true, true),
    ('chiaro_neon', false, true),
  ]) {
    testWidgets('schermate: $nome', (t) async {
      // Telefono stretto (360 × 780), con barra di stato e barra dei gesti.
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      t.view.padding = const FakeViewPadding(top: 84, bottom: 48);
      addTearDown(t.view.reset);
      tema.value = scuro ? ThemeMode.dark : ThemeMode.light;
      neon.value = conNeon;
      // Le schermate si fotografano senza l'animazione d'avvio.
      introFatta.value = true;
      // Nei test le ombre sono rettangoli neri: qui servono quelle vere.
      debugDisableShadows = false;
      try {
        await t.pumpWidget(
          RepaintBoundary(key: _cornice, child: const AllenamentiApp()),
        );
        // I dati si leggono da file veri: si aspetta finché compare il nome.
        for (
          var i = 0;
          i < 400 && find.text('Ciao Giulia').evaluate().isEmpty;
          i++
        ) {
          await _assesta(t, 1);
        }
        await _assesta(t, 20);

        await _foto(t, nome, '01_oggi');
        await _scorri(t);
        await _foto(t, nome, '02_oggi_giu');
        await _scorri(t);
        await _foto(t, nome, '03_oggi_fondo');

        await t.tap(find.byKey(ChiaviTour.voci[1]));
        await _assesta(t);
        await _foto(t, nome, '04_progressi');
        await _scorri(t);
        await _foto(t, nome, '05_progressi_giu');
        await _scorri(t);
        await _foto(t, nome, '06_progressi_fondo');

        // Nella versione semplice il Coach non è nella barra.
        if (find.byKey(ChiaviTour.voci[2]).evaluate().isNotEmpty) {
          await t.tap(find.byKey(ChiaviTour.voci[2]));
          await _assesta(t);
          await _foto(t, nome, '07_coach');
        }

        await t.tap(find.byKey(ChiaviTour.voci[3]));
        await _assesta(t);
        await _foto(t, nome, '08_profilo');
        await _scorri(t);
        await _foto(t, nome, '09_profilo_giu');
        await _scorri(t);
        await _foto(t, nome, '10_profilo_fondo');
        await _scorri(t);
        await _foto(t, nome, '10_profilo_versione');

        // L'avviso di una versione nuova (release finta).
        unawaited(
          proponiAggiornamento(
            t.element(find.byKey(ChiaviTour.voci[3])),
            Rilascio(
              versione: '1.1.0',
              novita: const [
                'Aggiornamenti dall\'app: avviso, download e installazione senza Obtainium.',
                'Esercizi: istruzioni in inglese tradotte dall\'italiano, solo unità metriche.',
              ],
              nomeApk: 'Avidididadi-1.1.0-arm64-v8a.apk',
              apk: Uri.parse('https://github.com/x/y.apk'),
              somme: Uri.parse('https://github.com/x/SHA256SUMS.txt'),
            ),
          ),
        );
        await _assesta(t);
        await _foto(t, nome, '20_aggiornamento');
        t.state<NavigatorState>(find.byType(Navigator).first).pop();
        await _assesta(t);

        // Le pagine interne: si aprono toccando le righe, come sul telefono.
        await _apri(t, nome, 3, find.text('Esercizi'), '11_esercizi');
        await _apri(t, nome, 3, find.text('Le mie zone'), '12_zone');
        await _apri(t, nome, 3, find.text('Prepara le sedute'), '13_prepara');
        await _apri(t, nome, 3, find.text('Le mie attività'), '14_attivita');
        await _apri(t, nome, 3, find.text('Il mio obiettivo'), '16_obiettivo');
        await _apri(
          t,
          nome,
          3,
          find.byTooltip('Storico di peso e misure'),
          '17_misure',
          pagine: 2,
        );
        await _apri(
          t,
          nome,
          1,
          find.text('10 allenamenti'),
          '15_sport_corsa',
          pagine: 3,
        );
        await _apri(t, nome, 0, find.text('Corsa: Lungo'), '18_sessione');
        await _apri(
          t,
          nome,
          0,
          find.text('Vedi tutto il mese'),
          '19_mese',
          torna: false,
        );
        // L'allenamento guidato: la prossima seduta di forza, poi il player.
        await t.tap(find.byKey(ChiaviTour.voci[0]));
        await _assesta(t);
        final forza = find.text('Forza');
        if (forza.evaluate().isNotEmpty) {
          await t.ensureVisible(forza.first);
          await _assesta(t, 3);
          await t.tap(forza.first);
          await _assesta(t, 25);
          await _foto(t, nome, '20_seduta');
          await _scorri(t);
          await _foto(t, nome, '21_seduta_giu');
          final inizia = find.text('Inizia allenamento');
          if (inizia.evaluate().isNotEmpty) {
            await t.tap(inizia.first);
            await _assesta(t, 25);
            await _foto(t, nome, '22_allenamento');
          }
        }

        // Chiude l'app e lascia scadere i timer rimasti.
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 3));
      } finally {
        debugDisableShadows = true;
      }
    });
  }

  // La pagina dei dati della bici all'aperto (senza mappa: nei test non c'è).
  for (final (nome, scuro, conNeon) in const [
    ('scuro_neon', true, true),
    ('chiaro_rosso', false, false),
  ]) {
    testWidgets('bici all\'aperto: $nome', (t) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      t.view.padding = const FakeViewPadding(top: 84, bottom: 48);
      addTearDown(t.view.reset);
      final prima = vistaMappa.value;
      vistaMappa.value = VistaMappa.pagine;
      addTearDown(() => vistaMappa.value = prima);
      temaScuroAttivo = scuro;
      neonAttivo = conNeon;
      debugDisableShadows = false;
      try {
        await t.pumpWidget(
          RepaintBoundary(
            key: _cornice,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: creaTema(
                scuro ? Brightness.dark : Brightness.light,
                neon: conNeon,
              ),
              home: EsecuzioneScreen(
                state: AppState(),
                sport: 'Bici',
                tipo: 'Uscita',
                nome: 'Uscita in bici',
                libera: true,
                passi: passiLiberi('Bici', 'Uscita in bici'),
              ),
            ),
          ),
        );
        await _assesta(t, 6);
        final inizia = find.textContaining('Inizia');
        if (inizia.evaluate().isNotEmpty) {
          await t.tap(inizia.first);
          await _assesta(t, 6);
        }
        await _foto(t, nome, '30_bici_dati');
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 3));
      } finally {
        debugDisableShadows = true;
      }
    });
  }
  // La bici al chiuso col rullo (vista_bici.dart): il rullo è finto, potenza
  // e cadenza arrivano come pacchetti "Indoor Bike Data".
  for (final (nome, scuro, conNeon) in const [
    ('scuro_neon', true, true),
    ('scuro_rosso', true, false),
    ('chiaro_neon', false, true),
    ('chiaro_rosso', false, false),
  ]) {
    testWidgets('bici al chiuso col rullo: $nome', (t) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      t.view.padding = const FakeViewPadding(top: 84, bottom: 48);
      addTearDown(t.view.reset);
      addTearDown(() {
        sensoreBici.comandabile = false;
        sensoreBici.stato = StatoSensore.spento;
        sensoreBici.azzera();
        sensoreBattito.stato = StatoSensore.spento;
        sensoreBattito.azzera();
      });
      temaScuroAttivo = scuro;
      neonAttivo = conNeon;
      debugDisableShadows = false;
      // 36 km/h e 90 pedalate al minuto, con i watt che cambiano.
      List<int> rullo(int watt) => [
        0x44, 0x00, 0x10, 0x0E, 0xB4, 0x00, watt & 0xFF, watt >> 8, //
      ];
      WorkoutStep passo(
        int k,
        String nome,
        String minuti,
        String intensita, {
        String serie = '',
        String recupero = '',
      }) => WorkoutStep(
        id: 'rullo',
        sport: 'Bici',
        nome: 'Intervalli',
        durataTot: 43,
        ordine: k,
        fase: 'principale',
        descrizione: nome,
        serie: serie,
        ripetizioni: '',
        distanzaM: '',
        durataMin: minuti,
        intensita: intensita,
        recuperoS: recupero,
        note: '',
      );
      try {
        sensoreBici.stato = StatoSensore.collegato;
        sensoreBici.leggi(0, rullo(150));
        await t.pumpWidget(
          RepaintBoundary(
            key: _cornice,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: creaTema(
                scuro ? Brightness.dark : Brightness.light,
                neon: conNeon,
              ),
              home: EsecuzioneScreen(
                state: AppState()..profilo.ftpManuale = 214,
                sport: 'Bici',
                tipo: 'Intervalli',
                nome: 'Intervalli 2 × 6 min',
                passi: [
                  passo(1, 'Riscaldamento', '15', 'zona 2'),
                  passo(
                    2,
                    'Ripetute',
                    '6',
                    'zona 4',
                    serie: '2',
                    recupero: '180',
                  ),
                  passo(3, 'Defaticamento', '10', 'zona 1'),
                ],
              ),
            ),
          ),
        );
        await _assesta(t, 6);
        final inizia = find.textContaining('Inizia');
        if (inizia.evaluate().isNotEmpty) {
          await t.tap(inizia.first);
          await _assesta(t, 4);
        }
        // Qualche secondo di pedalata, per riempire il grafico dei watt.
        for (final w in [138, 146, 152, 149, 155, 151]) {
          sensoreBici.leggi(0, rullo(w));
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 1100)),
          );
          await t.pump(const Duration(seconds: 1));
        }
        await _assesta(t, 4);
        await _foto(t, nome, '31_bici_rullo');
        // La stessa pagina con la fascia cardio collegata: 142 battiti.
        sensoreBattito.stato = StatoSensore.collegato;
        sensoreBattito.leggi(0, [0x00, 142]);
        await _assesta(t, 4);
        await _foto(t, nome, '32_bici_rullo_battito');
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 3));
      } finally {
        debugDisableShadows = true;
      }
    });
  }
  // La forza con la fascia cardio: il tempo è una barra, il video è grande.
  for (final (nome, scuro, conNeon) in const [
    ('scuro_neon', true, true),
    ('scuro_rosso', true, false),
    ('chiaro_neon', false, true),
    ('chiaro_rosso', false, false),
  ]) {
    testWidgets('forza col battito: $nome', (t) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      t.view.padding = const FakeViewPadding(top: 84, bottom: 48);
      addTearDown(t.view.reset);
      addTearDown(() {
        sensoreBattito.stato = StatoSensore.spento;
        sensoreBattito.azzera();
      });
      temaScuroAttivo = scuro;
      neonAttivo = conNeon;
      debugDisableShadows = false;
      WorkoutStep passo(int k, String nome, String id, String rip, String s) =>
          WorkoutStep(
            id: 'forza',
            sport: 'Forza',
            nome: 'Gambe',
            durataTot: 30,
            ordine: k,
            fase: 'principale',
            descrizione: nome,
            serie: s,
            ripetizioni: rip,
            distanzaM: '',
            durataMin: '',
            intensita: '',
            recuperoS: '',
            note: '',
            esercizio: id,
          );
      final state = AppState();
      try {
        await t.runAsync(state.load);
        sensoreBattito.stato = StatoSensore.collegato;
        sensoreBattito.leggi(0, [0x00, 128]);
        await t.pumpWidget(
          RepaintBoundary(
            key: _cornice,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: creaTema(
                scuro ? Brightness.dark : Brightness.light,
                neon: conNeon,
              ),
              home: EsecuzioneScreen(
                state: state,
                sport: 'Forza',
                tipo: 'Gambe',
                nome: 'Gambe',
                passi: [
                  passo(1, 'Squat', 'Bodyweight_Squat', '30 s', ''),
                  passo(2, 'Plank', 'Plank', '40 s', ''),
                  passo(3, 'Affondi', 'Bodyweight_Squat', '10', '3'),
                ],
              ),
            ),
          ),
        );
        await _assesta(t, 4);
        await t.tap(find.textContaining('Inizia'));
        await _assesta(t, 6);
        await _foto(t, nome, '33_forza_battito');
        await t.tap(find.text('Avanti'));
        await _assesta(t, 6);
        await _foto(t, nome, '34_forza_preparati');
        await t.tap(find.text('Salta recupero'));
        await _assesta(t, 2);
        await t.tap(find.text('Avanti'));
        await _assesta(t, 6);
        await _foto(t, nome, '35_forza_ripetizioni_battito');
        // Senza fascia: stessa pagina, senza la riga del battito.
        sensoreBattito.stato = StatoSensore.spento;
        sensoreBattito.azzera();
        await _assesta(t, 6);
        await _foto(t, nome, '36_forza_senza_battito');
        await t.tap(find.text('Avanti'));
        await _assesta(t, 6);
        await _foto(t, nome, '37_forza_recupero_senza_battito');
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 3));
      } finally {
        debugDisableShadows = true;
      }
    });
  }

  // L'immagine da condividere di una seduta a corpo libero.
  for (final (nome, scuro, conNeon) in const [
    ('scuro_neon', true, true),
    ('scuro_rosso', true, false),
    ('chiaro_neon', false, true),
    ('chiaro_rosso', false, false),
  ]) {
    testWidgets('condividi forza: $nome', (t) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      addTearDown(() => formatoCondiviso.value = FormatoCondiviso.post);
      temaScuroAttivo = scuro;
      neonAttivo = conNeon;
      debugDisableShadows = false;
      final giorno = DateTime(2026, 12, 31);
      final state = AppState();
      try {
        await t.runAsync(state.load);
        state.serieFatte = [
          for (final (id, rip) in const [
            ('Ankle_Circles', [10]),
            ('Bodyweight_Squat', [40, 40, 40, 40]),
            ('Pushups', [20, 20, 18, 15]),
            ('Pullups', [8, 7, 6, 6]),
            ('Pistol_Squat', [6, 6, 5]),
          ])
            for (final (k, r) in rip.indexed)
              SerieFatta(
                data: giorno,
                esercizio: id,
                nome: state.esercizi.firstWhere((e) => e.id == id).nome,
                serie: k + 1,
                ripetizioni: r,
              ),
        ];
        await t.pumpWidget(
          RepaintBoundary(
            key: _cornice,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: creaTema(
                scuro ? Brightness.dark : Brightness.light,
                neon: conNeon,
              ),
              home: Builder(
                builder: (c) => TextButton(
                  onPressed: () => apriCondividiSessione(
                    c,
                    state,
                    Sessione(
                      id: 'f',
                      data: giorno,
                      sport: 'Forza',
                      tipo: 'Circuito',
                      durataMin: 35,
                      fcMedia: 138,
                      calorieAttive: 310,
                    ),
                  ),
                  child: const Text('apri'),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('apri'));
        await _assesta(t, 8);
        await _foto(t, nome, '38_condividi_esercizi');
        await t.tap(find.text('Muscoli'));
        await _assesta(t, 6);
        await _foto(t, nome, '39_condividi_muscoli');
        await t.tap(find.text('Poster'));
        await _assesta(t, 8);
        await _foto(t, nome, '40_condividi_poster');
        formatoCondiviso.value = FormatoCondiviso.storia;
        await _assesta(t, 8);
        await _foto(t, nome, '41_condividi_storia');
      } finally {
        debugDisableShadows = true;
      }
    });
  }

  // Una seduta di circuito finita con la freccia: tempi sì, ripetizioni no.
  for (final (nome, scuro, conNeon) in const [
    ('scuro_neon', true, true),
    ('scuro_rosso', true, false),
    ('chiaro_neon', false, true),
    ('chiaro_rosso', false, false),
  ]) {
    testWidgets('seduta di circuito: $nome', (t) async {
      t.view.physicalSize = const Size(1080, 4600);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      temaScuroAttivo = scuro;
      neonAttivo = conNeon;
      debugDisableShadows = false;
      final giorno = DateTime(2026, 12, 31);
      const nomeCircuito = 'Circuito busto viaggio 4 giri';
      final state = AppState();
      EsercizioScheda e(String id, String rip) => EsercizioScheda(
        esercizio: id,
        nome: state.esercizi.firstWhere((x) => x.id == id).nome,
        serie: 4,
        ripetizioni: rip,
        recuperoS: 10,
        circuito: 1,
        recuperoGiriS: 60,
      );
      final sessione = Sessione(
        id: 'app-2026-12-31-forza-1932',
        data: giorno,
        inizio: DateTime(2026, 12, 31, 19, 32),
        fine: DateTime(2026, 12, 31, 20, 7),
        sport: 'Forza',
        tipo: 'Circuito',
        durataMin: 35,
        fcMedia: 109,
        fcMax: 140,
        calorieAttive: 256,
        fonte: fonteApp,
        note: nomeCircuito,
      );
      try {
        await t.runAsync(() async {
          await state.load();
          state.circuiti = [
            Circuito(
              id: 'c',
              nome: nomeCircuito,
              esercizi: [
                e('Pushups', '15'),
                e('Superman_Pull', '15'),
                e('Push-Ups_-_Close_Triceps_Position', '10'),
                e('Prone_W_Raise', '12'),
                e('Dead_Bug', '20'),
                e('Plank_Shoulder_Taps', '20'),
                e('Mountain_Climbers', '30'),
              ],
            ),
          ];
          final blocchi = blocchiDa(
            state.passiDiCircuito(state.circuiti.first),
          );
          await state.registraSvolta(sessione);
          await state.salvaIntervalliApp(
            sessione.id,
            intervalliDaTratti(
              blocchi,
              trattiDaTempi({
                for (final (k, b) in blocchi.indexed)
                  k: Duration(seconds: b.secondi ?? 40 + k),
              }, sessione.inizio!),
            ),
          );
        });
        await t.pumpWidget(
          RepaintBoundary(
            key: _cornice,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: creaTema(
                scuro ? Brightness.dark : Brightness.light,
                neon: conNeon,
              ),
              home: Builder(
                builder: (c) => Column(
                  children: [
                    TextButton(
                      onPressed: () => apriSvolta(c, state, sessione),
                      child: const Text('seduta'),
                    ),
                    TextButton(
                      onPressed: () =>
                          apriCondividiSessione(c, state, sessione),
                      child: const Text('condividi'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('seduta'));
        await _assesta(t, 8);
        await _foto(t, nome, '42_seduta_circuito');
        await t.pageBack();
        await _assesta(t, 6);
        await t.tap(find.text('condividi'));
        await _assesta(t, 8);
        await _foto(t, nome, '44_condividi_esercizi');
        await t.tap(find.text('Poster'));
        await _assesta(t, 8);
        await _foto(t, nome, '43_condividi_senza_ripetizioni');
      } finally {
        debugDisableShadows = true;
      }
    });
  }

  // Sedute senza circuito: ogni esercizio del catalogo con la sua figura.
  for (final (nome, scuro, conNeon) in const [
    ('scuro_neon', true, true),
    ('scuro_rosso', true, false),
    ('chiaro_neon', false, true),
    ('chiaro_rosso', false, false),
  ]) {
    testWidgets('figure nelle sedute: $nome', (t) async {
      t.view.physicalSize = const Size(1080, 3400);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      temaScuroAttivo = scuro;
      neonAttivo = conNeon;
      debugDisableShadows = false;
      final giorno = DateTime(2027, 1, 4);
      final state = AppState();
      List<WorkoutStep> seduta(String sport, List<(String, String)> esercizi) =>
          [
            for (final (k, (fase, id)) in esercizi.indexed)
              WorkoutStep(
                id: idAllenamentoAgente(giorno, sport),
                sport: sport,
                nome: '',
                durataTot: 40,
                ordine: k + 1,
                fase: fase,
                descrizione: id,
                serie: fase == 'principale' ? '3' : '1',
                ripetizioni: fase == 'principale' ? '10' : '30 s',
                distanzaM: '',
                durataMin: '',
                intensita: '',
                recuperoS: fase == 'principale' ? '60' : '',
                note: '',
                esercizio: id,
              ),
          ];
      try {
        await t.runAsync(state.load);
        state.allenamentiAgente = [
          ...seduta('Forza', const [
            ('riscaldamento', 'Arm_Circles'),
            ('principale', 'Bodyweight_Squat'),
            ('principale', 'Push-Ups_-_Close_Triceps_Position'),
            ('principale', 'Split_Jump'),
            ('mobilità', 'Cat_Stretch'),
          ]),
          ...seduta('Mobilità', const [
            ('mobilità', 'Cat_Stretch'),
            ('mobilità', 'Arm_Circles'),
            ('mobilità', 'Dead_Bug'),
          ]),
        ];
        for (final (sport, foto) in const [
          ('Forza', '45_seduta_forza'),
          ('Mobilità', '46_seduta_mobilita'),
        ]) {
          await t.pumpWidget(
            RepaintBoundary(
              key: _cornice,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: creaTema(
                  scuro ? Brightness.dark : Brightness.light,
                  neon: conNeon,
                ),
                home: WorkoutScreen(
                  key: ValueKey(sport),
                  state: state,
                  data: giorno,
                  sport: sport,
                  tipo: '',
                  fascia: '',
                  durataMin: 40,
                ),
              ),
            ),
          );
          await _assesta(t, 8);
          await _foto(t, nome, foto);
        }
      } finally {
        debugDisableShadows = true;
      }
    });
  }
}
