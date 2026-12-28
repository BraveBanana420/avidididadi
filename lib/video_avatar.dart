import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'animazioni_esercizi.dart';

/// PROVA: gli esercizi che hanno anche il video MP4 (assets/avatar/video),
/// per confrontarlo con la WebP: pesa meno della metà.
const videoInProva = {
  'squat',
  'squat_jump',
  'panca_piana',
  'leg_press',
  'alzata_turca',
};

/// Il video di un esercizio, muto e ripetuto all'infinito.
///
/// Sotto c'è il suo primo fotogramma, che si vede finché il video non parte.
/// Se il telefono non riesce a leggerlo si torna alla WebP animata. Si ferma
/// quando è coperto da un'altra pagina o dal 3D (TickerMode) e, da solo,
/// quando l'app va in secondo piano.
class VideoAvatar extends StatefulWidget {
  final AvatarEsercizio avatar;
  final Widget webp;
  const VideoAvatar(this.avatar, {super.key, required this.webp});

  @override
  State<VideoAvatar> createState() => _VideoAvatarState();
}

class _VideoAvatarState extends State<VideoAvatar> {
  late final VideoPlayerController _video;
  bool _pronto = false;
  bool _guasto = false;
  bool _attivo = true;

  String get _base => '${cartellaAvatar}video/${widget.avatar.nome}';

  @override
  void initState() {
    super.initState();
    _video = VideoPlayerController.asset(
      '$_base.mp4',
      // Il video è muto: la musica di chi si allena non si deve fermare. E lo
      // schermo resta acceso solo se lo chiede l'allenamento, non per il video.
      videoPlayerOptions: VideoPlayerOptions(
        mixWithOthers: true,
        preventsDisplaySleepDuringVideoPlayback: false,
      ),
    )..addListener(_controlla);
    unawaited(_prepara());
  }

  Future<void> _prepara() async {
    try {
      await _video.initialize();
      if (!mounted) return;
      await _video.setLooping(true);
      await _video.setVolume(0);
      if (!mounted) return;
      setState(() => _pronto = true);
      _aggiorna();
    } catch (_) {
      if (mounted) setState(() => _guasto = true);
    }
  }

  /// Un errore può arrivare anche a video già partito.
  void _controlla() {
    if (_video.value.hasError && !_guasto && mounted) {
      setState(() => _guasto = true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attivo = TickerMode.valuesOf(context).enabled;
    _aggiorna();
  }

  void _aggiorna() {
    if (!_pronto || _guasto) return;
    unawaited(_attivo ? _video.play() : _video.pause());
  }

  @override
  void dispose() {
    _video.removeListener(_controlla);
    unawaited(_video.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_guasto) return widget.webp;
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset('$_base.webp', fit: BoxFit.contain),
        if (_pronto) ...[
          VideoPlayer(_video),
          // Solo per la prova: dice che si sta guardando il video e non la WebP.
          Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: scheme.inverseSurface,
                  shape: const StadiumBorder(),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  child: Text(
                    'MP4',
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: scheme.onInverseSurface),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
