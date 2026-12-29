import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'animazioni_esercizi.dart';

/// Il video di un esercizio, muto e ripetuto all'infinito.
///
/// Sotto c'è il suo primo fotogramma, che si vede finché il video non parte.
/// Finché [file] è null (da scaricare, o senza rete) c'è solo quello.
/// Se il telefono non riesce a leggerlo resta quello. Il video si ferma quando
/// è coperto da un'altra pagina o dal 3D (TickerMode) e, da solo,
/// quando l'app va in secondo piano.
class VideoAvatar extends StatefulWidget {
  final AvatarEsercizio avatar;
  final File? file;
  const VideoAvatar(this.avatar, {super.key, required this.file});

  @override
  State<VideoAvatar> createState() => _VideoAvatarState();
}

class _VideoAvatarState extends State<VideoAvatar> {
  VideoPlayerController? _video;
  bool _pronto = false;
  bool _guasto = false;
  bool _attivo = true;

  @override
  void initState() {
    super.initState();
    _apri();
  }

  @override
  void didUpdateWidget(VideoAvatar vecchio) {
    super.didUpdateWidget(vecchio);
    if (vecchio.file?.path == widget.file?.path) return;
    _chiudi();
    _pronto = _guasto = false;
    _apri();
  }

  void _apri() {
    final file = widget.file;
    if (file == null) return;
    final video = _video = VideoPlayerController.file(
      file,
      // Il video è muto: la musica di chi si allena non si deve fermare. E lo
      // schermo resta acceso solo se lo chiede l'allenamento, non per il video.
      videoPlayerOptions: VideoPlayerOptions(
        mixWithOthers: true,
        preventsDisplaySleepDuringVideoPlayback: false,
      ),
    )..addListener(_controlla);
    unawaited(_prepara(video));
  }

  Future<void> _prepara(VideoPlayerController video) async {
    // Cambiato o chiuso mentre si preparava.
    bool vecchio() => !mounted || _video != video;
    try {
      await video.initialize();
      if (vecchio()) return;
      await video.setLooping(true);
      await video.setVolume(0);
      if (vecchio()) return;
      setState(() => _pronto = true);
      _aggiorna();
    } catch (_) {
      if (!vecchio()) setState(() => _guasto = true);
    }
  }

  /// Un errore può arrivare anche a video già partito.
  void _controlla() {
    if ((_video?.value.hasError ?? false) && !_guasto && mounted) {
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
    final video = _video;
    if (video == null || !_pronto || _guasto) return;
    unawaited(_attivo ? video.play() : video.pause());
  }

  void _chiudi() {
    final video = _video;
    _video = null;
    video?.removeListener(_controlla);
    if (video != null) unawaited(video.dispose());
  }

  @override
  void dispose() {
    _chiudi();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        Image(
          image: immagineFerma(widget.avatar.fermo),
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
        if (_video case final video? when _pronto && !_guasto)
          VideoPlayer(video),
      ],
    );
  }
}
