import 'package:allenamenti_app/brick.dart';
import 'package:allenamenti_app/circuito.dart';
import 'package:allenamenti_app/models.dart';
import 'package:allenamenti_app/previsti.dart';
import 'package:allenamenti_app/scheda.dart';
import 'package:allenamenti_app/widget_home.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final oggi = DateTime(2026, 10, 23); // venerdì
  PianoRiga r(int giorno, String sport, {String tipo = '', int min = 45}) =>
      PianoRiga(
        data: DateTime(2026, 10, giorno),
        fascia: 'Mattina',
        sport: sport,
        tipo: tipo,
        durataMin: min,
      );

  final piano = [
    r(19, 'Forza'),
    r(22, 'Corsa', tipo: 'Fartlek'),
    r(23, 'Forza'),
    r(24, 'Corsa', tipo: 'Lungo', min: 60),
    r(25, 'Riposo'),
    r(28, 'Arrampicata'),
    r(29, 'Attività libera', tipo: 'Kayak'),
  ];
  final sessioni = [
    Sessione(
      id: 'a',
      data: DateTime(2026, 10, 22),
      sport: 'Corsa',
      durataMin: 40,
    ),
  ];
  const circuito = Circuito(
    id: 'c1',
    nome: 'HIIT breve',
    esercizi: [EsercizioScheda(nome: 'Plank', ripetizioni: '30 s')],
  );
  const brick = Brick(
    id: 'b1',
    nome: 'Domenica',
    parti: [
      ParteBrick(sport: 'Bici', tipo: '', nome: 'Bici'),
      ParteBrick(sport: 'Corsa', tipo: '', nome: 'Corsa'),
    ],
  );

  final dati = datiWidget(
    previstiIl: (d) => [
      for (final r in sedutePreviste(piano, sessioni, d)) SedutaPrevista(r),
      if (d.day == 24 || d.day == 26) CircuitoDaFare(d, circuito),
      if (d.day == 27) BrickDaFare(d, brick),
    ],
    sessioni: sessioni,
    oggi: oggi,
    scuro: true,
    cartellaIcone: '/icone',
    haPassi: (r) => r.sport == 'Forza',
    minutiCircuito: (_) => 23,
    minutiDi: (r) => r.durataMin,
  );
  final giorni = dati['giorni'] as Map<String, dynamic>;

  test('due settimane da lunedì, una voce per giorno', () {
    expect(giorni.length, 14);
    expect(giorni.keys.first, '2026-10-19');
    expect(giorni.keys.last, '2026-11-01');
  });

  test('oggi: seduta da fare con il pulsante per iniziare', () {
    final g = giorni['2026-10-23'];
    expect(g['stato'], 'previsto');
    expect(g['titolo'], 'Forza');
    expect(g['sottotitolo'], '45 min · mattina');
    expect(g['passi'], true);
    expect(g['icona'], '/icone/forza.png');
  });

  test('giorni fatti, da fare e di riposo per i cerchi della settimana', () {
    expect(giorni['2026-10-22']['stato'], 'fatto');
    expect(giorni['2026-10-22']['cerchio'], 'fatto');
    expect(giorni['2026-10-22']['coloreCerchio'], isNot(0));
    expect(giorni['2026-10-19']['cerchio'], 'previsto'); // non fatto
    expect(giorni['2026-10-24']['titolo'], 'Lungo');
    expect(giorni['2026-10-24']['sottotitolo'], 'Corsa · 60 min · mattina');
    expect(giorni['2026-10-25']['stato'], 'riposo');
    expect(giorni['2026-10-25']['cerchio'], 'vuoto');
  });

  test('circuiti, brick e ogni altro sport si vedono come le sedute', () {
    final c = giorni['2026-10-26'];
    expect(c['stato'], 'previsto');
    expect(c['cerchio'], 'previsto');
    expect(c['titolo'], 'HIIT breve');
    expect(c['sottotitolo'], 'Forza · 23 min');
    expect(c['icona'], '/icone/forza.png');
    expect(c['passi'], true);
    expect(giorni['2026-10-24']['altre'], 1); // la corsa e il circuito
    final b = giorni['2026-10-27'];
    expect(b['titolo'], 'Domenica');
    expect(b['sottotitolo'], 'Bici → Corsa');
    expect(b['passi'], true);
    expect(giorni['2026-10-28']['icona'], '/icone/arrampicata.png');
    expect(giorni['2026-10-29']['titolo'], 'Kayak');
    expect(giorni['2026-10-29']['icona'], '/icone/attivita.png');
  });

  test('la prossima seduta ha un testo breve, i giorni fatti e vuoti no', () {
    expect(giorni['2026-10-24']['breve'], 'Lungo · 60 min');
    expect(giorni['2026-10-26']['breve'], 'HIIT breve · 23 min');
    expect(giorni['2026-10-27']['breve'], 'Domenica');
    expect(giorni['2026-10-22']['breve'], '');
    expect(giorni['2026-10-25']['breve'], '');
    final testi = dati['testi'] as Map;
    expect(testi['domani'], 'Domani');
    expect((testi['giorni'] as List).length, 7);
  });

  test('i colori seguono il tema scelto nell\'app', () {
    expect(dati['scuro'], true);
    expect((dati['colori'] as Map)['accento'], 0xFFFF3B47);
  });
}
