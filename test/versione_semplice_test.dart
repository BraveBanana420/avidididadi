import 'package:allenamenti_app/glossario.dart';
import 'package:flutter_test/flutter_test.dart';

/// Versione semplice: l'intensità si dice con le sensazioni, senza zone.
void main() {
  test('"zona 2" diventa come ci si deve sentire', () {
    expect(senzaZone('zona 2'), 'Facile: riesci a parlare');
  });

  test('con due zone vale la più alta, il limite da non passare', () {
    expect(senzaZone('zona 1-2'), senzaZone('zona 2'));
    expect(senzaZone('Zone 3–4'), senzaZone('zona 4'));
  });

  test('il resto del testo resta com\'è', () {
    final t = senzaZone('zona 2, con 4 allunghi da 20 s');
    expect(t, startsWith('Facile: riesci a parlare'));
    expect(t, endsWith('con 4 allunghi da 20 s'));
  });

  test('senza zone non cambia niente', () {
    expect(senzaZone('passo 5:30/km'), 'passo 5:30/km');
    expect(senzaZone(''), '');
  });
}
