import 'dart:convert';
import 'dart:io';

import 'package:allenamenti_app/animazioni_esercizi.dart';
import 'package:allenamenti_app/animazioni_pacchetti.dart';
import 'package:allenamenti_app/scarica_animazioni.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'finta_animazione.dart';

/// Un pacchetto come lo fa tool/pacchetti_animazioni.py, con la sua impronta.
(Uint8List, String) pacchetto(List<List<int>> parti) {
  final dati = [
    ...ascii.encode('[${parti.map((p) => p.length).join(', ')}]\n'),
    for (final p in parti) ...p,
  ];
  return (
    Uint8List.fromList(gzip.encode(dati)),
    sha256.convert(dati).toString(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('un pacchetto si apre solo con la sua impronta', () {
    final (dati, impronta) = pacchetto([
      [1, 2, 3],
      [10, 10],
      [],
    ]);
    expect(apriPacchetto(dati, impronta), [
      [1, 2, 3],
      [10, 10],
      isEmpty,
    ]);
    expect(apriPacchetto(dati, impronta.replaceRange(0, 1, 'z')), isNull);
    expect(apriPacchetto(Uint8List.fromList([1, 2]), impronta), isNull);
    final (due, improntaDue) = pacchetto([
      [1],
      [2],
    ]);
    expect(apriPacchetto(due, improntaDue), isNull);
  });

  test('un pacchetto che si gonfia troppo viene scartato', () {
    final (dati, impronta) = pacchetto([Uint8List(20 * 1024 * 1024), [], []]);
    expect(dati.length, lessThan(100 * 1024));
    expect(apriPacchetto(dati, impronta), isNull);
  });

  group('scaricando', () {
    late HttpServer server;
    late Directory cartella;
    late List<String> chieste;
    var guasto = false;
    var aConsumo = false;
    final squat = avatarEsercizi['Bodyweight_Squat']!;
    final plank = avatarEsercizi['Plank']!;

    setUp(() async {
      // Il binding dei test blocca la rete: qui il server è sul computer.
      HttpOverrides.global = null;
      cartella = cartellaConAnimazioni([]);
      chieste = [];
      guasto = aConsumo = false;
      soloWifi.value = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('avidididadi/avvio'),
            (c) async => c.method == 'reteAConsumo' ? aConsumo : null,
          );
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseAnimazioni = 'http://127.0.0.1:${server.port}/';
      server.listen((r) {
        final nome = r.uri.pathSegments.last;
        chieste.add(nome);
        final chiave = nome.substring(0, nome.lastIndexOf('-'));
        final a = avatarEsercizi.values.firstWhere((x) => x.chiave == chiave);
        final (dati, _) = pacchetto([
          for (final f in [
            'video/${a.chiave}.mp4',
            '3d/dati/${a.nome}.js',
            '3d/pelle/${a.pelle}.js',
          ])
            File('strumenti/avatar/$f').readAsBytesSync(),
        ]);
        if (guasto) dati[dati.length ~/ 2] ^= 1;
        r.response
          ..add(dati)
          ..close();
      });
    });
    tearDown(() async {
      await server.close(force: true);
      cartella.deleteSync(recursive: true);
    });

    test('arriva una volta sola e resta sul telefono', () async {
      expect(await animazionePronta(squat), isNull);
      // Due richieste insieme, un download solo.
      final due = await Future.wait([
        scaricaAnimazione(squat),
        scaricaAnimazione(squat),
      ]);
      expect(chieste, [
        nomePacchetto(squat.chiave, pacchettiAnimazioni[squat.chiave]!.$1),
      ]);
      final d = '${cartella.path}/animazioni';
      expect(
        due.first!.video.readAsBytesSync(),
        File('strumenti/avatar/video/squat_muscoli.mp4').readAsBytesSync(),
      );
      for (final f in [
        'avatar3d.html',
        'avatar3d.js',
        'dati/squat.js',
        'pelle/squat_muscoli.js',
      ]) {
        expect(File('$d/$f').existsSync(), isTrue, reason: f);
      }
      // Dopo un aggiornamento dell'app (che riparte) c'è ancora.
      azzeraAnimazioni();
      await pulisciAnimazioni();
      expect(await scaricaAnimazione(squat), isNotNull);
      expect(chieste, hasLength(1));
      expect((await statoAnimazioni()).pronte, 1);
    });

    test('un file rovinato non si tiene', () async {
      guasto = true;
      expect(await scaricaAnimazione(squat), isNull);
      expect(await animazionePronta(squat), isNull);
      expect(await animazioneVecchia(squat), isNull);
      guasto = false;
      expect(await scaricaAnimazione(squat), isNotNull);
    });

    test(
      'corretta in una versione nuova: la vecchia resta finché serve',
      () async {
        await scaricaAnimazione(squat);
        File('${cartella.path}/animazioni/fatte/squat_muscoli.txt')
            .writeAsStringSync('impronta di prima');
        expect(await animazionePronta(squat), isNull);
        guasto = true;
        expect(await scaricaAnimazione(squat), isNull);
        expect(await animazioneVecchia(squat), isNotNull);
        guasto = false;
        expect(await scaricaAnimazione(squat), isNotNull);
        expect(await animazionePronta(squat), isNotNull);
      },
    );

    test('in anticipo solo con il Wi-Fi, subito anche senza', () async {
      aConsumo = true;
      const id = ['Bodyweight_Squat', 'Plank', 'Plank', 'non_esiste', ''];
      await preparaAnimazioni(id);
      expect(chieste, isEmpty);
      await preparaAnimazioni(id.take(1), subito: true);
      expect(chieste, hasLength(1));
      aConsumo = false;
      await preparaAnimazioni(id);
      expect(chieste, hasLength(2));
      expect(await animazionePronta(plank), isNotNull);
    });

    test('tutte: con i dati mobili chiede il Wi-Fi, poi si ferma', () async {
      aConsumo = true;
      expect(await scaricaTutte(), EsitoTutte.soloWifi);
      expect(scaricoTutte.value, isNull);
      aConsumo = false;
      void dopoDue() {
        if ((scaricoTutte.value?.$1 ?? 0) >= 2) fermaScarico();
      }

      scaricoTutte.addListener(dopoDue);
      expect(await scaricaTutte(), EsitoTutte.annullato);
      scaricoTutte.removeListener(dopoDue);
      final s = await statoAnimazioni();
      expect(s.pronte, inInclusiveRange(2, 5));
      expect(s.byte, greaterThan(0));
      await cancellaAnimazioni();
      expect((await statoAnimazioni()).pronte, 0);
      expect(await scaricaAnimazione(squat), isNotNull);
    });

    test('la pulizia toglie solo quelle che non si usano più', () async {
      await scaricaAnimazione(squat);
      final d = '${cartella.path}/animazioni';
      File('$d/video/tolto_muscoli.mp4').writeAsStringSync('x');
      File('$d/fatte/tolto_muscoli.txt').writeAsStringSync('x');
      await pulisciAnimazioni();
      expect(File('$d/video/tolto_muscoli.mp4').existsSync(), isFalse);
      expect(File('$d/fatte/tolto_muscoli.txt').existsSync(), isFalse);
      expect(await animazionePronta(squat), isNotNull);
    });
  });
}
