import 'dart:io';

import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/motivazione.dart';
import 'package:allenamenti_app/scheda.dart';
import 'package:allenamenti_app/scheda_condivisa.dart';
import 'package:allenamenti_app/screens/benvenuto_screen.dart';
import 'package:allenamenti_app/screens/schede_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Chi ha un personal trainer: nessun piano dell'app, il calendario lo riempie
// la sua scheda.
void main() {
  late Directory cartella;
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    cartella = Directory.systemTemp.createTempSync('trainer_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (c) async => cartella.path,
        );
  });
  tearDownAll(() => cartella.deleteSync(recursive: true));
  setUp(() {
    for (final f in cartella.listSync(recursive: true).whereType<File>()) {
      f.deleteSync();
    }
  });

  final oggi = soloData(DateTime.now());
  DateTime tra(int n) => DateTime(oggi.year, oggi.month, oggi.day + n);
  final file = csvScheda(
    Scheda(
      id: 't',
      nome: 'Massa',
      inizio: tra(-60),
      fine: tra(-60 + 27),
      giorni: const [
        GiornoScheda(
          nome: 'Busto',
          giorni: {1, 4},
          esercizi: [
            EsercizioScheda(nome: 'Panca piana', kg: [30]),
          ],
        ),
        GiornoScheda(
          nome: 'Gambe',
          giorni: {6},
          esercizi: [EsercizioScheda(nome: 'Squat')],
        ),
      ],
    ),
  );
  Scheda ricevuta([String id = 'a']) => schedaDaCsv(file, id: id, oggi: oggi);

  test('nessun piano finché non arriva la scheda', () async {
    final s = AppState();
    await s.configuraConTrainer(nome: 'Anna');
    expect(s.primaVolta, false);
    expect([...s.piano, ...s.settimana, ...s.workout], isEmpty);

    await s.salvaScheda(ricevuta());
    // Quattro settimane per tre giorni, e solo quelli.
    expect(s.piano, hasLength(12));
    expect({for (final r in s.piano) r.data.weekday}, {1, 4, 6});
    expect(s.piano.every((r) => r.sport == 'Forza'), true);
    expect(s.piano.last.data.isAfter(tra(27)), false);
    expect({for (final x in s.settimana) x.giorno}, {1, 4, 6});
    // Ogni seduta ha gli esercizi della scheda, nessuno dell'app.
    expect(s.programma, hasLength(12));
    expect(
      {for (final w in s.workout) w.descrizione},
      {'Panca piana', 'Squat'},
    );
  });

  test('una seduta spostata a mano resta cambiando solo i pesi', () async {
    final s = AppState();
    await s.configuraConTrainer(nome: '');
    await s.salvaScheda(ricevuta());
    final tolta = s.piano[5].data;
    await s.salvaGiorno(tolta, const []);
    await s.aggiornaPesiScheda('a', {
      'Panca piana': [35],
    });
    expect(s.piano, hasLength(11));
    // Cambiando i giorni, invece, il calendario si rifà.
    await s.salvaScheda(
      s.schede.single.copyWith(
        giorni: [
          s.schede.single.giorni.first.copyWith(giorni: {2}),
        ],
      ),
    );
    expect({for (final r in s.piano) r.data.weekday}, {2});
    expect(s.settimana.single.giorno, 2);
  });

  test('tolta la scheda il calendario torna vuoto', () async {
    final s = AppState();
    await s.configuraConTrainer(nome: '');
    await s.salvaScheda(ricevuta());
    await s.eliminaScheda('a');
    expect([...s.piano, ...s.settimana], isEmpty);
  });

  test('il piano dell\'app c\'è solo se lo si crea', () async {
    final s = AppState();
    await s.configuraConTrainer(nome: '');
    await s.configuraDaZero(
      nome: '',
      sport: ['Corsa'],
      giorni: 3,
      minuti: 30,
      livello: 'principiante',
      nuovo: true,
    );
    // Il trainer resta: lo si toglie dal Profilo.
    expect((s.profilo.trainer, s.profilo.soloSchede), (true, false));
    expect(s.piano, isNotEmpty);
  });

  test('chi ha già una settimana sua non se la vede cambiare', () async {
    final s = AppState();
    await s.configuraDaZero(
      nome: '',
      sport: ['Corsa'],
      giorni: 3,
      minuti: 30,
      livello: 'principiante',
    );
    final prima = [for (final r in s.piano) '${r.data} ${r.sport}'];
    await s.salvaScheda(ricevuta());
    expect([for (final r in s.piano) '${r.data} ${r.sport}'], prima);
  });

  test('un piano nuovo non tocca i giorni della scheda', () async {
    final s = AppState();
    await s.configuraConTrainer(nome: '');
    await s.salvaScheda(ricevuta()); // forza lunedì, giovedì e sabato
    List<(DateTime, String, int)> forza(bool Function(DateTime) quando) => [
      for (final r in s.piano)
        if (r.sport == 'Forza' && quando(r.data)) (r.data, r.tipo, r.durataMin),
    ];
    bool vale(DateTime d) => !d.isAfter(tra(27));
    final prima = forza(vale);
    expect(prima, hasLength(12));

    for (final sport in [
      ['Corsa'],
      ['Corsa', 'Forza'],
    ]) {
      await s.configuraDaZero(
        nome: '',
        sport: sport,
        giorni: 6,
        minuti: 30,
        livello: 'intermedio',
        settimane: 8,
        nuovo: true,
      );
      // Stesse sedute, negli stessi giorni, da sole e con i loro esercizi.
      expect(forza(vale), prima);
      final giorni = {for (final r in prima) r.$1};
      expect(s.piano.where((r) => giorni.contains(r.data)), hasLength(12));
      for (final d in giorni) {
        expect(
          {for (final w in s.passiDel(d, 'Forza')) w.descrizione}
              .difference({'Panca piana', 'Squat'}),
          isEmpty,
        );
        expect(s.passiDel(d, 'Forza'), isNotEmpty);
      }
      // Gli altri giorni li riempie l'app, anche dopo la scheda.
      expect(s.piano.any((r) => r.sport == 'Corsa' && vale(r.data)), true);
      expect(s.piano.any((r) => !vale(r.data)), true);
    }

    // La scheda dopo va ancora da sola nel calendario.
    final due = ricevuta('b');
    await s.salvaScheda(
      due.copyWith(
        giorni: [
          due.giorni.first.copyWith(giorni: {2, 5}),
        ],
      ),
    );
    expect({for (final d in forza(vale)) d.$1.weekday}, {2, 5});
    expect(s.piano.any((r) => r.sport == 'Corsa'), true);
  });

  test('quattro settimane sono 28 giorni anche con il cambio dell\'ora', () {
    final s = Scheda(
      id: 'x',
      nome: '',
      inizio: DateTime(2027, 3, 20),
      fine: DateTime(2027, 4, 16),
      giorni: const [],
    );
    expect(s.durataGiorni, 28);
    expect(durataScheda(28), '4 settimane');
    expect(durataScheda(7), '1 settimana');
    expect(durataScheda(15), '15 giorni');
  });

  test('invito a prendere un trainer: a chi, quando e con che parole', () {
    Sessione s(int fa) => Sessione(
      id: '$fa',
      data: tra(-fa),
      sport: 'Corsa',
      tipo: '',
      durataMin: 30,
      distanzaKm: 5,
    );
    int? invito(List<int> giorniFa, DateTime? prossimo) => invitoTrainer(
      sessioni: giorniFa.map(s),
      oggi: oggi,
      prossimo: prossimo,
    );
    final costante = [for (var i = 0; i < 15; i++) i * 6];
    // La prima volta a tutti: i complimenti solo se ci sono allenamenti.
    expect(invito([], null), 0);
    expect(invito(costante, null), 15);
    // Poi dopo tre mesi, e solo a chi si sta allenando.
    expect(invito(costante, tra(1)), null);
    expect(invito(costante, oggi), 15);
    expect(invito([1, 8], oggi), null);
    expect(invito([for (final g in costante) g ~/ 2 + 20], oggi), null);
  });

  testWidgets('l\'invito non lo vede chi ha un trainer o lo è', (t) async {
    await t.runAsync(() async {
      final s = AppState();
      expect(s.invitoTrainerOggi, null); // prima apertura
      s.profilo.benvenuto = true;
      expect(s.invitoTrainerOggi, 0);
      s.profilo.trainer = true;
      expect(s.invitoTrainerOggi, null);
      s.profilo
        ..trainer = false
        ..sonoTrainer = true;
      expect(s.invitoTrainerOggi, null);
      s.profilo.sonoTrainer = false;
      await s.chiudiInvitoTrainer();
      expect(s.invitoTrainerOggi, null);
      // Resta chiuso riaprendo l'app.
      final dopo = AppState();
      await dopo.load();
      expect(dopo.invitoTrainerOggi, null);
      expect(
        dopo.profilo.prossimoInvitoTrainer,
        DateTime(oggi.year, oggi.month + 3, oggi.day),
      );
    });
  });

  test('dal Profilo si cambia ruolo senza perdere niente', () async {
    final s = AppState();
    await s.configuraDaZero(
      nome: 'Luca',
      sport: ['Corsa'],
      giorni: 3,
      minuti: 30,
      livello: 'intermedio',
    );
    expect(s.profilo.ruoloTrainer, 'no');
    final piano = [...s.piano];

    await s.impostaRuoloTrainer('sono');
    await s.salvaSchedaCliente(ricevuta('anna'));
    await s.impostaRuoloTrainer('ho');
    expect((s.profilo.trainer, s.profilo.sonoTrainer), (true, false));
    expect(s.piano, piano);
    // Ora la scheda del trainer va da sola nel calendario, con il piano.
    await s.salvaScheda(ricevuta());
    expect(s.piano.where((r) => r.sport == 'Forza'), hasLength(12));
    expect(s.piano.where((r) => r.sport == 'Corsa'), hasLength(piano.length));

    await s.impostaRuoloTrainer('no');
    final dopo = AppState();
    await dopo.load();
    expect(dopo.profilo.ruoloTrainer, 'no');
    expect(dopo.schedeClienti.single.id, 'anna');
    expect(dopo.piano, hasLength(piano.length + 12));
  });

  test(
    'chi scrive da solo la prima scheda non risulta avere un trainer',
    () async {
      final s = AppState();
      await s.salvaScheda(ricevuta());
      expect(s.piano, hasLength(12));
      expect((s.profilo.ruoloTrainer, s.profilo.soloSchede), ('no', true));
      await s.salvaScheda(ricevuta().copyWith(archiviata: true));
      expect(s.piano, isEmpty);
    },
  );

  // Caso reale: un trainer che prepara una cliente alla maratona.
  test('scheda di corsa mandata: giorni, passi e durata giusti', () async {
    final trainer = Scheda(
      id: 't',
      nome: 'Maratona',
      sport: 'Corsa',
      inizio: oggi,
      fine: tra(13),
      giorni: const [
        GiornoScheda(
          nome: 'Ripetute',
          giorni: {2},
          esercizi: [
            EsercizioScheda(
              nome: 'Riscaldamento',
              fase: 'riscaldamento',
              serie: 1,
              durataMin: '15',
              recuperoS: 0,
            ),
            EsercizioScheda(
              nome: 'Forte',
              serie: 6,
              distanzaM: '1000',
              intensita: 'passo 4:30/km',
              recuperoS: 120,
            ),
          ],
        ),
        GiornoScheda(
          nome: 'Lungo',
          giorni: {7},
          esercizi: [
            EsercizioScheda(
              nome: 'Lungo',
              serie: 1,
              distanzaM: '30000',
              intensita: 'zona 2',
              recuperoS: 0,
            ),
          ],
        ),
      ],
    );
    final s = AppState();
    await s.configuraConTrainer(nome: '');
    await s.salvaScheda(schedaDaCsv(csvScheda(trainer), id: 'c', oggi: oggi));
    expect(s.piano, hasLength(4));
    final minuti = {for (final r in s.piano) r.data.weekday: s.minutiDi(r)};
    // 15' + 6 x 4:30 + 5 recuperi da 2' = 52'; 30 km a 6:00 = 3 ore.
    expect(minuti, {2: 55, 7: 180});
    expect(s.programma.every((p) => p.sport == 'Corsa'), true);
    expect(
      minutiGiorno(
        const GiornoScheda(
          nome: 'Vasche',
          esercizi: [
            EsercizioScheda(
              nome: 'x',
              serie: 10,
              distanzaM: '100',
              intensita: 'passo 2:00/100 m',
              recuperoS: 20,
            ),
          ],
        ),
        'Nuoto',
      ),
      25,
    );
  });

  test('le schede dei clienti non toccano le proprie', () async {
    final s = AppState();
    await s.configuraConTrainer(nome: 'Marta', sonoTrainer: true);
    await s.salvaScheda(ricevuta('mia'));
    final piano = [...s.piano];
    await s.salvaSchedaCliente(ricevuta('anna'));
    await s.salvaSchedaCliente(ricevuta('luca').copyWith(nome: 'Luca'));
    await s.salvaSchedaCliente(ricevuta('anna').copyWith(nome: 'Anna'));
    expect([for (final x in s.schedeClienti) x.nome], ['Anna', 'Luca']);
    expect(s.schede.single.id, 'mia');
    expect(s.piano, piano);
    await s.eliminaSchedaCliente('luca');

    // Restano dopo aver chiuso l'app.
    final dopo = AppState();
    await dopo.load();
    expect(dopo.profilo.sonoTrainer, true);
    expect(dopo.schedeClienti.single.nome, 'Anna');
    expect(
      dopo.schedeClienti.single.giorni.first.esercizi.single.nome,
      'Panca piana',
    );
    expect(dopo.schede.single.id, 'mia');
  });

  Future<AppState> finoAllaDomanda(WidgetTester t) async {
    // Largo: il carattere dei test occupa più spazio di quello vero.
    t.view.physicalSize = const Size(2400, 2700);
    t.view.devicePixelRatio = 2.7;
    addTearDown(t.view.reset);
    final s = AppState();
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => Navigator.of(c).push(
              MaterialPageRoute<void>(
                builder: (_) => BenvenutoScreen(state: s),
              ),
            ),
            child: const Text('Oggi'),
          ),
        ),
      ),
    );
    Future<void> tocca(String testo) async {
      await t.tap(find.text(testo));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    }

    await tocca('Oggi');
    await tocca('Iniziamo');
    await tocca('Avanti');
    expect(find.text('Hai un personal trainer?'), findsOneWidget);
    return s;
  }

  Future<void> tocca(WidgetTester t, String testo) async {
    await t.runAsync(() async {
      await t.tap(find.text(testo));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('primo avvio: dal trainer alla pagina per importare', (t) async {
    final s = await finoAllaDomanda(t);
    await tocca(t, 'Sì, ho un personal trainer');
    await tocca(t, 'Importa una scheda');
    expect(find.byType(SchedeScreen), findsOneWidget);
    expect(find.byType(BenvenutoScreen), findsNothing);
    expect(find.text('Importa una scheda'), findsOneWidget);
    expect((s.profilo.trainer, s.piano.length), (true, 0));
  });

  testWidgets('primo avvio: "Non adesso" torna a Oggi senza piano', (t) async {
    final s = await finoAllaDomanda(t);
    await tocca(t, 'Sì, ho un personal trainer');
    await tocca(t, 'Non adesso');
    expect(find.text('Oggi'), findsOneWidget);
    expect((s.profilo.trainer, s.piano.length), (true, 0));
  });

  testWidgets('primo avvio: senza trainer le domande di sempre', (t) async {
    await finoAllaDomanda(t);
    await tocca(t, 'No, mi alleno per conto mio');
    await tocca(t, 'Avanti');
    expect(find.text('Cosa ti piacerebbe fare?'), findsOneWidget);
  });

  testWidgets('primo avvio: senza rispondere si va avanti lo stesso', (
    t,
  ) async {
    final s = await finoAllaDomanda(t);
    await tocca(t, 'Avanti');
    expect(find.text('Cosa ti piacerebbe fare?'), findsOneWidget);
    expect((s.profilo.trainer, s.profilo.sonoTrainer), (false, false));
  });

  testWidgets('primo avvio: chi è un trainer va alle schede dei clienti', (
    t,
  ) async {
    final s = await finoAllaDomanda(t);
    await tocca(t, 'Sono io un personal trainer');
    await tocca(t, 'Le schede dei clienti');
    expect(find.byType(SchedeScreen), findsOneWidget);
    expect(find.text('Le schede dei clienti'), findsOneWidget);
    expect((s.profilo.sonoTrainer, s.piano.length), (true, 0));

    // Una scheda nuova: senza esercizi non si manda.
    await tocca(t, 'Nuova scheda');
    await tocca(t, 'Forza');
    await t.scrollUntilVisible(
      find.text('Salva e invia al cliente'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tocca(t, 'Salva e invia al cliente');
    expect(s.schedeClienti, isEmpty);
  });
}
