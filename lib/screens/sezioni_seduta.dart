import 'package:flutter/material.dart';

import '../animazioni_esercizi.dart';
import '../app_state.dart';
import '../circuito.dart';
import '../esecuzione.dart';
import '../esercizi.dart';
import '../l10n/lingua.dart';
import '../l10n/vocabolario.dart';
import '../models.dart';
import '../pulse.dart';
import 'catalogo_screen.dart';

/// Una parte della seduta (riscaldamento, circuito, defaticamento): il titolo
/// si tocca per aprirla e chiuderla.
class SezioneSeduta extends StatefulWidget {
  final String titolo;
  final String sottotitolo;
  final bool aperta;
  final Widget child;
  const SezioneSeduta({
    super.key,
    required this.titolo,
    this.sottotitolo = '',
    this.aperta = true,
    required this.child,
  });

  @override
  State<SezioneSeduta> createState() => _SezioneSedutaState();
}

class _SezioneSedutaState extends State<SezioneSeduta> {
  late bool _aperta = widget.aperta;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final durata = durataMovimento(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _aperta,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => _aperta = !_aperta),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.titolo, style: t.titleLarge),
                          if (widget.sottotitolo.isNotEmpty)
                            Text(
                              widget.sottotitolo,
                              style: t.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    AnimatedRotation(
                      turns: _aperta ? 0.5 : 0,
                      duration: durata,
                      child: const Icon(Icons.expand_more_rounded),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: durata,
          alignment: Alignment.topCenter,
          child: _aperta
              ? Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 12),
                  child: widget.child,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// Riscaldamento o defaticamento della seduta [passi], con le sue figure.
/// Niente se la seduta non ce l'ha.
class SezioneContorno extends StatelessWidget {
  final AppState state;
  final List<WorkoutStep> passi;
  final TipoSezione tipo;
  final bool aperta;
  const SezioneContorno({
    super.key,
    required this.state,
    required this.passi,
    required this.tipo,
    this.aperta = true,
  });

  @override
  Widget build(BuildContext context) {
    final s = sezioniDi(passi).where((s) => s.tipo == tipo).firstOrNull;
    if (s == null) return const SizedBox.shrink();
    final suoi = passi.skip(s.primo).take(s.quanti).toList();
    return SezioneSeduta(
      titolo: titoloSezione(tipo),
      sottotitolo: [
        quantiEsercizi(suoi.length),
        l10n.crcCirca((durataStimata(suoi).inSeconds / 60).ceil()),
      ].join(' · '),
      aperta: aperta,
      child: GrigliaEsercizi(state: state, passi: suoi),
    );
  }
}

/// Gli esercizi con la loro figura e quanto farne. Un tocco apre l'animazione
/// con le istruzioni.
class GrigliaEsercizi extends StatelessWidget {
  final AppState state;
  final List<WorkoutStep> passi;
  const GrigliaEsercizi({super.key, required this.state, required this.passi});

  static const _spazio = 12.0;

  @override
  Widget build(BuildContext context) {
    final perId = {for (final e in state.esercizi) e.id: e};
    final t = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, box) {
        // Con i caratteri grandi tre colonne sono troppo strette.
        final minima = MediaQuery.textScalerOf(context).scale(96);
        final colonne = ((box.maxWidth + _spazio) / (minima + _spazio))
            .floor()
            .clamp(2, 3);
        final larga = (box.maxWidth - _spazio * (colonne - 1)) / colonne;
        return Wrap(
          spacing: _spazio,
          runSpacing: 16,
          children: [
            for (final p in passi)
              SizedBox(
                width: larga.floorToDouble(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FiguraEsercizio(
                      state: state,
                      esercizio: perId[p.esercizio],
                    ),
                    const SizedBox(height: 6),
                    if (quantoBreve(p) case final q when q.isNotEmpty)
                      Text(q, style: t.titleSmall),
                    Text(
                      perId[p.esercizio]?.nome ?? mostra(p.descrizione),
                      style: t.bodySmall,
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

final _soloNumeri = RegExp(r'^[\d\s–-]+$');

/// "40×", "12 per lato", "30 s", con i kg se ci sono: sotto la figura c'è poco
/// posto.
String quantoBreve(WorkoutStep p) {
  final r = p.ripetizioni.trim();
  final kg = p.kg.split(';').where((k) => k.trim().isNotEmpty).toSet();
  // I giri del circuito li dice già il titolo della sezione.
  final serie = p.circuito > 0 ? 1 : int.tryParse(p.serie.trim()) ?? 1;
  final quanto = _soloNumeri.hasMatch(r)
      ? '$r×'
      : mostraTesto(quantitaPasso(p));
  return [
    serie > 1 ? '$serie × $quanto' : quanto,
    if (kg.isNotEmpty) '${kg.join('-')} kg',
  ].where((x) => x.isNotEmpty).join(' · ');
}

/// Il primo fotogramma dell'animazione: fermo, perché tanti video insieme
/// rallenterebbero il telefono. Un tocco apre quella vera.
class FiguraEsercizio extends StatelessWidget {
  final AppState state;
  final Esercizio? esercizio;
  const FiguraEsercizio({
    super.key,
    required this.state,
    required this.esercizio,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final e = esercizio;
    final file = e == null ? null : animazioneDi(e.id);
    final icona = ColoredBox(
      color: scheme.surfaceContainerHigh,
      child: Center(
        child: Icon(
          Icons.fitness_center_rounded,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
    final figura = AspectRatio(
      // Le figure sdraiate sono larghe: in un quadrato si taglierebbero.
      aspectRatio: 1.25,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: file == null || file.startsWith('https://')
            ? icona
            : Image.asset(
                file,
                fit: BoxFit.cover,
                cacheHeight: 360,
                filterQuality: FilterQuality.medium,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => icona,
              ),
      ),
    );
    if (e == null) return figura;
    return Semantics(
      button: true,
      label: l10n.guardaMovimento(e.nome),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => EsercizioScreen(state: state, esercizio: e),
          ),
        ),
        child: figura,
      ),
    );
  }
}
