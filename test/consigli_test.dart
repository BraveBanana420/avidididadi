import 'package:allenamenti_app/consigli.dart';
import 'package:allenamenti_app/csv.dart';
import 'package:allenamenti_app/esercizi.dart';
import 'package:allenamenti_app/generatore_forza.dart';
import 'package:allenamenti_app/l10n/lingua.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/profilo.dart';
import 'package:allenamenti_app/recupero.dart';
import 'package:allenamenti_app/registro_forza.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Sabato 19 dicembre 2026.
  final oggi = DateTime(2026, 12, 19);
  var n = 0;
  Sessione s(
    DateTime d, {
    String sport = 'Corsa',
    int min = 45,
    double km = 0,
  }) => Sessione(
    id: 's${n++}',
    data: d,
    sport: sport,
    durataMin: min,
    distanzaKm: km,
  );
  PianoRiga p(String sport, int min, [DateTime? d]) =>
      PianoRiga(data: d ?? oggi, fascia: '', sport: sport, durataMin: min);
  DateTime giorni(int fa) => DateTime(oggi.year, oggi.month, oggi.day - fa);

  // Due allenamenti a settimana nelle ultime settimane: storico tranquillo.
  final tranquillo = [for (var i = 2; i <= 20; i += 3) s(giorni(i))];

  List<TipoConsiglio> tipi(List<Consiglio> c) => [for (final x in c) x.tipo];

  test('niente da dire: nessun consiglio', () {
    expect(
      consigliDelGiorno(sessioni: tranquillo, previsti: const [], oggi: oggi),
      isEmpty,
    );
  });

  group('recupero', () {
    // Quattro settimane di FC a riposo intorno a 52 e HRV intorno a 60.
    List<GiornoRecupero> storico(GiornoRecupero oggiR) => [
      for (var i = 28; i >= 1; i--)
        GiornoRecupero(giorni(i), fcRiposo: 52, hrv: 60, sonnoMin: 450),
      oggiR,
    ];

    test('battiti a riposo alti: accorcia se serve, con i numeri', () {
      final pr = valutaRecupero(
        storico(GiornoRecupero(oggi, fcRiposo: 59, hrv: 58, sonnoMin: 430)),
        oggi,
      );
      final c = consigliDelGiorno(
        sessioni: tranquillo,
        previsti: [p('Bici', 50)],
        oggi: oggi,
        prontezza: pr,
      );
      expect(c.first.tipo, TipoConsiglio.recupero);
      expect(c.first.cosa, l10n.cnsAscoltaCosa);
      expect(c.first.perche, contains('59 bpm'));
      expect(c.first.perche, contains('52'));
    });

    test('battiti alti, HRV bassa e poco sonno: seduta più corta', () {
      final pr = valutaRecupero(
        storico(GiornoRecupero(oggi, fcRiposo: 60, hrv: 45, sonnoMin: 320)),
        oggi,
      );
      expect(pr!.stato, StatoRecupero.basso);
      final c = consigliDelGiorno(
        sessioni: tranquillo,
        previsti: [p('Corsa', 40)],
        oggi: oggi,
        prontezza: pr,
      );
      expect(c.first.cosa, l10n.cnsAccorciaCosa);
      expect(c.first.perche, contains('60 bpm'));
      expect(c.first.perche, contains('45 ms'));
      expect(c.first.perche, contains('5 h 20'));
    });

    test('recupero basso senza sedute in programma: riposo', () {
      final pr = valutaRecupero(
        storico(GiornoRecupero(oggi, fcRiposo: 60, hrv: 45, sonnoMin: 320)),
        oggi,
      );
      final c = consigliDelGiorno(
        sessioni: tranquillo,
        previsti: const [],
        oggi: oggi,
        prontezza: pr,
      );
      expect(c.first.cosa, l10n.cnsRiposaCosa);
    });

    test('dormito poco e basta: niente lavori intensi', () {
      final pr = valutaRecupero(
        storico(GiornoRecupero(oggi, fcRiposo: 52, hrv: 60, sonnoMin: 330)),
        oggi,
      );
      final c = consigliDelGiorno(
        sessioni: tranquillo,
        previsti: const [],
        oggi: oggi,
        prontezza: pr,
      );
      expect(c.single.cosa, l10n.cnsSonnoCosa);
      expect(c.single.perche, contains('5 h 30'));
    });

    test('tutto bene: nessun consiglio sul recupero', () {
      final pr = valutaRecupero(
        storico(GiornoRecupero(oggi, fcRiposo: 50, hrv: 66, sonnoMin: 470)),
        oggi,
      );
      expect(
        consigliDelGiorno(
          sessioni: tranquillo,
          previsti: const [],
          oggi: oggi,
          prontezza: pr,
        ),
        isEmpty,
      );
    });
  });

  group('bere e reintegrare', () {
    test('75 minuti di bici in programma: borraccia', () {
      final c = consigliDelGiorno(
        sessioni: tranquillo,
        previsti: [p('Bici', 75)],
        oggi: oggi,
      );
      expect(c.single.tipo, TipoConsiglio.bere);
      expect(c.single.cosa, l10n.cnsBereCosa);
      expect(c.single.perche, contains('1 h 15'));
    });

    test('due ore di bici: anche qualcosa da mangiare', () {
      final c = consigliDelGiorno(
        sessioni: tranquillo,
        previsti: [p('Bici', 120)],
        oggi: oggi,
      );
      expect(c.single.cosa, l10n.cnsBereMangiareCosa);
    });

    test('45 minuti di bici o un nuoto lungo: niente borraccia', () {
      expect(
        consigliDelGiorno(
          sessioni: tranquillo,
          previsti: [p('Bici', 45), p('Nuoto', 70)],
          oggi: oggi,
        ),
        isEmpty,
      );
    });

    test('corsa lunga ieri: reintegra, con durata e distanza', () {
      final c = consigliDelGiorno(
        sessioni: [...tranquillo, s(giorni(1), min: 105, km: 18.2)],
        previsti: const [],
        oggi: oggi,
      );
      expect(c.single.tipo, TipoConsiglio.reintegro);
      expect(
        c.single.perche,
        l10n.cnsReintegroIeriPerche('Corsa, 1 h 45 min, 18,2 km'),
      );
      expect(c.single.perche, contains('1 h 45'));
      expect(c.single.perche, contains('18,2 km'));
    });

    test('la corsa lunga di tre giorni fa non conta più', () {
      final c = consigliDelGiorno(
        sessioni: [s(giorni(3), min: 105), s(giorni(6)), s(giorni(9))],
        previsti: const [],
        oggi: oggi,
      );
      expect(tipi(c), isNot(contains(TipoConsiglio.reintegro)));
    });
  });

  group('riposo e ripresa', () {
    test('sei giorni di fila: un giorno di riposo', () {
      final c = consigliDelGiorno(
        sessioni: [for (var i = 0; i < 6; i++) s(giorni(i))],
        previsti: const [],
        oggi: oggi,
      );
      expect(c.single.tipo, TipoConsiglio.riposo);
      expect(c.single.perche, contains('6'));
    });

    test('con il riposo già in programma non serve dirlo', () {
      final c = consigliDelGiorno(
        sessioni: [for (var i = 1; i <= 7; i++) s(giorni(i))],
        previsti: const [],
        oggi: oggi,
        riposoOggi: true,
      );
      expect(c, isEmpty);
    });

    test('giorni di fila: oggi ancora vuoto non interrompe', () {
      expect(giorniDiFila([s(giorni(1)), s(giorni(2)), s(giorni(4))], oggi), 2);
      expect(giorniDiFila([s(giorni(2))], oggi), 0);
    });

    test('due settimane di pausa: riparti con calma', () {
      final c = consigliDelGiorno(
        sessioni: [s(giorni(14)), s(giorni(17))],
        previsti: [p('Corsa', 40)],
        oggi: oggi,
      );
      expect(c.single.tipo, TipoConsiglio.ripresa);
      expect(c.single.perche, contains('14'));
    });
  });

  test('carico salito di colpo: più leggero, con la percentuale', () {
    final c = consigliDelGiorno(
      sessioni: tranquillo,
      previsti: const [],
      oggi: oggi,
      rapporto: 1.72,
    );
    expect(c.single.tipo, TipoConsiglio.carico);
    expect(c.single.perche, contains('72%'));
  });

  test('al massimo due consigli, dal più importante', () {
    final c = consigliDelGiorno(
      sessioni: [for (var i = 0; i < 8; i++) s(giorni(i), min: 100)],
      previsti: [p('Bici', 90)],
      oggi: oggi,
      rapporto: 1.8,
    );
    expect(c, hasLength(consigliMassimi));
    expect(tipi(c), [TipoConsiglio.carico, TipoConsiglio.riposo]);
  });

  test('previsti di oggi: niente riposo né sport già fatti', () {
    final piano = [
      p('Corsa', 40),
      p('Forza', 30),
      p('Riposo', 0),
      p('Bici', 80, giorni(-1)),
    ];
    final fatti = [s(oggi, sport: 'Forza')];
    expect(
      [for (final r in previstiOggi(piano, fatti, oggi)) r.sport],
      ['Corsa'],
    );
  });

  group('un giorno che salta sempre', () {
    // Settimana tipo lunedì corsa, mercoledì forza, sabato corsa: oggi è
    // sabato 19 dicembre.
    Slot slot(int g, String sport) =>
        Slot(giorno: g, fascia: 'Mattina', sport: sport, durataMin: 30);
    final settimana = [slot(1, 'Corsa'), slot(3, 'Forza'), slot(6, 'Corsa')];
    final piano = [
      for (var i = 28; i >= -7; i--)
        for (final x in settimana)
          if (giorni(i).weekday == x.giorno) p(x.sport, 30, giorni(i)),
    ];
    Spostamento? prova(List<Sessione> fatte, [List<Slot>? sett]) => daSpostare(
      settimana: sett ?? settimana,
      piano: piano,
      sessioni: fatte,
      oggi: oggi,
    );
    List<Sessione> nei(Set<int> gg, [String sport = 'Corsa']) => [
      for (var i = 27; i >= 1; i--)
        if (gg.contains(giorni(i).weekday)) s(giorni(i), sport: sport),
    ];

    test('solo il fine settimana: la forza va alla domenica', () {
      final x = prova(nei({6, 7}))!;
      expect((x.sport, x.da, x.a), ('Forza', 3, 7));
    });

    test('la forza fatta sempre di giovedì: il giorno giusto è quello', () {
      final x = prova([
        ...nei({1, 6}),
        ...nei({4}, 'Forza'),
      ])!;
      expect((x.sport, x.da, x.a), ('Forza', 3, 4));
    });

    test('chi segue il piano, o è fermo, non riceve niente', () {
      expect(prova(nei({1, 3, 6})), isNull);
      expect(prova(const []), isNull);
      // Tre giorni saltati ma nessun altro giorno libero in cui si allena.
      expect(prova(nei({1})), isNull);
    });

    test('dopo lo spostamento non lo chiede più', () {
      expect(
        prova(nei({1, 6, 7}), [
          slot(1, 'Corsa'),
          slot(6, 'Corsa'),
          slot(7, 'Forza'),
        ]),
        isNull,
      );
    });

    test('il consiglio dice cosa spostare e si fa con un tocco', () {
      final c = consigliDelGiorno(
        sessioni: nei({6, 7}),
        previsti: const [],
        oggi: oggi,
        settimana: settimana,
        piano: piano,
      ).singleWhere((c) => c.tipo == TipoConsiglio.sposta);
      expect(c.cosa, contains('da mercoledì a domenica'));
      expect(c.sposta!.a, 7);
    });
  });

  group('un attrezzo, quando il corpo libero non basta più', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late List<Esercizio> catalogo;
    setUpAll(() async => catalogo = await caricaEsercizi());

    int prova({
      int facili = 4,
      int altri = 4,
      int fa = 3,
      String livello = 'avanzato',
      Attrezzatura attrezzatura = const {},
    }) {
      final libero = [
        for (final e in catalogo)
          if (e.tipo == 'forza' && e.corpoLibero && !aTenuta(e.id)) e.id,
      ];
      return corpoLiberoFinito(
        risultati: [
          for (var i = 0; i < facili + altri; i++)
            RisultatoEsercizio(
              giorni(fa),
              libero[i],
              i < facili ? 25 : 10,
              EsitoEsercizio.giusto,
            ),
        ],
        catalogo: catalogo,
        attrezzatura: attrezzatura,
        livello: livello,
        obiettivo: 'generale',
        oggi: oggi,
      );
    }

    test('solo a chi è avanzato, senza pesi e con tanti facili', () {
      expect(prova(), 4);
      expect(prova(facili: 3, altri: 0), 0);
      expect(prova(altri: 20), 0); // c'è ancora tanto da fare
      expect(prova(fa: 40), 0);
      expect(prova(livello: 'intermedio'), 0);
      expect(
        prova(
          attrezzatura: {
            'manubri': [5, 10],
          },
        ),
        0,
      );
      // La panca da sola non aggiunge peso.
      expect(prova(attrezzatura: {'panca': []}), 4);
    });

    test('dice quanti sono, ed è l\'ultimo dei consigli', () {
      List<Consiglio> con(List<Sessione> sessioni, int facili) =>
          consigliDelGiorno(
            sessioni: sessioni,
            previsti: const [],
            oggi: oggi,
            facili: facili,
          );
      final c = con(tranquillo, 5).single;
      expect(c.tipo, TipoConsiglio.attrezzo);
      expect(c.perche, startsWith('5 esercizi'));
      expect(con(tranquillo, 0), isEmpty);
      expect(con([s(giorni(12))], 5).map((x) => x.tipo), [
        TipoConsiglio.ripresa,
        TipoConsiglio.attrezzo,
      ]);
    });

    test('la data in cui riproporlo resta nel profilo', () {
      final p = Profilo()..attrezzoRimandato = DateTime(2027, 1, 18);
      Tabella tabella(List<List<String>> righe) =>
          Tabella(const {'chiave': 0, 'valore': 1}, righe);
      expect(Profilo.da(tabella(p.toRows())).attrezzoRimandato, giorni(-30));
      // Un profilo scritto prima.
      expect(Profilo.da(tabella([])).attrezzoRimandato, isNull);
    });
  });
}
