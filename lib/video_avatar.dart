import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'animazioni_esercizi.dart';

/// Il video di un esercizio, muto e ripetuto all'infinito.
///
/// Sotto c'è il suo primo fotogramma, che si vede finché il video non parte.
/// Se il telefono non riesce a leggerlo resta quello. Il video si ferma quando
/// è coperto da un'altra pagina o dal 3D (TickerMode) e, da solo,
/// quando l'app va in secondo piano.
class VideoAvatar extends StatefulWidget {
  final AvatarEsercizio avatar;
  const VideoAvatar(this.avatar, {super.key});

  @override
  State<VideoAvatar> createState() => _VideoAvatarState();
}

class _VideoAvatarState extends State<VideoAvatar> {
  late final VideoPlayerController _video;
  bool _pronto = false;
  bool _guasto = false;
  bool _attivo = true;

  @override
  void initState() {
    super.initState();
    _video = VideoPlayerController.asset(
      widget.avatar.video,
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
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          widget.avatar.fermo,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          errorBuilder: (c, e, s) => Center(
            child: Icon(
              Icons.broken_image_rounded,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        if (_pronto && !_guasto) VideoPlayer(_video),
      ],
    );
  }
}
