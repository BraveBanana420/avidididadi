import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../avviso.dart';
import '../circuito.dart';
import '../esecuzione.dart';
import '../esercizi.dart';
import '../models.dart';
import '../l10n/lingua.dart';
import '../l10n/vocabolario.dart';
import '../pulse.dart';
import '../registro_forza.dart';
import '../scheda.dart';
import '../widgets.dart';
import 'schede_screen.dart';
import 'altre_pagine.dart';
import 'esecuzione_screen.dart';
import 'hero_seduta.dart';
import 'sezioni_seduta.dart';

/// "4 giri · 5 esercizi · circa 12 min": un circuito in una riga.
String descriviCircuito(List<EsercizioScheda> esercizi) => [
  ..._formula(esercizi),
  // AMRAP ed EMOM dicono già i loro minuti.
  if (esercizi.first.modoCircuito == ModoCircuito.giri)
    l10n.crcCirca(_minuti(passiCircuito('', esercizi))),
].join(' · ');

/// Come [descriviCircuito], per un circuito che si fa da solo: la durata conta
/// anche riscaldamento e defaticamento.
String descriviDaSolo(AppState state, Circuito c) => [
  ..._formula(c.esercizi),
  l10n.crcInTutto(_minuti(_interi(state, c))),
].join(' · ');

List<String> _formula(List<EsercizioScheda> esercizi) => [
  formulaCircuito(
    esercizi.first.modoCircuito,
    giri: esercizi.first.serie,
    minuti: esercizi.first.minutiCircuito,
    esercizi: esercizi.length,
  ),
  quantiEsercizi(esercizi.length),
];

int _minuti(List<WorkoutStep> passi) =>
    (durataStimata(passi).inSeconds / 60).ceil();

List<WorkoutStep> _interi(AppState state, Circuito c) => passiCircuitoInteri(
  c,
  catalogo: state.esercizi,
  attrezzatura: state.attrezzatura,
);

/// I circuiti salvati: farli partire, cambiarli, crearne di nuovi.
class CircuitiScreen extends StatelessWidget {
  final AppState state;
  const CircuitiScreen({super.key, required this.state});

  void _apri(BuildContext context, [Circuito? c]) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EditorCircuitoScreen(state: state, circuito: c),
    ),
  );

  Future<void> _programma(BuildContext context, Circuito c) async {
    final messenger = ScaffoldMessenger.of(context);
    final oggi = soloData(DateTime.now());
    final d = await showDatePicker(
      context: context,
      initialDate: oggi,
      firstDate: oggi,
      lastDate: oggi.add(const Duration(days: 365)),
    );
    if (d == null) return;
    await state.programmaCircuito(c.id, d);
    messenger.showSnackBar(
      avviso(content: Text(l10n.brkInCalendario(c.nome, dataLunga(d)))),
    );
  }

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
                  sottotitolo: descriviDaSolo(state, c),
                  linea: false,
                  onTap: () => _guarda(context, state, c),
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
                        onSelected: (v) => switch (v) {
                          'data' => _programma(context, c),
                          'modifica' => _apri(context, c),
                          _ => _elimina(context, c),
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
      passi: _interi(state, c),
    );

void _guarda(BuildContext context, AppState state, Circuito c) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SessioneCircuitoScreen(state: state, circuito: c),
      ),
    );

