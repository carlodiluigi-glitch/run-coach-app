import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/lap.dart';
import 'package:run_coach_app/models/running_activity.dart';
import 'package:run_coach_app/services/confronto_sedute.dart';
import 'package:run_coach_app/services/pace_zone_engine.dart';
import 'package:run_coach_app/services/session_classifier.dart';

/// Il confronto con le sedute uguali e il passo in piano (2.26).
void main() {
  group('il passo in piano', () {
    test('il fattore: piano 1, salita pesa, discesa aiuta (ma meno)', () {
      expect(PassoInPiano.fattore(0), 1);
      expect(PassoInPiano.fattore(0.05), closeTo(1.175, 0.0001));
      expect(PassoInPiano.fattore(-0.05), closeTo(0.91, 0.0001));
      // la discesa aiuta meno di quanto la salita costa
      expect(1 - PassoInPiano.fattore(-0.05),
          lessThan(PassoInPiano.fattore(0.05) - 1));
      // oltre il 9% in discesa si frena
      expect(PassoInPiano.fattore(-0.15),
          greaterThan(PassoInPiano.fattore(-0.09)));
    });

    /// Un tracciato dritto, un punto al secondo, a [ms] metri al secondo,
    /// con la quota che sale di [pendenza] per metro.
    List<RoutePoint> tracciato(double ms, double pendenza, {int secondi = 900}) {
      const double gradiLat = 1 / 111320.0;
      return <RoutePoint>[
        for (int i = 0; i <= secondi; i++)
          RoutePoint(
            latitude: 45.0 + i * ms * gradiLat,
            longitude: 9.0,
            elapsedSeconds: i,
            speed: ms,
            altitude: 100 + i * ms * pendenza,
          ),
      ];
    }

    test('in piano il passo in piano è il passo vero', () {
      final double? p = PassoInPiano.di(tracciato(3, 0));
      expect(p, closeTo(1000 / 3, 1000 / 3 * 0.03));
    });

    test('in salita al 5% il passo in piano è più veloce', () {
      final double vero = 1000 / 3;
      final double? p = PassoInPiano.di(tracciato(3, 0.05));
      expect(p, isNotNull);
      expect(p!, lessThan(vero * 0.9));
      expect(p, closeTo(vero / 1.175, vero * 0.05));
    });

    test('senza quota non si stima', () {
      final List<RoutePoint> senza = <RoutePoint>[
        for (final RoutePoint r in tracciato(3, 0))
          RoutePoint(
            latitude: r.latitude,
            longitude: r.longitude,
            elapsedSeconds: r.elapsedSeconds,
            speed: r.speed,
          ),
      ];
      expect(PassoInPiano.di(senza), isNull);
    });
  });

  group('riconoscere la seduta', () {
    RunningActivity ripetute(List<double> metri, List<int> secondi) {
      final List<Lap> giri = <Lap>[];
      int t = 600;
      int n = 1;
      giri.add(Lap(
          number: n++,
          distanceMeters: 1800,
          durationSeconds: 600,
          totalTimeSeconds: t,
          stepKind: 'warmup'));
      for (int i = 0; i < metri.length; i++) {
        t += secondi[i];
        giri.add(Lap(
            number: n++,
            distanceMeters: metri[i],
            durationSeconds: secondi[i],
            totalTimeSeconds: t,
            stepKind: 'interval'));
        t += 120;
        giri.add(Lap(
            number: n++,
            distanceMeters: 300,
            durationSeconds: 120,
            totalTimeSeconds: t,
            stepKind: 'recovery'));
      }
      return RunningActivity(
        id: 'r${metri.length}',
        startTime: DateTime(2026, 12, 20, 8),
        name: 'Ripetute',
        type: ActivityType.workout,
        durationSeconds: t,
        distanceMeters: 10000,
        laps: giri,
      );
    }

    test('4 × 2000 m', () {
      final SedutaConfrontabile s = ConfrontoService.descrivi(
        ripetute(<double>[2010, 1995, 2003, 1990], <int>[480, 482, 478, 480]),
      )!;
      expect(s.famiglia, FamigliaSeduta.ripetute);
      expect(s.chiave, 'ripetute:d2000');
      expect(s.etichetta, '4 × 2000 m');
      expect(s.ripetute, 4);
      expect(s.passo, closeTo(240, 1));
    });

    test('3 × 2000 m è uguale a 4 × 2000 m', () {
      final SedutaConfrontabile a = ConfrontoService.descrivi(
        ripetute(<double>[2000, 2000, 2000, 2000], <int>[480, 480, 480, 480]),
      )!;
      final SedutaConfrontabile b = ConfrontoService.descrivi(
        ripetute(<double>[2000, 2000, 2000], <int>[470, 470, 470]),
      )!;
      expect(ConfrontoService.simili(a, b), isTrue);
    });

    test('ripetute a tempo: 4 × 4 min', () {
      final SedutaConfrontabile s = ConfrontoService.descrivi(
        ripetute(<double>[1000, 1050, 980, 1020], <int>[240, 240, 240, 240]),
      )!;
      expect(s.chiave, 'ripetute:t240');
      expect(s.etichetta, '4 × 4 min');
    });

    test('2000 m e 1000 m non sono uguali', () {
      final SedutaConfrontabile a = ConfrontoService.descrivi(
        ripetute(<double>[2000, 2000, 2000], <int>[480, 480, 480]),
      )!;
      final SedutaConfrontabile b = ConfrontoService.descrivi(
        ripetute(<double>[1000, 1000, 1000], <int>[230, 230, 230]),
      )!;
      expect(ConfrontoService.simili(a, b), isFalse);
    });

    SessionAnalysis analisi(SessionIntensity i) => SessionAnalysis(
          intensity: i,
          qualityMinutes: 0,
          hardMinutes: 0,
          timeInZone: const <TrainingZone, double>{},
          totalMinutes: 45,
          averagePaceSecPerKm: 330,
          explanation: '',
        );

    RunningActivity corsa(double km) => RunningActivity(
          id: 'c$km',
          startTime: DateTime(2026, 12, 21, 8),
          name: 'Lento',
          type: ActivityType.free,
          durationSeconds: (km * 330).round(),
          distanceMeters: km * 1000,
        );

    test('un lento si riconosce dall\'analisi', () {
      final SedutaConfrontabile s = ConfrontoService.descrivi(
        corsa(8.2),
        analisi: analisi(SessionIntensity.easy),
      )!;
      expect(s.famiglia, FamigliaSeduta.lento);
      expect(s.etichetta, 'Lento di 8,2 km');
      expect(s.passo, closeTo(330, 0.5));
    });

    test('un medio non si confronta', () {
      expect(
        ConfrontoService.descrivi(corsa(8),
            analisi: analisi(SessionIntensity.moderate)),
        isNull,
      );
    });

    test('lenti simili: entro il 20% di distanza', () {
      final SedutaConfrontabile a = ConfrontoService.descrivi(corsa(8),
          analisi: analisi(SessionIntensity.easy))!;
      final SedutaConfrontabile b = ConfrontoService.descrivi(corsa(9.5),
          analisi: analisi(SessionIntensity.easy))!;
      final SedutaConfrontabile c = ConfrontoService.descrivi(corsa(12),
          analisi: analisi(SessionIntensity.easy))!;
      expect(ConfrontoService.simili(a, b), isTrue);
      expect(ConfrontoService.simili(a, c), isFalse);
    });
  });

  group('il confronto', () {
    SedutaConfrontabile lento(
      String id,
      int giorno, {
      double passo = 330,
      double? inPiano,
      double? battito = 140,
    }) =>
        SedutaConfrontabile(
          id: id,
          data: DateTime(2026, 12, giorno, 8),
          famiglia: FamigliaSeduta.lento,
          chiave: 'lento',
          etichetta: 'Lento di 8,0 km',
          metri: 8000,
          passo: passo,
          passoInPiano: inPiano,
          battito: battito,
        );

    final List<SedutaConfrontabile> prima = <SedutaConfrontabile>[
      lento('a', 10, inPiano: 330),
      lento('b', 13, inPiano: 332),
      lento('c', 16, inPiano: 328),
    ];

    test('solo le sedute di prima, dalla più recente', () {
      final ConfrontoSedute c = ConfrontoService.confronta(
        lento('oggi', 20, inPiano: 330),
        <SedutaConfrontabile>[...prima, lento('dopo', 24, inPiano: 300)],
      )!;
      expect(c.precedenti.map((SedutaConfrontabile s) => s.id),
          <String>['c', 'b', 'a']);
    });

    test('nessuna seduta uguale prima: niente confronto', () {
      expect(
        ConfrontoService.confronta(
            lento('oggi', 20), const <SedutaConfrontabile>[]),
        isNull,
      );
    });

    test('con una sola seduta di prima: la tabella sì, la frase no', () {
      final ConfrontoSedute c = ConfrontoService.confronta(
          lento('oggi', 20, inPiano: 320), <SedutaConfrontabile>[prima.first])!;
      expect(c.verdetto, isNull);
    });

    test('collinare ma più veloce in piano, stesso cuore: migliora', () {
      // passo vero più lento (sali-scendi), ma in piano 10 s più veloce
      final String v = ConfrontoService.verdetto(
        lento('oggi', 20, passo: 345, inPiano: 320, battito: 140),
        prima,
      )!;
      expect(v, contains('Più veloce di 10 s/km (in piano)'));
      expect(v, contains('stai migliorando'));
    });

    test('più veloce ma col cuore più alto: non per forza in forma', () {
      final String v = ConfrontoService.verdetto(
        lento('oggi', 20, inPiano: 318, battito: 148),
        prima,
      )!;
      expect(v, contains('cuore più alto di 8'));
    });

    test('più lento senza cuore più basso: stanchezza', () {
      final String v = ConfrontoService.verdetto(
        lento('oggi', 20, inPiano: 342, battito: 141),
        prima,
      )!;
      expect(v, contains('stanchezza'));
    });

    test('stesso passo, cuore più basso: costa meno', () {
      final String v = ConfrontoService.verdetto(
        lento('oggi', 20, inPiano: 331, battito: 135),
        prima,
      )!;
      expect(v, contains('ti costa meno'));
    });

    test('ripetute: la frase parla delle ripetute', () {
      SedutaConfrontabile r(String id, int g, double p) => SedutaConfrontabile(
            id: id,
            data: DateTime(2026, 12, g),
            famiglia: FamigliaSeduta.ripetute,
            chiave: 'ripetute:d2000',
            etichetta: '4 × 2000 m',
            metri: 2000,
            ripetute: 4,
            passo: p,
            battito: 160,
          );
      final String v = ConfrontoService.verdetto(
        r('oggi', 20, 228),
        <SedutaConfrontabile>[r('a', 5, 240), r('b', 12, 238)],
      )!;
      expect(v, contains('rispetto alle tue ripetute da 2000 m'));
      expect(v, isNot(contains('(in piano)')));
    });
  });

}
