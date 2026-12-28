import 'dart:convert';
import 'dart:io';

import 'package:allenamenti_app/animazioni_esercizi.dart';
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

  test('le animazioni del kit hanno video e dati 3D, uguali al kit', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    const kit = 'strumenti/avatar/';
    void uguale(String asset, String originale) {
      expect(
        File(asset).readAsBytesSync(),
        File('$kit$originale').readAsBytesSync(),
        reason: asset,
      );
      // Senza la cartella in pubspec il file non entra nell'APK.
      expect(
        pubspec,
        contains('- ${asset.substring(0, asset.lastIndexOf('/') + 1)}\n'),
      );
    }

    uguale('${cartellaAvatar}3d/avatar3d.html', '3d/avatar3d.html');
    uguale('${cartellaAvatar}3d/avatar3d.js', '3d/avatar3d.js');
    for (final MapEntry(:key, value: a) in avatarEsercizi.entries) {
      expect(animazioniEsercizi.keys, isNot(contains(key)));
      uguale(a.video, 'video/${a.nome}_${a.stile}.mp4');
      uguale(a.fermo, 'video/${a.nome}_${a.stile}.webp');
      uguale(a.dati, '3d/dati/${a.nome}.js');
      uguale(a.pelle, a.pelle.replaceFirst(cartellaAvatar, ''));
    }
  });

  test('i video sono H.264, partono subito e non pesano troppo', () {
    final attesi = <String>{};
    for (final a in avatarEsercizi.values) {
      attesi.addAll([a.video, a.fermo]);
      final dati = File(a.video).readAsBytesSync();
      final testo = latin1.decode(dati);
      expect(testo.substring(4, 8), 'ftyp', reason: a.video);
      expect(testo, contains('avc1'), reason: a.video);
      // L'indice prima delle immagini: il video parte senza leggerlo tutto.
      expect(testo.indexOf('moov'), lessThan(testo.indexOf('mdat')));
      expect(dati.length, lessThan(1024 * 1024), reason: a.video);
      // Il primo fotogramma è fermo, non una WebP animata.
      final fermo = latin1.decode(File(a.fermo).readAsBytesSync());
      expect(fermo, isNot(contains('ANIM')), reason: a.fermo);
    }
    // Un file rimasto da prima peserebbe nell'APK senza servire a niente.
    final presenti = Directory(cartellaAvatar)
        .listSync()
        .whereType<File>()
        .map((f) => f.path.replaceAll('\\', '/'))
        .toSet();
    expect(presenti, attesi);
  });

  test('si girano in 3D tutti gli esercizi, senza file rimasti da prima', () {
    Set<String> file(String cartella) =>
        Directory('${cartellaAvatar}3d/$cartella')
            .listSync()
            .map((f) => f.path.replaceAll('\\', '/'))
            .toSet();
    final tutti = avatarEsercizi.values;
    expect(file('dati'), {for (final a in tutti) a.dati});
    expect(file('pelle'), {for (final a in tutti) a.pelle});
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
