import 'package:flutter/material.dart';

import '../l10n/lingua.dart';
import '../pulse.dart';
import '../tema.dart';

/// La seduta da fare, in grande e sfumata: un solo pulsante, Inizia. La stessa
/// per le sedute del piano e per i circuiti.
class SchedaHero extends StatelessWidget {
  final IconData icona; // grande e trasparente, come decorazione

  /// Quando: "Oggi · mattina". Vuota se il giorno è già scritto sopra e il
  /// momento non c'è: allora la riga non si mostra.
  final String etichetta;
  final String titolo;
  final String sottotitolo;
  final String? spiegazione;

  /// Null se non c'è niente da far partire: il pulsante apre i dettagli.
  final VoidCallback? onInizia;
  final VoidCallback onDettagli;
  const SchedaHero({
    super.key,
    required this.icona,
    required this.etichetta,
    required this.titolo,
    required this.sottotitolo,
    this.spiegazione,
    required this.onInizia,
    required this.onDettagli,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = Pulse.di(context);
    final ink = p.suPrimario;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: p.hero,
        borderRadius: BorderRadius.circular(32),
        boxShadow: p.ombraHero,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: Stack(
          children: [
            Positioned(
              right: -36,
              top: -30,
              child: Icon(icona, size: 190, color: ink.withValues(alpha: 0.10)),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (etichetta.isNotEmpty) ...[
                    Text(
                      maiuscole(etichetta),
                      style: TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  // Il nome di un circuito lo scrive l'utente: può essere lungo.
                  Text(
                    titolo,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: t.displaySmall?.copyWith(color: ink, height: 1),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    sottotitolo,
                    style: TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  if (spiegazione case final testo?) ...[
                    const SizedBox(height: 12),
                    Text(
                      testo,
                      style: TextStyle(color: ink, fontSize: 14, height: 1.4),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: PulsantePrincipale(
                          testo: onInizia == null
                              ? l10n.vediAllenamento
                              : l10n.inizia2,
                          icona: onInizia == null
                              ? Icons.chevron_right_rounded
                              : Icons.play_arrow_rounded,
                          gradiente: LinearGradient(colors: [ink, ink]),
                          colore: Colors.white,
                          onPressed: onInizia ?? onDettagli,
                        ),
                      ),
                      if (onInizia != null) ...[
                        const SizedBox(width: 10),
                        Tooltip(
                          message: l10n.primaGuardaEsercizi,
                          child: Material(
                            type: MaterialType.transparency,
                            shape: CircleBorder(
                              side: BorderSide(color: ink, width: 2),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: onDettagli,
                              child: SizedBox(
                                width: 60,
                                height: 60,
                                child: Icon(
                                  Icons.format_list_bulleted_rounded,
                                  color: ink,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