/// Il circuito com'è da fare: riscaldamento, giri e defaticamento, ognuno con
/// le figure dei suoi esercizi. Da qui si parte o si cambia.
class SessioneCircuitoScreen extends StatelessWidget {
  final AppState state;
  final Circuito circuito;
  const SessioneCircuitoScreen({
    super.key,
    required this.state,
    required this.circuito,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      // Dopo "Modifica" vale quello appena salvato.
      final c =
          state.circuiti.where((x) => x.id == circuito.id).firstOrNull ??
          circuito;
      final primo = c.esercizi.first;
      final passi = _interi(state, c);
      final aGiri = primo.modoCircuito == ModoCircuito.giri;
      return Scaffold(
        appBar: AppBar(title: Text(c.nome)),
        bottomNavigationBar: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            16 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Row(
            spacing: 12,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 60)),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        EditorCircuitoScreen(state: state, circuito: c),
                  ),
                ),
                icon: const Icon(Icons.edit_rounded),
                label: Text(l10n.modifica),
              ),
              Expanded(
                child: PulsantePrincipale(
                  icona: Icons.play_arrow_rounded,
                  testo: l10n.inizia2,
                  onPressed: () => avviaCircuito(context, state, c),
                ),
              ),
            ],
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: [
            Text(
              l10n.crcInTutto(_minuti(passi)),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            SezioneContorno(
              state: state,
              passi: passi,
              tipo: TipoSezione.riscaldamento,
            ),
            SezioneSeduta(
              titolo: l10n.circuito,
              sottotitolo: [
                descriviCircuito(c.esercizi),
                if (aGiri && primo.recuperoS > 0)
                  l10n.recuperoS(primo.recuperoS),
                if (aGiri && primo.recuperoGiriS > 0)
                  l10n.crcRecuperoGiri(primo.recuperoGiriS),
              ].join(' · '),
              child: GrigliaEsercizi(
                state: state,
                passi: passiCircuito(c.nome, c.esercizi),
              ),
            ),
            SezioneContorno(
              state: state,
              passi: passi,
              tipo: TipoSezione.defaticamento,
            ),
          ],
        ),
      );
    },
  );
}

/// "23 minuti · Giri fissi · 4 giri · 5 esercizi": accanto al tempo il tipo,
/// che dal nome ("Tabata", "HIIT") non si capisce. AMRAP ed EMOM lo dicono già.
String _suOggi(AppState state, Circuito c) => [
  l10n.quantiMinuti(_minuti(_interi(state, c))),
  if (c.esercizi.first.modoCircuito == ModoCircuito.giri) l10n.crcAGiri,
  ..._formula(c.esercizi),
].join(' · ');

/// Il circuito da fare, in grande come una seduta di forza del piano.
class HeroCircuito extends StatelessWidget {
  final AppState state;
  final Circuito circuito;
  final String etichetta;
  const HeroCircuito({
    super.key,
    required this.state,
    required this.circuito,
    required this.etichetta,
  });

  @override
  Widget build(BuildContext context) => SchedaHero(
    icona: iconaSport('Forza'),
    etichetta: etichetta,
    titolo: circuito.nome,
    sottotitolo: _suOggi(state, circuito),
    spiegazione: switch (circuito.esercizi.first.modoCircuito) {
      ModoCircuito.giri => l10n.crcSpiegazione,
      ModoCircuito.amrap => l10n.crcAmrapSpiega,
      ModoCircuito.emom => l10n.crcEmomSpiega,
    },
    onInizia: () => avviaCircuito(context, state, circuito),
    onDettagli: () => _guarda(context, state, circuito),
  );
}

/// Nella scheda del giorno: il circuito in programma accanto ad altro (o uno
/// passato non fatto), come le altre sedute di forza.
class RigaCircuitoPrevisto extends StatelessWidget {
  final AppState state;
  final Circuito circuito;
  final DateTime giorno;
  const RigaCircuitoPrevisto({
    super.key,
    required this.state,
    required this.circuito,
    required this.giorno,
  });

