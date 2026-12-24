import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../avviso.dart' as barra;
import '../battito.dart';
import '../brick.dart';
import '../dati_live.dart';
import '../esecuzione.dart';
import '../gps.dart';
import '../in_corso.dart';
import '../l10n/lingua.dart';
import '../l10n/vocabolario.dart';
import '../models.dart';
import '../notifica_allenamento.dart';
import '../percorso.dart';
import '../pulse.dart';
import '../widgets.dart';
import 'brick_screen.dart';
import 'esecuzione_screen.dart';

bool _inAvvio = false; // un doppio tocco non ne apre due

/// Fa partire un brick; con [ripresa] riparte da dove si era interrotto.
Future<void> avviaBrick(
  BuildContext context,
  AppState state,
  Brick brick, {
  BrickInCorso? ripresa,
  AllenamentoInCorso? parte,
}) async {
  if (allenamentoAperto.value) {
    ScaffoldMessenger.of(context)
        .showSnackBar(barra.avviso(content: Text(l10n.allGiaInCorso)));
    return;
  }
  if (_inAvvio) return;
  _inAvvio = true;
  try {
    // La prima parte controlla il GPS da sola, nei preparativi.
    final conGps = brick.parti
        .skip((ripresa?.indice ?? 0) + 1)
        .where((p) => p.usaGps)
        .firstOrNull;
    if (conGps != null && !await gpsUtilizzabile() && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        barra.avviso(
          content: Text(l10n.brkGpsSpento(mostra(nomeParte(conGps)))),
        ),
      );
    }
  } finally {
    _inAvvio = false;
  }
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => BrickInCorsoScreen(
        state: state,
        brick: brick,
        ripresa: ripresa,
        parte: parte,
      ),
    ),
  );
}

/// Il brick mentre lo si fa: una parte alla volta nella modalità allenamento,
/// e in mezzo il cambio, con il suo cronometro. Schermo acceso e battito
/// restano per tutto il tempo: l'orologio non si scollega nel T1.
class BrickInCorsoScreen extends StatefulWidget {
  final AppState state;
  final Brick brick;
  final BrickInCorso? ripresa;
  final AllenamentoInCorso? parte; // la parte interrotta a metà
  const BrickInCorsoScreen({
    super.key,
    required this.state,
    required this.brick,
    this.ripresa,
    this.parte,
  });

  @override
  State<BrickInCorsoScreen> createState() => _BrickInCorsoScreenState();
}

class _BrickInCorsoScreenState extends State<BrickInCorsoScreen> {
  late int _indice = widget.ripresa?.indice ?? 0;
  late bool _inCambio = widget.ripresa?.inCambio ?? false;
  late DateTime? _fineUltima = widget.ripresa?.fineUltima;
  late Duration _cambio = widget.ripresa?.cambio ?? Duration.zero;
  late final List<TappaFatta> _fatte = [...?widget.ripresa?.fatte];
  late AllenamentoInCorso? _daRiprendere = widget.parte;

  /// GPS acceso durante il cambio: poi lo usa (e lo chiude) la parte.
  RegistratoreGps? _gps;
  bool _gpsCeduto = false;

  BrickFatto? _fatto; // riepilogo finale
  bool _concluso = false;

  /// Salvataggi in fila, uno dopo l'altro.
  Future<void> _coda = Future.value();
  Timer? _tic;
  DateTime _notificataIl = DateTime(2000);

  /// Le parti di oggi: nel cambio si può dire se la prossima è al chiuso,
  /// senza toccare il brick salvato.
  late final List<ParteBrick> _parti = [...widget.brick.parti];
  ParteBrick get _parte => _parti[_indice];

  @override
  void initState() {
    super.initState();
    allenamentoAperto.value = true;
    schermoAcceso(true);
    sensoreBattito.avvia();
    if (_inCambio) _entraNelCambio();
  }

  @override
  void dispose() {
    _tic?.cancel();
    if (!_gpsCeduto) _gps?.dispose();
    if (!_concluso) {
      allenamentoAperto.value = false;
      sensoreBattito.ferma();
      schermoAcceso(false);
      togliNotifica();
    }
    super.dispose();
  }

