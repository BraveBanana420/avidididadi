import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../pulse.dart';
import '../l10n/lingua.dart';
import 'assistente_screen.dart';
import 'calendar_screen.dart';
import 'profile_screen.dart';
import 'progress_screen.dart';
import 'tour.dart';

/// Apre l'app sopra l'allenamento in corso, salendo dal basso come la
/// maniglia che la tira su. L'allenamento sotto continua: cronometro, voce,
/// bip, GPS e rullo non si fermano.
Future<void> apriAppSopraAllenamento(
  BuildContext context, {
  required AppState state,
  required String Function() riassunto,
}) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    transitionDuration: durataMovimento(context),
    reverseTransitionDuration: durataMovimento(context),
    pageBuilder: (_, _, _) =>
        AppSopraAllenamento(state: state, riassunto: riassunto),
    transitionsBuilder: (_, animazione, _, child) => SlideTransition(
      position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
        CurvedAnimation(parent: animazione, curve: Curves.easeOutCubic),
      ),
      child: child,
    ),
  ),
);

/// Le sezioni dell'app (Oggi, Progressi, Coach, Profilo) aperte durante un
/// allenamento, con in alto la barra "In corso" che riporta all'allenamento.
class AppSopraAllenamento extends StatefulWidget {
  final AppState state;

  /// Il riassunto dell'allenamento in corso, letto ogni secondo.
  final String Function() riassunto;
  const AppSopraAllenamento({
    super.key,
    required this.state,
    required this.riassunto,
  });

  @override
  State<AppSopraAllenamento> createState() => _AppSopraAllenamentoState();
}

class _AppSopraAllenamentoState extends State<AppSopraAllenamento> {
  final _pagine = PageController();
  int _tab = 0;

  List<int> get _sezioni =>
      widget.state.coachInVista ? const [0, 1, 2, 3] : const [0, 1, 3];

  @override
  void dispose() {
    _pagine.dispose();
    super.dispose();
  }

  void _vaiA(int i) {
    _pagine.jumpToPage(i);
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final sezioni = _sezioni;
        final tab = _tab.clamp(0, sezioni.length - 1);
        final pagine = {
          0: CalendarScreen(state: state),
          1: ProgressScreen(state: state),
          2: AssistenteScreen(state: state),
          3: ProfileScreen(state: state),
        };
        final voci = {
          0: VoceBarra(Icons.today_rounded, l10n.oggi),
          1: VoceBarra(Icons.insights_rounded, l10n.progressi),
          2: VoceBarra(Icons.forum_rounded, l10n.coach),
          3: VoceBarra(Icons.person_outline_rounded, l10n.profilo),
        };
        // Indietro: dalle altre sezioni a Oggi, da Oggi all'allenamento.
        return PopScope(
          canPop: tab == 0,
          onPopInvokedWithResult: (uscita, _) {
            if (!uscita) _vaiA(0);
          },
          child: SenzaChiaviTour(
            child: Scaffold(
              extendBody: true,
              backgroundColor: Colors.transparent,
              body: SfondoPulse(
                child: Column(
                  children: [
                    _BarraInCorso(
                      riassunto: widget.riassunto,
                      onTorna: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      // La barra in alto occupa già lo spazio del sistema.
                      child: MediaQuery.removePadding(
                        context: context,
                        removeTop: true,
                        child: PageView(
                          controller: _pagine,
                          onPageChanged: (i) => setState(() => _tab = i),
                          children: [
                            for (final s in sezioni) _TieniViva(pagine[s]!),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              bottomNavigationBar: BarraPulse(
                attiva: tab,
                voci: [for (final s in sezioni) voci[s]!],
                onTocca: _vaiA,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// In alto: l'allenamento continua. Un tocco riporta all'allenamento.
class _BarraInCorso extends StatefulWidget {
  final String Function() riassunto;
  final VoidCallback onTorna;
  const _BarraInCorso({required this.riassunto, required this.onTorna});

  @override
  State<_BarraInCorso> createState() => _BarraInCorsoState();
}

class _BarraInCorsoState extends State<_BarraInCorso> {
  late final Timer _tic;

  @override
  void initState() {
    super.initState();
    _tic = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tic.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final testo = TextStyle(color: scheme.onPrimary);
    return Material(
      color: scheme.primary,
      child: InkWell(
        onTap: widget.onTorna,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            child: Row(
              children: [
                Icon(Icons.timer_rounded, color: scheme.onPrimary, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.allInCorso, style: t.labelSmall?.merge(testo)),
                      Text(
                        widget.riassunto(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleSmall
                            ?.merge(testo)
                            .copyWith(
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                    ],
                  ),
                ),
                Text(
                  l10n.allTorna,
                  style: t.labelLarge
                      ?.merge(testo)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
                Icon(Icons.expand_more_rounded, color: scheme.onPrimary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Mantiene lo stato di una sezione quando esce dallo schermo.
class _TieniViva extends StatefulWidget {
  final Widget child;
  const _TieniViva(this.child);

  @override
  State<_TieniViva> createState() => _TieniVivaState();
}

class _TieniVivaState extends State<_TieniViva>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
