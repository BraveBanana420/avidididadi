import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'animazioni_esercizi.dart';
import 'l10n/lingua.dart';
import 'pulse.dart';
import 'scarica_animazioni.dart';
import 'storage.dart';
import 'video_avatar.dart';

/// Quanto si aspetta il 3D: una WebView troppo vecchia per leggere la pagina
/// non manda nemmeno l'errore.
const attesaAvatar3d = Duration(seconds: 15);

/// Se il suggerimento "Trascina per girare" è già servito. Null = non ancora
/// letto da vista3d.txt.
bool? _suggerimentoVisto;

Future<File> _fileSuggerimento() async =>
    File('${await Storage.cartella()}/vista3d.txt');

Future<bool> _leggiSuggerimento() async {
  try {
    return _suggerimentoVisto ??= await (await _fileSuggerimento()).exists();
  } catch (_) {
    return false; // illeggibile: lo si mostra ancora
  }
}

Future<void> _segnaSuggerimento() async {
  _suggerimentoVisto = true;
  try {
    await (await _fileSuggerimento()).writeAsString('si');
  } catch (_) {
    // non salvato: vale solo per questa sessione
  }
}

/// L'animazione di un esercizio fatta con il kit dell'avatar: il video e, sopra,
/// la freccia che apre la stessa figura in 3D, da girare col dito.
///
/// La prima volta si scarica: intanto, e se non c'è rete, si vede l'immagine
/// ferma. Con la rete assente al posto della freccia c'è il tasto per riprovare.
///
/// Il 3D nasce solo al tocco della freccia e sparisce quando si chiude. Finché
/// non è pronto, o se non parte, si vede il video.
class AnimazioneAvatar extends StatefulWidget {
  final AvatarEsercizio avatar;

  /// Senza freccia: per le anteprime, dove un tocco apre l'animazione grande.
  final bool con3d;

  /// Girata in orizzontale, per l'altro lato. Il 3D si specchia da solo dentro
  /// la sua pagina, così il dito la gira dal verso giusto.
  final bool specchio;
  const AnimazioneAvatar(
    this.avatar, {
    super.key,
    this.con3d = true,
    this.specchio = false,
  });

  @override
  State<AnimazioneAvatar> createState() => _AnimazioneAvatarState();
}

class _AnimazioneAvatarState extends State<AnimazioneAvatar> {
  AnimazioneScaricata? _scaricata;
  bool _scaricando = false;
  bool _mancante = false; // non si è riusciti a scaricarla

  WebViewController? _web;
  bool _pronto = false;
  bool _guasto = false; // qui il 3D non funziona: via la freccia
  bool _suggerimento = false;
  Timer? _attesa;

  late final AppLifecycleListener _vitaApp;
  bool _appDavanti = true;
  bool _paginaDavanti = true;
  bool _sulloSchermo = true;
  bool _inPausa = false;
  ScrollPosition? _scorrimento;

  @override
  void initState() {
    super.initState();
    _vitaApp = AppLifecycleListener(
      onStateChange: (s) {
        _appDavanti =
            s == AppLifecycleState.resumed || s == AppLifecycleState.inactive;
        _aggiornaPausa();
      },
    );
    animazioniCancellate.addListener(_cancellata);
    unawaited(_scarica());
  }

  Future<void> _scarica() async {
    final a = widget.avatar;
    bool vecchio() => !mounted || widget.avatar != a;
    _scaricata = null;
    _mancante = _scaricando = false;
    var pronta = await animazionePronta(a);
    if (vecchio()) return;
    if (pronta == null) {
      setState(() => _scaricando = true);
      pronta = await scaricaAnimazione(a) ?? await animazioneVecchia(a);
      if (vecchio()) return;
    }
    setState(() {
      _scaricata = pronta;
      _scaricando = false;
      _mancante = pronta == null;
    });
  }

