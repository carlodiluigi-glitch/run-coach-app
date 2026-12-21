import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/lap.dart';
import 'package:run_coach_app/models/running_activity.dart';
import 'package:run_coach_app/services/elevation_service.dart';
import 'package:run_coach_app/services/session_classifier.dart';
import 'package:run_coach_app/services/warmup_check.dart';
import 'package:run_coach_app/widgets/share_posters.dart';

Lap _giro(int n, double metri, int secondi, String tipo) => Lap(
      number: n,
      distanceMeters: metri,
      durationSeconds: secondi,
      totalTimeSeconds: secondi * n,
      stepKind: tipo,
    );

List<Lap> _ripetute(List<int> secondi) => <Lap>[
      for (int i = 0; i < secondi.length; i++)
        _giro(i + 1, 1000, secondi[i], 'interval'),
    ];

RunningActivity _seduta() => RunningActivity(
      id: 'r1',
      startTime: DateTime(2026, 12, 18, 18, 30),
      name: 'Ripetute 5x1000',
      type: ActivityType.free,
      durationSeconds: 3000,
      distanceMeters: 10020,
      heartRateAverage: 152,
      heartRateMax: 176,
      laps: <Lap>[
        _giro(1, 2000, 720, 'warmup'),
        for (int i = 0; i < 5; i++) ...<Lap>[
          _giro(2 + i * 2, 1000, 230 - i * 2, 'interval'),
          _giro(3 + i * 2, 200, 90, 'recovery'),
        ],
        _giro(12, 1500, 560, 'cooldown'),
      ],
    );

void main() {
  group('la locandina della seduta', () {
    test('c\'è solo con almeno due ripetute', () {
      expect(canShowSession(_seduta()), isTrue);
      expect(repsOf(_seduta()).length, 5);
      final RunningActivity lento = RunningActivity(
        id: 'l',
        startTime: DateTime(2026, 12, 18),
        name: 'Lento',
        type: ActivityType.free,
        durationSeconds: 3600,
        distanceMeters: 10000,
      );
      expect(canShowSession(lento), isFalse);
    });

    test('il commento: progressione, regolari, calo', () {
      expect(sessionComment(_ripetute(<int>[240, 236, 233, 230])),
          startsWith('In progressione'));
      expect(sessionComment(_ripetute(<int>[232, 234, 231, 233])),
          startsWith('Regolari'));
      expect(sessionComment(_ripetute(<int>[225, 232, 238, 245])),
          startsWith('In calo'));
    });

    testWidgets('le due locandine si disegnano senza strappi',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final Widget w in <Widget>[
        PosterSeduta(activity: _seduta(), intensity: SessionIntensity.hard),
        PosterTabellone(
          activity: _seduta(),
          elevation: const ElevationService().of(const <RoutePoint>[]),
          intensity: SessionIntensity.hard,
        ),
      ]) {
        await tester.pumpWidget(
          MaterialApp(home: Scaffold(body: Center(child: w))),
        );
        expect(tester.takeException(), isNull);
      }
      expect(find.textContaining('FATTA DA CHI CORRE'), findsOneWidget);
    });
  });

  group('la voce dopo il riscaldamento', () {
    test('dice chiaro se si può fare la seduta', () {
      expect(
        WarmupSpeech.forVerdict(const WarmupVerdict(
          kind: WarmupVerdictKind.ok,
          message: 'Riscaldamento fatto: cuore nella norma.',
        )),
        contains('Via libera: oggi puoi fare la seduta.'),
      );
      final String attenzione = WarmupSpeech.forVerdict(const WarmupVerdict(
        kind: WarmupVerdictKind.attention,
        message: 'Battito un po\' più alto del solito a questo passo, più '
            '6. Se le gambe rispondono, vai pure.',
      ));
      expect(attenzione, contains('Puoi fare la seduta'));
      expect(attenzione, isNot(contains('vai pure')));
      expect(
        WarmupSpeech.forVerdict(const WarmupVerdict(
          kind: WarmupVerdictKind.tired,
          message: 'Oggi il cuore è stanco.',
        )),
        contains('Oggi la qualità no'),
      );
      expect(
        WarmupSpeech.forVerdict(const WarmupVerdict(
          kind: WarmupVerdictKind.learning,
          message: 'Sto imparando.',
        )),
        contains('sto ancora imparando'),
      );
    });

    test('se la misura non riesce lo dice e si parte lo stesso', () {
      final String s = WarmupSpeech.forProblem(WarmupProblem.noisy);
      expect(s, contains('fascia'));
      expect(s, contains('seduta prevista'));
      expect(WarmupSpeech.forProblem(null), contains('troppo corto'));
    });

    test('nel lento dice come stai, senza parlare di seduta', () {
      for (final WarmupVerdictKind k in WarmupVerdictKind.values) {
        final String s = WarmupSpeech.forVerdictEasy(WarmupVerdict(
          kind: k,
          message: 'Battito un po\' più alto del solito. Se le gambe '
              'rispondono, vai pure.',
        ));
        expect(s, startsWith('Controllo della forma'));
        expect(s, isNot(contains('seduta')));
        expect(s, isNot(contains('vai pure')));
      }
      expect(WarmupSpeech.forProblemEasy(WarmupProblem.noisy),
          contains('fascia'));
      expect(WarmupSpeech.forProblemEasy(null), isNot(contains('seduta')));
    });
  });
}
