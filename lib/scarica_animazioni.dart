import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'animazioni_esercizi.dart';
import 'catalogo_nuovo.dart';
import 'config.dart';
import 'rete.dart';
import 'storage.dart';

// Video e viste 3D degli esercizi non sono nell'app: si scaricano da GitHub
// (release "animazioni", pubblicata da animazioni.yml) la prima volta che
// servono e restano nella cartella privata. Nell'app ci sono solo le immagini
// ferme, così è leggera e si usa anche senza rete.

const _canale = MethodChannel('avidididadi/avvio');

/// Da dove si scaricano i pacchetti e il catalogo. Si cambia solo nei test.
String baseAnimazioni = '$urlRepository/releases/download/animazioni/';

/// Un pacchetto pesa circa mezzo MB, e aperto meno del doppio: più di così non
/// è nostro.
const _maxPacchetto = 4 * 1024 * 1024;
const _maxContenuto = 8 * 1024 * 1024;

/// Quanti giorni di allenamenti si preparano in anticipo.
const giorniInAnticipo = 7;

/// Se scaricare in anticipo solo con il Wi-Fi (o un'altra rete senza limiti).
/// L'esercizio che si sta guardando si scarica sempre. Salvato in
/// animazioni.txt.
final soloWifi = ValueNotifier<bool>(true);

/// Quante animazioni sono state scaricate e quante ne restano, mentre si
/// scaricano tutte dal Profilo. Null se non sta succedendo.
final scaricoTutte = ValueNotifier<(int, int)?>(null);

/// Cambia quando si cancellano le animazioni: chi le mostra lo deve sapere.
final animazioniCancellate = ValueNotifier<int>(0);

/// I file di un'animazione scaricata.
class AnimazioneScaricata {
  final String cartella;
  final AvatarEsercizio avatar;
  const AnimazioneScaricata(this.cartella, this.avatar);

  File get video => File('$cartella/video/${avatar.chiave}.mp4');

  /// La pagina della vista 3D, accanto ai suoi dati.
  String get pagina3d => '$cartella/avatar3d.html';
}

/// Il nome del pacchetto su GitHub: con l'impronta, quindi non cambia mai.
String nomePacchetto(String chiave, String impronta) =>
    '$chiave-${impronta.substring(0, 12)}.bin';

/// Il contenuto di un gzip, o null se non è quello con questa [impronta].
Uint8List? apriGzip(Uint8List pacchetto, String impronta) {
  try {
    final aperto = BytesBuilder(copy: false);
    final uscita = ByteConversionSink.withCallback((_) {});
    final gz = gzip.decoder.startChunkedConversion(_Conta(aperto, uscita));
    // A pezzi: un file fatto apposta non riempie la memoria.
    for (var i = 0; i < pacchetto.length; i += 65536) {
      final fine = i + 65536 < pacchetto.length ? i + 65536 : pacchetto.length;
      gz.add(Uint8List.sublistView(pacchetto, i, fine));
    }
    gz.close();
    final dati = aperto.takeBytes();
    return sha256.convert(dati).toString() == impronta ? dati : null;
  } catch (_) {
    return null;
  }
}

/// Le tre parti di un pacchetto (video, dati 3D, colori 3D), o null se non è
/// quello con questa [impronta].
List<Uint8List>? apriPacchetto(Uint8List pacchetto, String impronta) {
  final dati = apriGzip(pacchetto, impronta);
  if (dati == null) return null;
  try {
    final riga = dati.indexOf(10);
    final lunghezze = (jsonDecode(utf8.decode(dati.sublist(0, riga))) as List)
        .cast<int>();
    if (lunghezze.length != 3) return null;
    var da = riga + 1;
    return [
      for (final l in lunghezze) Uint8List.sublistView(dati, da, da += l),
    ];
  } catch (_) {
    return null;
  }
}

/// Raccoglie i pezzi aperti e si ferma se sono troppi.
class _Conta extends ByteConversionSink {
  final BytesBuilder dati;
  final ByteConversionSink fine;
  _Conta(this.dati, this.fine);

  @override
  void add(List<int> pezzo) {
    if (dati.length + pezzo.length > _maxContenuto) {
      throw const FormatException('troppo grande');
    }
    dati.add(pezzo);
  }

  @override
  void close() => fine.close();
}

Future<String> _cartella() async => '${await Storage.cartella()}/animazioni';

/// Scritto per ultimo, con l'impronta: se c'è, l'animazione è completa ed è
/// quella di questa versione dell'app.
File _segno(String cartella, String chiave) =>
    File('$cartella/fatte/$chiave.txt');

