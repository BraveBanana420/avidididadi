import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Scambio di testo con le altre app tramite la condivisione di Android:
/// verso l'app dell'assistente e, solo se collegato, la risposta indietro.
class Condivisione {
  static const _canale = MethodChannel('avidididadi/avvio');

  /// Apre il menu "Condividi" di Android con il testo.
  static Future<void> condividi(String testo, String titolo) async {
    try {
      await _canale.invokeMethod('condividi', {
        'testo': testo,
        'titolo': titolo,
      });
    } on MissingPluginException {
      // fuori da Android: niente menu
    }
  }

  /// Apre il menu "Condividi" con un file di cache/condivisi (un'immagine PNG,
  /// se non si dice un altro [tipo]) e, se c'è, un testo di accompagnamento.
  static Future<void> condividiImmagine(
    String percorso, {
    String testo = '',
    String tipo = 'image/png',
    required String titolo,
  }) async {
    try {
      await _canale.invokeMethod('condividiImmagine', {
        'percorso': percorso,
        'tipo': tipo,
        'testo': testo,
        'titolo': titolo,
      });
    } on MissingPluginException {
      // fuori da Android: niente menu
    }
  }

  /// Apre il menu "Condividi" con un file CSV di nome [nome].
  static Future<void> condividiCsv(
    String csv,
    String nome, {
    required String testo,
    required String titolo,
  }) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/condivisi');
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    final f = File('${dir.path}/$nome');
    await f.writeAsString(csv, flush: true);
    await condividiImmagine(
      f.path,
      testo: testo,
      tipo: 'text/csv',
      titolo: titolo,
    );
  }

  /// Il file di una scheda aperto da un'altra app (una volta sola).
  static Future<String?> schedaRicevuta() async {
    try {
      return await _canale.invokeMethod<String>('schedaCondivisa');
    } on MissingPluginException {
      return null;
    }
  }

  /// Accende o spegne Avidididadi tra le app a cui condividere un testo.
  static Future<void> ricevi(bool attiva) async {
    try {
      await _canale.invokeMethod('ricezioneAgente', attiva);
    } on MissingPluginException {
      // fuori da Android
    }
  }

  /// Testo condiviso con cui è stata aperta l'app (una volta sola).
  static Future<String?> testoAllAvvio() async {
    try {
      return await _canale.invokeMethod<String>('testoCondiviso');
    } on MissingPluginException {
      return null;
    }
  }
}