  /// Cancellata dal Profilo: si torna all'immagine ferma.
  void _cancellata() {
    if (!mounted) return;
    setState(() {
      _spegni();
      _scaricata = null;
      _mancante = true;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Falso quando un'altra pagina copre questa.
    _paginaDavanti = TickerMode.valuesOf(context).enabled;
    _aggiornaPausa();
    final nuovo = Scrollable.maybeOf(context)?.position;
    if (nuovo != _scorrimento) {
      _scorrimento?.removeListener(_scorre);
      _scorrimento = nuovo?..addListener(_scorre);
    }
  }

  @override
  void didUpdateWidget(AnimazioneAvatar vecchio) {
    super.didUpdateWidget(vecchio);
    if (vecchio.avatar != widget.avatar ||
        vecchio.specchio != widget.specchio ||
        !widget.con3d) {
      _spegni();
      _guasto = false;
    }
    if (vecchio.avatar != widget.avatar) unawaited(_scarica());
  }

  @override
  void dispose() {
    animazioniCancellate.removeListener(_cancellata);
    _spegni();
    _vitaApp.dispose();
    _scorrimento?.removeListener(_scorre);
    super.dispose();
  }

  /// L'avviso arriva prima che la pagina si sposti: si guarda a fine fotogramma.
  void _scorre() {
    if (_web == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _controllaSchermo());
  }

  /// Scorrendo la pagina la figura può uscire dallo schermo restando viva.
  void _controllaSchermo() {
    if (_web == null || !mounted) return;
    final io = context.findRenderObject();
    final area = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (io is! RenderBox || area is! RenderBox) return;
    if (!io.attached || !io.hasSize || !area.hasSize) return;
    final riquadro = io.localToGlobal(Offset.zero, ancestor: area) & io.size;
    _sulloSchermo = riquadro.overlaps(Offset.zero & area.size);
    _aggiornaPausa();
  }

  void _aggiornaPausa() {
    final pausa = !(_appDavanti && _paginaDavanti && _sulloSchermo);
    if (!_pronto || pausa == _inPausa) return;
    _inPausa = pausa;
    _esegui('pausa($pausa)');
  }

  Future<void> _esegui(String js) async {
    try {
      await _web?.runJavaScript(js);
    } catch (_) {
      // La pagina si sta chiudendo: non c'è più niente da comandare.
    }
  }

  Future<void> _apri() async {
    final a = widget.avatar;
    final scaricata = _scaricata;
    if (scaricata == null) return;
    try {
      final web = WebViewController();
      setState(() => _web = web);
      _attesa = Timer(attesaAvatar3d, () => _fallito(web));
      await web.setJavaScriptMode(JavaScriptMode.unrestricted);
      await web.setBackgroundColor(sfondoAvatar);
      await web.addJavaScriptChannel(
        'Avatar',
        onMessageReceived: (m) => _messaggio(web, m.message),
      );
      await web.setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (_web != web) return;
            final specchio = widget.specchio ? ',true' : '';
            _esegui("apri('${a.nome}','${a.stile}'$specchio)");
          },
        ),
      );
      // Chiuso mentre si preparava: non si carica più niente.
      if (_web == web) await web.loadFile(scaricata.pagina3d);
    } catch (_) {
      _fallito(_web);
    }
  }

  Future<void> _messaggio(WebViewController web, String testo) async {
    if (!mounted || _web != web) return;
    if (testo.startsWith('errore')) return _fallito(web);
    if (testo != 'pronto') return;
    _attesa?.cancel();
    setState(() => _pronto = true);
    _controllaSchermo();
    _aggiornaPausa();
    final visto = await _leggiSuggerimento();
    if (!visto && mounted && _web == web) setState(() => _suggerimento = true);
  }

  void _fallito(WebViewController? web) {
    if (!mounted || _web != web) return;
    setState(() {
      _spegni();
      _guasto = true;
    });
  }

  /// Toglie il 3D. La pagina vuota ferma subito il disegno, senza aspettare
  /// che Android liberi la WebView.
  void _spegni() {
    _attesa?.cancel();
    final web = _web;
    _web = null;
    _pronto = _suggerimento = _inPausa = false;
    _sulloSchermo = true;
    if (web != null) unawaited(_svuota(web));
  }

  static Future<void> _svuota(WebViewController web) async {
    try {
      await web.loadRequest(Uri.parse('about:blank'));
    } catch (_) {
      // Già liberata.
    }
  }

  void _toccata() {
    if (!_suggerimento) return;
    setState(() => _suggerimento = false);
    _segnaSuggerimento();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final web = _web;
    return AspectRatio(
      aspectRatio: 2,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: sfondoAvatar,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (web != null)
                Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (_) => _toccata(),
                  child: WebViewWidget(
                    key: ObjectKey(web),
                    controller: web,
                    // Il dito gira la figura invece di scorrere la pagina.
                    gestureRecognizers: {
                      Factory<OneSequenceGestureRecognizer>(
                        EagerGestureRecognizer.new,
                      ),
                    },
                  ),
                ),
              // Sopra il 3D finché non è pronto; poi si ferma e lascia passare
              // il dito.
              IgnorePointer(
                key: const ValueKey('video'),
                child: AnimatedOpacity(
                  opacity: _pronto ? 0 : 1,
                  duration: durataMovimento(context),
                  child: TickerMode(
                    enabled: !_pronto,
                    child: Transform.flip(
                      flipX: widget.specchio,
                      child: VideoAvatar(
                        widget.avatar,
                        key: ValueKey(widget.avatar.chiave),
                        file: _scaricata?.video,
                      ),
                    ),
                  ),
                ),
              ),
              if (_suggerimento)
                Align(
                  alignment: const Alignment(0, 0.92),
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: scheme.inverseSurface,
                        shape: const StadiumBorder(),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Text(
                          l10n.vista3dTrascina,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(color: scheme.onInverseSurface),
                        ),
                      ),
                    ),
                  ),
                ),
              if (_scaricando || (_mancante && widget.con3d))
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton.filledTonal(
                    tooltip: _scaricando
                        ? l10n.animazioneScarico
                        : l10n.animazioneScarica,
                    onPressed: _scaricando ? null : _scarica,
                    icon: _scaricando
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_rounded),
                  ),
                ),
              if (widget.con3d && !_guasto && _scaricata != null)
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton.filledTonal(
                    isSelected: web != null,
                    tooltip: web == null
                        ? l10n.vista3dApri
                        : l10n.vista3dChiudi,
                    onPressed: web == null ? _apri : () => setState(_spegni),
                    icon: web != null && !_pronto
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.threesixty_rounded),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
