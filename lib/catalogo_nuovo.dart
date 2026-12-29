import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'aggiornamento.dart';
import 'animazioni_esercizi.dart';
import 'animazioni_pacchetti.dart';
import 'rete.dart';
import 'scarica_animazioni.dart';
import 'storage.dart';

// Il catalogo degli esercizi si espande senza aggiornare l'app: al massimo una
// volta al giorno si chiede a GitHub (release "animazioni") se ce n'è uno più
// nuovo di quello compreso nell'app. Dentro ci sono i testi degli esercizi e
// l'elenco delle animazioni; lo prepara tool/pacchetti_animazioni.py e lo
// pubblica animazioni.yml, solo da main.

/// Il formato che questa versione dell'app sa leggere. Se un giorno cambia, i
/// file avranno un altro nome e le versioni vecchie non li vedranno.
const formatoCatalogo = 1;

/// Oggi pesa circa 100 KB, e aperto mezzo MB.
const _maxCatalogo = 2 * 1024 * 1024;
const _maxFermo = 200 * 1024;

/// Un catalogo scaricato: vince su quello compreso nell'app.
class CatalogoNuovo {
  final int numero;
  final List<Map<String, dynamic>> esercizi;
  final Map<String, AvatarEsercizio> avatar;

  /// Impronta e peso in KB di ogni pacchetto, come [pacchettiNellApp].
  final Map<String, (String, int)> pacchetti;

  /// Impronta dell'immagine ferma di ogni animazione.
  final Map<String, String> fermi;

  /// Gli esercizi a tempo, da aggiungere a quelli che l'app conosce.
  final Set<String> tenute;

  /// Dove stanno le immagini ferme scaricate.
  final String cartella;

  const CatalogoNuovo({
    required this.numero,
    required this.esercizi,
    required this.avatar,
    required this.pacchetti,
    required this.fermi,
    required this.tenute,
    required this.cartella,
  });

  /// Il catalogo da [testo], o null se c'è qualcosa che non torna: meglio
  /// quello compreso nell'app. I nomi finiscono in percorsi di file e nella
  /// pagina 3D, quindi si accettano solo lettere, numeri e trattini bassi.
  static CatalogoNuovo? da(String testo, String cartella) {
    try {
      final j = jsonDecode(testo) as Map<String, dynamic>;
      if (j['formato'] != formatoCatalogo) return null;
      final nome = RegExp(r'^[a-z0-9_]+$');
      final impronta = RegExp(r'^[0-9a-f]{64}$');
      final pacchetti = <String, (String, int)>{};
      final fermi = <String, String>{};
      for (final MapEntry(:key, :value) in (j['animazioni'] as Map).entries) {
        final [String i, int kb, String fermo] = value as List;
        if (!nome.hasMatch(key as String) ||
            !impronta.hasMatch(i) ||
            !impronta.hasMatch(fermo)) {
          return null;
        }
        pacchetti[key] = (i, kb);
        fermi[key] = fermo;
      }
      final avatar = <String, AvatarEsercizio>{};
      for (final MapEntry(:key, :value) in (j['avatar'] as Map).entries) {
        final [String n, String stile] = value as List;
        final a = AvatarEsercizio(n, stile);
        if (!nome.hasMatch(n) ||
            !nome.hasMatch(stile) ||
            !pacchetti.containsKey(a.chiave)) {
          return null;
        }
        avatar[key as String] = a;
      }
      return CatalogoNuovo(
        numero: j['numero'] as int,
        esercizi: (j['esercizi'] as List).cast<Map<String, dynamic>>().toList(),
        avatar: avatar,
        pacchetti: pacchetti,
        fermi: fermi,
        tenute: (j['tenute'] as List).cast<String>().toSet(),
        cartella: cartella,
      );
    } catch (_) {
      return null;
    }
  }

  /// L'immagine ferma di [chiave], se non è quella compresa nell'app.
  String? fermo(String chiave) {
    final i = fermi[chiave];
    if (i == null || pacchetti[chiave]?.$1 == pacchettiNellApp[chiave]?.$1) {
      return null;
    }
    return '$cartella/fermi/${nomeFermo(chiave, i)}';
  }
}

/// Il nome di un'immagine ferma su GitHub e sul telefono.
String nomeFermo(String chiave, String impronta) =>
    '$chiave-${impronta.substring(0, 12)}.webp';

/// Il catalogo scaricato in uso, null se vale quello compreso nell'app.
CatalogoNuovo? catalogoNuovo;

/// Le animazioni che valgono adesso.
Map<String, (String, int)> get pacchettiAnimazioni {
  final n = catalogoNuovo;
  return n == null ? pacchettiNellApp : {...pacchettiNellApp, ...n.pacchetti};
}

