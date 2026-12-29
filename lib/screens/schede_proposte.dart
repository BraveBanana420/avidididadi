import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../avviso.dart';
import '../agente_esterno.dart';
import '../allenamento_agente.dart';
import '../allenamento_arrampicata.dart';
import '../app_state.dart';
import '../assistente.dart';
import '../brick.dart';
import '../brick_agente.dart';
import '../circuito.dart';
import '../circuito_agente.dart';
import '../esercizi.dart';
import '../esecuzione.dart';
import '../forza_agente.dart';
import '../models.dart';
import '../potenza.dart';
import '../scheda.dart';
import '../dati_live.dart';
import '../widgets.dart';
import 'circuito_screen.dart';
import 'allenamenti_arrampicata_screen.dart';
import 'profilo_allenamento.dart';
import '../l10n/lingua.dart';
import '../l10n/vocabolario.dart';

// Anteprime delle proposte del coach (chat con la chiave API) e
// dell'assistente esterno: allenamenti passo per passo, piano nuovo e
// scheda di forza graduale, brick.

/// Anteprima degli allenamenti scritti dall'agente: giorno, durata, passi (in
/// bici con il diagramma dei watt) e conferma.
class SchedaAllenamenti extends StatelessWidget {
  final AppState state;
  final List<AllenamentoAgente> allenamenti;
  final String motivo;
  final MessaggioChat?
  messaggio; // dalla chat del coach; null: assistente esterno
  /// Falso quando la risposta cambia più cose: si applica tutto insieme.
  final bool conPulsante;
  const SchedaAllenamenti({
    super.key,
    this.conPulsante = true,
    required this.state,
    required this.allenamenti,
    required this.motivo,
    this.messaggio,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final oggi = soloData(DateTime.now());
    final zp = state.zonePotenza;
    final passati = allenamenti.where((a) => a.data.isBefore(oggi)).length;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(
              allenamenti.length == 1
                  ? l10n.allenamentoNuovo
                  : l10n.allenamentiNuovi(allenamenti.length),
              style: t.titleSmall,
            ),
            if (motivo.isNotEmpty) Text(motivo, style: t.bodySmall),
            for (final a in allenamenti) ...[
              Text(
                '${titoloSessione(a.sport, a.tipo)} · ${dataLunga(a.data)}'
                '${a.durataMin > 0 ? l10n.min4(a.durataMin) : ''}',
                style: t.titleSmall,
              ),
              Text(a.nome, style: t.bodySmall),
              if (zp != null && stessoSport(a.sport, 'Bici'))
                ProfiloAllenamento(
                  barre: barreDa(blocchiDa(a.passi), zp),
                  zone: zp,
                  altezza: 48,
                ),
              for (final s in a.passi)
                Text(
                  '• ${s.descrizione}: ${intensitaCon(s.riepilogo, a.sport, zp, state.zone)}',
                  style: t.bodySmall,
                ),
              if (state.piano.any(
                (r) =>
                    r.data == a.data &&
                    stessoSport(r.sport, a.sport) &&
                    !a.data.isBefore(oggi),
              ))
                Text(
                  l10n.prendePostoSedutaQuel(mostra(a.sport).toLowerCase()),
                  style: t.bodySmall,
                ),
            ],
            if (passati > 0)
              Text(
                passati == 1
                    ? l10n.unoGiornoPassatoNon
                    : l10n.sonoGiorniPassatiNon(passati),
                style: t.bodySmall,
              ),
            if (messaggio?.applicata ?? state.rispostaApplicata)
              Text(l10n.messoNelCalendario)
            else if (conPulsante)
              FilledButton.icon(
                onPressed: passati == allenamenti.length
                    ? null
                    : () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final n = await state.applicaAllenamentiAgente(
                          allenamenti,
                          da: messaggio,
                        );
                        messenger.showSnackBar(
                          avviso(
                            content: Text(
                              n == 0
                                  ? l10n.nienteMettereDateSono
                                  : n == 1
                                  ? l10n.allenamentoMessoNelCalendario
                                  : l10n.allenamentiMessiNelCalendario(n),
                            ),
                          ),
                        );
                      },
                icon: const Icon(Icons.event_available_rounded),
                label: Text(l10n.mettiNelCalendario),
              ),
          ],
        ),
      ),
    );
  }
}

