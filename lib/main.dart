import 'dart:async';

import 'package:flutter/material.dart';

import 'aggiornamento.dart';
import 'avviso.dart';
import 'app_state.dart';
import 'condivisione.dart';
import 'health_connect.dart';
import 'in_corso.dart';
import 'brick.dart';
import 'previsti.dart';
import 'screens/circuito_screen.dart';
import 'catalogo_nuovo.dart';
import 'screens/brick_in_corso_screen.dart';
import 'intro_avvio.dart';
import 'models.dart';
import 'pulse.dart';
import 'scarica_animazioni.dart';
import 'sincronizzazione.dart';
import 'screens/esecuzione_screen.dart';
import 'widget_home.dart';
import 'screens/assistente_screen.dart';
import 'screens/accettazione_screen.dart';
import 'screens/aggiornamento_dialog.dart';
import 'screens/benvenuto_screen.dart';
import 'screens/privacy_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/schede_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/tour.dart';
import 'tema.dart';
import 'webhook_sfondo.dart';
import 'l10n/lingua.dart';
import 'l10n/app_localizations.dart';
import 'screens/lingua_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await caricaTema();
  await caricaLingua();
  await caricaTour();
  await caricaAggiornamenti();
  // L'APK di un aggiornamento non installato non resta sul telefono.
  unawaited(pulisciAggiornamenti());
  await caricaSoloWifi();
  await caricaCatalogoNuovo();
  unawaited(pulisciAnimazioni());
  // Per mandare la coda del webhook anche ad app chiusa, quando torna la rete.
  await preparaSfondoWebhook();
  runApp(const AllenamentiApp());
}

class AllenamentiApp extends StatelessWidget {
  const AllenamentiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([tema, neon, lingua]),
      builder: (context, _) => MaterialApp(
        title: 'Avidididadi',
        debugShowCheckedModeBanner: false,
        theme: creaTema(Brightness.light, neon: neon.value),
        darkTheme: creaTema(Brightness.dark, neon: neon.value),
        themeMode: tema.value,
        // Italiano o inglese, scelta nell'app (non quella del telefono):
        // anche i calendari e i pulsanti di sistema la seguono.
        locale: Locale(codiceLingua),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        // I colori degli sport seguono il tema in uso.
        builder: (context, child) {
          temaScuroAttivo = Theme.of(context).brightness == Brightness.dark;
          neonAttivo = neon.value;
          // All'apertura, sopra tutto (anche le pagine del primo avvio).
          return ConIntro(child: child!);
        },
        home: const HomePage(),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final state = AppState();

  /// Ultima sincronizzazione (avvio o ritorno nell'app); null finché l'avvio
  /// non ha finito.
  DateTime? _sincronizzataIl;

  /// Tornando nell'app dopo un allenamento con l'orologio le sessioni nuove
  /// arrivano da sole, senza doverla chiudere e riaprire.
  @override
  void didChangeAppLifecycleState(AppLifecycleState stato) {
    if (stato != AppLifecycleState.resumed) return;
    // Il webhook ritenta a ogni ritorno nell'app: leggero se la coda è vuota.
    state.svuotaCodaWebhook();
    final ora = DateTime.now();
    if (!daRisincronizzare(_sincronizzataIl, ora)) return;
    _sincronizzataIl = ora;
    () async {
      await state.sincronizzaHc();
      await state.sincronizzaIntervals();
    }();
  }

  final pagine = PageController();

  /// La pagina visibile nella barra (non la sezione: senza Coach, Profilo è
  /// la terza).
  int tab = 0;

  /// Le sezioni nella barra: 0 Oggi, 1 Progressi, 2 Coach, 3 Profilo. Nella
  /// versione semplice il Coach c'è solo con l'assistente collegato.
  List<int> _sezioniPrima = const [0, 1, 2, 3];
  bool _stesse(List<int> a, List<int> b) =>
      a.length == b.length && a.indexed.every((e) => b[e.$1] == e.$2);

  List<int> get _sezioni =>
      state.coachInVista ? const [0, 1, 2, 3] : const [0, 1, 3];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Il giro guidato passa da una sezione all'altra.
    vaiAllaSezione = (sezione) {
      final i = _sezioni.indexOf(sezione);
      if (!mounted || i < 0) return;
      pagine.jumpToPage(i);
      setState(() => tab = i);
    };
    _avvia();
  }

