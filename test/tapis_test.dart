import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/lap.dart';
import 'package:run_coach_app/models/run_snapshot.dart';
import 'package:run_coach_app/models/running_activity.dart';
import 'package:run_coach_app/models/user_settings.dart';
import 'package:run_coach_app/services/tapis.dart';
import 'package:run_coach_app/utils/units.dart';

RunningActivity _corsa({double metri = 10000, bool tapis = true}) =>
    RunningActivity(
      startTime: DateTime(2026, 12, 27, 18),
      name: 'Tapis roulant',
      type: ActivityType.free,
      durationSeconds: 3000,
      distanceMeters: metri,
      tapis: tapis,
      laps: const <Lap>[
        Lap(
          number: 1,
          distanceMeters: 5000,
          durationSeconds: 1500,
          totalTimeSeconds: 1500,
        ),
        Lap(
          number: 2,
          distanceMeters: 5000,
          durationSeconds: 1500,
          totalTimeSeconds: 3000,
        ),
      ],
    );

void main() {
  group('la velocità del nastro', () {
    test('si arrotonda al decimo, come sul display', () {
      final double v = Tapis.arrotonda(12.34 / 3.6, UnitSystem.metric);
      expect(v * 3.6, closeTo(12.3, 1e-9));
    });

    test('ogni tocco cambia di 0,1 km/h', () {
      final double v = Tapis.cambia(10 / 3.6, 1, UnitSystem.metric);
      expect(v * 3.6, closeTo(10.1, 1e-9));
      final double w = Tapis.cambia(10 / 3.6, -5, UnitSystem.metric);
      expect(w * 3.6, closeTo(9.5, 1e-9));
    });

    test('non scende sotto il minimo e non sale oltre il massimo', () {
      expect(Tapis.cambia(Tapis.minimaMps, -10, UnitSystem.metric),
          Tapis.minimaMps);
      expect(Tapis.cambia(Tapis.massimaMps, 10, UnitSystem.metric),
          Tapis.massimaMps);
    });

    test('in miglia si arrotonda al decimo di miglio orario', () {
      final double v = Tapis.cambia(Tapis.partenzaMps, 1, UnitSystem.imperial);
      final double mph = UnitSystem.imperial.speedFrom(v);
      expect((mph * 10).roundToDouble() / 10, closeTo(mph, 1e-9));
    });

    test('si scrive con la virgola', () {
      expect(Tapis.etichetta(12.5 / 3.6, UnitSystem.metric), '12,5 km/h');
    });

    test('la voce dice a che velocità mettere il nastro', () {
      // 4:48 al km sono 12,5 km/h.
      expect(Tapis.fraseVelocita(288, UnitSystem.metric),
          'Tapis a 12,5 chilometri orari.');
      expect(Tapis.fraseVelocita(null, UnitSystem.metric), isNull);
    });
  });

  group('la correzione con la distanza del nastro', () {
    test('vince il nastro, e i giri si riproporzionano', () {
      final RunningActivity c = Tapis.correggi(_corsa(), 10500)!;
      expect(c.distanceMeters, 10500);
      expect(c.laps[0].distanceMeters, closeTo(5250, 1e-9));
      expect(c.laps[1].distanceMeters, closeTo(5250, 1e-9));
      // I tempi non si toccano.
      expect(c.durationSeconds, 3000);
      expect(c.laps[0].durationSeconds, 1500);
      expect(c.tapis, isTrue);
    });

    test('un numero assurdo (un 6,4 scritto 64) non rovina la corsa', () {
      expect(Tapis.correggi(_corsa(metri: 6400), 64000), isNull);
      expect(Tapis.correggi(_corsa(metri: 6400), 640), isNull);
      expect(Tapis.correggi(_corsa(), 0), isNull);
    });

    test('se coincide non c\'è niente da correggere', () {
      expect(Tapis.correggi(_corsa(), 10000), isNull);
    });
  });

  group('la corsa sul tapis si salva e si riconosce', () {
    test('il segno del tapis sopravvive al salvataggio', () {
      final RunningActivity letta =
          RunningActivity.fromJson(_corsa().toJson());
      expect(letta.tapis, isTrue);
      expect(letta.distanzaDalNastro, isTrue);
      expect(letta.laps.length, 2);
    });

    test('una corsa all\'aperto non ha il segno', () {
      final RunningActivity fuori = _corsa(tapis: false);
      expect(fuori.toJson().containsKey('tapis'), isFalse);
      expect(RunningActivity.fromJson(fuori.toJson()).tapis, isFalse);
      expect(fuori.distanzaDalNastro, isFalse);
    });

    test('anche il tapis scritto a mano ha la distanza dal nastro', () {
      final RunningActivity aMano = RunningActivity(
        startTime: DateTime(2026, 12, 27),
        name: 'Tapis roulant',
        type: ActivityType.treadmill,
        durationSeconds: 1800,
        distanceMeters: 5000,
      );
      expect(aMano.distanzaDalNastro, isTrue);
    });

    test('anche la corsa recuperata dopo una chiusura resta sul tapis', () {
      final RunSnapshot foto = RunSnapshot(
        startTime: DateTime(2026, 12, 27, 18),
        savedAt: DateTime(2026, 12, 27, 18, 20),
        elapsedSeconds: 1200,
        distanceMeters: 3500,
        name: 'Tapis roulant',
        type: ActivityType.free,
        laps: const <Lap>[],
        route: const <RoutePoint>[],
        tapis: true,
      );
      final RunSnapshot letta = RunSnapshot.fromJson(foto.toJson());
      expect(letta.tapis, isTrue);
      expect(letta.toActivity().tapis, isTrue);
    });
  });
}
