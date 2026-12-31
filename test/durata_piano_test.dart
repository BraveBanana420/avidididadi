import 'dart:io';

import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/carico.dart';
import 'package:allenamenti_app/consigli.dart';
import 'package:allenamenti_app/csv.dart';
import 'package:allenamenti_app/esercizi.dart';
import 'package:allenamenti_app/feedback.dart';
import 'package:allenamenti_app/generatore_endurance.dart';
import 'package:allenamenti_app/generatore_forza.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/profilo.dart';
import 'package:allenamenti_app/registro_forza.dart';
import 'package:allenamenti_app/storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lunedì 28 dicembre 2026: in mezzo a 26 settimane cade il cambio dell'ora.
final _lunedi = DateTime(2026, 12, 28);

PianoEndurance _genera(String sport, {int minuti = 30}) => generaPianoEndurance(
  piano: [
    for (var w = 0; w < 32; w++)
      for (final g in [0, 2, 5])
        PianoRiga(
          data: DateTime(2026, 12, 28 + 7 * w + g),
          fascia: 'Mattina',
          sport: sport,
          durataMin: minuti,
        ),
  ],
  storico: const [],
  sport: {sport},
  inizio: _lunedi,
  da: _lunedi,
  principiante: true,
);

/// I passi della seduta del giorno [g] (0 = lunedì) nella settimana [w].
List<WorkoutStep> _passi(PianoEndurance p, String sport, int w, int g) {
  final d = DateTime(2026, 12, 28 + 7 * w + g);
  return [
    for (final x in p.passi)
      if (x.id == '${prefissoEndurance(sport)}${isoData(d)}') x,
  ];
}

