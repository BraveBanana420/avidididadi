import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/csv.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/scheda.dart';
import 'package:allenamenti_app/scheda_condivisa.dart';
import 'package:allenamenti_app/screens/schede_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final oggi = DateTime(2027, 1, 2, 15, 30);
  // La scheda che un personal trainer manda a una cliente.
  final trainer = Scheda(
    id: 'sch-trainer',
    nome: 'Busto, gambe e "core"',
    inizio: DateTime(2026, 11, 2),
    fine: DateTime(2026, 12, 1),
    giorni: const [
      GiornoScheda(
        nome: 'Busto',
        giorni: {1, 4},
        esercizi: [
          EsercizioScheda(
            nome: 'Panca piana',
            serie: 4,
            ripetizioni: '8-10',
            recuperoS: 120,
            kg: [20, 22.5, 25],
            note: 'Scendi piano,\nsenza rimbalzo',
          ),
          EsercizioScheda(
            nome: 'Piegamenti',
            serie: 3,
            circuito: 1,
            recuperoS: 15,
            recuperoGiriS: 60,
          ),
          EsercizioScheda(
            nome: 'Plank',
            serie: 3,
            ripetizioni: '40 s',
            circuito: 1,
            recuperoS: 15,
            recuperoGiriS: 60,
          ),
        ],
      ),
      GiornoScheda(nome: 'Da decidere', giorni: {6}),
    ],
  );

  Scheda leggi(String t) => schedaDaCsv(t, id: 'sch-mia', oggi: oggi);

  test('andata e ritorno: la scheda è la stessa, da oggi', () {
    final testo = csvScheda(trainer);
    final r = leggi(testo);
    expect(r.id, 'sch-mia');
    expect(r.nome, trainer.nome);
    expect(r.sport, 'Forza');
    expect(r.inizio, DateTime(2027, 1, 2));
    expect(r.durataGiorni, 30);
    expect(righeEserciziSchede([r.copyWith()]).map((x) => x.skip(1)), [
      for (final x in righeEserciziSchede([trainer])) x.skip(1),
    ]);
    expect(r.giorni.first.esercizi[1].modoCircuito, ModoCircuito.giri);
    // Niente che dica chi l'ha scritta o quando.
    expect(testo, isNot(contains('sch-trainer')));
    expect(testo, isNot(contains('2026')));
  });

  test('corsa, senza scadenza', () {
    final r = leggi(
      csvScheda(
        Scheda(
          id: 'x',
          nome: '',
          sport: 'Corsa',
          inizio: oggi,
          giorni: const [
            GiornoScheda(
              nome: 'Ripetute',
              giorni: {3},
              esercizi: [
                EsercizioScheda(
                  nome: 'Veloce',
                  serie: 6,
                  distanzaM: '400',
                  intensita: 'zona 4',
                  recuperoS: 90,
                ),
              ],
            ),
          ],
        ),
      ),
    );
    expect(r.sport, 'Corsa');
    expect(r.fine, isNull);
    expect(r.giorni.single.esercizi.single.distanzaM, '400');
  });

  test('un file che non è una scheda si rifiuta', () {
    for (final t in [
      '',
      'ciao',
      'data,sport\n2026-01-01,Corsa\n',
      csvScheda(trainer).replaceAll(',Forza,', ',Scacchi,'),
      csvScheda(trainer.copyWith(giorni: const [GiornoScheda(nome: 'A')])),
      '\u0000\u0001PK',
    ]) {
      expect(() => leggi(t), throwsFormatException, reason: t);
    }
  });

  test('numeri impossibili riportati a valori sensati', () {
    final r = leggi(
      toCsv([
        [
          'avidididadi', 'nome_scheda', 'sport', 'durata_giorni', 'scheda', //
          'giorno', 'giorni_settimana', 'ordine', 'nome', 'serie',
          'recupero_s', 'durata_min', 'distanza_m',
        ],
        [
          '1', 'N' * 500, 'Corsa', '999999', 'condivisa', //
          'A', '1;9', '1', 'Corri', '100000', '-5', '1e12', '',
        ],
      ]),
    );
    final e = r.giorni.single.esercizi.single;
    expect(r.nome, hasLength(100));
    expect(r.durataGiorni, lessThanOrEqualTo(731));
    expect(r.giorni.single.giorni, {1});
    expect((e.serie, e.recuperoS, e.durataMin), (50, 0, '10'));
  });

  test('nome del file', () {
    expect(nomeFileScheda('Busto / Gambe!'), 'scheda-busto-gambe.csv');
    expect(nomeFileScheda('../../x'), 'scheda-x.csv');
    expect(nomeFileScheda(''), 'scheda.csv');
  });

  test('due schede dallo stesso giorno: vale l\'ultima salvata', () {
    final a = leggi(csvScheda(trainer));
    final b = schedaDaCsv(csvScheda(trainer), id: 'seconda', oggi: oggi);
    expect(schedaDel([a, b], oggi)!.id, 'seconda');
  });

  Future<void> apri(WidgetTester t, String testo, AppState state) async {
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 2.7;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => apriSchedaDaTesto(c, state, testo),
              child: const Text('apri'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('apri'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('ricevuta: si vede prima, non si salva da sola', (t) async {
    final state = AppState();
    final ora = soloData(DateTime.now());
    state.schede = [
      trainer.copyWith(nome: 'La mia', inizio: ora, fine: () => null),
    ];
    await apri(t, csvScheda(trainer), state);
    expect(find.byType(SchedaScreen), findsOneWidget);
    expect(find.textContaining('Scheda ricevuta'), findsOneWidget);
    expect(find.textContaining('prende il posto di "La mia"'), findsOneWidget);
    expect(find.textContaining('Panca piana'), findsWidgets);
    expect(find.text('Salva la scheda'), findsOneWidget);
    expect(state.schede.single.nome, 'La mia');
  });

  testWidgets('un file sbagliato dà solo un avviso', (t) async {
    await apri(t, 'ciao', AppState());
    expect(find.byType(SchedaScreen), findsNothing);
    expect(
      find.text('Il file non è una scheda di Avidididadi.'),
      findsOneWidget,
    );
  });
}