Future<bool> _presente(String cartella, String chiave) async {
  try {
    return await _segno(cartella, chiave).readAsString() ==
        pacchettiAnimazioni[chiave]?.$1;
  } catch (_) {
    return false;
  }
}

/// L'animazione di [a] se è già sul telefono, senza scaricare.
Future<AnimazioneScaricata?> animazionePronta(AvatarEsercizio a) async {
  try {
    final d = await _cartella();
    if (!await _presente(d, a.chiave)) return null;
    await _pagina(d);
    return AnimazioneScaricata(d, a);
  } catch (_) {
    return null;
  }
}

/// L'animazione di [a] di una versione precedente dell'app, se quella nuova
/// non si riesce a scaricare: meglio di un'immagine ferma.
Future<AnimazioneScaricata?> animazioneVecchia(AvatarEsercizio a) async {
  try {
    final d = await _cartella();
    if (!await _segno(d, a.chiave).exists()) return null;
    await _pagina(d);
    return AnimazioneScaricata(d, a);
  } catch (_) {
    return null;
  }
}

final _inCorso = <String, Future<AnimazioneScaricata?>>{};

/// L'animazione di [a], scaricata se manca. Null se non si riesce (di solito
/// perché non c'è rete).
Future<AnimazioneScaricata?> scaricaAnimazione(AvatarEsercizio a) =>
    _inCorso[a.chiave] ??= _scarica(a).whenComplete(() {
      _inCorso.remove(a.chiave);
    });

Future<AnimazioneScaricata?> _scarica(AvatarEsercizio a) async {
  final gia = await animazionePronta(a);
  final impronta = pacchettiAnimazioni[a.chiave]?.$1;
  if (gia != null || impronta == null) return gia;
  final giro = animazioniCancellate.value;
  final dati = await scaricaLimitato(
    Uri.parse('$baseAnimazioni${nomePacchetto(a.chiave, impronta)}'),
    maxByte: _maxPacchetto,
    tempo: const Duration(seconds: 60),
  );
  if (dati == null) return null;
  // Fuori dal filo principale: l'interfaccia non deve scattare.
  final parti = await _apriAParte(dati, impronta);
  // Cancellate intanto dal Profilo: non si rimettono.
  if (parti == null || giro != animazioniCancellate.value) return null;
  try {
    final d = await _cartella();
    final segno = _segno(d, a.chiave);
    if (await segno.exists()) await segno.delete();
    final file = [
      AnimazioneScaricata(d, a).video,
      File('$d/dati/${a.nome}.js'),
      File('$d/pelle/${a.pelle}.js'),
    ];
    for (final (i, f) in file.indexed) {
      await scriviFile(f, parti[i]);
    }
    await _pagina(d);
    await scriviFile(segno, utf8.encode(impronta));
    return AnimazioneScaricata(d, a);
  } catch (_) {
    return null; // di solito memoria piena
  }
}

Future<List<Uint8List>?> _apriAParte(Uint8List dati, String impronta) =>
    Isolate.run(() => apriPacchetto(dati, impronta));

/// Prima su un file temporaneo: se l'app si chiude non resta un file a metà.
Future<void> scriviFile(File f, List<int> dati) async {
  await f.parent.create(recursive: true);
  final tmp = File('${f.path}.tmp');
  await tmp.writeAsBytes(dati, flush: true);
  await tmp.rename(f.path);
}

Future<void>? _paginaCopiata;

/// La pagina della vista 3D va accanto ai dati, perché li carica da lì. Si
/// ricopia a ogni avvio dell'app: dopo un aggiornamento può essere cambiata.
Future<void> _pagina(String cartella) => _paginaCopiata ??= () async {
  try {
    for (final n in ['avatar3d.js', 'avatar3d.html']) {
      final dati = await rootBundle.load('${cartellaAvatar}3d/$n');
      await scriviFile(File('$cartella/$n'), Uint8List.sublistView(dati));
    }
  } catch (_) {
    _paginaCopiata = null;
    rethrow;
  }
}();

/// Se la rete di adesso è a consumo (dati mobili). Nel dubbio sì.
Future<bool> reteAConsumo() async {
  try {
    return await _canale.invokeMethod<bool>('reteAConsumo') ?? true;
  } catch (_) {
    return true;
  }
}

/// Le animazioni degli esercizi [id], senza doppioni.
Set<AvatarEsercizio> _di(Iterable<String> id) => {
  for (final x in id) ?avatarEsercizi[x],
};