/// Anteprima di un piano nuovo dell'agente: settimane, problemi, conferma.
class SchedaPiano extends StatelessWidget {
  final AppState state;
  final PianoAgente piano;
  final MessaggioChat?
  messaggio; // dalla chat del coach; null: assistente esterno
  /// Falso quando la risposta cambia più cose: si applica tutto insieme.
  final bool conPulsante;
  const SchedaPiano({
    super.key,
    this.conPulsante = true,
    required this.state,
    required this.piano,
    this.messaggio,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final esito = state.valutaPianoDa(piano);
    final settimane = <DateTime, List<PianoRiga>>{};
    for (final r in esito.sedute) {
      final w = r.data.subtract(Duration(days: r.data.weekday - 1));
      (settimane[w] ??= []).add(r);
    }
    final app = state.assistente.appEsterna;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.pianoNuovo(dataLunga(piano.da)), style: t.titleSmall),
            if (piano.motivo.isNotEmpty) Text(piano.motivo, style: t.bodySmall),
            const SizedBox(height: 8),
            if (messaggio?.applicata ?? state.rispostaApplicata)
              Text(l10n.applicatoTroviNelCalendario)
            else ...[
              Text(
                l10n.seduteSettimaneSostituisceCalendario(
                  esito.sedute.length,
                  settimane.length,
                ),
              ),
              for (final e in settimane.entries.take(3))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l10n.settimana5(
                      e.key.day,
                      e.key.month,
                      e.value
                          .map(
                            (r) =>
                                '${giorniSettimana[r.data.weekday - 1].substring(0, 3)} ${titoloSessione(r.sport, r.tipo)} ${r.durataMin}′',
                          )
                          .join(' · '),
                    ),
                    style: t.bodySmall,
                  ),
                ),
              if (settimane.length > 3)
                Text(l10n.altreSettimane, style: t.bodySmall),
              if (esito.problemi.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.nonApplicabile,
                  style: t.labelLarge?.copyWith(color: scheme.primary),
                ),
                for (final p in esito.problemi.take(6))
                  Text('• $p', style: t.bodySmall),
                if (messaggio != null)
                  Text(l10n.scriviAlCoachCorreggerlo, style: t.bodySmall)
                else
                  TextButton.icon(
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await Clipboard.setData(
                        ClipboardData(
                          text: correzioneAgente(
                            esito.problemi,
                            state.assistente.codiceEsterno,
                          ),
                        ),
                      );
                      messenger.showSnackBar(
                        avviso(
                          content: Text(l10n.copiatoIncollaloCorreggere(app)),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded),
                    label: Text(l10n.copiaProblemi(app)),
                  ),
              ] else if (conPulsante)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: FilledButton.icon(
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final n = await state.applicaPianoAgente(
                        piano,
                        da: messaggio,
                      );
                      messenger.showSnackBar(
                        avviso(
                          content: Text(
                            n == 0
                                ? l10n.pianoNonPiuApplicabile
                                : l10n.pianoApplicatoSeduteNel(n),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: Text(l10n.applicaPiano),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Anteprima degli allenamenti di arrampicata dell'assistente: vanno nella
/// raccolta e, quelli con la data, nel calendario.
class SchedaArrampicata extends StatelessWidget {
  final AppState state;
  final List<PropostaArrampicata> proposte;
  final MessaggioChat?
  messaggio; // dalla chat del coach; null: assistente esterno
  /// Falso quando la risposta cambia più cose: si applica tutto insieme.
  final bool conPulsante;
  const SchedaArrampicata({
    super.key,
    this.conPulsante = true,
    required this.state,
    required this.proposte,
    this.messaggio,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final oggi = soloData(DateTime.now());
    final conData = proposte.where((p) => p.data != null).length;
    final passate = proposte
        .where((p) => p.data != null && p.data!.isBefore(oggi))
        .length;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(
              proposte.length == 1
                  ? l10n.allenamentoArrampicata
                  : l10n.allenamentiArrampicata2(proposte.length),
              style: t.titleSmall,
            ),
            for (final p in proposte) ...[
              Row(
                children: [
                  for (final tipo in p.allenamento.tipi)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(iconaTipoArrampicata(tipo), size: 18),
                    ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      l10n.min2(p.allenamento.nome, p.allenamento.minuti),
                      style: t.titleSmall,
                    ),
                  ),
                ],
              ),
              Text(
                [
                  if (p.allenamento.categoria.isNotEmpty)
                    p.allenamento.categoria,
                  p.data == null
                      ? l10n.nellaRaccolta
                      : l10n.nelCalendario2(dataLunga(p.data!)),
                ].join(' · '),
                style: t.bodySmall,
              ),
              for (final e in p.allenamento.esercizi)
                Text('• ${e.nome}: ${e.riassunto}', style: t.bodySmall),
            ],
            if (passate > 0) Text(l10n.datePassateNonVanno, style: t.bodySmall),
            if (messaggio?.applicata ?? state.rispostaApplicata)
              Text(l10n.salvato)
            else if (conPulsante)
              FilledButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final (salvati, messi) = await state
                      .applicaProposteArrampicata(proposte, da: messaggio);
                  messenger.showSnackBar(
                    avviso(
                      content: Text(
                        [
                          salvati == 1
                              ? l10n.salvatoNegliAllenamentiArrampicata
                              : l10n.salvatiNegliAllenamentiArrampicata(
                                  salvati,
                                ),
                          if (messi > 0)
                            messi == 1
                                ? l10n.unoNelCalendario
                                : l10n.sonoNelCalendario(messi),
                        ].join(' '),
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.save_alt_rounded),
                label: Text(
                  conData > passate ? l10n.salvaMettiNelCalendario : l10n.salva,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Una risposta che cambia più cose (per esempio togliere una seduta e
/// mettere un allenamento preciso): un pulsante solo le applica tutte, così
/// non si rischia di applicarne metà.
class SchedaApplicaTutto extends StatelessWidget {
  final AppState state;
  final RispostaAgente risposta;
  final MessaggioChat?
  messaggio; // dalla chat del coach; null: assistente esterno
  const SchedaApplicaTutto({
    super.key,
    required this.state,
    required this.risposta,
    this.messaggio,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final applicata = messaggio?.applicata ?? state.rispostaApplicata;
    final pianoKo =
        risposta.piano != null &&
        !state.valutaPianoDa(risposta.piano!).applicabile;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Text(l10n.piuCambiInsieme, style: t.titleSmall),
            Text(l10n.piuCambiSpiegazione, style: t.bodySmall),
            if (applicata)
              Text(l10n.tuttoApplicato)
            else if (pianoKo)
              Text(l10n.pianoDaCorreggerePrima, style: t.bodySmall)
            else
              FilledButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  if (!await confermaSostituzione(
                    context,
                    state,
                    brick: risposta.brick ?? const [],
                    circuiti: risposta.circuiti ?? const [],
                  )) {
                    return;
                  }
                  final fatto = await state.applicaTutto(
                    risposta,
                    da: messaggio,
                  );
                  messenger.showSnackBar(
                    avviso(
                      content: Text(
                        fatto.isEmpty
                            ? l10n.nienteApplicarePianoCambiato
                            : l10n.fattoRiassunto(fatto),
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.done_all_rounded),
                label: Text(l10n.applicaTutto),
              ),
          ],
        ),
      ),
    );
  }
}

/// Anteprima della scheda di forza graduale dell'assistente: fasi con le
/// date, giorni ed esercizi, cosa prende il posto di cosa e conferma.
class SchedaForza extends StatelessWidget {
  final AppState state;
  final PropostaForza proposta;
  final MessaggioChat?
  messaggio; // dalla chat del coach; null: assistente esterno
  const SchedaForza({
    super.key,
    required this.state,
    required this.proposta,
    this.messaggio,
    this.conPulsante = true,
  });

  /// Falso quando la scheda fa parte di una risposta con più cambi: si
  /// applica con il pulsante "Applica tutto".
  final bool conPulsante;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cambi = conPropostaForza(state.schede, proposta);
    final mancanti = giorniSenzaForza(state.settimana, proposta);
    String giorni(Iterable<int> g) => (g.toList()..sort())
        .map((d) => giorniSettimana[d - 1].substring(0, 3))
        .join(', ');
    final perId = {for (final e in state.esercizi) e.id: e};
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              children: [
                Icon(iconaSport('Forza'), color: coloreSport('Forza')),
                const SizedBox(width: 8),
                Expanded(child: Text(proposta.nome, style: t.titleSmall)),
              ],
            ),
            Text(
              l10n.forzaDalAl(
                dataLunga(proposta.inizio),
                dataLunga(proposta.fine),
              ),
              style: t.bodySmall,
            ),
            if (proposta.motivo.isNotEmpty)
              Text(proposta.motivo, style: t.bodySmall),
            for (final f in proposta.fasi) ...[
              Text(f.nome, style: t.titleSmall),
              Text(
                l10n.forzaDalAl(dataLunga(f.inizio), dataLunga(f.fine!)),
                style: t.bodySmall,
              ),
              for (final g in f.giorni) ...[
                Text('${g.nome} · ${giorni(g.giorni)}', style: t.labelLarge),
                for (final r in righeEserciziForza(g.esercizi, perId))
                  Text(r, style: t.bodySmall),
              ],
            ],
            if (cambi.accorciate.isNotEmpty)
              Text(
                l10n.forzaAccorciate(cambi.accorciate.join(', ')),
                style: t.bodySmall,
              ),
            if (cambi.tolte.isNotEmpty)
              Text(l10n.forzaTolte(cambi.tolte.join(', ')), style: t.bodySmall),
            if (mancanti.isNotEmpty)
              Text(
                l10n.forzaAggiungeGiorni(giorni(mancanti)),
                style: t.bodySmall,
              ),
            if (messaggio?.applicata ?? state.rispostaApplicata)
              Text(l10n.salvato)
            else if (conPulsante)
              FilledButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await state.applicaPropostaForza(proposta, da: messaggio);
                  messenger.showSnackBar(
                    avviso(content: Text(l10n.forzaSchedaSalvata)),
                  );
                },
                icon: const Icon(Icons.save_alt_rounded),
                label: Text(l10n.salvaScheda),
              ),
          ],
        ),
      ),
    );
  }
}

