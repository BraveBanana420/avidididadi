import 'dart:convert';
import 'dart:math';

import 'package:allenamenti_app/agente_esterno.dart';
import 'package:allenamenti_app/allenamento_agente.dart';
import 'package:allenamenti_app/assistente.dart';
import 'package:allenamenti_app/esecuzione.dart';
import 'package:allenamenti_app/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codice = 'AVD-K7Q2XM';
  final oggi = DateTime(2026, 10, 26); // lunedì

  String blocco(Object json, [String c = codice]) =>
      'Ecco la proposta.\n```\n<avidididadi codice="$c">\n'
      '${jsonEncode(json)}\n</avidididadi>\n```';

  test('codice casuale nel formato giusto', () {
    final a = nuovoCodiceAgente(Random(1));
    expect(a, matches(RegExp(r'^AVD-[A-Z2-9]{6}$')));
    expect(nuovoCodiceAgente(Random(2)), isNot(a));
  });

  test('il messaggio contiene codice e dati, non la logica dell\'app', () {
    final m = messaggioInizialeAgente(
      codice: codice,
      contesto: 'SESSIONI: ...',
      oggi: oggi,
    );
    expect(m, contains('codice="$codice"'));
    expect(m, contains('SESSIONI: ...'));
    expect(
      datiAgente(codice: codice, contesto: 'X', oggi: oggi),
      contains(codice),
    );
  });

  test('legge le modifiche con il codice giusto', () {
    final r = leggiRispostaAgente(
      blocco({
        'modifiche': [
          {
            'azione': 'cambia',
            'data': '2026-10-28',
            'sport': 'Corsa',
            'durata_min': 30,
          },
        ],
      }),
      codice,
    );
    expect(r.modifiche!.single.azione, Azione.cambia);
    expect(r.piano, isNull);
  });

  test(
    'il formato delle risposte c\'è sia all\'inizio sia nei dati aggiornati',
    () {
      // Caso reale: un agente in una chat nuova riceve solo i dati aggiornati
      // e non sa come scrivere il blocco.
      final dati = datiAgente(codice: codice, contesto: 'X', oggi: oggi);
      final inizio = messaggioInizialeAgente(
        codice: codice,
        contesto: 'X',
        oggi: oggi,
      );
      for (final m in [dati, inizio]) {
        expect(m, contains('<avidididadi codice="$codice">'));
        expect(m, contains('</avidididadi>'));
        expect(m, contains('"modifiche"'));
        expect(m, contains('"piano"'));
        expect(m, contains('"forza"'));
        // Una volta sola, non ripetuto.
        expect('UN SOLO blocco'.allMatches(m), hasLength(1));
      }
      expect(inizio, contains('allenatore personale'));
    },
  );

  // Caso reale: ChatGPT analizzava i dati e il blocco andava chiesto a parte.
  test(
    'il blocco è chiesto nella stessa risposta, all\'inizio e alla fine',
    () {
      final dati = datiAgente(codice: codice, contesto: 'MIEI', oggi: oggi);
      final inizio = messaggioInizialeAgente(
        codice: codice,
        contesto: 'MIEI',
        oggi: oggi,
      );
      for (final m in [dati, inizio]) {
        expect('nella STESSA risposta'.allMatches(m), hasLength(1));
        expect(m.indexOf('COSA DEVI FARE'), lessThan(m.indexOf('MIEI\n')));
        expect(
          m.trim(),
          endsWith('"Nessuna modifica da importare:" seguito dal perché.'),
        );
        expect(m, contains('DEVE finire con il blocco'));
        expect(m, contains('spiegami sempre perché non c\'è'));
      }
      expect(istruzioniAgente(codice), contains('nella STESSA risposta'));
    },
  );

  test('il formato chiede un blocco solo e spiega "scambia"', () {
    final m = istruzioniAgente(codice);
    expect(m, contains('UN SOLO blocco'));
    expect(m, contains('"scambia"'));
  });

  test('due blocchi con il codice giusto: si applica tutto, non solo l\'ultimo', () {
    // Caso reale: l'agente toglie la bici di martedì in un blocco e manda le
    // ripetute di giovedì in un altro.
    final r = leggiRispostaAgente(
      '${blocco({
        'modifiche': [
          {'azione': 'rimuovi', 'data': '2026-10-27', 'sport': 'Bici'},
          {'azione': 'cambia', 'data': '2026-10-31', 'sport': 'Corsa', 'durata_min': 100},
        ],
      })}\n\nE poi:\n${blocco({
        'allenamenti': [
          {
            'data': '2026-10-29',
            'sport': 'Bici',
            'tipo': 'Intervalli',
            'nome': 'Soglia 3x10',
            'passi': [
              {'fase': 'riscaldamento', 'minuti': 15, 'intensita': '55-65%'},
              {'fase': 'principale', 'ripeti': 3, 'minuti': 10, 'intensita': '91-95%', 'recupero_s': 300},
              {'fase': 'defaticamento', 'minuti': 10, 'intensita': 'zona 1'},
            ],
          },
        ],
      })}',
      codice,
    );
    expect(r.parti, 2);
    expect(r.modifiche!.length, 2);
    expect(r.allenamenti!.single.nome, 'Soglia 3x10');
  });

  test('un blocco solo con modifiche e allenamenti insieme', () {
    final r = leggiRispostaAgente(
      blocco({
        'modifiche': [
          {'azione': 'rimuovi', 'data': '2026-10-27', 'sport': 'Bici'},
        ],
        'allenamenti': [
          {
            'data': '2026-10-29',
            'sport': 'Corsa',
            'tipo': 'Ripetute',
            'nome': '6x800',
            'passi': [
              {'fase': 'riscaldamento', 'minuti': 15, 'intensita': 'zona 2'},
              {
                'fase': 'principale',
                'ripeti': 6,
                'metri': 800,
                'intensita': 'passo 4:10/km',
                'recupero_s': 90,
              },
              {'fase': 'defaticamento', 'minuti': 10, 'intensita': 'zona 1'},
            ],
          },
        ],
      }),
      codice,
    );
    expect(r.parti, 2);
    expect(r.modifiche!.single.azione, Azione.rimuovi);
    expect(r.allenamenti!.single.sport, 'Corsa');
  });

  test('rifiuta risposte senza blocco, con un altro codice o rotte', () {
    expect(() => leggiRispostaAgente('ciao', codice), throwsFormatException);
    expect(
      () =>
          leggiRispostaAgente(blocco({'modifiche': []}, 'AVD-ALTRO1'), codice),
      throwsFormatException,
    );
    expect(
      () => leggiRispostaAgente(
        '<avidididadi codice="$codice">{rotto</avidididadi>',
        codice,
      ),
      throwsFormatException,
    );
    // Dopo lo scollegamento il codice è vuoto: niente passa.
    expect(
      () => leggiRispostaAgente(blocco({'modifiche': []}), ''),
      throwsFormatException,
    );
  });

  Map<String, dynamic> seduta(String data, String sport, int min) => {
    'data': data,
    'sport': sport,
    'durata_min': min,
    'tipo': 'Lento',
  };

  PianoAgente pianoDi(List<Map<String, dynamic>> sedute) => leggiRispostaAgente(
    blocco({
      'piano': {'da': '2026-10-26', 'motivo': 'base', 'sedute': sedute},
    }),
    codice,
  ).piano!;

  test('piano nuovo valido: sostituisce dal giorno di inizio', () {
    final vecchio = [
      PianoRiga(
        data: DateTime(2026, 10, 20),
        fascia: 'Mattina',
        sport: 'Corsa',
        durataMin: 40,
      ),
      PianoRiga(
        data: DateTime(2026, 10, 27),
        fascia: 'Mattina',
        sport: 'Bici',
        durataMin: 60,
      ),
    ];
    final e = valutaPianoAgente(
      piano: vecchio,
      sessioni: const [],
      proposta: pianoDi([
        seduta('2026-10-27', 'Corsa', 40),
        seduta('2026-10-29', 'Forza', 40),
        seduta('2026-11-03', 'Corsa', 45),
        seduta('2026-11-05', 'Forza', 45),
      ]),
      oggi: oggi,
    );
    expect(e.problemi, isEmpty);
    expect(e.applicabile, isTrue);
    // La riga passata resta, la bici del 27 sparisce.
    expect(e.piano.map((r) => r.sport), [
      'Corsa',
      'Corsa',
      'Forza',
      'Corsa',
      'Forza',
    ]);
    expect(e.piano.first.data, DateTime(2026, 10, 20));
    expect(rigaDaAssistente(e.piano[1]), isTrue);
  });

  test(
    'piano nuovo: niente riposo, crescita troppo rapida, sedute sbagliate',
    () {
      final e = valutaPianoAgente(
        piano: const [],
        sessioni: const [],
        proposta: pianoDi([
          for (var g = 26; g <= 31; g++) seduta('2026-10-$g', 'Corsa', 20),
          seduta('2026-11-01', 'Corsa', 10),
          seduta('2026-11-03', 'Corsa', 200),
          seduta('2026-10-20', 'Corsa', 30),
          seduta('2026-11-04', 'Golf', 30),
          seduta('2026-11-05', 'Nuoto', 500),
        ]),
        oggi: oggi,
      );
      expect(e.applicabile, isFalse);
      final testo = e.problemi.join('\n');
      expect(testo, contains('manca un giorno di riposo'));
      expect(testo, contains('troppi'));
      expect(testo, contains("prima dell'inizio"));
      expect(testo, contains('sport non previsto'));
      expect(testo, contains('durata non sensata'));
      expect(correzioneAgente(e.problemi, codice), contains(codice));
    },
  );

  test('la partenza tiene conto delle settimane fatte', () {
    final sessioni = [
      for (var i = 0; i < 4; i++)
        Sessione(
          id: 's$i',
          data: DateTime(2026, 10, 20).subtract(Duration(days: 7 * i)),
          sport: 'Corsa',
          durataMin: 300,
        ),
    ];
    final e = valutaPianoAgente(
      piano: const [],
      sessioni: sessioni,
      proposta: pianoDi([
        seduta('2026-10-27', 'Corsa', 150),
        seduta('2026-10-29', 'Corsa', 150),
      ]),
      oggi: oggi,
    );
    expect(e.problemi, isEmpty);
  });

  group('allenamenti scritti dall\'agente', () {
    final json = {
      'allenamenti': [
        {
          'data': '2026-11-06',
          'sport': 'bici',
          'tipo': 'Intervalli',
          'nome': 'VO2max 5x4',
          'motivo': 'Per alzare il VO2max.',
          'passi': [
            {
              'fase': 'riscaldamento',
              'nome': 'Pedalata agile',
              'minuti': 10,
              'intensita': '55-65%',
            },
            {
              'fase': 'principale',
              'nome': 'Ripetute',
              'ripeti': 5,
              'minuti': 4,
              'intensita': '106-112%',
              'recupero_s': 180,
            },
            {'fase': 'defaticamento', 'minuti': 10, 'intensita': 'zona 1'},
          ],
        },
      ],
    };

    test('si leggono con i passi, le ripetizioni e la durata', () {
      final r = leggiRispostaAgente(blocco(json), codice);
      final a = r.allenamenti!.single;
      expect(r.motivo, 'Per alzare il VO2max.');
      expect(a.sport, 'Bici');
      expect(a.data, DateTime(2026, 11, 6));
      expect(a.nome, 'VO2max 5x4');
      expect(a.passi, hasLength(3));
      expect(a.passi[1].serie, '5');
      expect(a.passi[1].intensita, '106-112%');
      expect(a.passi[1].recuperoS, '180');
      expect(a.passi[2].descrizione, 'Defaticamento');
      // 10 + 5×4 + 5 recuperi da 3 min (anche prima del defaticamento) + 10
      expect(a.durataMin, 55);
      expect(a.passi.every((s) => s.id == 'agente-2026-11-06-bici'), isTrue);
      expect(a.passi.every((s) => s.durataTot == 55), isTrue);
    });

    test('la durata scritta vale se i passi non hanno tempo', () {
      final r = leggiRispostaAgente(
        blocco({
          'allenamenti': [
            {
              'data': '2026-11-07',
              'sport': 'Corsa',
              'durata_min': 50,
              'passi': [
                {'metri': 10000, 'intensita': 'zona 2'},
              ],
            },
          ],
        }),
        codice,
      );
      final a = r.allenamenti!.single;
      expect(a.durataMin, 50);
      expect(a.passi.single.durataTot, 50);
      // Senza durata scritta: 0, perché i metri non dicono i minuti.
      expect(
        leggiRispostaAgente(
          blocco(json),
          codice,
        ).allenamenti!.single.durataIndicata,
        isNull,
      );
    });

    test('il blocco con i passi diventa blocchi per il player', () {
      final a = leggiRispostaAgente(blocco(json), codice).allenamenti!.single;
      final b = blocchiDa(a.passi);
      // riscaldamento + 5 ripetute + 5 recuperi + defaticamento
      expect(b, hasLength(12));
      expect(b.where((x) => x.tipo == TipoBlocco.recupero), hasLength(5));
      expect(b[1].secondi, 240);
    });

    test('anche l\'obiettivo secondario, dall\'assistente', () {
      final a = leggiRispostaAgente(
        blocco({
          'allenamenti': [
            {
              'data': '2026-11-07',
              'sport': 'Bici',
              'passi': [
                {'minuti': 20, 'intensita': '200 W', 'secondario': '85-90'},
              ],
            },
          ],
        }),
        codice,
      ).allenamenti!.single;
      expect(a.passi.single.obiettivo2, '85-90 rpm');
    });

    test('passi sbagliati: un messaggio chiaro', () {
      Map<String, dynamic> con(
        Map<String, dynamic> passo, [
        String sport = 'Bici',
      ]) => {
        'allenamenti': [
          {
            'data': '2026-11-06',
            'sport': sport,
            'passi': [passo],
          },
        ],
      };
      expect(
        () => leggiRispostaAgente(blocco(con({'nome': 'x'})), codice),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => leggiRispostaAgente(
          blocco(con({'minuti': 10, 'ripeti': 99})),
          codice,
        ),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => leggiRispostaAgente(blocco(con({'minuti': 10}, 'Forza')), codice),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => leggiRispostaAgente(blocco(con({'minuti': 301})), codice),
        throwsA(isA<FormatException>()),
      );
    });

    test('nel piano prende il posto della seduta di quel giorno', () {
      final a = leggiRispostaAgente(blocco(json), codice).allenamenti!.single;
      final piano = [
        PianoRiga(
          data: DateTime(2026, 11, 6),
          fascia: 'Mattina',
          sport: 'Bici',
          tipo: 'Uscita',
          durataMin: 60,
        ),
        PianoRiga(
          data: DateTime(2026, 11, 6),
          fascia: 'Sera',
          sport: 'Forza',
          durataMin: 45,
        ),
      ];
      final nuovo = pianoCon(piano, a);
      expect(nuovo, hasLength(2));
      final bici = nuovo.firstWhere((r) => r.sport == 'Bici');
      expect(bici.tipo, 'Intervalli');
      expect(bici.durataMin, 55);
      expect(bici.fascia, 'Mattina'); // l'orario resta quello di prima
      // In un giorno senza bici si aggiunge.
      expect(pianoCon([piano.last], a), hasLength(2));
    });

    test('le istruzioni spiegano il formato degli allenamenti', () {
      final m = istruzioniAgente(codice);
      expect(m, contains('"allenamenti"'));
      expect(m, contains('recupero_s'));
    });
  });
}
