import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/services/copia_android.dart';
import 'package:run_coach_app/services/forza_store.dart';
import 'package:run_coach_app/services/storage_service.dart';
import 'package:run_coach_app/services/warmup_check.dart';

/// La copia automatica di Android (2.23).
///
/// Due cose da non rompere:
/// - le regole xml devono copiare l'archivio e solo quello (niente mappe,
///   niente corsa in corso), uguali per Android vecchi e nuovi;
/// - la frase della pagina deve dire la verita' su quando e' stata fatta.
void main() {
  group('le regole di Android', () {
    final String vecchie =
        File('android/app/src/main/res/xml/regole_backup.xml')
            .readAsStringSync();
    final String nuove =
        File('android/app/src/main/res/xml/regole_estrazione.xml')
            .readAsStringSync();
    final String manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

    test('si copia la cartella dell\'archivio', () {
      expect(vecchie.contains('path="app_flutter/run_coach"'), isTrue);
      // una volta per la copia su Drive, una per il passaggio di telefono
      expect('path="app_flutter/run_coach"'.allMatches(nuove).length, 2);
    });

    test('la corsa in corso resta fuori', () {
      final String esclusa =
          'app_flutter/run_coach/${StorageService.runInProgressFileName}';
      expect(vecchie.contains(esclusa), isTrue);
      expect(esclusa.allMatches(nuove).length, 2);
    });

    test('le mappe non ci sono', () {
      expect(vecchie.contains('mappe'), isTrue,
          reason: 'il commento spiega perché restano fuori');
      expect(vecchie.contains('path="app_flutter"'), isFalse);
      expect(nuove.contains('path="app_flutter"'), isFalse);
      expect(nuove.contains('mappe'), isFalse);
    });

    test('il manifest le usa', () {
      expect(manifest.contains('android:fullBackupContent="@xml/regole_backup"'),
          isTrue);
      expect(
          manifest.contains(
              'android:dataExtractionRules="@xml/regole_estrazione"'),
          isTrue);
      expect(manifest.contains('android:backupAgent=".FalcataBackupAgent"'),
          isTrue);
      expect(manifest.contains('android:fullBackupOnly="true"'), isTrue);
    });
  });

  group('la copia a mano ha tutto', () {
    test('i nomi dei file degli altri sono gli stessi', () {
      expect(StorageService.forzaFileName, ForzaStore.fileName);
      expect(StorageService.riscaldamentiFileName, WarmupStore.fileName);
    });

    test('forza, pausa, coach e controlli della forma ci sono', () {
      for (final String f in <String>[
        StorageService.forzaFileName,
        StorageService.pausaFileName,
        StorageService.coachWeeksFileName,
        StorageService.riscaldamentiFileName,
      ]) {
        expect(StorageService.backupFiles.contains(f), isTrue, reason: f);
      }
      expect(
        StorageService.backupFiles
            .contains(StorageService.runInProgressFileName),
        isFalse,
      );
    });

    test('il riepilogo li chiama per nome', () {
      const BackupReport r = BackupReport.ok(<String>[
        StorageService.activitiesFileName,
        StorageService.forzaFileName,
        StorageService.pausaFileName,
      ]);
      expect(r.summary, 'Ho rimesso le corse, la forza e la pausa.');
    });
  });

  group('cosa scrive l\'agente', () {
    test('si leggono i millisecondi', () {
      final DateTime t = DateTime(2026, 12, 21, 3, 15);
      final StatoCopiaAndroid s = StatoCopiaAndroid.daTesti(
        fatta: '${t.millisecondsSinceEpoch}\n',
      );
      expect(s.fatta, t);
      expect(s.ferma, isFalse);
    });

    test('file vuoti o rotti non fanno danni', () {
      final StatoCopiaAndroid s =
          StatoCopiaAndroid.daTesti(fatta: '', troppo: 'boh', rimessa: null);
      expect(s.fatta, isNull);
      expect(s.troppoIl, isNull);
      expect(s.ferma, isFalse);
    });

    test('lo spazio superato dopo l\'ultima copia la ferma', () {
      final DateTime prima = DateTime(2026, 12, 10);
      final DateTime dopo = DateTime(2026, 12, 12);
      final StatoCopiaAndroid s = StatoCopiaAndroid.daTesti(
        fatta: '${prima.millisecondsSinceEpoch}',
        troppo: '${dopo.millisecondsSinceEpoch} 27262976 26214400',
      );
      expect(s.ferma, isTrue);
      expect(s.byteTroppo, 27262976);
    });

    test('una copia buona dopo lo spazio superato la fa ripartire', () {
      final StatoCopiaAndroid s = StatoCopiaAndroid.daTesti(
        fatta: '${DateTime(2026, 12, 14).millisecondsSinceEpoch}',
        troppo: '${DateTime(2026, 12, 12).millisecondsSinceEpoch} 1 2',
      );
      expect(s.ferma, isFalse);
    });
  });

  group('la frase della pagina', () {
    final DateTime oggi = DateTime(2026, 12, 22, 10);

    test('mai fatta: spiega quando la fa Android', () {
      final String f = CopiaAndroid.racconta(const StatoCopiaAndroid(),
          adesso: oggi);
      expect(f.contains('non ha ancora fatto'), isTrue);
      expect(f.contains('Wi-Fi'), isTrue);
    });

    test('fatta stanotte', () {
      final String f = CopiaAndroid.racconta(
        StatoCopiaAndroid(fatta: DateTime(2026, 12, 22, 3, 5)),
        adesso: oggi,
      );
      expect(f, startsWith('Ultima copia automatica: oggi alle 03:05.'));
      expect(f.contains('È passato'), isFalse);
    });

    test('vecchia: invita a controllare il backup', () {
      final String f = CopiaAndroid.racconta(
        StatoCopiaAndroid(fatta: DateTime(2026, 12, 10, 3)),
        adesso: oggi,
      );
      expect(f.contains('È passato'), isTrue);
    });

    test('ferma per lo spazio: manda alla copia a mano', () {
      final String f = CopiaAndroid.racconta(
        StatoCopiaAndroid(
          fatta: DateTime(2026, 12, 1),
          troppoIl: DateTime(2026, 12, 20),
          byteTroppo: 27262976,
        ),
        byteArchivio: 27262976,
        adesso: oggi,
      );
      expect(f.contains('si è fermata'), isTrue);
      expect(f.contains('26,0 MB'), isTrue);
      expect(f.contains('Salva una copia'), isTrue);
    });

    test('il peso dell\'archivio', () {
      final String f = CopiaAndroid.racconta(
        StatoCopiaAndroid(fatta: DateTime(2026, 12, 22, 3)),
        byteArchivio: 3355443,
        adesso: oggi,
      );
      expect(f.contains('3,2 MB su 25 MB'), isTrue);
    });

    test('vicino al limite: avvisa', () {
      final String f = CopiaAndroid.racconta(
        StatoCopiaAndroid(fatta: DateTime(2026, 12, 22, 3)),
        byteArchivio: 22 * 1024 * 1024,
        adesso: oggi,
      );
      expect(f.contains('vicino al limite'), isTrue);
    });

    test('peso piccolo', () {
      expect(CopiaAndroid.peso(2000), 'meno di 0,1 MB');
    });
  });
}