/// Se la proposta prende il posto di brick o circuiti già salvati (stesso
/// nome) chiede prima conferma: quelli vecchi non si recuperano. Vero se si
/// può salvare.
Future<bool> confermaSostituzione(
  BuildContext context,
  AppState state, {
  List<PropostaBrick> brick = const [],
  List<PropostaCircuito> circuiti = const [],
}) async {
  final nomiBrick = {for (final p in brick) p.brick.nome.toLowerCase()};
  final nomiCircuiti = {
    for (final p in circuiti) p.circuito.nome.toLowerCase(),
  };
  final sostituiti = [
    for (final b in state.brick)
      if (nomiBrick.contains(b.nome.toLowerCase())) b.nome,
    for (final c in state.circuiti)
      if (nomiCircuiti.contains(c.nome.toLowerCase())) c.nome,
  ];
  if (sostituiti.isEmpty) return true;
  final si = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(l10n.sostituireSalvati(sostituiti.join(', '))),
      content: Text(l10n.sostituireSalvatiTesto),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(l10n.annulla),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(l10n.sostituisci),
        ),
      ],
    ),
  );
  return si ?? false;
}

/// Gli esercizi di forza uno per riga; un circuito ha il suo titolo con giri
/// e recuperi, e sotto i suoi esercizi.
List<String> righeEserciziForza(
  List<EsercizioScheda> esercizi,
  Map<String, Esercizio> perId,
) => [
  for (final g in gruppiCircuito(esercizi, (e) => e.circuito)) ...[
    if (g.first.circuito > 0) '${l10n.circuito} · ${descriviCircuito(g)}',
    for (final e in g)
      '${e.circuito > 0 ? '   ' : ''}• '
          '${perId[e.esercizio]?.nome ?? mostra(e.nome)}: ${e.riassunto}'
          '${e.contorno ? ' (${titoloContorno(e.fase).toLowerCase()})' : ''}',
  ],
];

