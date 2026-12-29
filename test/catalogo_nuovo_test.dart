import 'dart:convert';
import 'dart:io';

import 'package:allenamenti_app/aggiornamento.dart';
import 'package:allenamenti_app/animazioni_esercizi.dart';
import 'package:allenamenti_app/animazioni_pacchetti.dart';
import 'package:allenamenti_app/catalogo_nuovo.dart';
import 'package:allenamenti_app/esercizi.dart';
import 'package:allenamenti_app/esercizi_nuovi.dart';
import 'package:allenamenti_app/generatore_forza.dart';
import 'package:allenamenti_app/scarica_animazioni.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'finta_animazione.dart';

final immagine = utf8.encode('immagine ferma');
final improntaFermo = sha256.convert(immagine).toString();
const improntaVideo =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

Map<String, dynamic> esercizio(String id, {List attrezzi = const []}) => {
  'id': id,
  'nome': 'Prova $id',
  'nome_en': 'Test $id',
  'nome_el': 'Δοκιμή $id',
  'tipo': 'forza',
  'schema': 'core',
  'livello': 'principiante',
  'nuovo': true,
  'attrezzi': attrezzi,
  'muscoli': ['abs'],
  'muscoli_secondari': <String>[],
  'istruzioni': ['Fallo.'],
  'istruzioni_en': ['Do it.'],
  'istruzioni_el': ['Κάν\' το.'],
  'immagini': <String>[],
};

