import 'dart:io';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/l10n/inglese.dart';
import 'package:run_coach_app/l10n/lingua.dart';

/// OGNI FRASE HA IL SUO INGLESE
/// ============================
///
/// Dalla 2.27 le frasi dell'app si scrivono in italiano dentro `tr('...')`,
/// e la versione inglese sta nei file `lib/l10n/en_*.dart`. Questo test
/// legge tutto il codice, trova ogni `tr('...')` e controlla che:
///
///  - la frase abbia la sua versione inglese;
///  - l'inglese abbia gli stessi segnaposto `{nome}` dell'italiano;
///  - dentro la frase non ci sia un `$`: i valori vanno nei segnaposto,
///    altrimenti la frase cambia ogni volta e non si trova piu'.
///
/// Cosi' una frase nuova senza traduzione fa diventare rossa la build,
/// invece di comparire in italiano a chi usa l'app in inglese.

/// Legge i letterali stringa (anche piu' d'uno uno dopo l'altro) che
/// iniziano in [testo] alla posizione [i]. Ritorna la frase e se dentro
/// c'era un `$` non protetto.
(String, bool)? _letterali(String testo, int i) {
  final StringBuffer out = StringBuffer();
  bool dollaro = false;
  bool trovato = false;
  while (true) {
    while (i < testo.length && ' \t\r\n'.contains(testo[i])) {
      i++;
    }
    if (i >= testo.length) break;
    final String q = testo[i];
    if (q != "'" && q != '"') break;
    trovato = true;
    i++;
    while (i < testo.length && testo[i] != q) {
      final String c = testo[i];
      if (c == r'\') {
        final String n = testo[i + 1];
        switch (n) {
          case 'n':
            out.write('\n');
            break;
          case 't':
            out.write('\t');
            break;
          default:
            out.write(n);
        }
        i += 2;
        continue;
      }
      if (c == r'$') dollaro = true;
      out.write(c);
      i++;
    }
    i++;
  }
  return trovato ? (out.toString(), dollaro) : null;
}

Set<String> _segnaposto(String s) => RegExp(r'\{(\w+)\}')
    .allMatches(s)
    .map((Match m) => m.group(1)!)
    .toSet();

void main() {
  tearDown(() => Lingua.imposta(inglese: false));

  test('ogni frase dentro tr() ha la sua versione inglese', () {
    // (?<!String ) salta la definizione di tr() in lingua.dart.
    final RegExp chiamata = RegExp(r'(?<![A-Za-z0-9_.$])(?<!String )tr\(');
    final List<String> problemi = <String>[];
    int frasi = 0;
    for (final FileSystemEntity f
        in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.contains('${Platform.pathSeparator}l10n${Platform.pathSeparator}en_')) {
        continue;
      }
      // Le righe di commento non contano: dentro ci sono esempi.
      final String testo = f
          .readAsLinesSync()
          .map((String r) => r.trimLeft().startsWith('//') ? '' : r)
          .join('\n');
      for (final RegExpMatch m in chiamata.allMatches(testo)) {
        final (String, bool)? letto = _letterali(testo, m.end);
        final int riga = '\n'.allMatches(testo.substring(0, m.start)).length + 1;
        final String dove = '${f.path}:$riga';
        if (letto == null) {
          problemi.add('$dove  tr() senza una frase scritta');
          continue;
        }
        final (String frase, bool dollaro) = letto;
        frasi++;
        if (dollaro) {
          problemi.add('$dove  "\$" dentro la frase: usa un segnaposto');
          continue;
        }
        final String? inglese = testiInglesi[frase];
        if (inglese == null) {
          problemi.add('$dove  manca l\'inglese: "$frase"');
          continue;
        }
        if (!setEquals(_segnaposto(frase), _segnaposto(inglese))) {
          problemi.add('$dove  segnaposto diversi: "$frase" / "$inglese"');
        }
      }
    }
    expect(frasi, greaterThan(300));
    expect(problemi, isEmpty, reason: problemi.take(30).join('\n'));
  });

  test('nessuna traduzione vuota', () {
    final List<String> vuote = testiInglesi.entries
        .where((MapEntry<String, String> e) => e.value.trim().isEmpty)
        .map((MapEntry<String, String> e) => e.key)
        .toList();
    expect(vuote, isEmpty);
  });

  test('di base si parla italiano', () {
    expect(tr('Oggi'), 'Oggi');
    expect(Lingua.virgola, ',');
  });

  test('in inglese la frase cambia e i valori restano al loro posto', () {
    Lingua.imposta(inglese: true);
    expect(tr('Oggi'), 'Today');
    expect(tr('Ciao {nome}', <String, Object?>{'nome': 'Carlo'}), 'Hi Carlo');
    expect(Lingua.virgola, '.');
  });

  test('una frase senza traduzione resta in italiano', () {
    Lingua.imposta(inglese: true);
    expect(tr('Frase che non esiste {x}', <String, Object?>{'x': 3}),
        'Frase che non esiste 3');
  });

  test('"come il telefono": italiano solo se il telefono e\' in italiano', () {
    Lingua.applica(LinguaScelta.automatica, linguaTelefono: 'it');
    expect(Lingua.inglese, isFalse);
    Lingua.applica(LinguaScelta.automatica, linguaTelefono: 'de');
    expect(Lingua.inglese, isTrue);
    Lingua.applica(LinguaScelta.italiano, linguaTelefono: 'en');
    expect(Lingua.inglese, isFalse);
    Lingua.applica(LinguaScelta.inglese, linguaTelefono: 'it');
    expect(Lingua.inglese, isTrue);
  });

  test('la scelta della lingua si salva e si rilegge', () {
    for (final LinguaScelta l in LinguaScelta.values) {
      expect(LinguaSceltaEtichetta.fromStorage(l.storageKey), l);
    }
    expect(LinguaSceltaEtichetta.fromStorage(null), LinguaScelta.automatica);
  });
}