void main() {
  test('da zero alla corsa continua senza gradini', () {
    final p = _genera('Corsa');
    int corsa(int w) => int.parse(
      _passi(
        p,
        'Corsa',
        w,
        0,
      ).firstWhere((x) => x.fase == 'principale').durataMin,
    );
    expect(
      [for (var w = 0; w < 14; w++) corsa(w)],
      [
        2, 2, 3, 2, //
        3, 4, 5, 4, //
        6, 8, 10, 8, //
        12, 15,
      ],
    );
    // Ogni settimana normale cresce al massimo della metà sulla più alta.
    var alta = corsa(0);
    for (var w = 1; w < 14; w++) {
      expect(corsa(w), lessThanOrEqualTo(alta * 1.5), reason: 'settimana $w');
      if (corsa(w) > alta) alta = corsa(w);
    }
    // Il tratto veloce arriva solo dopo la corsa continua.
    String tipo(int w) =>
        p.tipi[(DateTime(2026, 12, 28 + 7 * w + 2), 'Corsa')]!;
    expect(tipo(15), 'Lento');
    expect(tipo(16), 'Allunghi');
    expect(tipo(20), 'Fartlek');
    // Finite le tappe comincia il primo tema di chi è già allenato.
    expect(tipo(25), 'Fartlek');
    expect(tipo(29), 'Tempo run');
  });

  test('corsa e cammino: la seduta dura circa quanto deve', () {
    for (final minuti in [20, 30, 45, 60]) {
      final p = _genera('Corsa', minuti: minuti);
      for (var w = 0; w < 14; w++) {
        final passi = _passi(p, 'Corsa', w, 0);
        final x = passi.firstWhere((x) => x.fase == 'principale');
        var fatti = int.parse(x.serie) * (int.parse(x.durataMin) + 1);
        // Il resto del tempo si cammina, prima e dopo.
        for (final y in passi.where((y) => y != x)) {
          fatti += int.parse(y.durataMin);
        }
        // All'inizio mai più di venti minuti di corsa, anche con un'ora.
        if (w == 0) {
          expect(
            int.parse(x.serie) * int.parse(x.durataMin),
            lessThanOrEqualTo(20),
          );
        }
        expect(
          fatti,
          closeTo(x.durataTot, 7),
          reason: '$minuti min, settimana $w',
        );
      }
    }
  });

  test('camminata e bici da zero: i tratti impegnativi si allungano', () {
    int tratto(String sport, int w) => int.parse(
      _passi(
        _genera(sport, minuti: 45),
        sport,
        w,
        2,
      ).firstWhere((x) => x.fase == 'principale').durataMin,
    );
    expect(
      [
        for (final w in [4, 5, 6]) tratto('Camminata', w),
      ],
      [1, 2, 3],
    );
    expect(
      [
        for (final w in [4, 5, 6, 8]) tratto('Bici', w),
      ],
      [2, 3, 4, 5],
    );
    // Poi contano i minuti in salita di tutta la seduta: mai meno di prima.
    int salita(int w) {
      final x = _passi(
        _genera('Bici', minuti: 45),
        'Bici',
        w,
        2,
      ).firstWhere((x) => x.fase == 'principale');
      return int.parse(x.serie) * int.parse(x.durataMin);
    }

    expect(salita(8), greaterThan(salita(6)));
    expect(salita(9), greaterThanOrEqualTo(salita(8)));
  });

  test('la fine del piano è di domenica, dopo settimane intere', () {
    expect(finePiano(DateTime(2026, 12, 27), 4), DateTime(2027, 1, 25));
    expect(finePiano(_lunedi, 4), DateTime(2027, 1, 25));
    expect(finePiano(_lunedi, 24).weekday, DateTime.monday);
    expect(settimaneTra(_lunedi, DateTime(2027, 6, 14)), 24);
  });

  test('dopo una pausa si riprende da dove si era arrivati', () {
    final sabato = DateTime(2027, 1, 23); // ultima seduta di 4 settimane
    int settimana(DateTime da) => settimaneTra(
      lunediDi(inizioDopoPausa(_lunedi, sabato, da)),
      lunediDi(inizioBlocchi(da)),
    );
    expect(settimana(DateTime(2027, 1, 24)), 4); // senza pausa
    expect(settimana(DateTime(2027, 2, 8)), 4); // due settimane fermi
    expect(settimana(DateTime(2027, 3, 15)), 0); // più di un mese: si ripete
  });

  test('i profili vecchi: da zero solo nel primo mese', () {
    final oggi = DateTime(2026, 12, 27);
    Profilo p(String livello, DateTime? inizio) => Profilo()
      ..livello = livello
      ..inizioEndurance = inizio;
    expect(
      daZeroDaiVecchi(p('principiante', DateTime(2026, 12, 7)), oggi),
      true,
    );
    expect(
      daZeroDaiVecchi(p('principiante', DateTime(2026, 10, 5)), oggi),
      false,
    );
    expect(daZeroDaiVecchi(p('', DateTime(2026, 12, 7)), oggi), false);
    final t = Tabella(
      {'chiave': 0, 'valore': 1},
      (Profilo()
            ..daZero = true
            ..pianoSettimane = 4)
          .toRows(),
    );
    expect(Profilo.da(t).daZero, true);
    expect(Profilo.da(t).pianoSettimane, 4);
  });

  test('una corsa di 15 minuti ne dura 15, anche se è di qualità', () {
    final p = _genera('Corsa', minuti: 15);
    final corse = <String, List<WorkoutStep>>{};
    for (final x in p.passi) {
      (corse[x.id] ??= []).add(x);
    }
    final brevi = corse.values.where((c) => c.first.durataTot < 20);
    expect(brevi, isNotEmpty);
    for (final c in brevi) {
      expect(
        c.map((x) => x.nome).first,
        isNot(anyOf(contains('Tempo run'), contains('Fartlek'))),
      );
    }
  });

  group('nell\'app', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late Directory dati;
    setUp(() {
      dati = Directory.systemTemp.createTempSync('durata');
      final m =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      m.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => dati.path,
      );
      m.setMockMethodCallHandler(
        const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
        (_) async => null,
      );
    });
    tearDown(() => dati.deleteSync(recursive: true));

    Future<AppState> configura({
      List<String> sport = const ['Corsa'],
      int settimane = 4,
    }) async {
      final s = AppState();
      await s.configuraDaZero(
        nome: 'Marco',
        sport: sport,
        giorni: 3,
        minuti: 30,
        livello: 'principiante',
        settimane: settimane,
      );
      return s;
    }

    String corsa(AppState s, PianoRiga r) =>
        s.passiSeduta(r.data, r.sport, r.tipo).first.durataMin;

    test('4 settimane, poi altre 4 in progressione', () async {
      final s = await configura();
      final oggi = soloData(DateTime.now());
      final fine = finePiano(oggi, 4);
      expect(s.piano.every((r) => r.data.isBefore(fine)), true);
      expect(s.ultimoGiornoPiano!.weekday, DateTime.saturday);
      final prima = [for (final r in s.piano) (r.data, r.tipo, corsa(s, r))];

      final ultimo = await s.continuaPiano();
      expect(ultimo, DateTime(fine.year, fine.month, fine.day + 27));
      // Le prime 4 settimane restano uguali, poi si sale piano.
      expect([
        for (final r in s.piano.take(prima.length))
          (r.data, r.tipo, corsa(s, r)),
      ], prima);
      final dopo = s.piano.skip(prima.length).toList();
      expect(dopo.length, 12);
      expect(corsa(s, dopo.first), '3');
      expect(corsa(s, dopo.last), '4');
    });

    test('piano finito da tre settimane: continua da oggi, dallo stesso '
        'punto', () async {
      final s = await configura();
      final oggi = soloData(DateTime.now());
      DateTime indietro(DateTime d) => DateTime(d.year, d.month, d.day - 49);
      // Come se il piano fosse stato creato sette settimane fa.
      s.piano = [for (final r in s.piano) r.copia(data: indietro(r.data))];
      s.profilo.inizioEndurance = indietro(s.profilo.inizioEndurance!);
      await Storage.writePiano(s.piano);
      await s.continuaPiano();
      final nuove = s.piano.where((r) => !r.data.isBefore(oggi)).toList();
      final lunedi = lunediDi(inizioBlocchi(oggi));
      final prima = nuove.firstWhere((r) => !r.data.isBefore(lunedi));
      expect(corsa(s, prima), '3'); // la quinta settimana, non l'ottava
    });

    test('gli attrezzi scelti all\'inizio entrano nel piano', () async {
      final s = AppState()..esercizi = await caricaEsercizi();
      await s.configuraDaZero(
        nome: 'Marco',
        sport: ['Forza'],
        giorni: 3,
        minuti: 30,
        livello: 'principiante',
        conAttrezzi: {
          'manubri': [4, 6, 8],
        },
      );
      expect(s.attrezzatura.keys, ['manubri']);
      expect(s.workout.any((p) => p.note.contains('kg')), true);
      expect(
        attrezzaturaDa(await Storage.readTabella('attrezzatura.csv')).keys,
        ['manubri'],
      );
    });

    test(
      'il consiglio dell\'attrezzo, chiuso, non torna per un mese',
      () async {
        final s = AppState()..esercizi = await caricaEsercizi();
        final oggi = soloData(DateTime.now());
        final ieri = DateTime(oggi.year, oggi.month, oggi.day - 1);
        final id = '$prefissoForza${isoData(ieri)}';
        final facili = [
          for (final e in s.esercizi)
            if (e.tipo == 'forza' && e.corpoLibero && !aTenuta(e.id)) e,
        ].take(5).toList();
        s.profilo
          ..obiettivo = 'generale'
          ..livello = 'avanzato';
        s.workout = [
          for (final (i, e) in facili.indexed)
            WorkoutStep(
              id: id,
              sport: 'Forza',
              nome: 'A',
              durataTot: 45,
              ordine: i,
              fase: 'principale',
              descrizione: e.nome,
              serie: '1',
              ripetizioni: '20-25',
              distanzaM: '',
              durataMin: '',
              intensita: '',
              recuperoS: '',
              note: '',
              esercizio: e.id,
            ),
        ];
        s.serieFatte = [
          for (final e in facili)
            SerieFatta(
              data: ieri,
              esercizio: e.id,
              nome: e.nome,
              serie: 1,
              ripetizioni: 25,
            ),
        ];
        bool consigliato() =>
            s.consigliOggi.any((c) => c.tipo == TipoConsiglio.attrezzo);
        expect(consigliato(), isTrue);
        await s.chiudiConsigli();
        s.profilo.consigliChiusi = null; // domani
        expect(consigliato(), isFalse);
        s.profilo.attrezzoRimandato = oggi; // passato il mese
        expect(consigliato(), isTrue);
        // Con un paio di manubri non serve più.
        s.attrezzatura = {
          'manubri': [5, 10],
        };
        expect(consigliato(), isFalse);
      },
    );

    test('Gio e Ali: il livello segue le ripetizioni, mai il primo '
        'mese', () async {
      Future<String> dopo({
        required int giorni,
        bool conData = true,
        int fatica = 7,
      }) async {
        final s = AppState()..esercizi = await caricaEsercizi();
        await s.configuraDaZero(
          nome: 'Gio',
          sport: ['Forza'],
          giorni: 3,
          minuti: 30,
          livello: 'principiante',
        );
        final oggi = soloData(DateTime.now());
        DateTime fa(int n) => DateTime(oggi.year, oggi.month, oggi.day - n);
        s.profilo.cambioLivello = conData ? fa(giorni) : null;
        // Tre sedute passate, tutte al massimo.
        final modello = s.workout
            .where((x) => x.id == s.workout.first.id)
            .toList();
        s.workout = [
          for (final n in [6, 4, 2])
            for (final x in modello) x.conId('$prefissoForza${isoData(fa(n))}'),
        ];
        s.feedback = const [];
        for (final n in [6, 4, 2]) {
          await s.salvaSerie(fa(n), [
            for (final x in modello)
              if (x.fase == 'principale')
                if (ripetizioniPreviste(x.ripetizioni) case (_, final massimo))
                  SerieFatta(
                    data: fa(n),
                    esercizio: x.esercizio,
                    nome: x.descrizione,
                    serie: 1,
                    ripetizioni: massimo,
                  ),
          ]);
        }
        for (final n in [6, 4, 2]) {
          await s.salvaFeedback(FeedbackSessione(data: fa(n), fatica: fatica));
        }
        return s.profilo.livello;
      }

      expect(await dopo(giorni: 40), 'intermedio');
      expect(await dopo(giorni: 10), 'principiante');
      expect(await dopo(giorni: 40, fatica: 9), 'principiante');
      // Un profilo vecchio, senza data: non sale alla terza seduta.
      expect(await dopo(giorni: 0, conData: false, fatica: 3), 'principiante');
    });

    test(
      'la forza che salta si sposta con un tocco, anche in calendario',
      () async {
        final s = await configura(sport: ['Corsa', 'Forza']);
        final forza = s.settimana.singleWhere((x) => x.sport == 'Forza');
        final n = await s.spostaAllenamento(
          Spostamento('Forza', forza.giorno, 7),
        );
        expect(n, greaterThan(0));
        expect(s.settimana.singleWhere((x) => x.sport == 'Forza').giorno, 7);
        final oggi = soloData(DateTime.now());
        final prossime = s.piano.where(
          (r) => r.sport == 'Forza' && r.data.isAfter(oggi),
        );
        expect(prossime, isNotEmpty);
        expect(prossime.every((r) => r.data.weekday == 7), true);
      },
    );

    test('piano nuovo: si riparte, ma le preferenze restano', () async {
      final s = await configura(sport: ['Corsa', 'Forza'], settimane: 12);
      s.profilo.avanzata = 'si';
      await s.configuraDaZero(
        nome: '',
        sport: ['Corsa'],
        giorni: 3,
        minuti: 45,
        livello: 'intermedio',
        settimane: 8,
        nuovo: true,
      );
      expect(s.profilo.nome, 'Marco');
      expect(s.profilo.modoAvanzato, true);
      expect(s.profilo.obiettivo, isEmpty);
      expect(s.profilo.daZero, false);
      expect(s.piano.map((r) => r.sport).toSet(), {'Corsa'});
      expect(s.programma.every((p) => p.sport == 'Corsa'), true);
      expect(
        s.profilo.inizioEndurance,
        inizioBlocchi(soloData(DateTime.now())),
      );
      expect(s.ultimoGiornoPiano!.isBefore(finePiano(DateTime.now(), 8)), true);
    });
  });
}
