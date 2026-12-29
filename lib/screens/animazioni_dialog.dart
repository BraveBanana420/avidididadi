import 'package:flutter/material.dart';

import '../avviso.dart';
import '../l10n/lingua.dart';
import '../scarica_animazioni.dart';

/// Dal Profilo: quante animazioni ci sono sul telefono, scaricarle tutte per
/// usarle senza rete, o toglierle per fare spazio.
Future<void> mostraAnimazioni(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _Animazioni());

/// "12,3 MB" con la virgola o il punto della lingua scelta.
String _mb(double byte) {
  final t = (byte / (1024 * 1024)).toStringAsFixed(1);
  return codiceLingua == 'en' ? t : t.replaceAll('.', ',');
}

class _Animazioni extends StatefulWidget {
  const _Animazioni();

  @override
  State<_Animazioni> createState() => _AnimazioniState();
}

class _AnimazioniState extends State<_Animazioni> {
  ({int pronte, int byte, int kbMancanti})? _stato;

  @override
  void initState() {
    super.initState();
    _leggi();
  }

  Future<void> _leggi() async {
    final s = await statoAnimazioni();
    if (mounted) setState(() => _stato = s);
  }

  Future<void> _scarica() async {
    final messaggi = ScaffoldMessenger.of(context);
    final esito = await scaricaTutte();
    final testo = switch (esito) {
      EsitoTutte.fatto => l10n.animazioniTutteScaricate,
      EsitoTutte.soloWifi => l10n.animazioniServeWifi,
      EsitoTutte.errore => l10n.animazioniErrore,
      EsitoTutte.annullato => null,
    };
    if (testo != null) messaggi.showSnackBar(avviso(content: Text(testo)));
    await _leggi();
  }

  Future<void> _cancella() async {
    await cancellaAnimazioni();
    await _leggi();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([scaricoTutte, soloWifi]),
    builder: (context, _) {
      final s = _stato;
      final avanti = scaricoTutte.value;
      return AlertDialog(
        title: Text(l10n.animazioniEserciziTitolo),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.animazioniSpiegazione),
              const SizedBox(height: 12),
              if (avanti != null) ...[
                LinearProgressIndicator(value: avanti.$1 / avanti.$2),
                const SizedBox(height: 8),
                Text(l10n.animazioniAvanzamento(avanti.$1, avanti.$2)),
              ] else if (s != null)
                Text(l10n.animazioniSulTelefono(s.pronte, _mb(s.byte + 0.0))),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.animazioniSoloWifi),
                value: soloWifi.value,
                onChanged: avanti == null ? impostaSoloWifi : null,
              ),
              if (avanti != null)
                OutlinedButton(
                  onPressed: fermaScarico,
                  child: Text(l10n.annulla),
                )
              else if (s != null) ...[
                if (s.kbMancanti > 0)
                  FilledButton.icon(
                    onPressed: _scarica,
                    icon: const Icon(Icons.download_rounded),
                    label: Text(
                      l10n.animazioniScaricaTutte(_mb(s.kbMancanti * 1024)),
                    ),
                  ),
                if (s.pronte > 0) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _cancella,
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: Text(l10n.animazioniCancella),
                  ),
                ],
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.chiudi),
          ),
        ],
      );
    },
  );
}