/// Scarica in anticipo le animazioni degli esercizi [id], una alla volta. Con
/// [subito] (l'allenamento sta per cominciare) anche con i dati mobili. Al
/// primo errore smette: senza rete non serve insistere.
Future<void> preparaAnimazioni(
  Iterable<String> id, {
  bool subito = false,
}) async {
  final mancano = [
    for (final a in _di(id))
      if (await animazionePronta(a) == null) a,
  ];
  if (mancano.isEmpty) return;
  if (!subito && soloWifi.value && await reteAConsumo()) return;
  for (final a in mancano) {
    if (await scaricaAnimazione(a) == null) return;
  }
}

/// Com'è andato lo scarico di tutte le animazioni.
enum EsitoTutte { fatto, soloWifi, errore, annullato }

bool _ferma = false;

/// Ferma [scaricaTutte] dopo le animazioni già cominciate.
void fermaScarico() => _ferma = true;

/// Scarica tutte le animazioni che mancano, tre alla volta. L'avanzamento è in
/// [scaricoTutte]; quelle già scaricate restano anche se ci si ferma.
Future<EsitoTutte> scaricaTutte() async {
  if (scaricoTutte.value != null) return EsitoTutte.annullato;
  _ferma = false;
  final tutte = _di(avatarEsercizi.keys).toList();
  scaricoTutte.value = (0, tutte.length);
  try {
    if (soloWifi.value && await reteAConsumo()) return EsitoTutte.soloWifi;
    var fatte = 0, prossima = 0;
    var errore = false;
    Future<void> lavora() async {
      while (!_ferma && !errore && prossima < tutte.length) {
        final a = tutte[prossima++];
        if (await scaricaAnimazione(a) == null) {
          errore = true;
        } else {
          scaricoTutte.value = (++fatte, tutte.length);
        }
      }
    }

    await Future.wait([lavora(), lavora(), lavora()]);
    if (_ferma) return EsitoTutte.annullato;
    return errore ? EsitoTutte.errore : EsitoTutte.fatto;
  } finally {
    scaricoTutte.value = null;
  }
}

/// Quante animazioni ci sono sul telefono, quanti byte occupano e quanti KB
/// mancano da scaricare.
Future<({int pronte, int byte, int kbMancanti})> statoAnimazioni() async {
  var pronte = 0, byte = 0, kb = 0;
  try {
    final d = await _cartella();
    for (final MapEntry(:key, :value) in pacchettiAnimazioni.entries) {
      if (await _presente(d, key)) {
        pronte++;
      } else {
        kb += value.$2;
      }
    }
    if (await Directory(d).exists()) {
      await for (final f in Directory(d).list(recursive: true)) {
        if (f is File) byte += await f.length();
      }
    }
  } catch (_) {
    // una cartella che cambia mentre la si legge: il conto è solo indicativo
  }
  return (pronte: pronte, byte: byte, kbMancanti: kb);
}

/// Toglie tutte le animazioni dal telefono. Tornano quando servono.
Future<void> cancellaAnimazioni() async {
  fermaScarico();
  animazioniCancellate.value++;
  final d = Directory(await _cartella());
  if (await d.exists()) await d.delete(recursive: true);
  _paginaCopiata = null;
}

/// Toglie i file delle animazioni che questa versione dell'app non usa più.
Future<void> pulisciAnimazioni() async {
  try {
    final d = await _cartella();
    if (!await Directory(d).exists()) return;
    final avatar = avatarEsercizi.values;
    final buoni = {
      for (final a in avatar) ...{
        'video/${a.chiave}.mp4',
        'dati/${a.nome}.js',
        'pelle/${a.pelle}.js',
        'fatte/${a.chiave}.txt',
      },
    };
    for (final c in ['video', 'dati', 'pelle', 'fatte']) {
      final sotto = Directory('$d/$c');
      if (!await sotto.exists()) continue;
      for (final f in sotto.listSync().whereType<File>()) {
        final nome = '$c/${f.uri.pathSegments.last}';
        if (!buoni.contains(nome)) await f.delete();
      }
    }
  } catch (_) {
    // ci riprova al prossimo avvio
  }
}

/// Legge animazioni.txt all'avvio.
Future<void> caricaSoloWifi() async {
  try {
    soloWifi.value = await Storage.leggiTesto('animazioni.txt') != 'tutte';
  } catch (_) {
    // illeggibile: resta solo Wi-Fi
  }
}

/// Sceglie se scaricare in anticipo solo con il Wi-Fi.
Future<void> impostaSoloWifi(bool solo) async {
  soloWifi.value = solo;
  await Storage.scriviTesto('animazioni.txt', solo ? 'wifi' : 'tutte');
}

/// Solo per i test: come se l'app fosse appena partita.
@visibleForTesting
void azzeraAnimazioni() {
  _paginaCopiata = null;
  _inCorso.clear();
}