Map<String, dynamic> catalogo({
  int? numero,
  String nome = 'prova',
  int formato = 1,
}) => {
  'formato': formato,
  'numero': numero ?? numeroCatalogo + 1,
  'esercizi': [
    esercizio('Prova'),
    esercizio(
      'Con_Attrezzo_Futuro',
      attrezzi: [
        ['jetpack'],
      ],
    ),
  ],
  'avatar': {
    'Prova': [nome, 'muscoli'],
  },
  'animazioni': {
    '${nome}_muscoli': [improntaVideo, 300, improntaFermo],
  },
  'tenute': ['Prova'],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => catalogoNuovo = null);

  test('un catalogo che non torna viene rifiutato', () {
    CatalogoNuovo? leggi(Object j) => CatalogoNuovo.da(jsonEncode(j), '/c');
    expect(leggi(catalogo()), isNotNull);
    expect(leggi(catalogo(formato: 2)), isNull);
    // I nomi finiscono nei percorsi e nella pagina 3D.
    expect(leggi(catalogo(nome: '../../fuori')), isNull);
    expect(leggi(catalogo(nome: "x');alert('")), isNull);
    expect(leggi({...catalogo(), 'animazioni': {}}), isNull);
    expect(leggi([]), isNull);
    expect(CatalogoNuovo.da('<html>', '/c'), isNull);
  });

  test('numero e impronta', () {
    expect(leggiNumeroCatalogo('12 $improntaVideo\n'), (12, improntaVideo));
    expect(leggiNumeroCatalogo('<html>Accedi al Wi-Fi</html>'), isNull);
    expect(leggiNumeroCatalogo('12 abc'), isNull);
  });

  group('scaricando', () {
    late HttpServer server;
    late Directory cartella;
    late List<String> chieste;
    late Map<String, dynamic> pubblicato;
    var fermoGuasto = false;
    final ora = DateTime(2027, 1, 10, 9);

    setUp(() async {
      HttpOverrides.global = null;
      cartella = cartellaConAnimazioni([]);
      chieste = [];
      pubblicato = catalogo();
      fermoGuasto = false;
      aggiornamentiAttivi.value = true;
      soloWifi.value = false;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseAnimazioni = 'http://127.0.0.1:${server.port}/';
      server.listen((r) {
        final nome = r.uri.pathSegments.last;
        chieste.add(nome);
        final dati = utf8.encode(jsonEncode(pubblicato));
        final impronta = sha256.convert(dati).toString();
        r.response.add(switch (nome) {
          'catalogo-1.txt' => utf8.encode(
            '${pubblicato['numero']} $impronta\n',
          ),
          _ when nome.startsWith('catalogo-1-') => gzip.encode(dati),
          _ => fermoGuasto ? [1, 2, 3] : immagine,
        });
        r.response.close();
      });
    });
    tearDown(() async {
      await server.close(force: true);
      soloWifi.value = true;
      cartella.deleteSync(recursive: true);
    });

    test('un esercizio nuovo arriva senza aggiornare l\'app', () async {
      final prima = await caricaEsercizi();
      expect(await aggiornaCatalogo(adesso: ora), isTrue);
      final dopo = await caricaEsercizi();
      // Quelli dell'app restano; chi usa un attrezzo sconosciuto si salta.
      expect(
        dopo.map((e) => e.id).toSet().difference({for (final e in prima) e.id}),
        {'Prova'},
      );
      expect(dopo.length, prima.length + 1);
      expect(aTenuta('Prova'), isTrue);
      expect(pacchettiAnimazioni['prova_muscoli'], (improntaVideo, 300));
      expect(File(animazioneDi('Prova')!).readAsBytesSync(), immagine);
      expect(immagineFerma(animazioneDi('Prova')!), isA<FileImage>());
      expect(animazioneDi('Plank'), startsWith('assets/'));

      // Resta alla prossima apertura, e per un giorno non si chiede più.
      catalogoNuovo = null;
      await caricaCatalogoNuovo();
      expect(catalogoNuovo?.numero, numeroCatalogo + 1);
      chieste.clear();
      expect(
        await aggiornaCatalogo(adesso: ora.add(const Duration(hours: 5))),
        isFalse,
      );
      expect(chieste, isEmpty);
      // Il giorno dopo si chiede solo il numero.
      expect(
        await aggiornaCatalogo(adesso: ora.add(const Duration(days: 1))),
        isFalse,
      );
      expect(chieste, ['catalogo-1.txt']);
    });

    test('se manca un\'immagine resta il catalogo di prima', () async {
      fermoGuasto = true;
      expect(await aggiornaCatalogo(adesso: ora), isFalse);
      expect(catalogoNuovo, isNull);
      // Non aspetta il giorno dopo.
      fermoGuasto = false;
      expect(await aggiornaCatalogo(adesso: ora), isTrue);
    });

    test('un catalogo più vecchio dell\'app non conta', () async {
      pubblicato = catalogo(numero: numeroCatalogo);
      expect(await aggiornaCatalogo(adesso: ora), isFalse);
      expect(chieste, ['catalogo-1.txt']);
      // Scaricato prima di aggiornare l'app: si butta.
      final f = File('${cartella.path}/catalogo/catalogo.json')
        ..writeAsStringSync(jsonEncode(pubblicato));
      await caricaCatalogoNuovo();
      expect(catalogoNuovo, isNull);
      expect(f.existsSync(), isFalse);
    });

    test('con gli aggiornamenti spenti non si chiede niente', () async {
      aggiornamentiAttivi.value = false;
      expect(await aggiornaCatalogo(adesso: ora), isFalse);
      expect(chieste, isEmpty);
    });

    test('con i dati mobili aspetta il Wi-Fi', () async {
      soloWifi.value = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('avidididadi/avvio'),
            (c) async => c.method == 'reteAConsumo' ? true : null,
          );
      expect(await aggiornaCatalogo(adesso: ora), isFalse);
      expect(chieste, isEmpty);
    });
  });

  group('etichetta Nuovo', () {
    final a = Esercizio.da(esercizio('Aggiunto'));
    final v = Esercizio.da({...esercizio('Vecchio'), 'nuovo': false});
    final dopo = Esercizio.da(esercizio('Arrivato_Dopo'));
    final oggi = DateTime(2027, 1, 10, 18);

    test('chi aggiorna l\'app la vede su quelli aggiunti', () {
      final visti = aggiornaVisti(null, [a, v], oggi, primaVolta: false);
      expect(eNuovo(visti, 'Aggiunto', oggi), isTrue);
      expect(eNuovo(visti, 'Vecchio', oggi), isFalse);
      expect(
        eNuovo(visti, 'Aggiunto', oggi.add(const Duration(days: 29))),
        isTrue,
      );
      expect(
        eNuovo(visti, 'Aggiunto', oggi.add(const Duration(days: 30))),
        isFalse,
      );
    });

    test('chi la installa adesso no, ma sì su quelli che arrivano poi', () {
      final visti = aggiornaVisti(null, [a, v], oggi, primaVolta: true);
      expect(eNuovo(visti, 'Aggiunto', oggi), isFalse);
      final poi = aggiornaVisti(visti, [a, v, dopo], oggi, primaVolta: false);
      expect(eNuovo(poi, 'Arrivato_Dopo', oggi), isTrue);
      expect(eNuovo(poi, 'Aggiunto', oggi), isFalse);
    });
  });
}
