import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// GLI ACCENTI SONO ACCENTI
/// ========================
///
/// Nelle prime versioni gli accenti si scrivevano con l'apostrofo ("piu'",
/// "e'", "qualita'") e cosi' comparivano sullo schermo e nella voce. Dalla
/// 2.20 il testo per chi usa l'app ha gli accenti veri. Questo test guarda
/// tutto il codice e si accorge se ne torna uno con l'apostrofo.
///
/// Restano con l'apostrofo, perche' sono giusti cosi': "po'" (un po'), e gli
/// imperativi "da'", "fa'", "sta'", "va'", "di'".
void main() {
  test('nel testo dell\'app gli accenti non sono apostrofi', () {
    final RegExp accento =
        RegExp(r"(\b\w*?)([aeiouAEIOU])\\'(?![A-Za-zÀ-ÿ])");
    const Set<String> giusti = <String>{'po', 'Po', 'PO', 'da', 'fa', 'sta', 'va', 'di', 'mo'};
    final List<String> trovati = <String>[];
    for (final FileSystemEntity f
        in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final List<String> righe = f.readAsLinesSync();
      for (int i = 0; i < righe.length; i++) {
        final String r = righe[i].trimLeft();
        if (r.startsWith('//') || r.startsWith('*')) continue;
        for (final RegExpMatch m in accento.allMatches(righe[i])) {
          final String parola = '${m.group(1)}${m.group(2)}';
          if (giusti.contains(parola)) continue;
          trovati.add('${f.path}:${i + 1}  $parola\'');
        }
      }
    }
    expect(trovati, isEmpty, reason: trovati.take(20).join('\n'));
  });
}
