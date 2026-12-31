import 'package:allenamenti_app/adattamento.dart';
import 'package:allenamenti_app/esercizi.dart';
import 'package:allenamenti_app/feedback.dart';
import 'package:allenamenti_app/generatore_endurance.dart';
import 'package:allenamenti_app/generatore_forza.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/registro_forza.dart';
import 'package:flutter_test/flutter_test.dart';

/// Chi non si è mai allenato: 30 minuti, due corse (mercoledì e sabato) e due
/// sedute di forza (lunedì e venerdì), per 12 settimane.
final lunedi = DateTime(2027, 1, 4);
DateTime giorno(int settimana, int g) =>
    DateTime(lunedi.year, lunedi.month, lunedi.day + 7 * settimana + g);

List<PianoRiga> _piano(String sport, List<int> giorni) => [
  for (var w = 0; w < 12; w++)
    for (final g in giorni)
      PianoRiga(
        data: giorno(w, g),
        fascia: 'Mattina',
        sport: sport,
        durataMin: 30,
      ),
];

typedef _Corsa = ({int durata, int serie, int minuti});

/// Le settimane una dopo l'altra, rigenerando il piano ogni lunedì come fa
/// l'app. [esito] dice com'è andata; null = corsa saltata. L'app registra un
/// minuto in meno della seduta prevista (l'ultimo recupero non si conta).
List<List<_Corsa>> _corri(
  EsitoSeduta? Function(int settimana) esito, {
  bool lungo = true,
}) {
  final storico = <Sessione>[];
  final esiti = <(DateTime, EsitoSeduta)>[];
  return [
    for (var w = 0; w < 12; w++)
      () {
        final p = generaPianoEndurance(
          piano: _piano('Corsa', [2, 5]),
          storico: storico,
          sport: {'Corsa'},
          inizio: lunedi,
          da: giorno(w, 0),
          esiti: {'Corsa': esiti},
          principiante: true,
          lungo: lungo,
        );
        final passi = [
          for (final g in [2, 5])
            p.passi.firstWhere(
              (x) =>
                  x.id == 'corsa_${isoData(giorno(w, g))}' &&
                  x.fase == 'principale',
            ),
        ];
        for (final (i, x) in passi.indexed) {
          final e = esito(w);
          if (e == null) continue;
          final d = giorno(w, i == 0 ? 2 : 5);
          esiti.add((d, e));
          storico.add(
            Sessione(
              id: '$d',
              data: d,
              sport: 'Corsa',
              durataMin: x.durataTot - 1,
            ),
          );
        }
        return [
          for (final x in passi)
            (
              durata: x.durataTot,
              serie: int.tryParse(x.serie) ?? 1,
              minuti: int.parse(x.durataMin),
            ),
        ];
      }(),
  ];
}

