import 'package:flutter/material.dart';

import '../app_state.dart';
import '../attivita.dart';
import '../avviso.dart';
import '../brick.dart';
import '../dati_live.dart';
import '../esecuzione.dart';
import '../l10n/lingua.dart';
import '../l10n/vocabolario.dart';
import '../models.dart';
import '../percorso.dart';
import '../pulse.dart';
import '../scheda.dart';
import '../widgets.dart';
import 'altra_attivita_sheet.dart';
import 'brick_in_corso_screen.dart';
import 'calendar_screen.dart';
import 'schede_screen.dart';
import 'workout_screen.dart';

/// "Bici → Corsa": gli sport del brick in ordine.
String sportInFila(Iterable<String> sport) => sport.map(mostra).join(' → ');

/// I brick creati: farli partire, metterli in calendario, cambiarli.
class BrickScreen extends StatelessWidget {
  final AppState state;
  const BrickScreen({super.key, required this.state});

  void _apri(BuildContext context, [Brick? b]) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EditorBrickScreen(state: state, brick: b),
    ),
  );

  Future<void> _programma(BuildContext context, Brick b) async {
    final messenger = ScaffoldMessenger.of(context);
    final oggi = soloData(DateTime.now());
    final d = await showDatePicker(
      context: context,
      initialDate: oggi,
      firstDate: oggi,
      lastDate: oggi.add(const Duration(days: 365)),
    );
    if (d == null) return;
    await state.programmaBrick(b.id, d);
    messenger.showSnackBar(
      avviso(content: Text(l10n.brkInCalendario(b.nome, dataLunga(d)))),
    );
  }

  Future<void> _elimina(BuildContext context, Brick b) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.brkEliminare(b.nome)),
        content: Text(l10n.brkEliminareTesto),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l10n.annulla),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(l10n.elimina),
          ),
        ],
      ),
    );
    if (si == true) await state.eliminaBrick(b.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      bottomNavigationBar: const MargineBarraSistema(),
      appBar: AppBar(title: Text(l10n.brkTitolo)),
      body: ListenableBuilder(
        listenable: state,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(l10n.brkSpiegazione, style: t.bodyMedium),
            const SizedBox(height: 16),
            for (final b in state.brick)
              SuperficiePulse(
                margine: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                child: RigaPulse(
                  segno: const IconaQuadrata(Icons.swap_horiz_rounded),
                  titolo: b.nome,
                  sottotitolo: sportInFila(b.parti.map(nomeParte)),
                  linea: false,
                  onTap: () => _apri(context, b),
                  fine: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filledTonal(
                        tooltip: l10n.inizia2,
                        onPressed: () => avviaBrick(context, state, b),
                        icon: const Icon(Icons.play_arrow_rounded),
                      ),
                      PopupMenuButton<String>(
                        tooltip: mostra('Altro'),
                        onSelected: (v) => switch (v) {
                          'data' => _programma(context, b),
                          'modifica' => _apri(context, b),
                          _ => _elimina(context, b),
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'data',
                            child: Text(l10n.brkMettiInCalendario),
                          ),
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
              testo: l10n.brkCrea,
              onPressed: () => _apri(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// Crea o cambia un brick: il nome e gli sport, uno dopo l'altro.
class EditorBrickScreen extends StatefulWidget {
  final AppState state;
  final Brick? brick;
  const EditorBrickScreen({super.key, required this.state, this.brick});

  @override
  State<EditorBrickScreen> createState() => _EditorBrickScreenState();
}

class _EditorBrickScreenState extends State<EditorBrickScreen> {
  late final _nome = TextEditingController(text: widget.brick?.nome ?? '');
  late List<ParteBrick> _parti = [...?widget.brick?.parti];
  late final String _id =
      widget.brick?.id ?? 'b${DateTime.now().millisecondsSinceEpoch}';
  bool _cambiato = false;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _imposta(List<ParteBrick> parti) => setState(() {
    _parti = parti;
    _cambiato = true;
  });

  void _cambia(int i, ParteBrick p) => _imposta([..._parti]..[i] = p);

  void _sposta(int i, int verso) {
    final l = [..._parti];
    l.insert(i + verso, l.removeAt(i));
    _imposta(l);
  }

  Future<void> _aggiungi() async {
    final scelta = await scegliAttivitaLibera(
      context,
      titolo: l10n.brkCheSport,
      sottotitolo: _parti.isEmpty ? l10n.brkSiParteDa : l10n.brkSiAggiunge,
    );
    if (scelta == null || !mounted) return;
    var (sport, tipo, nome) = scelta;
    var conGps = false;
    if (stessoSport(sport, sportAttivitaLibera)) {
      final altra = await chiediAltraAttivita(context, widget.state);
      if (altra == null || !mounted) return;
      (tipo, conGps) = altra;
      nome = tipo;
    }
    _imposta([
      ..._parti,
      ParteBrick(sport: sport, tipo: tipo, nome: nome, conGps: conGps),
    ]);
  }

  Brick get _brick => Brick(
    id: _id,
    nome: _nome.text.trim().isEmpty
        ? sportInFila(_parti.map(nomeParte))
        : nomeConSport(_nome.text.trim()),
    parti: _parti,
  );

  Future<void> _salva({bool avvia = false}) async {
    final navigator = Navigator.of(context);
    final b = _brick;
    await widget.state.salvaBrick(b);
    if (!mounted) return;
    setState(() => _cambiato = false);
    if (avvia) {
      avviaBrick(context, widget.state, b);
    } else {
      navigator.pop();
    }
  }

  Future<void> _uscita() async {
    final navigator = Navigator.of(context);
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.brkUscireSenzaSalvare),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l10n.annulla),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(l10n.esci),
          ),
        ],
      ),
    );
    if (si == true && mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final valido = _brick.valido;
    return PopScope(
      canPop: !_cambiato,
      onPopInvokedWithResult: (fatto, _) {
        if (!fatto) _uscita();
      },
      child: Scaffold(
        bottomNavigationBar: const MargineBarraSistema(),
        appBar: AppBar(
          title: Text(widget.brick == null ? l10n.brkCrea : l10n.brkModifica),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _nome,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.nome,
                hintText: _parti.isEmpty
                    ? l10n.brkEsNome
                    : sportInFila(_parti.map(nomeParte)),
              ),
              onChanged: (_) => setState(() => _cambiato = true),
            ),
            const SizedBox(height: 16),
            for (final (i, p) in _parti.indexed) ...[
              if (i > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    '↓ ${l10n.brkCambio(i)}',
                    textAlign: TextAlign.center,
                    style: t.labelLarge,
                  ),
                ),
              _ParteCard(
                state: widget.state,
                parte: p,
                cambia: (n) => _cambia(i, n),
                su: i > 0 ? () => _sposta(i, -1) : null,
                giu: i < _parti.length - 1 ? () => _sposta(i, 1) : null,
                togli: () => _imposta([..._parti]..removeAt(i)),
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _aggiungi,
              icon: const Icon(Icons.add_rounded),
              label: Text(l10n.brkAggiungiSport),
            ),
            if (!valido)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l10n.brkServonoDue,
                  textAlign: TextAlign.center,
                  style: t.bodySmall,
                ),
              ),
            const SizedBox(height: 20),
            PulsantePrincipale(
              icona: Icons.play_arrow_rounded,
              testo: l10n.brkSalvaEInizia,
              onPressed: valido ? () => _salva(avvia: true) : null,
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: valido ? _salva : null,
              child: Text(l10n.salva),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Modo { libera, tempo, passi }

/// Una parte del brick: libera, a tempo o con esercizi (o passi) precisi.
class _ParteCard extends StatefulWidget {
  final AppState state;
  final ParteBrick parte;
  final ValueChanged<ParteBrick> cambia;
  final VoidCallback? su;
  final VoidCallback? giu;
  final VoidCallback togli;
  const _ParteCard({
    required this.state,
    required this.parte,
    required this.cambia,
    required this.su,
    required this.giu,
    required this.togli,
  });

  @override
  State<_ParteCard> createState() => _ParteCardState();
}

class _ParteCardState extends State<_ParteCard> {
  /// "Esercizi" scelto ma ancora vuoto: l'elenco si apre lo stesso.
  bool _passiAperti = false;

  ParteBrick get p => widget.parte;

  _Modo get _modo => p.esercizi.isNotEmpty || _passiAperti
      ? _Modo.passi
      : p.durataMin > 0
      ? _Modo.tempo
      : _Modo.libera;

  void _scegli(_Modo m) {
    setState(() => _passiAperti = m == _Modo.passi);
    widget.cambia(
      p.copyWith(
        esercizi: m == _Modo.passi ? p.esercizi : const [],
        durataMin: m == _Modo.tempo ? 30 : 0,
      ),
    );
  }

  /// Le sedute già pronte di questo sport: il piano dei prossimi giorni e i
  /// giorni delle schede; per la forza anche i circuiti salvati.
  List<(String, List<EsercizioScheda>)> get _pronte {
    final oggi = soloData(DateTime.now());
    final fine = oggi.add(const Duration(days: 14));
    return [
      for (final r in widget.state.piano)
        if (stessoSport(r.sport, p.sport) &&
            !r.data.isBefore(oggi) &&
            !r.data.isAfter(fine))
          if (widget.state.passiSeduta(r.data, r.sport, r.tipo) case final passi
              when passi.isNotEmpty)
            (
              '${titoloSessione(r.sport, r.tipo)} · '
                  '${quandoGiorno(r.data, oggi)}',
              [for (final x in passi) esercizioDaPasso(x, p.sport)],
            ),
      for (final s in widget.state.schede)
        if (stessoSport(s.sport, p.sport) && !s.archiviata)
          for (final g in s.giorni)
            if (g.esercizi.isNotEmpty) ('${s.nome} · ${g.nome}', g.esercizi),
      if (stessoSport(p.sport, 'Forza'))
        for (final c in widget.state.circuiti)
          ('${l10n.circuito} · ${c.nome}', c.esercizi),
    ];
  }

  Future<void> _copia() async {
    final pronte = _pronte;
    final scelta = await showModalBottomSheet<List<EsercizioScheda>>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(c).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Text(
                l10n.brkCopiaSeduta,
                style: Theme.of(c).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              for (final (nome, e) in pronte)
                RigaPulse(
                  segno: IconaQuadrata(
                    iconaSport(p.sport),
                    colore: coloreSport(p.sport),
                  ),
                  titolo: nome,
                  onTap: () => Navigator.pop(c, e),
                ),
            ],
          ),
        ),
      ),
    );
    if (scelta == null) return;
    widget.cambia(p.copyWith(esercizi: [...scelta]));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final forza = stessoSport(p.sport, 'Forza');
    final conAttrezzo =
        sportConPercorso(p.sport, p.tipo) && !stessoSport(p.sport, 'Nuoto');
    final modo = _modo;
    return SuperficiePulse(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconaQuadrata(iconaSport(p.sport), colore: coloreSport(p.sport)),
              const SizedBox(width: 14),
              Expanded(child: Text(mostra(nomeParte(p)), style: t.titleMedium)),
              if (widget.su != null)
                IconButton(
                  tooltip: l10n.spostaSu,
                  onPressed: widget.su,
                  icon: const Icon(Icons.arrow_upward_rounded),
                ),
              if (widget.giu != null)
                IconButton(
                  tooltip: l10n.spostaGiu,
                  onPressed: widget.giu,
                  icon: const Icon(Icons.arrow_downward_rounded),
                ),
              IconButton(
                tooltip: l10n.togli,
                onPressed: widget.togli,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final (m, testo) in [
                (_Modo.libera, l10n.brkLibera),
                (_Modo.tempo, l10n.brkATempo),
                if (conPassiPropri(p.sport))
                  (_Modo.passi, forza ? l10n.brkEsercizi : l10n.brkPassi),
              ])
                ChoiceChip(
                  label: Text(testo),
                  selected: modo == m,
                  onSelected: (_) => modo == m ? null : _scegli(m),
                ),
            ],
          ),
          if (modo == _Modo.libera)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(l10n.brkLiberaSpiega, style: t.bodySmall),
            ),
          if (modo == _Modo.tempo)
            Row(
              children: [
                Expanded(child: Text(l10n.quantiMinuti(p.durataMin))),
                IconButton.filledTonal(
                  tooltip: l10n.brkMenoMinuti,
                  onPressed: p.durataMin > 5
                      ? () => widget.cambia(
                          p.copyWith(durataMin: p.durataMin - 5),
                        )
                      : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                IconButton.filledTonal(
                  tooltip: l10n.brkPiuMinuti,
                  onPressed: p.durataMin < 600
                      ? () => widget.cambia(
                          p.copyWith(durataMin: p.durataMin + 5),
                        )
                      : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
          if (modo == _Modo.passi) ...[
            const SizedBox(height: 8),
            ElencoEsercizi(
              state: widget.state,
              sport: p.sport,
              esercizi: p.esercizi,
              cambia: (e) => widget.cambia(p.copyWith(esercizi: e)),
            ),
            if (_pronte.isNotEmpty)
              TextButton.icon(
                onPressed: _copia,
                icon: const Icon(Icons.content_copy_rounded),
                label: Text(l10n.brkCopiaSeduta),
              ),
          ],
          if (conAttrezzo)
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.indoor2(attrezzoAlChiuso(p.sport))),
                value: p.alChiuso,
                onChanged: (v) => widget.cambia(p.copyWith(alChiuso: v)),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Brick fatti

/// Tempo totale, le parti e i cambi, nell'ordine in cui si sono fatti.
class RiepilogoBrick extends StatelessWidget {
  final AppState state;
  final BrickFatto fatto;
  const RiepilogoBrick({super.key, required this.state, required this.fatto});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          fmtTimer(fatto.totale),
          style: t.displaySmall?.cifreFisse,
          textAlign: TextAlign.center,
        ),
        Text(l10n.tempoTotale, style: t.bodySmall, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        SuperficiePulse(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              for (final (i, x) in fatto.tappe.indexed) ...[
                if (i > 0)
                  RigaPulse(
                    segno: const IconaQuadrata(Icons.swap_horiz_rounded),
                    titolo: l10n.brkCambio(i),
                    fine: Text(
                      fmtTimer(x.cambio),
                      style: t.titleSmall?.cifreFisse,
                    ),
                  ),
                () {
                  final s = sessioneDiTappa(x, state.sessioni);
                  return RigaPulse(
                    segno: IconaQuadrata(
                      iconaSport(x.sport),
                      colore: coloreSport(x.sport),
                    ),
                    titolo: titoloSessione(x.sport, s?.tipo ?? x.tipo),
                    sottotitolo: s == null
                        ? null
                        : [
                            if (s.distanzaKm > 0) fmtKm(s.distanzaKm),
                            if (ritmo(s) case final r?)
                              '${fmtRitmo(s.sport, r)} ${unitaRitmo(s.sport)}',
                            if (s.potenzaMedia > 0) '${s.potenzaMedia} W',
                            if (s.fcMedia > 0) '♥ ${s.fcMedia}',
                          ].join(' · '),
                    linea: i < fatto.tappe.length - 1,
                    onTap: s == null
                        ? null
                        : () => apriSvolta(context, state, s),
                    fine: Text(
                      fmtTimer(x.tempo),
                      style: t.titleSmall?.cifreFisse,
                    ),
                  );
                }(),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Un brick dello storico.
class BrickFattoScreen extends StatelessWidget {
  final AppState state;
  final BrickFatto fatto;
  const BrickFattoScreen({super.key, required this.state, required this.fatto});

  Future<void> _elimina(BuildContext context) async {
    final navigator = Navigator.of(context);
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.brkEliminare(fatto.nome)),
        content: Text(l10n.brkEliminareFattoTesto),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l10n.annulla),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(l10n.elimina),
          ),
        ],
      ),
    );
    if (si != true) return;
    navigator.pop();
    await state.eliminaBrickFatto(fatto);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: const MargineBarraSistema(),
    appBar: AppBar(
      title: Text(fatto.nome),
      actions: [
        IconButton(
          tooltip: l10n.elimina,
          onPressed: () => _elimina(context),
          icon: const Icon(Icons.delete_outline_rounded),
        ),
      ],
    ),
    body: ListenableBuilder(
      listenable: state,
      builder: (_, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [RiepilogoBrick(state: state, fatto: fatto)],
      ),
    ),
  );
}

