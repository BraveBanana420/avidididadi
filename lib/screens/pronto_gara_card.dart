import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../pronto_gara.dart';
import '../pulse.dart';
import '../riepilogo_condiviso.dart';
import '../widgets.dart';
import '../l10n/lingua.dart';
import '../l10n/vocabolario.dart';
import 'obiettivo_screen.dart';

String _dataBreve(DateTime d) => '${two(d.day)}/${two(d.month)}/${d.year}';

/// Quanto sei pronto per la gara obiettivo. [compatta] in Progressi (un
/// tocco apre l'obiettivo), completa nella pagina dell'obiettivo. Senza
/// obiettivo, in Progressi, un invito a sceglierne uno.
class ProntoGaraCard extends StatelessWidget {
  final AppState state;
  final bool compatta;
  const ProntoGaraCard({super.key, required this.state, this.compatta = false});

  void _apriObiettivo(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => ObiettivoScreen(state: state)),
  );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final o = state.profilo.obiettivoGara;
    final p = state.prontoGara;
    if (o == null || p == null) {
      if (!compatta) return const SizedBox.shrink();
      return RigaPulse(
        segno: const IconaQuadrata(Icons.flag_rounded),
        titolo: l10n.pgInvitoTitolo,
        sottotitolo: l10n.pgInvitoSotto,
        onTap: () => _apriObiettivo(context),
      );
    }
    final oggi = soloData(DateTime.now());
    final perc = (p.quota * 100).round();
    final previsto = p.previsto.totale;
    final secondario = t.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final andamento = switch (p.andamento) {
      Andamento.avanti => l10n.pgAvanti,
      Andamento.inLinea => l10n.pgInLinea((p.attesa * 100).round()),
      Andamento.indietro => l10n.pgIndietro((p.attesa * 100).round()),
    };
    return SuperficiePulse(
      margine: EdgeInsets.only(top: compatta ? 16 : 0, bottom: 16),
      onTap: compatta ? () => _apriObiettivo(context) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconaQuadrata(Icons.flag_rounded, evidenza: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.pgTitolo,
                      style: t.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      l10n.pgGara(
                        o.nome,
                        _dataBreve(o.data),
                        o.settimaneMancanti(oggi),
                      ),
                      style: secondario,
                    ),
                  ],
                ),
              ),
              Text(
                '$perc%',
                style: t.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _BarraConAttesa(quota: p.quota, attesa: p.attesa),
          const SizedBox(height: 8),
          Text(andamento, style: t.bodyMedium),
          if (previsto != null) ...[
            const SizedBox(height: 8),
            Text(
              o.tempoMin > 0
                  ? l10n.pgPrevistoObiettivo(
                      fmtTempoGara(previsto),
                      fmtTempoGara(o.tempoMin * 60),
                    )
                  : l10n.pgPrevisto(fmtTempoGara(previsto)),
              style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
          if (!compatta) ...[
            const SizedBox(height: 16),
            for (final v in p.voci) _RigaVoce(v),
            const SizedBox(height: 4),
            if (p.previsto.frazioni.isNotEmpty) ...[
              if (previsto == null)
                Text(l10n.pgPrevistoParziale, style: t.bodyMedium),
              if (p.previsto.frazioni.length > 1 || previsto == null)
                Text(
                  [
                    for (final e in p.previsto.frazioni.entries)
                      '${mostra(e.key)} ${fmtTempoGara(e.value)}',
                  ].join(' · '),
                  style: t.bodyMedium,
                ),
              const SizedBox(height: 4),
              Text(l10n.pgPrevistoNota, style: secondario),
            ] else
              Text(l10n.pgPrevistoNessuno, style: secondario),
            if (p.previste > 0) ...[
              const SizedBox(height: 12),
              Text(l10n.pgCostanza(p.fatte, p.previste), style: t.bodyMedium),
              Text(l10n.pgCostanzaNota, style: secondario),
            ],
            const SizedBox(height: 12),
            Text(l10n.pgComeSiCalcola, style: secondario),
          ],
        ],
      ),
    );
  }
}

/// La barra della prontezza con una tacca dove conviene essere oggi.
class _BarraConAttesa extends StatelessWidget {
  final double quota;
  final double attesa;
  const _BarraConAttesa({required this.quota, required this.attesa});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 16,
      child: LayoutBuilder(
        builder: (context, c) => Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerLeft,
          children: [
            BarraAvanzamento(quota, altezza: 10),
            Positioned(
              left: (c.maxWidth * attesa - 1.5).clamp(0, c.maxWidth - 3),
              top: 0,
              bottom: 0,
              child: Container(
                width: 3,
                decoration: BoxDecoration(
                  color: scheme.onSurface,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un indicatore: "Nuotata più lunga · 1,2 km di 1,5 km", con la sua barra.
class _RigaVoce extends StatelessWidget {
  final VoceGara v;
  const _RigaVoce(this.v);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final colore = coloreSport(v.sport);
    final nome = v.tipo == TipoVoceGara.volume
        ? l10n.pgVolume(mostra(v.sport))
        : l10n.pgLungo(mostra(v.sport));
    final fatto = fmtDistanza(v.sport, v.fatto);
    final serve = fmtDistanza(v.sport, v.serve);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PallinoPulse(colore),
              const SizedBox(width: 8),
              Expanded(child: Text(nome, style: t.bodyMedium)),
              Text(
                v.tipo == TipoVoceGara.volume
                    ? l10n.pgDiSettimana(fatto, serve)
                    : l10n.pgDi(fatto, serve),
                style: t.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: v.quota,
              minHeight: 6,
              color: colore,
              backgroundColor: scheme.surfaceContainerHigh,
            ),
          ),
        ],
      ),
    );
  }
}