  Future<void> _avvia() async {
    // Health Connect può aprire l'app per mostrare l'informativa sulla privacy.
    HealthConnectService.quandoChiedePrivacy(
      _apriPrivacy,
      avviaDaWidget: _avviaOggi,
      testoCondiviso: _daAgente,
      schedaCondivisa: _apriSchedaRicevuta,
    );
    // L'installatore di Android ha annullato o non è riuscito.
    esitoAggiornamento = (esito) {
      final testo = testoEsitoInstallazione(esito);
      if (testo == null || !mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(avviso(content: Text(testo)));
    };
    final azione = await HealthConnectService.azioneAvvio();
    if (HealthConnectService.azioniPrivacy.contains(azione)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _apriPrivacy());
    }
    await state.load();
    // Primo avvio: prima di tutto la lingua.
    if (lingua.value == null && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => const LinguaScreen(primoAvvio: true),
        ),
      );
    }
    // Prima di usare l'app si accettano termini e informativa (di nuovo se
    // sono cambiati).
    if (state.profilo.terminiAccettati != versioneTermini && mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => AccettazioneScreen(state: state),
        ),
      );
    }
    // Il widget della schermata home segue piano, sedute fatte, tema e
    // lingua.
    state.addListener(_aggiornaWidget);
    tema.addListener(_aggiornaWidget);
    neon.addListener(_aggiornaWidget);
    lingua.addListener(_aggiornaWidget);
    _aggiornaWidget();
    if (azione == azioneAvviaWidget) _avviaOggi();
    // Avidididadi nel menu Condividi solo con l'assistente esterno collegato
    // (anche dopo un ripristino del backup).
    await Condivisione.ricevi(state.assistente.esterno);
    // Aperta condividendo la risposta dell'assistente collegato.
    final condiviso = await Condivisione.testoAllAvvio();
    if (condiviso != null) _daAgente(condiviso);
    // Un allenamento interrotto (app chiusa da Android o bloccata).
    final interrotto = await leggiInCorso();
    final brick = await leggiBrickInCorso();
    if (brick != null && mounted) {
      await _proponiRipresaBrick(brick, interrotto);
    } else if (interrotto != null && mounted) {
      await _proponiRipresa(interrotto);
    }
    // Prima apertura: domande semplici e il piano è pronto.
    // Chi ha installato l'app per la scheda del suo trainer la trova subito
    // dopo.
    _prontoPerSchede = true;
    if (state.primaVolta && mounted) {
      unawaited(
        Navigator.of(context)
            .push(
              MaterialPageRoute<void>(
                builder: (_) => BenvenutoScreen(state: state),
              ),
            )
            .then((_) => _apriSchedaRicevuta()),
      );
    } else {
      unawaited(_apriSchedaRicevuta());
    }
    // All'apertura sincronizza solo se Health Connect è già collegato:
    // nessuna richiesta di permessi senza che l'utente lo chieda.
    await state.sincronizzaHc();
    await state.sincronizzaIntervals();
    _sincronizzataIl = DateTime.now();
    // Dopo la sincronizzazione, così il backup ha anche le sessioni nuove.
    await state.backupAutomatico();
    // Le animazioni dei prossimi giorni, per averle anche senza rete.
    unawaited(preparaAnimazioni(state.eserciziInArrivo(giorniInAnticipo)));
    // Esercizi e animazioni aggiunti dopo questa versione dell'app.
    unawaited(state.cercaEserciziNuovi());
    // Versione nuova su GitHub: un avviso che si chiude, non al primo avvio
    // e non sopra un'altra pagina (es. l'allenamento partito dal widget).
    if (!state.primaVolta && mounted) {
      final (_, nuova) = await cercaAggiornamento();
      if (nuova != null && mounted && !Navigator.of(context).canPop()) {
        await proponiAggiornamento(context, nuova);
      }
    }
  }

  /// Un brick rimasto a metà: si riprende la parte o il cambio. Se lo si
  /// scarta, le parti già finite restano nello storico.
  Future<void> _proponiRipresaBrick(
    BrickInCorso b,
    AllenamentoInCorso? parte,
  ) async {
    if (await _chiediRipresa(b.brick.nome) == true && mounted) {
      final sua =
          !b.inCambio &&
          parte != null &&
          stessoSport(parte.sport, b.brick.parti[b.indice].sport);
      avviaBrick(
        context,
        state,
        b.brick,
        ripresa: b,
        parte: sua ? parte : null,
      );
      return;
    }
    if (b.fatte.length > 1) {
      await state.registraBrickFatto(brickFattoDa(b.brick, b.fatte));
    }
    await cancellaInCorso();
    await cancellaBrickInCorso();
  }

  /// Chiede se riprendere la seduta rimasta a metà.
  Future<void> _proponiRipresa(AllenamentoInCorso r) async {
    if (await _chiediRipresa(r.riassunto) == true && mounted) {
      riprendiAllenamento(context, state, r);
    } else {
      await cancellaInCorso();
    }
  }

  Future<bool?> _chiediRipresa(String riassunto) => showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.restore_rounded),
      title: Text(l10n.allenamentoInterrotto),
      content: Text(l10n.appSiEraChiusa(riassunto)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(l10n.scarta),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(l10n.riprendi),
        ),
      ],
    ),
  );

  Timer? _attesaWidget;

  /// Aggiorna il widget poco dopo l'ultimo cambiamento (non a ogni notifica).
  void _aggiornaWidget() {
    _attesaWidget?.cancel();
    _attesaWidget = Timer(
      const Duration(seconds: 1),
      () => aggiornaWidgetHome(state),
    );
  }

  /// Dal pulsante ▶ del widget: il primo allenamento di oggi con esercizi
  /// (seduta, circuito o brick) parte subito nella modalità allenamento.
  void _avviaOggi() {
    if (!mounted) return;
    final oggi = soloData(DateTime.now());
    for (final p in state.previstiIl(oggi)) {
      switch (p) {
        case CircuitoDaFare(:final circuito):
          avviaCircuito(context, state, circuito);
        case BrickDaFare(:final brick):
          avviaBrick(context, state, brick);
        case SedutaPrevista(riga: final r):
          final passi = state.passiSeduta(r.data, r.sport, r.tipo);
          if (passi.isEmpty) continue;
          avviaAllenamento(
            context,
            state,
            sport: r.sport,
            tipo: r.tipo,
            nome: passi.first.nome.isEmpty
                ? titoloSessione(r.sport, r.tipo)
                : passi.first.nome,
            passi: passi,
          );
      }
      return;
    }
  }

  /// Risposta dell'assistente condivisa con l'app: anteprima nella pagina Coach.
  void _daAgente(String testo) {
    if (!mounted || !state.assistente.esterno) return;
    state.riceviDaAgente(testo);
    vaiAllaSezione?.call(2);
    // Se è aperta un'altra pagina (es. un allenamento) non si chiude: avviso.
    if (Navigator.of(context).canPop()) {
      ScaffoldMessenger.of(context)
          .showSnackBar(avviso(content: Text(l10n.rispostaRicevutaTroviCoach)));
    }
  }

  /// Falso finché i dati non sono caricati e i termini accettati: una scheda
  /// arrivata prima aspetta.
  bool _prontoPerSchede = false;

  /// La scheda aperta da un'altra app (WhatsApp…): si vede prima di salvarla.
  Future<void> _apriSchedaRicevuta() async {
    if (!_prontoPerSchede) return;
    final testo = await Condivisione.schedaRicevuta();
    if (testo == null || !mounted) return;
    apriSchedaDaTesto(context, state, testo);
  }

  void _apriPrivacy() {
    if (!mounted) return;
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const PrivacyScreen()));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _attesaWidget?.cancel();
    state.removeListener(_aggiornaWidget);
    tema.removeListener(_aggiornaWidget);
    neon.removeListener(_aggiornaWidget);
    lingua.removeListener(_aggiornaWidget);
    pagine.dispose();
    super.dispose();
  }

  /// Passa a una sezione: animazione solo verso quella accanto, altrimenti
  /// salto diretto.
  void _vaiA(int i) {
    if ((i - tab).abs() == 1) {
      pagine.animateToPage(
        i,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    } else {
      pagine.jumpToPage(i);
    }
    setState(() => tab = i);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => _schermata(context),
  );

  Widget _schermata(BuildContext context) {
    final sezioni = _sezioni;
    coachInBarra = sezioni.contains(2);
    // Il Coach compare o sparisce (versione completa accesa o spenta): si
    // resta nella stessa sezione, o si torna a Oggi se era il Coach.
    if (!_stesse(sezioni, _sezioniPrima)) {
      final aperta = tab < _sezioniPrima.length ? _sezioniPrima[tab] : 0;
      tab = sezioni.indexOf(aperta).clamp(0, sezioni.length - 1);
      _sezioniPrima = sezioni;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (pagine.hasClients) pagine.jumpToPage(tab);
      });
    }
    final pagineSezioni = {
      0: _TieniViva(child: CalendarScreen(state: state)),
      1: _TieniViva(child: ProgressScreen(state: state)),
      2: _TieniViva(child: AssistenteScreen(state: state)),
      3: _TieniViva(child: ProfileScreen(state: state)),
    };
    final vociSezioni = {
      0: VoceBarra(Icons.today_rounded, l10n.oggi),
      1: VoceBarra(Icons.insights_rounded, l10n.progressi),
      2: VoceBarra(Icons.forum_rounded, l10n.coach),
      3: VoceBarra(Icons.person_outline_rounded, l10n.profilo),
    };
    return IndietroAOggi(
      sezione: tab,
      tornaAOggi: () => _vaiA(0),
      child: Scaffold(
        // La barra fluttua sopra le schede; dietro, il fondo con i bagliori.
        extendBody: true,
        backgroundColor: Colors.transparent,
        // Si cambia sezione scorrendo di lato o dalla barra in basso.
        body: SfondoPulse(
          child: PageView(
            controller: pagine,
            onPageChanged: (i) => setState(() => tab = i),
            children: [for (final s in sezioni) pagineSezioni[s]!],
          ),
        ),
        bottomNavigationBar: BarraPulse(
          key: ChiaviTour.barra,
          chiavi: [for (final s in sezioni) ChiaviTour.voci[s]],
          attiva: tab,
          voci: [for (final s in sezioni) vociSezioni[s]!],
          onTocca: _vaiA,
        ),
      ),
    );
  }
}

/// Il tasto indietro nelle sezioni principali: dalle altre si torna a Oggi,
/// da Oggi si esce dall'app (come nelle altre app Android).
class IndietroAOggi extends StatelessWidget {
  final int sezione;
  final VoidCallback tornaAOggi;
  final Widget child;
  const IndietroAOggi({
    super.key,
    required this.sezione,
    required this.tornaAOggi,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: sezione == 0,
    onPopInvokedWithResult: (uscita, _) {
      if (!uscita) tornaAOggi();
    },
    child: child,
  );
}

/// Mantiene lo stato di una sezione (periodo, mese, scroll) quando esce dallo schermo.
class _TieniViva extends StatefulWidget {
  final Widget child;
  const _TieniViva({required this.child});

  @override
  State<_TieniViva> createState() => _TieniVivaState();
}

class _TieniVivaState extends State<_TieniViva>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
