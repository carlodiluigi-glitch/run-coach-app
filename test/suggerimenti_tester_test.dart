import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/services/native_bridge.dart';
import 'package:run_coach_app/widgets/guida_veloce.dart';

/// I suggerimenti dei tester (dicembre 2026): guida veloce, valuta,
/// consiglia, conferma prima di uscire.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('la guida ha una pagina per ogni parte dell\'app', () {
    expect(pagineGuida.map((PaginaGuida g) => g.titolo),
        <String>['Oggi', 'CORRI', 'Piano', 'Storico', 'Tu']);
    for (final PaginaGuida g in pagineGuida) {
      expect(g.testo.length, lessThan(200), reason: g.titolo);
    }
  });

  test('il consiglio porta alla pagina giusta del Play Store', () {
    expect(testoConsiglio(),
        contains('details?id=com.runcoachapp.run_coach_app'));
  });

  test('niente premi in cambio di recensioni (Google lo vieta)', () {
    final String t = testoConsiglio().toLowerCase();
    for (final String parola in <String>['gratis', 'premio', 'sconto', 'codice']) {
      expect(t.contains(parola), isFalse, reason: parola);
    }
  });

  test('senza codice nativo valuta e consiglia non rompono niente', () async {
    expect(await valutaFalcata(bridge: NativeBridge()), isFalse);
    await consigliaFalcata(bridge: NativeBridge());
  });

  test('da Oggi, Indietro chiede conferma prima di uscire', () {
    final String shell =
        File('lib/screens/main_shell.dart').readAsStringSync();
    expect(shell.contains('canPop: false'), isTrue);
    expect(shell.contains('Premi di nuovo Indietro per uscire'), isTrue);
  });

  group('"Ti piace Falcata?" in Home', () {
    final DateTime oggi = DateTime(2026, 12, 26);

    test('non prima di cinque corse', () {
      expect(passaparolaDaMostrare(corse: 4), isFalse);
      expect(passaparolaDaMostrare(corse: 5), isTrue);
    });

    test('valutato o consigliato: mai più', () {
      expect(passaparolaDaMostrare(corse: 40, stato: 'fatto'), isFalse);
    });

    test('"Non ora": torna dopo un mese', () {
      final int dieciGiorniFa =
          oggi.subtract(const Duration(days: 10)).millisecondsSinceEpoch;
      final int quarantaGiorniFa =
          oggi.subtract(const Duration(days: 40)).millisecondsSinceEpoch;
      expect(
          passaparolaDaMostrare(
              corse: 20, stato: 'dopo:$dieciGiorniFa', adesso: oggi),
          isFalse);
      expect(
          passaparolaDaMostrare(
              corse: 20, stato: 'dopo:$quarantaGiorniFa', adesso: oggi),
          isTrue);
    });
  });

  test('il pulsante dello Store esiste anche nel codice nativo', () {
    final String activity = File(
            'android/app/src/main/kotlin/com/runcoachapp/run_coach_app/MainActivity.kt')
        .readAsStringSync();
    expect(activity.contains('"apriStore"'), isTrue);
    expect(activity.contains('market://details?id='), isTrue);
  });
}
