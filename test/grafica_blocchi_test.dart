import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/app/theme.dart';
import 'package:run_coach_app/models/training_plan.dart';
import 'package:run_coach_app/models/workout.dart';
import 'package:run_coach_app/models/workout_step.dart';
import 'package:run_coach_app/widgets/plan_week_view.dart';
import 'package:run_coach_app/widgets/workout_blocks.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(width: 360, child: child),
        ),
      ),
    );

/// 2 km di riscaldamento, 3 x (2000 m + 3 minuti), 1 km di defaticamento.
Workout _treperduemila() => Workout(
      name: '3 x 2000',
      blocks: <WorkoutBlock>[
        WorkoutBlock(steps: <WorkoutStep>[
          WorkoutStep(
            type: StepType.warmup,
            goalType: StepGoalType.distance,
            goalDistanceMeters: 2000,
          ),
        ]),
        WorkoutBlock(repeat: 3, steps: <WorkoutStep>[
          WorkoutStep(
            type: StepType.interval,
            goalType: StepGoalType.distance,
            goalDistanceMeters: 2000,
            paceTarget: const PaceTarget(
              fastestSecPerKm: 255,
              slowestSecPerKm: 262,
            ),
          ),
          WorkoutStep(
            type: StepType.recovery,
            goalType: StepGoalType.time,
            goalSeconds: 180,
          ),
        ]),
        WorkoutBlock(steps: <WorkoutStep>[
          WorkoutStep(
            type: StepType.cooldown,
            goalType: StepGoalType.distance,
            goalDistanceMeters: 1000,
          ),
        ]),
      ],
    );

void main() {
  group('colori delle sedute', () {
    test('ogni tipo di passo ha il suo colore', () {
      expect(WorkoutColors.forStep(StepType.warmup), WorkoutColors.easy);
      expect(WorkoutColors.forStep(StepType.cooldown), WorkoutColors.easy);
      expect(WorkoutColors.forStep(StepType.interval), WorkoutColors.work);
      expect(WorkoutColors.forStep(StepType.recovery), WorkoutColors.recovery);
    });

    test('un tratto di corsa prende il colore della seduta', () {
      expect(
        WorkoutColors.forStep(StepType.run, kind: SessionKind.easy),
        WorkoutColors.easy,
      );
      expect(
        WorkoutColors.forStep(StepType.run, kind: SessionKind.long),
        WorkoutColors.long,
      );
      expect(
        WorkoutColors.forStep(StepType.run, kind: SessionKind.threshold),
        WorkoutColors.steady,
      );
    });

    test('la ripetuta e\' il blocco piu\' alto, il recupero il piu\' basso',
        () {
      expect(WorkoutColors.heightFor(StepType.interval), 1.0);
      expect(
        WorkoutColors.heightFor(StepType.recovery),
        lessThan(WorkoutColors.heightFor(StepType.warmup)),
      );
    });

    test('ogni seduta e ogni fase hanno un colore', () {
      for (final SessionKind k in SessionKind.values) {
        expect(WorkoutColors.forKind(k), isA<Color>());
      }
      for (final PlanPhase f in PlanPhase.values) {
        expect(phaseColor(f), isA<Color>());
      }
    });
  });

  testWidgets('la barra ha un blocco per passo', (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(
      WorkoutBlocksBar(workout: _treperduemila()),
    ));
    // 1 riscaldamento + 3 x 2 + 1 defaticamento = 8 blocchi.
    final Row riga = tester.widget<Row>(find.descendant(
      of: find.byType(WorkoutBlocksBar),
      matching: find.byType(Row),
    ).first);
    expect(riga.children.whereType<Expanded>().length, 8);
  });

  testWidgets('in corsa il blocco attuale si riempie',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(
      WorkoutBlocksBar(
        workout: _treperduemila(),
        currentIndex: 3,
        currentProgress: 0.6,
        flat: true,
        height: 16,
      ),
    ));
    final FractionallySizedBox pieno = tester.widget<FractionallySizedBox>(
      find.byType(FractionallySizedBox),
    );
    expect(pieno.widthFactor, closeTo(0.6, 1e-9));
  });

  testWidgets('la legenda mostra solo i colori presenti',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(
      WorkoutBlocksLegend(workout: _treperduemila()),
    ));
    expect(find.text('Facile'), findsOneWidget);
    expect(find.text('Ripetuta'), findsOneWidget);
    expect(find.text('Recupero'), findsOneWidget);
    expect(find.text('Lungo'), findsNothing);
  });

  testWidgets('il volume della settimana somma i chilometri previsti',
      (WidgetTester tester) async {
    final DateTime lunedi = DateTime(2026, 12, 7);
    final PlanWeek settimana = PlanWeek(
      number: 6,
      phase: PlanPhase.build,
      startDate: lunedi,
      targetKm: 24,
      sessions: <PlannedSession>[
        PlannedSession(
          date: lunedi,
          kind: SessionKind.easy,
          title: 'Lento',
          detail: '',
          distanceMeters: 8000,
        ),
        PlannedSession(
          date: lunedi.add(const Duration(days: 3)),
          kind: SessionKind.threshold,
          title: '3 x 2000',
          detail: '',
          workout: _treperduemila(),
        ),
      ],
    );
    await tester.pumpWidget(_wrap(
      WeekVolumeCard(week: settimana, activities: const []),
    ));
    // Niente sbordi: le barrette dei giorni devono stare nella scheda.
    expect(tester.takeException(), isNull);
    expect(find.text('VOLUME DELLA SETTIMANA'), findsOneWidget);
    // Nessuna corsa: zero per cento della settimana fatto.
    expect(find.text('0%'), findsOneWidget);
  });
}
