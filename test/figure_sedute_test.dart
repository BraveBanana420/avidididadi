import 'package:allenamenti_app/allenamento_agente.dart';
import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/csv.dart';
import 'package:allenamenti_app/esercizi.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/scheda.dart';
import 'package:allenamenti_app/screens/schede_screen.dart';
import 'package:allenamenti_app/screens/sezioni_seduta.dart';
import 'package:allenamenti_app/screens/workout_screen.dart';
import 'package:allenamenti_app/sincronizzazione.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Ogni esercizio del catalogo ha la sua figura, in qualsiasi seduta: non solo
// nel riscaldamento e nei circuiti.

void main() {
  final giorno = DateTime(2027, 1, 4);
  late List<Esercizio> catalogo;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    catalogo = await caricaEsercizi();
  });

  WorkoutStep passo(
    String sport,
    int ordine,
    String fase,
    String esercizio, {
    int circuito = 0,
  }) => WorkoutStep(
    id: idAllenamentoAgente(giorno, sport),
    nome: 'Seduta',
    sport: sport,
    durataTot: 40,
    ordine: ordine,
    fase: fase,
    descrizione: esercizio.isEmpty ? 'Salto della corda' : esercizio,
    esercizio: esercizio,
    serie: '3',
    ripetizioni: '10',
    distanzaM: '',
    durataMin: '',
    intensita: '',
    recuperoS: '60',
    note: '',
    circuito: circuito,
  );

  Future<void> apri(
    WidgetTester t,
    String sport,
    List<WorkoutStep> passi, {
    bool fatta = false,
  }) async {
    t.view.physicalSize = const Size(360, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: WorkoutScreen(
          state: AppState()
            ..esercizi = catalogo
            ..allenamentiAgente = passi
            ..piano = [PianoRiga(data: giorno, fascia: 'Mattina', sport: sport)]
            ..sessioni = [
              if (fatta)
                Sessione(
                  id: 'app-1',
                  data: giorno,
                  sport: sport,
                  tipo: '',
                  durataMin: 40,
                  fonte: fonteApp,
                ),
            ],
          data: giorno,
          sport: sport,
          tipo: '',
          fascia: '',
          durataMin: 40,
        ),
      ),
    );
  }

  testWidgets('forza senza circuito: figure anche nella parte centrale', (
    t,
  ) async {
    await apri(t, 'Forza', [
      passo('Forza', 1, 'riscaldamento', 'Arm_Circles'),
      passo('Forza', 2, 'principale', 'Bodyweight_Squat'),
      passo('Forza', 3, 'principale', 'Split_Jump'),
      passo('Forza', 4, 'mobilità', 'Cat_Stretch'),
    ]);
    expect(find.byType(FiguraEsercizio), findsNWidgets(4));
    // Schermo stretto e caratteri grandi: ci sta tutto lo stesso.
    t.view.physicalSize = const Size(320, 4000);
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pump();
    expect(t.takeException(), isNull);
  });

  testWidgets('circuito dentro la seduta: figure', (t) async {
    await apri(t, 'Forza', [
      passo('Forza', 1, 'riscaldamento', 'Arm_Circles'),
      passo('Forza', 2, 'principale', 'Bodyweight_Squat', circuito: 1),
      passo('Forza', 3, 'principale', 'Split_Jump', circuito: 1),
    ]);
    expect(find.byType(FiguraEsercizio), findsNWidgets(3));
  });

  testWidgets('mobilità: figure; scritto a mano: solo il testo', (t) async {
    await apri(t, 'Mobilità', [
      passo('Mobilità', 1, 'mobilità', 'Cat_Stretch'),
      passo('Mobilità', 2, 'mobilità', 'Arm_Circles'),
      passo('Mobilità', 3, 'mobilità', ''),
    ]);
    expect(find.byType(FiguraEsercizio), findsNWidgets(2));
    expect(find.text('Salto della corda'), findsOneWidget);
  });

  testWidgets('sedute già salvate, da fare e fatte: figure', (t) async {
    // Un file di prima dei circuiti, con un esercizio che poi è stato
    // sostituito nel catalogo.
    const colonne = ['id_workout', 'sport', 'ordine', 'fase', 'descrizione'];
    final vecchia = Tabella({
      for (final (i, c) in [...colonne, 'id_esercizio'].indexed) c: i,
    }, []);
    final id = idAllenamentoAgente(giorno, 'Forza');
    final passi = [
      for (final r in [
        [id, 'Forza', '1', 'riscaldamento', 'Circonduzioni', 'Arm_Circles'],
        [id, 'Forza', '2', 'principale', 'Squat', 'Bodyweight_Squat'],
        [
          id,
          'Forza',
          '3',
          'principale',
          'Affondi camminati',
          'Bodyweight_Walking_Lunge',
        ],
      ])
        WorkoutStep.da(vecchia, r)!,
    ];
    for (final fatta in [false, true]) {
      await apri(t, 'Forza', passi, fatta: fatta);
      expect(
        find.byType(FiguraEsercizio),
        findsNWidgets(3),
        reason: 'fatta: $fatta',
      );
    }
  });

  testWidgets('schede e brick: figure in elenco, circuiti compresi', (t) async {
    EsercizioScheda e(String id, {int circuito = 0}) => EsercizioScheda(
      esercizio: id,
      nome: id.isEmpty ? 'A mano' : id,
      ripetizioni: '10',
      circuito: circuito,
    );
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ElencoEsercizi(
              state: AppState()..esercizi = catalogo,
              sport: 'Forza',
              esercizi: [
                e('Bodyweight_Squat'),
                e(''),
                e('Split_Jump', circuito: 1),
                e('Crunches', circuito: 1),
              ],
              cambia: (_) {},
            ),
          ),
        ),
      ),
    );
    expect(find.byType(FiguraEsercizio), findsNWidgets(3));
  });
}