  void _inFila(Future<void> Function() f) {
    _coda = _coda.then((_) => f()).catchError((Object e) {
      debugPrint('Brick: salvataggio non riuscito $e');
    });
  }

  void _salvaStato() {
    final b = BrickInCorso(
      brick: Brick(
        id: widget.brick.id,
        nome: widget.brick.nome,
        parti: [..._parti],
      ),
      indice: _indice,
      inCambio: _inCambio,
      fineUltima: _fineUltima,
      cambio: _cambio,
      fatte: [..._fatte],
      salvato: DateTime.now(),
    );
    _inFila(() => salvaBrickInCorso(b));
  }

  /// Si cerca il segnale già nel cambio: alla partenza è pronto.
  void _accendiGps() {
    if (!_parte.usaGps) return;
    _gpsCeduto = false;
    _gps = RegistratoreGps(_parte.sport)..avvia();
  }

  /// La prossima parte al chiuso o all'aperto: dopo "Parti" non si cambia più.
  void _cambiaAlChiuso(bool chiuso) {
    setState(() {
      _parti[_indice] = _parte.copyWith(alChiuso: chiuso);
      _gps?.dispose();
      _gps = null;
      _accendiGps();
    });
    _salvaStato();
  }

  void _entraNelCambio() {
    _accendiGps();
    _tic = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      if (DateTime.now().difference(_notificataIl) >
          const Duration(seconds: 5)) {
        _notificataIl = DateTime.now();
        mostraNotifica(
          titolo:
              '${l10n.brkCambio(_indice)} · '
              '${l10n.brkPoi(mostra(nomeParte(_parte)))}',
          testo: switch (sensoreBattito.bpm) {
            final bpm? => '♥ $bpm',
            null => '',
          },
          base: _fineUltima!,
        );
      }
      setState(() {});
    });
  }

  void _parteFatta(Sessione s, DateTime quando, Future<void> salvata) {
    _fatte.add(
      TappaFatta(
        idSessione: s.id,
        sport: s.sport,
        tipo: s.tipo,
        inizio: s.inizio!,
        fine: s.fine!,
        cambio: _cambio,
      ),
    );
    _daRiprendere = null;
    _inFila(() => salvata);
    if (_indice == _parti.length - 1) {
      _concludi();
      return;
    }
    setState(() {
      _indice++;
      _inCambio = true;
      _fineUltima = quando;
      _gps = null;
    });
    _entraNelCambio();
    _salvaStato();
    // Solo dopo aver segnato la parte come fatta; se la successiva è già
    // partita, quel file è suo.
    _inFila(() async {
      if (_inCambio) await cancellaInCorso();
    });
  }

  void _partiAdesso() {
    _tic?.cancel();
    setState(() {
      _cambio = DateTime.now().difference(_fineUltima!);
      _inCambio = false;
      _gpsCeduto = true;
    });
  }

  /// Fine del brick: le parti fatte diventano un allenamento solo. Con una
  /// parte sola resta una sessione normale.
  Future<void> _concludi() async {
    _tic?.cancel();
    if (_fatte.isEmpty) {
      _inFila(cancellaBrickInCorso);
      Navigator.of(context).pop();
      return;
    }
    final fatto = brickFattoDa(widget.brick, _fatte);
    setState(() {
      _concluso = true;
      if (!_gpsCeduto) _gps?.dispose();
      _gpsCeduto = true;
    });
    allenamentoAperto.value = false;
    sensoreBattito.ferma();
    schermoAcceso(false);
    _inFila(() async {
      if (_fatte.length > 1) await widget.state.registraBrickFatto(fatto);
      await cancellaBrickInCorso();
      await cancellaInCorso();
    });
    await _coda;
    togliNotifica();
    unawaited(widget.state.inviaDopoAllenamento());
    if (mounted) setState(() => _fatto = fatto);
  }

  Future<void> _chiediFine() async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.brkFinireQui),
        content: Text(l10n.brkFinireQuiTesto),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l10n.continua),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(l10n.terminaQui),
          ),
        ],
      ),
    );
    if (si == true && mounted && _inCambio) await _concludi();
  }

  @override
  Widget build(BuildContext context) {
    if (_concluso) return _riepilogo(context);
    if (_inCambio) return _paginaCambio(context);
    final p = _parte;
    return EsecuzioneScreen(
      key: ValueKey(_indice),
      state: widget.state,
      sport: p.sport,
      tipo: p.tipo,
      nome: p.nome,
      passi: _daRiprendere?.passi ?? p.passi,
      libera: p.libera,
      conGps: p.conGps,
      ripresa: _daRiprendere,
      tappa: TappaInCorso(
        numero: _indice + 1,
        totale: _parti.length,
        prossima: _indice + 1 < _parti.length
            ? nomeParte(_parti[_indice + 1])
            : null,
        alChiuso: p.alChiuso,
        gps: _gps,
        onPartita: _salvaStato,
        onFatta: _parteFatta,
        onEsci: _concludi,
      ),
    );
  }

  Widget _paginaCambio(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = _parte;
    final nome = mostra(nomeParte(p));
    final corre = DateTime.now().difference(_fineUltima!);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (fatto, _) {
        if (!fatto) _chiediFine();
      },
      child: Scaffold(
        bottomNavigationBar: const MargineBarraSistema(),
        body: SfondoPulse(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            Text(
                              l10n.brkCambio(_indice),
                              style: t.headlineMedium,
                            ),
                            const SizedBox(height: 8),
                            FittedBox(
                              child: Text(
                                fmtTimer(corre),
                                style: t.displayLarge
                                    ?.copyWith(fontSize: 88)
                                    .cifreFisse,
                              ),
                            ),
                            const SizedBox(height: 24),
                            SuperficiePulse(
                              child: Row(
                                children: [
                                  IconaQuadrata(
                                    iconaSport(p.sport),
                                    colore: coloreSport(p.sport),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(l10n.poi, style: t.bodySmall),
                                        Text(nome, style: t.titleMedium),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (sportConPercorso(p.sport, p.tipo))
                              Material(
                                type: MaterialType.transparency,
                                child: SwitchListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  title: Text(
                                    l10n.indoor2(attrezzoAlChiuso(p.sport)),
                                  ),
                                  value: p.alChiuso,
                                  onChanged: _cambiaAlChiuso,
                                ),
                              ),
                            const SizedBox(height: 16),
                            if (sensoreBattito.bpm case final bpm?)
                              Text('♥ $bpm bpm', style: t.titleLarge),
                            if (_gps case final gps?) ...[
                              const SizedBox(height: 8),
                              RigaStatoGps(
                                gps: gps,
                                riaccendi: () async => gps.avvia(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  PulsantePrincipale(
                    altezza: 88,
                    icona: Icons.play_arrow_rounded,
                    testo: l10n.brkParti(nome),
                    onPressed: corre < attesaDoppioTocco ? null : _partiAdesso,
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: _chiediFine,
                    child: Text(l10n.terminaQui),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _riepilogo(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final fatto = _fatto;
    return PopScope(
      // Finché si salva non si esce.
      canPop: fatto != null,
      child: Scaffold(
        bottomNavigationBar: const MargineBarraSistema(),
        body: SfondoPulse(
          child: SafeArea(
            child: fatto == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const SizedBox(height: 16),
                      Center(
                        child: AnelloPulse(
                          valore: 1,
                          dimensione: 120,
                          spessore: 10,
                          child: Icon(
                            Icons.emoji_events_rounded,
                            size: 52,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        l10n.allenamentoCompletato2,
                        style: t.headlineMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ListenableBuilder(
                        listenable: widget.state,
                        builder: (_, _) =>
                            RiepilogoBrick(state: widget.state, fatto: fatto),
                      ),
                      const SizedBox(height: 20),
                      PulsantePrincipale(
                        icona: Icons.check_rounded,
                        testo: l10n.fatto,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
