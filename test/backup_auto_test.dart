import 'package:allenamenti_app/backup_auto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final lunedi = DateTime(2026, 11, 2, 7, 30);

  test('spento: mai', () {
    expect(backupDovuto(const ImpostazioniBackup(), lunedi), isFalse);
  });

  test('acceso senza backup: subito', () {
    const b = ImpostazioniBackup(cartella: 'content://x');
    expect(backupDovuto(b, lunedi), isTrue);
  });

  test('ogni giorno: aprendo l\'app un po\' prima il giorno dopo vale', () {
    final b = ImpostazioniBackup(
      cartella: 'content://x',
      frequenza: FrequenzaBackup.giorno,
      ultimo: lunedi,
    );
    expect(backupDovuto(b, lunedi.add(const Duration(hours: 3))), isFalse);
    expect(
      backupDovuto(b, lunedi.add(const Duration(hours: 23, minutes: 15))),
      isTrue,
    );
  });

  test('ogni settimana', () {
    final b = ImpostazioniBackup(cartella: 'content://x', ultimo: lunedi);
    expect(backupDovuto(b, lunedi.add(const Duration(days: 5))), isFalse);
    expect(
      backupDovuto(b, lunedi.add(const Duration(days: 6, hours: 23))),
      isTrue,
    );
  });

  group('proposta in Oggi', () {
    test('spento e mai rimandato: si propone subito', () {
      expect(
        avvisoBackup(const ImpostazioniBackup(), lunedi),
        AvvisoBackup.proponi,
      );
    });

    test('dopo il primo "Non ora" torna dopo 14 giorni', () {
      final b = ImpostazioniBackup(rimandato: lunedi, rimandi: 1);
      expect(
        avvisoBackup(b, lunedi.add(const Duration(days: 13))),
        AvvisoBackup.nessuno,
      );
      expect(
        avvisoBackup(b, lunedi.add(const Duration(days: 14))),
        AvvisoBackup.proponi,
      );
    });

    test('dal secondo "Non ora" torna dopo 30 giorni', () {
      final b = ImpostazioniBackup(rimandato: lunedi, rimandi: 2);
      expect(
        avvisoBackup(b, lunedi.add(const Duration(days: 29))),
        AvvisoBackup.nessuno,
      );
      expect(
        avvisoBackup(b, lunedi.add(const Duration(days: 30))),
        AvvisoBackup.proponi,
      );
    });

    test('acceso: zitto se va, avvisa se non è riuscito', () {
      final b = ImpostazioniBackup(cartella: 'content://x', ultimo: lunedi);
      expect(avvisoBackup(b, lunedi), AvvisoBackup.nessuno);
      expect(
        avvisoBackup(b.copyWith(errore: 'Non riesco a scrivere'), lunedi),
        AvvisoBackup.errore,
      );
    });

    test('il "Non ora" resta salvato', () {
      final b = ImpostazioniBackup(rimandato: lunedi, rimandi: 2);
      final r = ImpostazioniBackup.da(b.toText());
      expect(r.rimandato, lunedi);
      expect(r.rimandi, 2);
      // File vecchi, senza queste righe: mai rimandato.
      final vecchio = ImpostazioniBackup.da('cartella=\nfrequenza=giorno\n');
      expect(vecchio.rimandato, isNull);
      expect(vecchio.rimandi, 0);
    });
  });

  test('nome del file come il backup a mano', () {
    expect(nomeBackup(lunedi), 'avidididadi_backup_2026-11-02.gz');
  });

  test('tiene solo il backup nuovo e non tocca gli altri file', () {
    const file = [
      ('ottobre', 'avidididadi_backup_2026-10-26.gz'),
      ('mattina', 'avidididadi_backup_2026-11-02.gz'),
      ('nuovo', 'avidididadi_backup_2026-11-02 (1).gz'),
      ('foto', 'vacanze.jpg'),
      ('mio', 'avidididadi_backup_vecchio_a_mano.gz'),
    ];
    expect(
      backupDaCancellare(file, 'nuovo'),
      unorderedEquals(['ottobre', 'mattina']),
    );
    // Il nuovo non si vede nella cartella: meglio non cancellare niente.
    expect(backupDaCancellare(file, 'altro'), isEmpty);
  });

  group('scrittura nella cartella', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const canale = MethodChannel('avidididadi/avvio');
    final cancellati = <Object?>[];
    String? scritto;
    setUp(() {
      cancellati.clear();
      scritto = 'nuovo';
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(canale, (c) async {
            switch (c.method) {
              case 'scriviInCartella':
                return scritto;
              case 'fileInCartella':
                return [
                  'vecchio',
                  'avidididadi_backup_2026-10-26.gz',
                  'nuovo',
                  'avidididadi_backup_2026-11-02.gz',
                ];
              case 'cancellaInCartella':
                cancellati.add((c.arguments as Map)['id']);
            }
            return null;
          });
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(canale, null),
    );
    final gia = ImpostazioniBackup(
      cartella: 'content://x',
      ultimo: DateTime(2026, 10, 26),
    );

    test('scritto il nuovo, cancella quello di prima', () async {
      final r = await scriviBackupAuto(gia, Uint8List(1), ora: lunedi);
      expect(r.ultimo, lunedi);
      expect(cancellati, ['vecchio']);
    });

    test('se la scrittura non riesce non cancella niente', () async {
      scritto = null;
      final r = await scriviBackupAuto(gia, Uint8List(1), ora: lunedi);
      expect(r.errore, isNotEmpty);
      expect(r.ultimo, gia.ultimo);
      expect(cancellati, isEmpty);
    });

    test('il primo dopo l\'accensione non cancella quelli trovati', () async {
      const b = ImpostazioniBackup(cartella: 'content://x');
      final r = await scriviBackupAuto(b, Uint8List(1), ora: lunedi);
      expect(r.ultimo, lunedi);
      expect(cancellati, isEmpty);
    });
  });

  test('impostazioni salvate e rilette', () {
    final b = ImpostazioniBackup(
      cartella: 'content://com.android.externalstorage.documents/tree/x',
      nomeCartella: 'Documents',
      frequenza: FrequenzaBackup.giorno,
      ultimo: lunedi,
      errore: '',
    );
    final r = ImpostazioniBackup.da(b.toText());
    expect(r.cartella, b.cartella);
    expect(r.nomeCartella, 'Documents');
    expect(r.frequenza, FrequenzaBackup.giorno);
    expect(r.ultimo, lunedi);
    expect(ImpostazioniBackup.da('').attivo, isFalse);
  });
}
