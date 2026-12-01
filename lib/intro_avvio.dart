import 'package:flutter/material.dart';

import 'tema.dart';

/// L'animazione all'apertura dell'app: l'icona (la piastra nera col
/// cancelletto in rilievo) si allarga e diventa la fascia nera del logo, il
/// suo cancelletto lascia il posto a quello in corsivo e "avidididadi" esce
/// verso destra. Solo quando l'app parte da zero, una volta: un tocco la salta
/// e con le animazioni del telefono spente non compare.
final introFatta = ValueNotifier<bool>(false);

/// Durata del movimento; poi una breve pausa sul logo e la dissolvenza.
const durataIntro = Duration(milliseconds: 1100);
const _pausa = Duration(milliseconds: 250);
const _uscita = Duration(milliseconds: 250);

/// Lato dell'icona all'inizio e altezza della fascia alla fine.
const _latoIcona = 150.0;
const _altezzaFascia = 88.0;

/// Le fasi si sovrappongono e frenano solo alla fine, così il movimento è
/// continuo: comparsa, piastra che si allarga, cancelletto che cambia,
/// scritta che scorre.
class FasiIntro {
  final double t;
  const FasiIntro(this.t);

  double _tratto(double da, double a, [Curve curva = Curves.linear]) =>
      curva.transform(((t - da) / (a - da)).clamp(0.0, 1.0));

  static const _morbida = Cubic(0.5, 0, 0.2, 1);
  static const _scorre = Cubic(0.4, 0, 0.2, 1);

  /// Comparsa della piastra e dell'icona.
  double get comparsa => _tratto(0, 0.13, Curves.easeOut);

  /// Da piastra quadrata (0) a fascia da bordo a bordo (1).
  double get allarga => _tratto(0.13, 0.71, _morbida);

  /// Icona: si rimpicciolisce e sfuma mentre la piastra si allarga.
  double get icona => _tratto(0.13, 0.61, _morbida);

  /// Il cancelletto in corsivo del nome.
  double get cancelletto => _tratto(0.29, 0.55, Curves.easeInOut);

  /// Quanta parte di "avidididadi" si vede.
  double get scritta => _tratto(0.42, 1, _scorre);
}

/// Copre l'app per il tempo dell'animazione, poi chiama [onFine].
class IntroAvvio extends StatefulWidget {
  final VoidCallback onFine;
  const IntroAvvio({super.key, required this.onFine});

  @override
  State<IntroAvvio> createState() => _IntroAvvioState();
}

class _IntroAvvioState extends State<IntroAvvio> with TickerProviderStateMixin {
  late final _movimento = AnimationController(
    vsync: this,
    duration: durataIntro,
  );
  late final _dissolvenza = AnimationController(vsync: this, duration: _uscita);
  bool _finita = false;

  @override
  void initState() {
    super.initState();
    _movimento.forward().whenComplete(() async {
      await Future<void>.delayed(_pausa);
      if (mounted) _chiudi();
    });
  }

  Future<void> _chiudi() async {
    if (_finita) return;
    _finita = true;
    _movimento.stop();
    await _dissolvenza.forward();
    widget.onFine();
  }

  @override
  void dispose() {
    _movimento.dispose();
    _dissolvenza.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fondo = Theme.of(context).colorScheme.surface;
    final stile = stileMarchio(Theme.of(context).textTheme.displaySmall)
        ?.copyWith(color: testoMarchio, height: 1.2);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _chiudi,
      child: FadeTransition(
        opacity: ReverseAnimation(_dissolvenza),
        child: ColoredBox(
          color: fondo,
          child: LayoutBuilder(
            builder: (context, vincoli) => AnimatedBuilder(
              animation: _movimento,
              builder: (context, _) {
                final f = FasiIntro(_movimento.value);
                final larga = vincoli.maxWidth;
                final a = f.allarga;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    Opacity(
                      opacity: f.comparsa,
                      child: Container(
                        width: _latoIcona + (larga - _latoIcona) * a,
                        height: _latoIcona + (_altezzaFascia - _latoIcona) * a,
                        decoration: BoxDecoration(
                          color: fasciaMarchio,
                          borderRadius: BorderRadius.circular(34 * (1 - a)),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Opacity(
                          opacity: f.cancelletto,
                          child: Text('#', style: stile),
                        ),
                        ClipRect(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            widthFactor: f.scritta,
                            child: Text('avidididadi', style: stile),
                          ),
                        ),
                      ],
                    ),
                    Opacity(
                      opacity: f.comparsa * (1 - f.icona),
                      child: Transform.scale(
                        scale:
                            (0.94 + 0.06 * f.comparsa) * (1 - 0.68 * f.icona),
                        child: Image.asset(
                          'assets/immagini/icona.png',
                          width: _latoIcona,
                          height: _latoIcona,
                          semanticLabel: 'Avidididadi',
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Mette [IntroAvvio] sopra l'app alla prima apertura del processo, se le
/// animazioni del telefono sono accese.
class ConIntro extends StatelessWidget {
  final Widget child;
  const ConIntro({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final ferma = MediaQuery.disableAnimationsOf(context);
    return ValueListenableBuilder<bool>(
      valueListenable: introFatta,
      builder: (context, fatta, _) => Stack(
        children: [
          child,
          if (!fatta && !ferma)
            Positioned.fill(
              child: IntroAvvio(onFine: () => introFatta.value = true),
            ),
        ],
      ),
    );
  }
}
