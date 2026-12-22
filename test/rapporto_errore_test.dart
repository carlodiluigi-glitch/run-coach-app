import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/services/native_bridge.dart';
import 'package:run_coach_app/widgets/rapporto_errore.dart';

/// Il rapporto di errore (2.24): l'app non manda niente da sola, chiede.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('senza codice nativo non c\'è nessun rapporto, e niente si rompe',
      () async {
    final NativeBridge b = NativeBridge();
    expect(await b.ultimoErrore(), isNull);
    expect(await b.condividiTesto('x'), isFalse);
    await b.cancellaErrore();
  });

  test('il testo dice cos\'è e lascia spazio per spiegare', () {
    final String t = testoRapporto('  Falcata 2.24.0\nerrore  ');
    expect(t, startsWith('Rapporto di errore di Falcata'));
    expect(t, endsWith('Falcata 2.24.0\nerrore'));
  });

  test('il registratore nativo c\'è ed è acceso all\'avvio', () {
    const String dir =
        'android/app/src/main/kotlin/com/runcoachapp/run_coach_app/';
    final String registro = File('${dir}RegistroErrori.kt').readAsStringSync();
    final String activity = File('${dir}MainActivity.kt').readAsStringSync();
    expect(registro.contains('setDefaultUncaughtExceptionHandler'), isTrue);
    // dopo aver scritto, la chiusura deve proseguire come sempre
    expect(registro.contains('precedente?.uncaughtException'), isTrue);
    expect(activity.contains('RegistroErrori.installa('), isTrue);
    expect(activity.contains('"ultimoErrore"'), isTrue);
    expect(activity.contains('"cancellaErrore"'), isTrue);
    expect(activity.contains('"condividiTesto"'), isTrue);
  });
}
