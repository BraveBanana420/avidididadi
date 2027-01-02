import 'package:allenamenti_app/app_state.dart';
import 'package:allenamenti_app/screens/profile_screen.dart';
import 'package:allenamenti_app/screens/schede_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Caso reale: la scheda del personal trainer non si trovava senza accendere
  // prima le funzioni avanzate.
  for (final avanzata in ['no', 'si']) {
    testWidgets('"Le mie schede" nel Profilo, funzioni avanzate: $avanzata', (
      t,
    ) async {
      t.view.physicalSize = const Size(1080, 6000);
      t.view.devicePixelRatio = 2.7;
      addTearDown(t.view.reset);
      final state = AppState();
      state.profilo.avanzata = avanzata;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ProfileScreen(state: state)),
        ),
      );
      await t.pump(const Duration(seconds: 1));
      expect(
        find.text('Le mie zone'),
        avanzata == 'si' ? findsOneWidget : findsNothing,
      );
      await t.tap(find.text('Le mie schede'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(SchedeScreen), findsOneWidget);
      expect(find.text('Nuova scheda'), findsOneWidget);
    });
  }

  testWidgets('"Le schede dei clienti" solo per chi è un trainer', (t) async {
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 2.7;
    addTearDown(t.view.reset);
    for (final sono in [false, true]) {
      final state = AppState();
      state.profilo.sonoTrainer = sono;
      await t.pumpWidget(
        MaterialApp(
          key: ValueKey(sono),
          home: Scaffold(body: ProfileScreen(state: state)),
        ),
      );
      await t.pump(const Duration(seconds: 1));
      expect(
        find.text('Le schede dei clienti'),
        sono ? findsOneWidget : findsNothing,
      );
    }
  });

  testWidgets('dal Profilo si sceglie: ho, sono o nessuna delle due', (
    t,
  ) async {
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 2.7;
    addTearDown(t.view.reset);
    final state = AppState();
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProfileScreen(state: state)),
      ),
    );
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Mi alleno per conto mio'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Ho un personal trainer'), findsOneWidget);
    await t.tap(find.text('Sono un personal trainer'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(state.profilo.ruoloTrainer, 'sono');
  });
}
