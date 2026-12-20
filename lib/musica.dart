import 'package:flutter/services.dart';

// La musica durante l'allenamento: apre Spotify (o l'app della musica del
// telefono) e manda play/pausa, avanti e indietro al lettore che sta
// suonando, come i tasti delle cuffie. Nessun account da collegare.

const _canale = MethodChannel('avidididadi/avvio');

enum TastoMusica { indietro, playPausa, avanti }

/// Apre Spotify o, se non c'è, l'app della musica. Falso se non c'è nessuna.
Future<bool> apriMusica() async {
  try {
    return await _canale.invokeMethod<bool>('apriMusica') ?? false;
  } catch (_) {
    return false;
  }
}

/// Come un tasto delle cuffie: vale per Spotify e per gli altri lettori.
Future<void> tastoMusica(TastoMusica t) async {
  try {
    await _canale.invokeMethod('tastoMusica', t.name);
  } catch (_) {}
}