/// Anteprima dei circuiti dell'assistente. Vanno tra quelli salvati e, quelli
/// con la data, nel calendario.
class SchedaCircuiti extends StatelessWidget {
  final AppState state;
  final List<PropostaCircuito> proposte;
  final MessaggioChat?
  messaggio; // dalla chat del coach; null: assistente esterno
  /// Falso quando la risposta cambia più cose: si applica tutto insieme.
  final bool conPulsante;
  const SchedaCircuiti({
    super.key,
    this.conPulsante = true,
    required this.state,
    required this.proposte,
    this.messaggio,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final oggi = soloData(DateTime.now());
    final perId = {for (final e in state.esercizi) e.id: e};
    final applicata = messaggio?.applicata ?? state.rispostaApplicata;
    bool passata(PropostaCircuito p) => p.data?.isBefore(oggi) ?? false;
    final conData = proposte.any((p) => p.data != null && !passata(p));
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            for (final p in proposte) ...[
              Row(
                children: [
                  const Icon(Icons.loop_rounded),
                  const SizedBox(width: 8),
                  Expanded(child: Text(p.circuito.nome, style: t.titleSmall)),
                ],
              ),
              Text(
                p.data == null
                    ? l10n.crcAgTraSalvati
                    : l10n.nelCalendario2(dataLunga(p.data!)),
                style: t.bodySmall,
              ),
              if (p.motivo.isNotEmpty) Text(p.motivo, style: t.bodySmall),
              for (final r in righeEserciziForza([
                ...p.circuito.riscaldamento,
                ...p.circuito.esercizi,
                ...p.circuito.defaticamento,
              ], perId))
                Text(r, style: t.bodySmall),
              for (final (fase, suoi) in [
                ('riscaldamento', p.circuito.riscaldamento),
                ('defaticamento', p.circuito.defaticamento),
              ])
                if (suoi.isEmpty)
                  Text(
                    l10n.crcAgLoMetteApp(titoloContorno(fase)),
                    style: t.bodySmall,
                  ),
              if (!applicata &&
                  state.circuiti.any(
                    (c) =>
                        c.nome.toLowerCase() == p.circuito.nome.toLowerCase(),
                  ))
                Text(l10n.crcAgSostituisce, style: t.bodySmall),
            ],
            if (proposte.any(passata))
              Text(l10n.datePassateNonVanno, style: t.bodySmall),
            if (applicata)
              Text(l10n.salvato)
            else if (conPulsante)
              FilledButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  if (!await confermaSostituzione(
                    context,
                    state,
                    circuiti: proposte,
                  )) {
                    return;
                  }
                  final (salvati, messi) = await state.applicaProposteCircuiti(
                    proposte,
                    da: messaggio,
                  );
                  messenger.showSnackBar(
                    avviso(content: Text(l10n.crcAgFatto(salvati, messi))),
                  );
                },
                icon: const Icon(Icons.save_alt_rounded),
                label: Text(
                  conData ? l10n.salvaMettiNelCalendario : l10n.salva,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Anteprima dei brick dell'assistente: gli sport in fila con i loro passi.
/// Vanno tra i brick salvati e, quelli con la data, nel calendario.
class SchedaBrick extends StatelessWidget {
  final AppState state;
  final List<PropostaBrick> proposte;
  final MessaggioChat?
  messaggio; // dalla chat del coach; null: assistente esterno
  /// Falso quando la risposta cambia più cose: si applica tutto insieme.
  final bool conPulsante;
  const SchedaBrick({
    super.key,
    this.conPulsante = true,
    required this.state,
    required this.proposte,
    this.messaggio,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final oggi = soloData(DateTime.now());
    final zp = state.zonePotenza;
    final perId = {for (final e in state.esercizi) e.id: e};
    final applicata = messaggio?.applicata ?? state.rispostaApplicata;
    bool passata(PropostaBrick p) => p.data?.isBefore(oggi) ?? false;
    final conData = proposte.any((p) => p.data != null && !passata(p));

    String quanto(ParteBrick p) => p.durataMin > 0
        ? l10n.quantiMinuti(p.durataMin)
        : p.libera
        ? l10n.brkLibera
        : '';
    List<String> righe(ParteBrick p) => stessoSport(p.sport, 'Forza')
        ? righeEserciziForza(p.esercizi, perId)
        : [
            for (final e in p.esercizi)
              '• ${e.nome}: '
                  '${intensitaCon(e.riassunto, p.sport, zp, state.zone)}',
          ];

    // Le sedute di quel giorno che il brick non toglie: meglio saperlo.
    List<String> restano(PropostaBrick p) => [
      if (conPulsante && !applicata && !passata(p))
        for (final r in state.piano)
          if (r.data == p.data &&
              p.brick.parti.any((x) => stessoSport(x.sport, r.sport)))
            titoloSessione(r.sport, r.tipo),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            for (final p in proposte) ...[
              Row(
                children: [
                  const Icon(Icons.swap_horiz_rounded),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${l10n.brkTitolo} · ${p.brick.nome}',
                      style: t.titleSmall,
                    ),
                  ),
                ],
              ),
              Text(
                p.data == null
                    ? l10n.brkAgTraSalvati
                    : l10n.nelCalendario2(dataLunga(p.data!)),
                style: t.bodySmall,
              ),
              if (p.motivo.isNotEmpty) Text(p.motivo, style: t.bodySmall),
              for (final (i, x) in p.brick.parti.indexed) ...[
                if (i > 0) Text('↓ ${l10n.brkCambio(i)}', style: t.labelLarge),
                Row(
                  children: [
                    Icon(
                      iconaSport(x.sport),
                      size: 18,
                      color: coloreSport(x.sport),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        [
                          mostra(nomeParte(x)),
                          if (x.alChiuso)
                            l10n.indoor2(attrezzoAlChiuso(x.sport)),
                          if (quanto(x).isNotEmpty) quanto(x),
                        ].join(' · '),
                        style: t.labelLarge,
                      ),
                    ),
                  ],
                ),
                for (final r in righe(x)) Text(r, style: t.bodySmall),
              ],
              if (!applicata &&
                  state.brick.any(
                    (b) => b.nome.toLowerCase() == p.brick.nome.toLowerCase(),
                  ))
                Text(l10n.brkAgSostituisce, style: t.bodySmall),
              if (restano(p) case final l when l.isNotEmpty)
                Text(l10n.brkAgRestano(l.join(', ')), style: t.bodySmall),
            ],
            if (proposte.any(passata))
              Text(l10n.datePassateNonVanno, style: t.bodySmall),
            if (applicata)
              Text(l10n.salvato)
            else if (conPulsante)
              FilledButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  if (!await confermaSostituzione(
                    context,
                    state,
                    brick: proposte,
                  )) {
                    return;
                  }
                  final (salvati, messi) = await state.applicaProposteBrick(
                    proposte,
                    da: messaggio,
                  );
                  messenger.showSnackBar(
                    avviso(content: Text(l10n.brkAgFatto(salvati, messi))),
                  );
                },
                icon: const Icon(Icons.save_alt_rounded),
                label: Text(
                  conData ? l10n.salvaMettiNelCalendario : l10n.salva,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
