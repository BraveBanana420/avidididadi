import 'package:allenamenti_app/intro_avvio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Fasi dell\'animazione', () {
    test('all\'inizio si vede solo l\'icona che compare', () {
      const f = FasiIntro(0);
      expect(f.comparsa, 0);
      expect(f.allarga, 0);
      expect(f.cancelletto, 0);
      expect(f.scritta, 0);
    });

    test('alla fine c\'è il logo intero e l\'icona è sparita', () {
      const f = FasiIntro(1);
      expect(f.comparsa, 1);
      expect(f.allarga, 1);
      expect(f.icona, 1);
      expect(f.cancelletto, 1);
      expect(f.scritta, 1);
    });

    test('le fasi si sovrappongono, senza pause in mezzo', () {
      // A metà la piastra si sta ancora allargando mentre il cancelletto
      // in corsivo compare e la scritta comincia a scorrere.
      const f = FasiIntro(0.5);
      expect(f.allarga, inExclusiveRange(0, 1));
      expect(f.cancelletto, inExclusiveRange(0, 1));
      expect(f.scritta, inExclusiveRange(0, 1));
    });
  });

  testWidgets('copre l\'app e poi sparisce da sola', (tester) async {
    introFatta.value = false;
    await tester.pumpWidget(
      const MaterialApp(home: ConIntro(child: Text('app'))),
    );
    expect(find.byType(IntroAvvio), findsOneWidget);
    // Movimento, breve pausa sul logo e dissolvenza: meno di 2 secondi.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(IntroAvvio), findsNothing);
    expect(introFatta.value, isTrue);
    expect(find.text('app'), findsOneWidget);
  });

  testWidgets('un tocco la salta', (tester) async {
    introFatta.value = false;
    await tester.pumpWidget(
      const MaterialApp(home: ConIntro(child: Text('app'))),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(IntroAvvio));
    await tester.pumpAndSettle();
    expect(introFatta.value, isTrue);
  });

  testWidgets('con le animazioni spente non compare', (tester) async {
    introFatta.value = false;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      const MaterialApp(home: ConIntro(child: Text('app'))),
    );
    expect(find.byType(IntroAvvio), findsNothing);
  });
}
