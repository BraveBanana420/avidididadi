import 'dart:io';

import 'package:allenamenti_app/animazioni_esercizi.dart';
import 'package:allenamenti_app/catalogo_nuovo.dart';
import 'package:allenamenti_app/scarica_animazioni.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// La cartella dell'app nei test, con le animazioni degli esercizi [id] come
/// se fossero già state scaricate.
Directory cartellaConAnimazioni(Iterable<String> id) {
  final cartella = Directory.systemTemp.createTempSync('avatar');
  TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => cartella.path,
      );
  azzeraAnimazioni();
  for (final x in id) {
    final chiave = avatarEsercizi[x]!.chiave;
    File('${cartella.path}/animazioni/fatte/$chiave.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync(pacchettiAnimazioni[chiave]!.$1);
  }
  return cartella;
}

/// I file veri si leggono solo fuori dal tempo finto dei test. Con [finche] si
/// aspetta che compaia, al massimo 10 secondi: il disco può essere lento.
Future<void> disco(WidgetTester t, {Finder? finche}) async {
  for (
    var i = 0;
    i < 30 || (i < 2500 && finche != null && finche.evaluate().isEmpty);
    i++
  ) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 4)),
    );
    await t.pump();
  }
}