int difficoltaDi(Esercizio e) => e.difficolta;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('corsa da zero', () {
    int totale(List<_Corsa> s) => s.fold(0, (t, x) => t + x.durata);

    test('il volume cresce anche con poche sedute corte', () {
      final s = _corri((_) => EsitoSeduta.ok);
      expect(totale(s[0]), greaterThanOrEqualTo(55));
      expect(totale(s[10]), greaterThanOrEqualTo(70));
      // Mai più di uno scatto sopra la più impegnativa delle due prima.
      for (var w = 2; w < 12; w++) {
        final prima = totale(s[w - 1]) > totale(s[w - 2])
            ? totale(s[w - 1])
            : totale(s[w - 2]);
        expect(
          totale(s[w]),
          lessThanOrEqualTo((prima + 5).clamp(prima * 1.1, 999)),
          reason: 'settimana ${w + 1}',
        );
      }
      // Ogni quarta settimana si recupera.
      expect(totale(s[3]), lessThan(totale(s[2])));
      expect(s[7].first.minuti, lessThan(s[6].first.minuti));
    });

    test('se è facile i tratti di corsa si allungano prima', () {
      final ok = _corri((_) => EsitoSeduta.ok);
      final facile = _corri((_) => EsitoSeduta.facile);
      expect(facile[4].first.minuti, greaterThan(ok[4].first.minuti));
    });

    test('se è dura, fa male o si salta si torna indietro', () {
      final ok = _corri((_) => EsitoSeduta.ok);
      final dura = _corri((w) => w == 4 ? EsitoSeduta.pesante : EsitoSeduta.ok);
      expect(dura[5].first.minuti, lessThan(ok[5].first.minuti));
      final ferma = _corri((w) => w == 4 || w == 5 ? null : EsitoSeduta.ok);
      expect(ferma[6].first.minuti, lessThan(ok[6].first.minuti));
    });

    test('"Inizia oggi": sedute sempre da 30 minuti, ma si corre di più', () {
      final s = _corri((_) => EsitoSeduta.ok, lungo: false);
      expect(s[10].first.durata, 30);
      final corsi = [for (final x in s) x.first.serie * x.first.minuti];
      expect(corsi[10], greaterThan(corsi[0]));
    });
  });

  group('ruoli della settimana', () {
    // Aprire l'app il giorno del lungo non deve cambiarlo in un'uscita normale.
    for (final (sport, lungo) in [
      ('Bici', 'Uscita lunga'),
      ('Camminata', 'Camminata lunga'),
      ('Corsa', 'Lungo'),
    ]) {
      test('$sport: gli stessi rigenerando a metà settimana', () {
        Map<(DateTime, String), String> tipi(DateTime da) =>
            generaPianoEndurance(
              piano: _piano(sport, [1, 3, 5]),
              storico: const [],
              sport: {sport},
              inizio: lunedi,
              da: da,
            ).tipi;
        for (final w in [0, 1]) {
          final intera = tipi(giorno(w, 0));
          expect(intera[(giorno(w, 5), sport)], lungo);
          for (final g in [3, 5]) {
            expect(
              tipi(giorno(w, g))[(giorno(w, 5), sport)],
              intera[(giorno(w, 5), sport)],
            );
          }
        }
      });
    }

    test('un voto nella norma non accorcia il lungo previsto', () {
      List<int> lunghi(Map<String, List<(DateTime, EsitoSeduta)>> esiti) {
        final p = generaPianoEndurance(
          piano: _piano('Corsa', [0, 5]),
          storico: [
            Sessione(id: 'x', data: lunedi, sport: 'Corsa', durataMin: 30),
          ],
          sport: {'Corsa'},
          inizio: lunedi,
          da: giorno(0, 1),
          esiti: esiti,
        );
        return [
          for (var w = 0; w < 3; w++)
            p.passi
                .firstWhere((x) => x.id == 'corsa_${isoData(giorno(w, 5))}')
                .durataTot,
        ];
      }

      final senza = lunghi(const {});
      final con = lunghi({
        'Corsa': [(lunedi, EsitoSeduta.ok)],
      });
      expect(con, senza);
      expect(con.last, greaterThan(con.first));
    });

    test('saltare una corsa non accorcia quelle della settimana dopo', () {
      final p = generaPianoEndurance(
        piano: _piano('Corsa', [1, 5]),
        storico: [
          Sessione(id: 'x', data: giorno(0, 1), sport: 'Corsa', durataMin: 30),
        ],
        sport: {'Corsa'},
        inizio: lunedi,
        da: giorno(1, 0),
      );
      for (final g in [1, 5]) {
        expect(
          p.passi
              .firstWhere((x) => x.id == 'corsa_${isoData(giorno(1, g))}')
              .durataTot,
          greaterThanOrEqualTo(30),
        );
      }
    });

    test('nuoto da zero pesante: ancora vasche brevi', () {
      List<int> metri(EsitoSeduta esito) => [
        for (final x in generaPianoEndurance(
          piano: _piano('Nuoto', [1, 4]),
          storico: const [],
          sport: {'Nuoto'},
          inizio: lunedi,
          da: giorno(4, 0),
          principiante: true,
          esiti: {
            'Nuoto': [(giorno(4, 0), esito)],
          },
        ).passi)
          if (x.fase == 'principale') int.parse(x.distanzaM),
      ];
      expect(metri(EsitoSeduta.ok).first, 100);
      expect(metri(EsitoSeduta.pesante).first, 50);
    });

    test('nuoto da zero: vasche brevi, mai 200 metri di fila', () {
      final p = generaPianoEndurance(
        piano: _piano('Nuoto', [1, 4]),
        storico: const [],
        sport: {'Nuoto'},
        inizio: lunedi,
        da: lunedi,
        principiante: true,
      );
      final metri = [
        for (final x in p.passi)
          if (x.fase == 'principale') int.parse(x.distanzaM),
      ];
      expect(metri.first, 50);
      expect(metri.take(20), everyElement(lessThanOrEqualTo(100)));
    });
  });

  group('forza da zero', () {
    late List<Esercizio> esercizi;
    late Map<String, Esercizio> perId;
    setUpAll(() async {
      esercizi = await caricaEsercizi();
      perId = {for (final e in esercizi) e.id: e};
    });

    List<WorkoutStep> genera({
      DateTime? da,
      List<RisultatoEsercizio> risultati = const [],
      List<int> giorni = const [0, 4],
      String livello = 'principiante',
    }) => generaPianoForza(
      piano: _piano('Forza', giorni),
      esercizi: esercizi,
      attrezzatura: const {},
      obiettivo: 'generale',
      livello: livello,
      inizio: lunedi,
      da: da ?? lunedi,
      risultati: risultati,
    ).passi;
    WorkoutStep spinta(List<WorkoutStep> passi, DateTime d) => passi.firstWhere(
      (x) =>
          x.id == '$prefissoForza${isoData(d)}' &&
          x.fase == 'principale' &&
          perId[x.esercizio]!.schema == 'spinta_orizzontale',
    );

    test('si comincia dai piegamenti più facili, poi più difficili', () {
      final p = genera();
      expect(spinta(p, giorno(0, 0)).esercizio, 'Incline_Push-Up');
      expect(perId[spinta(p, giorno(4, 0)).esercizio]!.difficolta, 4);
      expect(perId[spinta(p, giorno(8, 0)).esercizio]!.difficolta, 5);
    });

    List<RisultatoEsercizio> fatte(WorkoutStep x, DateTime d, int ripetizioni) {
      return risultatiEsercizi([
        for (var i = 1; i <= 2; i++)
          SerieFatta(
            data: d,
            esercizio: x.esercizio,
            nome: x.descrizione,
            serie: i,
            ripetizioni: ripetizioni,
          ),
      ], genera(livello: 'intermedio'));
    }

    test('chi comincia trova squat e affondi con le mani sulle cosce', () {
      final gambe = [
        for (final p in genera(livello: 'principiante'))
          if (perId[p.esercizio] case final e?
              when p.fase == 'principale' && e.corpoLibero)
            e,
      ];
      final id = {for (final e in gambe) e.id};
      expect(id, contains('Assisted_Squat'));
      expect(id, contains('Bodyweight_Good_Morning'));
      // Sono il gradino sotto le versioni normali.
      int voto(String id) => perId[id]!.difficolta;
      expect(voto('Assisted_Squat'), lessThan(voto('Bodyweight_Squat')));
      expect(
        voto('Assisted_Lunge'),
        lessThan(voto('Bodyweight_Reverse_Lunge')),
      );
    });

    test('sette ripetizioni invece di dieci: un esercizio più facile', () {
      final d = giorno(0, 0);
      final x = spinta(genera(livello: 'intermedio'), d);
      expect(perId[x.esercizio]!.difficolta, 4);
      final r = fatte(x, d, 7);
      expect(r.single.esito, EsitoEsercizio.insufficiente);
      final dopo = genera(
        da: giorno(1, 0),
        risultati: r,
        livello: 'intermedio',
      );
      // Il gradino subito sotto i piegamenti a terra: sulle ginocchia.
      final facile = spinta(dopo, giorno(1, 0)).esercizio;
      expect(facile, 'Knee_Push_Up');
      expect(perId[facile]!.difficolta, lessThan(4));
    });

    test('nove invece di dieci: stesso esercizio, da dove si è arrivati', () {
      final d = giorno(0, 0);
      final x = spinta(genera(livello: 'intermedio'), d);
      final r = fatte(x, d, 9);
      expect(r.single.esito, EsitoEsercizio.giusto);
      final dopo = spinta(
        genera(da: giorno(1, 0), risultati: r, livello: 'intermedio'),
        giorno(1, 0),
      );
      expect(dopo.esercizio, x.esercizio);
      expect(dopo.ripetizioni, startsWith('10-'));
    });

    test('più del massimo in tutte le serie: uno più difficile', () {
      final d = giorno(0, 0);
      final x = spinta(genera(livello: 'intermedio'), d);
      final dopo = spinta(
        genera(
          da: giorno(1, 0),
          risultati: fatte(x, d, 20),
          livello: 'intermedio',
        ),
        giorno(1, 0),
      );
      expect(perId[dopo.esercizio]!.difficolta, greaterThan(4));
    });

    test('una seduta a settimana: A e B si alternano', () {
      final nomi = {
        for (final x in genera(giorni: [0])) x.id: x.nome.split(' · ').first,
      }.values.toList();
      expect(nomi[0], isNot(nomi[1]));
    });

    test('tre sedute a settimana: nessuna uguale a un\'altra', () {
      final p = genera(giorni: [0, 2, 5], livello: 'intermedio');
      Set<String> esercizi(int g) => {
        for (final x in p)
          if (x.id == '$prefissoForza${isoData(giorno(0, g))}' &&
              x.fase == 'principale')
            x.esercizio,
      };
      final (a, b, c) = (esercizi(0), esercizi(2), esercizi(5));
      expect(a.length, greaterThanOrEqualTo(5));
      expect(a.intersection(c).length, lessThanOrEqualTo(2));
      expect(a.intersection(b).length, lessThanOrEqualTo(2));
    });

    test('lo scarico non aggiunge esercizi', () {
      final p = genera(giorni: [0, 2, 5], livello: 'intermedio');
      int quanti(int w) => p
          .where(
            (x) =>
                x.id == '$prefissoForza${isoData(giorno(w, 0))}' &&
                x.fase == 'principale',
          )
          .length;
      expect(quanti(3), quanti(2));
    });

    test('mancare un numero alzato dai voti non rende più facile', () {
      final x = spinta(genera(livello: 'intermedio'), lunedi);
      int dopo(double media) => difficoltaDi(
        perId[spinta(
          genera(
            da: giorno(1, 0),
            risultati: [
              RisultatoEsercizio(
                lunedi,
                x.esercizio,
                media,
                EsitoEsercizio.insufficiente,
              ),
            ],
            livello: 'intermedio',
          ),
          giorno(1, 0),
        ).esercizio]!,
      );
      expect(dopo(12), 4); // dodici vere bastano, anche se ne chiedeva 18
      expect(dopo(5), lessThan(4));
    });

    test('il peso parte da quello usato davvero', () {
      String note(DateTime da, double kg, EsitoEsercizio esito) {
        final riga = _piano('Forza', [0, 3]);
        List<WorkoutStep> gen(DateTime d, List<RisultatoEsercizio> r) =>
            generaPianoForza(
              piano: riga,
              esercizi: esercizi,
              attrezzatura: const {
                'manubri': [2, 4, 6, 8, 10],
              },
              obiettivo: 'generale',
              livello: 'intermedio',
              inizio: lunedi,
              da: d,
              risultati: r,
            ).passi;
        bool caricato(WorkoutStep x) =>
            x.fase == 'principale' &&
            x.esercizio.isNotEmpty &&
            !perId[x.esercizio]!.corpoLibero;
        final x = gen(da, const []).firstWhere(caricato);
        return gen(da, [
          RisultatoEsercizio(giorno(0, 0), x.esercizio, 12, esito, kg: kg),
        ]).firstWhere((y) => y.esercizio == x.esercizio).note;
      }

      // Stesso blocco: stesso peso; blocco nuovo: uno in più.
      expect(note(giorno(1, 0), 6, EsitoEsercizio.superato), contains('6 kg'));
      expect(note(giorno(4, 0), 6, EsitoEsercizio.superato), contains('8 kg'));
      expect(note(giorno(4, 0), 6, EsitoEsercizio.giusto), contains('6 kg'));
      expect(
        note(giorno(1, 0), 6, EsitoEsercizio.insufficiente),
        contains('4 kg'),
      );
    });

    test('chi non è pronto resta sugli stessi piegamenti', () {
      // Quattro settimane a otto ripetizioni, meno delle dieci di partenza.
      final d = giorno(3, 0);
      final x = spinta(genera(livello: 'intermedio'), d);
      final dopo = spinta(
        genera(
          da: giorno(4, 0),
          risultati: [
            RisultatoEsercizio(d, x.esercizio, 9, EsitoEsercizio.giusto),
          ],
          livello: 'intermedio',
        ),
        giorno(4, 0),
      );
      expect(perId[dopo.esercizio]!.difficolta, lessThanOrEqualTo(4));
    });

    test('riscaldamento che cambia e niente pose faticose alla fine', () {
      final p = genera();
      Set<String> fase(DateTime d, String f) => {
        for (final x in p)
          if (x.id == '$prefissoForza${isoData(d)}' && x.fase == f) x.esercizio,
      };
      expect(
        fase(giorno(0, 0), 'riscaldamento'),
        isNot(fase(giorno(0, 4), 'riscaldamento')),
      );
      final finali = {
        for (final x in p)
          if (x.fase == 'mobilità') x.esercizio,
      };
      expect(finali, isNot(contains('Warrior_3')));
      expect(finali, isNot(contains('Chair_Pose')));
      expect(finali.length, greaterThan(6));
    });

    test('senza attrezzi la schiena si allena lo stesso', () {
      expect(
        genera().map((x) => x.esercizio),
        anyOf(contains('Superman_Pull'), contains('Superman')),
      );
    });

    test('due sedute giuste recuperano una giornata storta', () {
      FeedbackSessione f(int g, int fatica) => FeedbackSessione(
        data: giorno(0, g),
        sport: 'Forza',
        fatica: fatica,
        completata: true,
        dolore: false,
        note: '',
      );
      int dopo(List<FeedbackSessione> s) => regola(
        storico: s,
        faticaObiettivo: 7,
        regolazione: -1,
        livello: 'principiante',
      ).regolazione;
      expect(dopo([f(0, 9), f(2, 7)]), -1);
      expect(dopo([f(0, 9), f(2, 7), f(4, 7)]), 0);
    });
  });
}