  @override
  Widget build(BuildContext context) {
    final passato = giorno.isBefore(soloData(DateTime.now()));
    return RigaPulse(
      segno: IconaQuadrata(iconaSport('Forza'), colore: coloreSport('Forza')),
      titolo: circuito.nome,
      sottotitolo: [
        _suOggi(state, circuito),
        if (passato) l10n.nonFatto,
      ].join(' · '),
      linea: false,
      onTap: () => _guarda(context, state, circuito),
      // Si toglie da "Cambia gli allenamenti", come le altre sessioni.
      fine: passato
          ? null
          : IconButton.filledTonal(
              tooltip: l10n.inizia2,
              onPressed: () => avviaCircuito(context, state, circuito),
              icon: const Icon(Icons.play_arrow_rounded),
            ),
    );
  }
}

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
  late ModoCircuito _modo =
      _esercizi.firstOrNull?.modoCircuito ?? ModoCircuito.giri;
  // Un AMRAP non ha giri né recuperi suoi: se si cambia modo si parte dai
  // valori di sempre.
  late int _giri = _modo == ModoCircuito.amrap
      ? 3
      : _esercizi.firstOrNull?.serie ?? 3;
  late int _minuti = _modo == ModoCircuito.amrap
      ? _esercizi.first.minutiCircuito
      : 12;
  late int _recupero = _modo == ModoCircuito.giri
      ? _esercizi.firstOrNull?.recuperoS ?? 15
      : 15;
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
    modo: _modo,
    minuti: _minuti,
  );

  /// Riscaldamento e defaticamento dell'assistente restano anche cambiando il
  /// resto.
  Circuito get _circuito =>
      (widget.circuito ?? Circuito(id: _id, nome: '')).copyWith(
        nome: _nome.text.trim().isEmpty ? l10n.circuito : _nome.text.trim(),
        esercizi: _pronti,
      );

  late final _perId = {for (final e in widget.state.esercizi) e.id: e};

  /// Appena scelto l'esercizio si decide quanto farne.
  Future<void> _aggiungi() async {
    final scelto = await Navigator.of(context).push<EsercizioScheda>(
      MaterialPageRoute(
        builder: (_) => SceltaEsercizioScreen(state: widget.state),
      ),
    );
    if (scelto == null || !mounted) return;
    final catalogo = _perId[scelto.esercizio];
    final e = await _quantoFarne(
      context,
      scelto.copyWith(
        ripetizioni: quantoIniziale(catalogo),
        circuito: _esercizi.firstOrNull?.circuito ?? 1,
      ),
      catalogo,
    );
    if (e == null || !mounted) return;
    _cambia(() => _esercizi = [..._esercizi, e]);
  }

  Future<void> _modifica(int i) async {
    final e = await _quantoFarne(
      context,
      _esercizi[i],
      _perId[_esercizi[i].esercizio],
    );
    if (e == null || !mounted) return;
    _cambia(() => _esercizi = [..._esercizi]..[i] = e);
  }

  void _sposta(int i, int verso) => _cambia(() {
    final l = [..._esercizi];
    l.insert(i + verso, l.removeAt(i));
    _esercizi = l;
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
    final c = _circuito;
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
    final daSolo = _circuito;
    final interi = vuoto
        ? const <WorkoutStep>[]
        : _interi(widget.state, daSolo);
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
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final (m, testo) in [
                  (ModoCircuito.giri, l10n.crcAGiri),
                  (ModoCircuito.amrap, 'AMRAP'),
                  (ModoCircuito.emom, 'EMOM'),
                ])
                  ChoiceChip(
                    label: Text(testo),
                    selected: _modo == m,
                    onSelected: (_) {
                      if (_modo != m) _cambia(() => _modo = m);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(switch (_modo) {
              ModoCircuito.giri => l10n.crcAGiriSpiega,
              ModoCircuito.amrap => l10n.crcAmrapSpiega,
              ModoCircuito.emom => l10n.crcEmomSpiega,
            }, style: t.bodySmall),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const GlossarioScreen(),
                  ),
                ),
                icon: const Icon(Icons.menu_book_rounded),
                label: Text(l10n.paroleDellAllenamento),
              ),
            ),
            const SizedBox(height: 12),
            SuperficiePulse(
              child: Column(
                spacing: 8,
                children: [
                  if (_modo == ModoCircuito.amrap)
                    _Passetti(
                      testo: l10n.crcMinuti,
                      valore: '$_minuti',
                      meno: _minuti > 1 ? () => _cambia(() => _minuti--) : null,
                      piu: _minuti < minutiMaxAmrap
                          ? () => _cambia(() => _minuti++)
                          : null,
                    )
                  else
                    _Passetti(
                      testo: l10n.crcGiri,
                      valore: '$_giri',
                      meno: _giri > 1 ? () => _cambia(() => _giri--) : null,
                      piu: _giri < giriMax
                          ? () => _cambia(() => _giri++)
                          : null,
                    ),
                  if (_modo == ModoCircuito.giri)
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
                  // Da solo, dopo un AMRAP o un EMOM non viene più niente.
                  if (_modo == ModoCircuito.giri || _inElenco)
                    _Passetti(
                      testo: _modo == ModoCircuito.giri
                          ? l10n.crcTraGiri
                          : l10n.crcAllaFine,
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
            if (!vuoto && !_inElenco)
              SezioneContorno(
                state: widget.state,
                passi: interi,
                tipo: TipoSezione.riscaldamento,
                aperta: false,
              ),
            TitoloSezione(_inElenco ? l10n.esercizi : l10n.circuito),
            if (vuoto)
              Text(l10n.crcVuoto, style: t.bodySmall)
            else
              SuperficiePulse(
                padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: [
                      for (final (i, e) in _esercizi.indexed)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: SizedBox(
                            width: 72,
                            child: FiguraEsercizio(
                              state: widget.state,
                              esercizio: _perId[e.esercizio],
                            ),
                          ),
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
            if (!vuoto && !_inElenco)
              SezioneContorno(
                state: widget.state,
                passi: interi,
                tipo: TipoSezione.defaticamento,
                aperta: false,
              ),
            if (!vuoto) ...[
              const SizedBox(height: 16),
              Text(
                _inElenco
                    ? descriviCircuito(daSolo.esercizi)
                    : descriviDaSolo(widget.state, daSolo),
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

/// Quanto farne in ogni giro: ripetizioni o secondi, ed eventualmente per lato.
/// Restituisce l'esercizio cambiato, null se si chiude senza "Fatto".
Future<EsercizioScheda?> _quantoFarne(
  BuildContext context,
  EsercizioScheda e,
  Esercizio? catalogo,
) => showModalBottomSheet<EsercizioScheda>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _QuantoSheet(e, catalogo),
);

class _QuantoSheet extends StatefulWidget {
  final EsercizioScheda esercizio;
  final Esercizio? catalogo;
  const _QuantoSheet(this.esercizio, this.catalogo);

  @override
  State<_QuantoSheet> createState() => _QuantoSheetState();
}

class _QuantoSheetState extends State<_QuantoSheet> {
  late final Quanto _prima = quantoDa(widget.esercizio.ripetizioni);
  late bool _secondi = _prima.secondi;
  // Un lato alla volta: si conta sempre per lato, anche se era scritto senza.
  late bool _lato = _prima.lato || (widget.catalogo?.lati ?? false);
  late final _numero = TextEditingController(text: '${_prima.numero}');
  late final _kg = TextEditingController(
    text: widget.esercizio.kg.map(fmtKg).join(' '),
  );
  late final _note = TextEditingController(text: widget.esercizio.note);

  @override
  void dispose() {
    _numero.dispose();
    _kg.dispose();
    _note.dispose();
    super.dispose();
  }

  int get _n =>
      (int.tryParse(_numero.text.trim()) ?? _prima.numero).clamp(1, 600);

  void _passo(int verso) => setState(() {
    final passo = _secondi ? 5 : 1;
    _numero.text = '${(_n + verso * passo).clamp(1, 600)}';
  });

  /// Cambiando unità il numero di prima non ha più senso.
  void _unita(bool secondi) => setState(() {
    _secondi = secondi;
    _numero.text = secondi == _prima.secondi
        ? '${_prima.numero}'
        : secondi
        ? '30'
        : '12';
  });

  void _fatto() {
    final q = (numero: _n, secondi: _secondi, lato: _lato);
    Navigator.pop(
      context,
      widget.esercizio.copyWith(
        // Non toccato: resta com'era scritto, per esempio "8-10".
        ripetizioni: q == _prima
            ? widget.esercizio.ripetizioni
            : scriviQuanto(q),
        kg: leggiKgSerie(_kg.text),
        note: _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + spazioInBasso(context)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(widget.esercizio.nome, style: t.titleLarge),
            Text(l10n.crcOgniGiro, style: t.bodySmall),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text(l10n.ripetizioni)),
                ButtonSegment(value: true, label: Text(l10n.secondi)),
              ],
              selected: {_secondi},
              onSelectionChanged: (s) => _unita(s.first),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 12,
              children: [
                IconButton.filledTonal(
                  tooltip: l10n.crcMeno(l10n.ripetizioni),
                  onPressed: () => _passo(-1),
                  icon: const Icon(Icons.remove_rounded),
                ),
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _numero,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textAlign: TextAlign.center,
                    style: t.headlineMedium?.cifreFisse,
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: l10n.crcPiu(l10n.ripetizioni),
                  onPressed: () => _passo(1),
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.crcPerLato),
                subtitle: Text(l10n.crcPerLatoSpiega),
                value: _lato,
                onChanged: (v) => setState(() => _lato = v),
              ),
            ),
            TextField(
              controller: _kg,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: l10n.kg3),
            ),
            TextField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l10n.notePersonalTrainer),
            ),
            PulsantePrincipale(
              onPressed: _fatto,
              icona: Icons.check_rounded,
              testo: l10n.fatto,
            ),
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
