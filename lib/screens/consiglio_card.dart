import 'package:flutter/material.dart';

import '../app_state.dart';
import '../avviso.dart';
import '../consigli.dart';
import '../l10n/lingua.dart';
import '../l10n/vocabolario.dart';
import '../models.dart';
import '../pulse.dart';
import 'attrezzatura_screen.dart';

/// In Oggi: il consiglio del giorno, con cosa fare e perché. Si spegne dal
/// Profilo e si nasconde fino a domani con la ×; niente se non c'è nulla.
class ConsiglioDelGiorno extends StatelessWidget {
  final AppState state;
  const ConsiglioDelGiorno({super.key, required this.state});

  static const _icone = {
    TipoConsiglio.recupero: Icons.favorite_rounded,
    TipoConsiglio.carico: Icons.trending_up_rounded,
    TipoConsiglio.riposo: Icons.hotel_rounded,
    TipoConsiglio.reintegro: Icons.restaurant_rounded,
    TipoConsiglio.bere: Icons.water_drop_rounded,
    TipoConsiglio.ripresa: Icons.replay_rounded,
    TipoConsiglio.sposta: Icons.event_repeat_rounded,
    TipoConsiglio.attrezzo: Icons.fitness_center_rounded,
  };

  Future<void> _sposta(BuildContext context, Spostamento s) async {
    final messenger = ScaffoldMessenger.of(context);
    await state.spostaAllenamento(s);
    messenger.showSnackBar(
      avviso(
        content: Text(l10n.cnsSpostaFatto(mostra(s.sport), giornoInFrase(s.a))),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final consigli = state.consigliOggi;
    if (consigli.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return SuperficiePulse(
      margine: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_rounded, size: 20, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.cnsTitolo,
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                tooltip: l10n.cnsChiudi,
                onPressed: state.chiudiConsigli,
              ),
            ],
          ),
          for (final c in consigli)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 4, 12, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconaQuadrata(_icone[c.tipo]!),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.cosa,
                          style: t.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.cnsPerche(c.perche),
                          style: t.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        if (c.sposta case final s?)
                          TextButton.icon(
                            onPressed: () => _sposta(context, s),
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: Text(l10n.cnsSpostaTasto),
                          ),
                        if (c.tipo == TipoConsiglio.attrezzo)
                          TextButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    AttrezzaturaScreen(state: state),
                              ),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text(l10n.cnsAttrezzoTasto),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
