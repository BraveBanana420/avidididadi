import 'package:allenamenti_app/esercizi.dart';
import 'package:allenamenti_app/esecuzione.dart';
import 'package:allenamenti_app/generatore_mobilita.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/sincronizzazione.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<Esercizio> catalogo;
  setUpAll(() async => catalogo = await caricaEsercizi());
  final lunedi = DateTime(2026, 10, 26);

  test('seduta a tempo, sulla zona scelta, senza attrezzi', () {
    final s = sedutaMobilita(
      esercizi: catalogo,
      attrezzatura: const {},
      data: lunedi,
      minuti: 20,
      focus: 'Anche e gambe',
    );
    expect(s, isNotEmpty);
    expect(s.every((x) => x.sport == 'Mobilità'), true);
    // Tutta a tempo: la modalità allenamento passa da sola.
    expect(
      blocchiDa(s)
          .where((b) => b.tipo == TipoBlocco.lavoro)
          .every((b) => b.aTempo),
      true,
    );
    final perId = {for (final e in catalogo) e.id: e};
    final gambe = focusMobilita['Anche e gambe']!;
    final inZona = s.where(
      (x) => perId[x.esercizio]!.muscoli.any(gambe.contains),
    );
    expect(inZona.length, greaterThanOrEqualTo(s.length ~/ 2));
    // Niente rullo se non c'è nell'attrezzatura.
    expect(s.any((x) => perId[x.esercizio]!.schema == 'rullo'), false);
    // Durata vicina a quella prevista (cambi compresi).
    final secondi = blocchiDa(s).fold(0, (t, b) => t + (b.secondi ?? 0));
    expect(secondi, inInclusiveRange(12 * 60, 24 * 60));
  });

  test('per lato solo gli esercizi da fare su un lato e poi sull\'altro', () {
    final perId = {for (final e in catalogo) e.id: e};
    // Su un lato: anche le circonduzioni dell'anca e il rullo sui glutei.
    for (final id in [
      'Kneeling_Hip_Flexor',
      'Hip_Circles_prone',
      'Piriformis-SMR',
    ]) {
      expect(durataMobilita(perId[id]!), '30 s per lato', reason: id);
    }
    // Con tutti e due i lati insieme: lo stesso minuto, senza cambio lato.
    for (final id in ['Cat_Stretch', 'Childs_Pose', 'Quadriceps-SMR']) {
      expect(durataMobilita(perId[id]!), '60 s', reason: id);
    }
    expect(durataMobilita(perId['Arm_Circles']!), '30 s');
    expect(durataMobilita(perId['Neck_Rolls']!), '30 s');
    final s = sedutaMobilita(
      esercizi: catalogo,
      attrezzatura: const {'rullo': []},
      data: lunedi,
      minuti: 30,
      focus: 'Anche e gambe',
    );
    for (final x in s) {
      expect(
        x.ripetizioni.contains('per lato'),
        perId[x.esercizio]!.lati,
        reason: x.esercizio,
      );
    }
    // Le circonduzioni scaldano: vengono prima di tutto il resto.
    final circ = [for (final x in s) x.esercizio.contains('Circles')];
    expect(circ, [...circ]..sort((a, b) => (b ? 1 : 0) - (a ? 1 : 0)));
  });

  test('le rotazioni del collo scaldano: 30 s, prima degli allungamenti', () {
    // Con le rotazioni tutti gli esercizi passano prima o poi.
    var viste = 0;
    for (var giro = 0; giro < catalogo.length; giro++) {
      final s = sedutaMobilita(
        esercizi: catalogo,
        attrezzatura: const {},
        data: lunedi,
        minuti: 20,
        focus: 'Spalle e petto',
        rotazione: giro,
      );
      final i = s.indexWhere((x) => x.esercizio == 'Neck_Rolls');
      if (i < 0) continue;
      viste++;
      expect(s[i].ripetizioni, '30 s');
      expect(s[i].fase, 'riscaldamento');
      expect(s.take(i).every((x) => x.fase == 'riscaldamento'), isTrue);
    }
    expect(viste, greaterThan(0));
  });

  test('nel piano: dopo la corsa tocca alle gambe, poi le zone ruotano', () {
    PianoRiga r(int g, String sport) => PianoRiga(
      data: lunedi.add(Duration(days: g)),
      fascia: 'Sera',
      sport: sport,
      durataMin: 20,
    );
    final p = generaPianoMobilita(
      piano: [
        r(1, 'Corsa'),
        r(2, 'Mobilità'),
        r(4, 'Mobilità'),
        r(6, 'Mobilità'),
      ],
      esercizi: catalogo,
      attrezzatura: const {},
      da: lunedi,
    );
    expect(p.programma.length, 3);
    expect(p.tipi[lunedi.add(const Duration(days: 2))], 'Anche e gambe');
    expect(
      {
        p.tipi[lunedi.add(const Duration(days: 4))],
        p.tipi[lunedi.add(const Duration(days: 6))],
      }.length,
      2,
    );
    expect(
      p.programma.every((x) => x.idWorkout.startsWith(prefissoMobilita)),
      true,
    );
  });

  test('yoga e stretching diventano mobilità', () {
    expect(normSport('yoga'), 'Mobilità');
    expect(normSport('mobilita'), 'Mobilità');
    expect(normSport('MOBILITÀ'), 'Mobilità');
    expect(mappaAttivita('YOGA'), ('Mobilità', 'Yoga'));
    expect(mappaAttivita('FLEXIBILITY'), ('Mobilità', 'Stretching'));
  });
}