/// Numero e impronta da `12 <sha256>`, o null.
(int, String)? leggiNumeroCatalogo(String testo) {
  final m = RegExp(r'^(\d{1,9}) ([0-9a-f]{64})\s*$').firstMatch(testo);
  return m == null ? null : (int.parse(m[1]!), m[2]!);
}

Future<String> _cartella() async => '${await Storage.cartella()}/catalogo';

/// All'avvio: rimette in uso il catalogo scaricato, se è ancora più nuovo di
/// quello compreso nell'app (dopo un aggiornamento può non esserlo più).
Future<void> caricaCatalogoNuovo() async {
  catalogoNuovo = null;
  try {
    final d = await _cartella();
    final f = File('$d/catalogo.json');
    if (!await f.exists()) return;
    final c = CatalogoNuovo.da(await f.readAsString(), d);
    if (c == null || c.numero <= numeroCatalogo) {
      await Directory(d).delete(recursive: true);
    } else {
      catalogoNuovo = c;
    }
  } catch (_) {
    // illeggibile: resta quello compreso nell'app
  }
}

/// Se c'è un catalogo più nuovo lo scarica, con le immagini ferme che
/// mancano, e lo mette in uso. Vero se è cambiato. Al massimo una volta al
/// giorno, solo se la ricerca degli aggiornamenti è accesa e, come per gli
/// altri scarichi in anticipo, solo con il Wi-Fi se così è scelto.
Future<bool> aggiornaCatalogo({DateTime? adesso}) async {
  if (!aggiornamentiAttivi.value) return false;
  final ora = adesso ?? DateTime.now();
  try {
    final d = await _cartella();
    final segno = File('$d/controllo.txt');
    if (await segno.exists() &&
        !daControllare(DateTime.tryParse(await segno.readAsString()), ora)) {
      return false;
    }
    if (soloWifi.value && await reteAConsumo()) return false;
    final riga = await scaricaLimitato(
      Uri.parse('${baseAnimazioni}catalogo-$formatoCatalogo.txt'),
      maxByte: 1024,
    );
    final trovato = riga == null
        ? null
        : leggiNumeroCatalogo(utf8.decode(riga));
    if (trovato == null) return false;
    final (numero, impronta) = trovato;
    CatalogoNuovo? nuovo;
    if (numero > (catalogoNuovo?.numero ?? numeroCatalogo)) {
      nuovo = await _scarica(d, numero, impronta);
      if (nuovo == null) return false; // si riprova alla prossima apertura
      catalogoNuovo = nuovo;
      await _togliFermiVecchi(nuovo);
    }
    await segno.parent.create(recursive: true);
    await segno.writeAsString(ora.toIso8601String());
    return nuovo != null;
  } catch (_) {
    return false;
  }
}

Future<CatalogoNuovo?> _scarica(String d, int numero, String impronta) async {
  final dati = await scaricaLimitato(
    Uri.parse(
      '${baseAnimazioni}catalogo-$formatoCatalogo-'
      '${impronta.substring(0, 12)}.bin',
    ),
    maxByte: _maxCatalogo,
    tempo: const Duration(seconds: 60),
  );
  if (dati == null) return null;
  // Fuori dal filo principale: l'interfaccia non deve scattare.
  final testo = await _apriAParte(dati, impronta);
  final c = testo == null ? null : CatalogoNuovo.da(testo, d);
  if (c == null || c.numero != numero) return null;
  // Prima le immagini: un catalogo in uso le ha già tutte.
  for (final MapEntry(key: chiave, value: i) in c.fermi.entries) {
    final percorso = c.fermo(chiave);
    if (percorso == null || await File(percorso).exists()) continue;
    final immagine = await scaricaLimitato(
      Uri.parse('$baseAnimazioni${nomeFermo(chiave, i)}'),
      maxByte: _maxFermo,
    );
    if (immagine == null || sha256.convert(immagine).toString() != i) {
      return null;
    }
    await scriviFile(File(percorso), immagine);
  }
  await scriviFile(File('$d/catalogo.json'), utf8.encode(testo!));
  return c;
}

Future<String?> _apriAParte(Uint8List dati, String impronta) => Isolate.run(() {
  final aperti = apriGzip(dati, impronta);
  return aperti == null ? null : utf8.decode(aperti);
});

Future<void> _togliFermiVecchi(CatalogoNuovo c) async {
  final cartella = Directory('${c.cartella}/fermi');
  if (!await cartella.exists()) return;
  final buoni = {for (final k in c.fermi.keys) c.fermo(k)?.split('/').last};
  for (final f in cartella.listSync().whereType<File>()) {
    if (!buoni.contains(f.uri.pathSegments.last)) await f.delete();
  }
}
