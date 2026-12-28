import 'package:flutter/material.dart';

import '../app_state.dart';
import '../circuito.dart';
import '../esercizi.dart';
import '../l10n/lingua.dart';
import '../l10n/vocabolario.dart';
import '../pulse.dart';
import '../scheda.dart';
import '../widgets.dart';
import 'schede_screen.dart';
import 'esecuzione_screen.dart';

/// "4 giri · 5 esercizi · circa 12 min": un circuito in una riga.
String descriviCircuito(List<EsercizioScheda> esercizi) {
  final durata = durataCircuito(esercizi);
  return [
    quantiGiri(esercizi.first.serie),
    quantiEsercizi(esercizi.length),
    if (durata != null) l10n.crcCirca((durata.inSeconds / 60).ceil()),
  ].join(' · ');
}

/// I circuiti salvati: farli partire, cambiarli, crearne di nuovi.
class CircuitiScreen extends StatelessWidget {
  final AppState state;
  const CircuitiScreen({super.key, required this.state});

  void _apri(BuildContext context, [Circuito? c]) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EditorCircuitoScreen(state: state, circuito: c),
    ),
  );

  Future<void> _elimina(BuildContext context, Circuito c) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(l10n.brkEliminare(c.nome)),
        content: Text(l10n.crcEliminareTesto),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(l10n.annulla),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(l10n.elimina),
          ),
        ],
      ),
    );
    if (si == true) await state.eliminaCircuito(c.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      bottomNavigationBar: const MargineBarraSistema(),
      appBar: AppBar(title: Text(l10n.crcTitolo)),
      body: ListenableBuilder(
        listenable: state,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(l10n.crcSpiegazione, style: t.bodyMedium),
            const SizedBox(height: 16),
            for (final c in state.circuiti)
              SuperficiePulse(
                margine: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                child: RigaPulse(
                  segno: const IconaQuadrata(Icons.loop_rounded),
                  titolo: c.nome,
                  sottotitolo: descriviCircuito(c.esercizi),
                  linea: false,
                  onTap: () => _apri(context, c),
                  fine: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filledTonal(
                        tooltip: l10n.inizia2,
                        onPressed: () => avviaCircuito(context, state, c),
                        icon: const Icon(Icons.play_arrow_rounded),
                      ),
                      PopupMenuButton<String>(
                        tooltip: mostra('Altro'),
                        onSelected: (v) => v == 'modifica'
                            ? _apri(context, c)
                            : _elimina(context, c),
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'modifica',
                            child: Text(l10n.modifica),
                          ),
                          PopupMenuItem(
                            value: 'elimina',
                            child: Text(l10n.elimina),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 4),
            PulsantePrincipale(
              icona: Icons.add_rounded,
              testo: l10n.crcCrea,
              onPressed: () => _apri(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fa partire il circuito nella modalità allenamento: si salva come sessione
/// di forza di tipo "Circuito".
void avviaCircuito(BuildContext context, AppState state, Circuito c) =>
    avviaAllenamento(
      context,
      state,
      sport: 'Forza',
      tipo: sceltaCircuito,
      nome: c.nome,
      passi: passiCircuito(c.nome, c.esercizi),
    );

/// Crea o cambia un circuito: giri, recuperi ed esercizi. Con [parte] è un
/// pezzo di una scheda o di un brick: niente nome, e restituisce gli esercizi
/// a chi l'ha aperto invece di salvarlo tra i circuiti.
class EditorCircuitoScreen extends StatefulWidget {
  final AppState state;
  final Circuito? circuito;
  final List<EsercizioScheda>? parte;
  const EditorCircuitoScreen({
    super.key,
    required this.state,
    this.circuito,
    this.parte,
  });

  @override
  State<EditorCircuitoScreen> createState() => _EditorCircuitoScreenState();
}

class _EditorCircuitoScreenState extends State<EditorCircuitoScreen> {
  late final _nome = TextEditingController(text: widget.circuito?.nome ?? '');
  late List<EsercizioScheda> _esercizi = [
    ...?widget.parte ?? widget.circuito?.esercizi,
  ];
  late int _giri = _esercizi.firstOrNull?.serie ?? 3;
  late int _recupero = _esercizi.firstOrNull?.recuperoS ?? 15;
  late int _recuperoGiri = _esercizi.firstOrNull?.recuperoGiriS ?? 60;
  late final String _id =
      widget.circuito?.id ?? 'c${DateTime.now().millisecondsSinceEpoch}';
  bool _cambiato = false;

  bool get _inElenco => widget.parte != null;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _cambia(VoidCallback f) => setState(() {
    f();
    _cambiato = true;
  });

  /// Gli esercizi con giri e recuperi scelti qui sopra.
  List<EsercizioScheda> get _pronti => comeCircuito(
    _esercizi,
    numero: _esercizi.firstOrNull?.circuito.clamp(1, 1 << 30) ?? 1,
    giri: _giri,
    recuperoS: _recupero,
    recuperoGiriS: _recuperoGiri,
  );

  /// Un esercizio nuovo fa come l'ultimo: di solito in un circuito il tempo è
  /// uguale per tutti.
  Future<void> _aggiungi() async {
    final scelto = await Navigator.of(context).push<EsercizioScheda>(
      MaterialPageRoute(
        builder: (_) => SceltaEsercizioScreen(state: widget.state),
      ),
    );
    if (scelto == null || !mounted) return;
    _cambia(
      () => _esercizi = [
        ..._esercizi,
        scelto.copyWith(
          ripetizioni: _esercizi.lastOrNull?.ripetizioni ?? '30 s',
          circuito: _esercizi.firstOrNull?.circuito ?? 1,
        ),
      ],
    );
  }

  Future<void> _modifica(int i) async {
    final e = await modificaEsercizio(context, _esercizi[i], inCircuito: true);
    if (e == null || !mounted) return;
    _cambia(() => _esercizi = [..._esercizi]..[i] = e);
  }

  void _sposta(int i, int verso) => _cambia(() {
    final l = [..._esercizi];
    l.insert(i + verso, l.removeAt(i));
    _esercizi = l;
  });

  void _tempi(int lavoro, int recupero) => _cambia(() {
    _recupero = recupero;
    _esercizi = [
      for (final e in _esercizi)
        e.copyWith(ripetizioni: conTempo(e.ripetizioni, lavoro)),
    ];
  });

  Future<void> _salva({bool avvia = false}) async {
    final navigator = Navigator.of(context);
    if (_inElenco) {
      setState(() => _cambiato = false);
      // Prima si aggiorna canPop, poi si esce.
      await WidgetsBinding.instance.endOfFrame;
      navigator.pop(_pronti);
      return;
    }
    final c = Circuito(
      id: _id,
      nome: _nome.text.trim().isEmpty ? l10n.circuito : _nome.text.trim(),
      esercizi: _pronti,
    );
    await widget.state.salvaCircuito(c);
    if (!mounted) return;
    setState(() => _cambiato = false);
    if (avvia) {
      avviaCircuito(context, widget.state, c);
    } else {
      await WidgetsBinding.instance.endOfFrame;
      navigator.pop();
    }
  }

  Future<void> _uscita() async {
    final navigator = Navigator.of(context);
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.uscireSenzaSalvare),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(l10n.esci),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l10n.resta),
          ),
        ],
      ),
    );
    if (si == true && mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final vuoto = _esercizi.isEmpty;
    return PopScope(
      canPop: !_cambiato,
      onPopInvokedWithResult: (fatto, _) {
        if (!fatto) _uscita();
      },
      child: Scaffold(
        bottomNavigationBar: const MargineBarraSistema(),
        appBar: AppBar(title: Text(l10n.circuito)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!_inElenco) ...[
              TextField(
                controller: _nome,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l10n.nome,
                  hintText: l10n.crcEsNome,
                ),
                onChanged: (_) => setState(() => _cambiato = true),
              ),
              const SizedBox(height: 16),
            ],
            SuperficiePulse(
              child: Column(
                children: [
                  _Passetti(
                    testo: l10n.crcGiri,
                    valore: '$_giri',
                    meno: _giri > 1 ? () => _cambia(() => _giri--) : null,
                    piu: _giri < giriMax ? () => _cambia(() => _giri++) : null,
                  ),
                  const SizedBox(height: 8),
                  _Passetti(
                    testo: l10n.crcTraEsercizi,
                    valore: '$_recupero s',
                    meno: _recupero > 0
                        ? () => _cambia(
                            () => _recupero = (_recupero - 5).clamp(0, 300),
                          )
                        : null,
                    piu: _recupero < 300
                        ? () => _cambia(() => _recupero += 5)
                        : null,
                  ),
                  const SizedBox(height: 8),
                  _Passetti(
                    testo: l10n.crcTraGiri,
                    valore: '$_recuperoGiri s',
                    meno: _recuperoGiri > 0
                        ? () => _cambia(
                            () => _recuperoGiri = (_recuperoGiri - 10).clamp(
                              0,
                              600,
                            ),
                          )
                        : null,
                    piu: _recuperoGiri < 600
                        ? () => _cambia(() => _recuperoGiri += 10)
                        : null,
                  ),
                ],
              ),
            ),
            TitoloSezione(l10n.esercizi),
            if (vuoto)
              Text(l10n.crcVuoto, style: t.bodySmall)
            else
              SuperficiePulse(
                padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: [
                      for (final (i, e) in _esercizi.indexed)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(e.nome),
                          subtitle: Text(
                            mostraTesto(e.copyWith(circuito: 1).riassunto),
                          ),
                          onTap: () => _modifica(i),
                          trailing: PopupMenuButton<String>(
                            tooltip: mostra('Altro'),
                            onSelected: (v) => switch (v) {
                              'su' => _sposta(i, -1),
                              'giu' => _sposta(i, 1),
                              _ => _cambia(
                                () => _esercizi = [..._esercizi]..removeAt(i),
                              ),
                            },
                            itemBuilder: (_) => [
                              if (i > 0)
                                PopupMenuItem(
                                  value: 'su',
                                  child: Text(l10n.spostaSu),
                                ),
                              if (i < _esercizi.length - 1)
                                PopupMenuItem(
                                  value: 'giu',
                                  child: Text(l10n.spostaGiu),
                                ),
                              PopupMenuItem(
                                value: 'via',
                                child: Text(l10n.togli),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _aggiungi,
              icon: const Icon(Icons.add_rounded),
              label: Text(l10n.aggiungiEsercizio2),
            ),
            if (!vuoto) ...[
              TitoloSezione(l10n.crcTempiPronti),
              Text(l10n.crcTempiProntiSpiega, style: t.bodySmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (lavoro, recupero) in tempiPronti)
                    ChoiceChip(
                      label: Text(
                        lavoro == 20 && recupero == 10
                            ? '20/10 · Tabata'
                            : '$lavoro/$recupero',
                      ),
                      selected:
                          _recupero == recupero &&
                          _esercizi.every(
                            (e) =>
                                e.ripetizioni ==
                                conTempo(e.ripetizioni, lavoro),
                          ),
                      onSelected: (_) => _tempi(lavoro, recupero),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                descriviCircuito(_pronti),
                textAlign: TextAlign.center,
                style: t.titleSmall,
              ),
            ],
            const SizedBox(height: 16),
            if (_inElenco)
              PulsantePrincipale(
                icona: Icons.check_rounded,
                testo: l10n.fatto,
                onPressed: vuoto ? null : _salva,
              )
            else ...[
              PulsantePrincipale(
                icona: Icons.play_arrow_rounded,
                testo: l10n.brkSalvaEInizia,
                onPressed: vuoto ? null : () => _salva(avvia: true),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: vuoto ? null : _salva,
                child: Text(l10n.salva),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Un valore con i tasti meno e più.
class _Passetti extends StatelessWidget {
  final String testo;
  final String valore;
  final VoidCallback? meno;
  final VoidCallback? piu;
  const _Passetti({
    required this.testo,
    required this.valore,
    required this.meno,
    required this.piu,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(testo)),
      IconButton.filledTonal(
        tooltip: l10n.crcMeno(testo),
        onPressed: meno,
        icon: const Icon(Icons.remove_rounded),
      ),
      SizedBox(
        width: 64,
        child: Text(
          valore,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.cifreFisse,
        ),
      ),
      IconButton.filledTonal(
        tooltip: l10n.crcPiu(testo),
        onPressed: piu,
        icon: const Icon(Icons.add_rounded),
      ),
    ],
  );
}