/// Nella scheda del giorno: il brick fatto, una riga sola per tutto.
class RigaBrickFatto extends StatelessWidget {
  final AppState state;
  final BrickFatto fatto;
  const RigaBrickFatto({super.key, required this.state, required this.fatto});

  @override
  Widget build(BuildContext context) => RigaPulse(
    segno: const IconaQuadrata(Icons.check_rounded, evidenza: true),
    titolo: fatto.nome,
    sottotitolo: [
      sportInFila(fatto.tappe.map((x) => x.sport)),
      fmtTimer(fatto.totale),
    ].join(' · '),
    linea: false,
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BrickFattoScreen(state: state, fatto: fatto),
      ),
    ),
  );
}

/// Nella scheda del giorno: il brick in programma.
class RigaBrickPrevisto extends StatelessWidget {
  final AppState state;
  final Brick brick;
  final DateTime giorno;
  const RigaBrickPrevisto({
    super.key,
    required this.state,
    required this.brick,
    required this.giorno,
  });

  @override
  Widget build(BuildContext context) {
    final passato = giorno.isBefore(soloData(DateTime.now()));
    return RigaPulse(
      segno: const IconaQuadrata(Icons.swap_horiz_rounded),
      titolo: brick.nome,
      sottotitolo: [
        sportInFila(brick.parti.map(nomeParte)),
        if (passato) l10n.nonFatto,
      ].join(' · '),
      linea: false,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EditorBrickScreen(state: state, brick: brick),
        ),
      ),
      fine: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: l10n.brkTogliDalGiorno,
            onPressed: () => state.togliBrickDal(brick.id, giorno),
            icon: const Icon(Icons.close_rounded),
          ),
          if (!passato)
            IconButton.filledTonal(
              tooltip: l10n.inizia2,
              onPressed: () => avviaBrick(context, state, brick),
              icon: const Icon(Icons.play_arrow_rounded),
            ),
        ],
      ),
    );
  }
}
