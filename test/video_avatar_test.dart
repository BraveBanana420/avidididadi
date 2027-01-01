import 'dart:async';
import 'dart:io';

import 'package:allenamenti_app/immagini.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'finta_animazione.dart';

/// Un lettore finto: annota i comandi e decide se il video si legge.
class _FintoLettore extends VideoPlayerPlatform {
  final comandi = <String>[];
  bool rotto = false;

  @override
  Future<void> init() async {}
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    comandi.add('apri ${options.dataSource.uri}');
    return 1;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) {
    final eventi = StreamController<VideoEvent>();
    if (rotto) {
      eventi.addError(PlatformException(code: 'video', message: 'rotto'));
    } else {
      eventi.add(
        VideoEvent(
          eventType: VideoEventType.initialized,
          duration: const Duration(seconds: 3),
          size: const Size(1440, 720),
        ),
      );
    }
    return eventi.stream;
  }

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async =>
      comandi.add('musica $mixWithOthers');
  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(
    int playerId,
    bool prevents,
  ) async => comandi.add('schermo acceso $prevents');
  @override
  Future<void> setLooping(int playerId, bool looping) async =>
      comandi.add('ripeti $looping');
  @override
  Future<void> setVolume(int playerId, double volume) async =>
      comandi.add('volume $volume');
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> play(int playerId) async => comandi.add('via');
  @override
  Future<void> pause(int playerId) async => comandi.add('pausa');
  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;
  @override
  Future<void> dispose(int playerId) async => comandi.add('chiudi');
  @override
  Widget buildViewWithOptions(VideoViewOptions options) =>
      const SizedBox.expand(key: Key('lettore finto'));
}

void main() {
  late _FintoLettore lettore;
  late Directory cartella;
  setUp(() {
    VideoPlayerPlatform.instance = lettore = _FintoLettore();
    cartella = cartellaConAnimazioni(['Bodyweight_Squat']);
  });
  tearDown(() => cartella.deleteSync(recursive: true));

  Future<void> mostra(
    WidgetTester t,
    String id, {
    bool attivo = true,
    Finder? finche,
  }) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TickerMode(
            enabled: attivo,
            child: AnimazioneEsercizio(id: id, immagini: const []),
          ),
        ),
      ),
    );
    await disco(t, finche: finche);
  }

  testWidgets('il video si ripete muto, senza fermare la musica', (t) async {
    final video = find.byKey(const Key('lettore finto'));
    await mostra(t, 'Bodyweight_Squat', finche: video);
    expect(video, findsOneWidget);
    expect(
      lettore.comandi,
      containsAll([
        'musica true',
        'schermo acceso false',
        'apri ${Uri.file('${cartella.path}/animazioni/video/squat_muscoli.mp4')}',
        'ripeti true',
        'volume 0.0',
        'via',
      ]),
    );
    // Coperto da un'altra pagina si ferma, e poi riparte.
    await mostra(t, 'Bodyweight_Squat', attivo: false);
    expect(lettore.comandi.last, 'pausa');
    await mostra(t, 'Bodyweight_Squat');
    expect(lettore.comandi.last, 'via');

    await t.pumpWidget(const SizedBox());
    await t.runAsync(() => Future<void>.delayed(Duration.zero));
    await t.pump();
    expect(lettore.comandi.last, 'chiudi');
  });

  testWidgets('se il video non si legge resta il primo fotogramma', (t) async {
    lettore.rotto = true;
    await mostra(t, 'Bodyweight_Squat');
    expect(find.byKey(const Key('lettore finto')), findsNothing);
    final img = t.widget<Image>(find.byType(Image));
    expect(
      (img.image as AssetImage).assetName,
      'assets/avatar/squat_muscoli.webp',
    );
  });
}
