import 'dart:convert';
import 'dart:io';

import 'package:allenamenti_app/animazioni_esercizi.dart';
import 'package:allenamenti_app/catalogo_nuovo.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('senza animazione l\'esercizio usa le foto ', () {
    expect(animazioneDi('Esercizio_Senza_Animazione'), isNull);
  });

  test('una riga della mappa diventa il percorso dell\'asset', () {
    for (final MapEntry(:key, :value) in animazioniEsercizi.entries) {
      expect(animazioneDi(key), '$cartellaAnimazioni$value');
    }
  });

  test('la cartella delle animazioni esiste anche vuota', () {
    // pubspec la registra: se mancasse, la compilazione si fermerebbe.
    expect(Directory(cartellaAnimazioni).existsSync(), isTrue);
  });

  test('ogni animazione della mappa esiste ed è un WebP animato', () {
    for (final file in animazioniEsercizi.values) {
      final f = File('$cartellaAnimazioni$file');
      expect(f.existsSync(), isTrue, reason: file);
      final dati = f.readAsBytesSync();
      expect(String.fromCharCodes(dati.sublist(8, 12)), 'WEBP');
      // Il blocco ANIM c'è solo nei WebP animati (non nelle posizioni ferme).
      final fermo = posizioniFerme.any((id) => animazioniEsercizi[id] == file);
      expect(String.fromCharCodes(dati).contains('ANIM'), !fermo, reason: file);
    }
  });

  test('lo squat a corpo libero ha la sua animazione', () {
    expect(
      animazioneDi('Bodyweight_Squat'),
      'assets/avatar/squat_muscoli.webp',
    );
  });

  test('nell\'app ci sono solo le immagini ferme e la pagina 3D', () {
    const kit = 'strumenti/avatar/';
    final attesi = {
      '${cartellaAvatar}3d/avatar3d.html': '3d/avatar3d.html',
      '${cartellaAvatar}3d/avatar3d.js': '3d/avatar3d.js',
      for (final a in avatarEsercizi.values) a.fermo: 'video/${a.chiave}.webp',
    };
    // Un video rimasto qui peserebbe nell'APK di tutti.
    final presenti = Directory(cartellaAvatar)
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => f.path.replaceAll('\\', '/'))
        .toSet();
    expect(presenti, attesi.keys.toSet());
    for (final MapEntry(:key, :value) in attesi.entries) {
      final dati = File(key).readAsBytesSync();
      expect(dati, File('$kit$value').readAsBytesSync(), reason: key);
      // Il primo fotogramma è fermo, non una WebP animata.
      if (key.endsWith('.webp')) {
        expect(latin1.decode(dati), isNot(contains('ANIM')), reason: key);
      }
    }
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- $cartellaAvatar\n'));
    expect(pubspec, contains('- ${cartellaAvatar}3d/\n'));
    expect(
      animazioniEsercizi.keys.toSet().intersection(avatarEsercizi.keys.toSet()),
      isEmpty,
    );
  });

  test('ogni animazione ha il suo pacchetto, uguale ai file del kit', () {
    const kit = 'strumenti/avatar';
    expect(pacchettiAnimazioni.keys.toSet(), {
      for (final a in avatarEsercizi.values) a.chiave,
    });
    for (final a in avatarEsercizi.values) {
      final parti = [
        for (final f in [
          'video/${a.chiave}.mp4',
          '3d/dati/${a.nome}.js',
          '3d/pelle/${a.pelle}.js',
        ])
          File('$kit/$f').readAsBytesSync(),
      ];
      final riga = '[${parti.map((p) => p.length).join(', ')}]\n';
      final impronta = sha256.convert([
        ...ascii.encode(riga),
        for (final p in parti) ...p,
      ]);
      // Se fallisce: python3 tool/pacchetti_animazioni.py
      expect(
        pacchettiAnimazioni[a.chiave]!.$1,
        impronta.toString(),
        reason: a.chiave,
      );
    }
  });

  test('i video sono H.264, partono subito e non pesano troppo', () {
    for (final a in avatarEsercizi.values) {
      final dati = File('strumenti/avatar/video/${a.chiave}.mp4')
          .readAsBytesSync();
      final testo = latin1.decode(dati);
      expect(testo.substring(4, 8), 'ftyp', reason: a.chiave);
      expect(testo, contains('avc1'), reason: a.chiave);
      // L'indice prima delle immagini: il video parte senza leggerlo tutto.
      expect(testo.indexOf('moov'), lessThan(testo.indexOf('mdat')));
      expect(dati.length, lessThan(1024 * 1024), reason: a.chiave);
    }
  });

  test('i muscoli colorati sono quelli della scheda', () {
    // I nomi del kit e quelli del catalogo; uno nuovo va aggiunto qui.
    const nomi = {
      'quadricipiti': 'quadriceps',
      'glutei': 'gluteal',
      'femorali': 'hamstring',
      'spalle': 'deltoids',
      'tricipiti': 'triceps',
      'bicipiti': 'biceps',
      'avambracci': 'forearm',
      'petto': 'chest',
      'addominali': 'abs',
      'obliqui': 'obliques',
      'dorsali': 'upper-back',
      'lombari': 'lower-back',
      'trapezi': 'trapezius',
      'adduttori': 'adductors',
      'polpacci': 'calves',
      'tibiali': 'tibialis',
      'collo': 'neck',
    };
    final esercizi = (jsonDecode(
      File('assets/esercizi.json').readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>();
    for (final MapEntry(:key, value: a) in avatarEsercizi.entries) {
      if (a.stile != 'muscoli') continue;
      final e = esercizi.firstWhere((x) => x['id'] == key);
      final righe = File('strumenti/avatar/esercizi/${a.nome}.txt')
          .readAsLinesSync();
      Set<String?> kit(String voce) => righe
          .firstWhere((r) => r.startsWith('$voce '), orElse: () => voce)
          .split(' ')
          .skip(1)
          .map((m) => nomi[m])
          .toSet();
      expect(kit('muscoli'), (e['muscoli'] as List).toSet(), reason: key);
      expect(
        kit('muscoli_secondari'),
        (e['muscoli_secondari'] as List).toSet(),
        reason: key,
      );
    }
  });

  test('ogni animazione rispetta il suo limite di peso', () {
    // 300 KB a corpo libero, 400 KB con attrezzi o macchine (più dettagli).
    final esercizi = (jsonDecode(
      File('assets/esercizi.json').readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>();
    for (final MapEntry(:key, :value) in animazioniEsercizi.entries) {
      final e = esercizi.firstWhere((x) => x['id'] == key);
      final conAttrezzi = (e['attrezzi'] as List).isNotEmpty;
      final byte = File('$cartellaAnimazioni$value').lengthSync();
      expect(
        byte,
        lessThanOrEqualTo((conAttrezzi ? 400 : 300) * 1024),
        reason: value,
      );
    }
  });

  test('ogni animazione è di un esercizio del catalogo', () {
    final ids = (jsonDecode(
      File('assets/esercizi.json').readAsStringSync(),
    ) as List).map((e) => e['id']).toSet();
    for (final id in animazioniEsercizi.keys) {
      expect(ids, contains(id));
    }
  });

  test('ogni animazione ha il video originale e la sua fonte', () {
    final fonti = File('docs/animazioni/FONTI.md').readAsStringSync();
    for (final file in animazioniEsercizi.values) {
      final nome = file.replaceAll('.webp', '');
      expect(
        // Le posizioni ferme possono venire solo dall'immagine di partenza.
        File('docs/animazioni/originali/$nome.mp4').existsSync() ||
            File('docs/animazioni/originali/${nome}_primo.jpg').existsSync(),
        isTrue,
        reason: file,
      );
      expect(fonti, contains('`$file`'), reason: file);
    }
  });

  test('pubspec registra la cartella delle animazioni', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('- $cartellaAnimazioni'),
    );
  });
}
