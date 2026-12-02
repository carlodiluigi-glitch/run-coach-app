import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/user_settings.dart';
import 'package:run_coach_app/models/workout.dart';
import 'package:run_coach_app/models/workout_step.dart';
import 'package:run_coach_app/services/coach_phrases.dart';
import 'package:run_coach_app/services/workout_engine.dart';

/// Il tempo della ripetuta e il passo dei primi 300 metri.
///
/// La richiesta vera: "sul 3 x 2000 voglio vedere il tempo del 2000, cosi' mi
/// regolo, e dopo i primi 300 metri dimmi il passo al chilometro, cosi' lo
/// tengo per tutta la ripetuta".
void main() {
  /// 3 x 2000 a 4:00/km con 400 m di recupero, senza riscaldamento: si parte
  /// subito dalla prima ripetuta.
  Workout treVolteDuemila() => Workout(
        name: '3 x 2000',
        blocks: <WorkoutBlock>[
          WorkoutBlock(
            repeat: 3,
            steps: <WorkoutStep>[
              WorkoutStep(
                type: StepType.interval,
                goalType: StepGoalType.distance,
                goalDistanceMeters: 2000,
                paceTarget: const PaceTarget(
                  fastestSecPerKm: 235,
                  slowestSecPerKm: 245,
                ),
              ),
              WorkoutStep(
                type: StepType.recovery,
                goalType: StepGoalType.distance,
                goalDistanceMeters: 400,
              ),
            ],
          ),
        ],
      );

  test('l\'obiettivo della ripetuta e\' in tempo: 2000 a 4:00 = 8:00', () {
    final WorkoutEngine e = WorkoutEngine(treVolteDuemila())..start();
    expect(e.stepTargetSeconds, 480);
  });

  test('dopo 300 metri arriva il passo d\'avvio, una volta sola', () {
    final WorkoutEngine e = WorkoutEngine(treVolteDuemila())..start();

    // 290 m in 70 s: non ancora.
    List<WorkoutEvent> ev =
        e.update(totalDistanceMeters: 290, totalActiveSeconds: 70);
    expect(ev.any((WorkoutEvent x) => x.type == WorkoutEventType.openingPace),
        isFalse);
    expect(e.openingPaceSecPerKm, isNull);

    // 300 m in 73 s: 4:03/km.
    ev = e.update(totalDistanceMeters: 300, totalActiveSeconds: 73);
    final WorkoutEvent avvio = ev.firstWhere(
        (WorkoutEvent x) => x.type == WorkoutEventType.openingPace);
    expect(avvio.paceSecPerKm, closeTo(243.3, 0.5));
    expect(e.openingPaceSecPerKm, closeTo(243.3, 0.5));

    // Piu' avanti non si ripete.
    ev = e.update(totalDistanceMeters: 600, totalActiveSeconds: 146);
    expect(ev.any((WorkoutEvent x) => x.type == WorkoutEventType.openingPace),
        isFalse);
  });

  test('la proiezione dice a che tempo si chiude il 2000', () {
    final WorkoutEngine e = WorkoutEngine(treVolteDuemila())..start();
    e.update(totalDistanceMeters: 1000, totalActiveSeconds: 250);
    // 1000 m in 4:10 -> il 2000 si chiude in 8:20.
    expect(e.stepAveragePaceSecPerKm, closeTo(250, 0.1));
    expect(e.stepProjectedSeconds, 500);
  });

  test('ogni ripetuta ha il suo passo d\'avvio, il recupero no', () {
    final WorkoutEngine e = WorkoutEngine(treVolteDuemila())..start();
    e.update(totalDistanceMeters: 300, totalActiveSeconds: 72);
    e.update(totalDistanceMeters: 2000, totalActiveSeconds: 480);

    // Recupero: niente passo d'avvio, nemmeno dopo 300 metri.
    expect(e.currentStep?.step.type, StepType.recovery);
    expect(e.openingPaceSecPerKm, isNull);
    List<WorkoutEvent> ev =
        e.update(totalDistanceMeters: 2350, totalActiveSeconds: 600);
    expect(ev.any((WorkoutEvent x) => x.type == WorkoutEventType.openingPace),
        isFalse);

    // Seconda ripetuta: parte a 2400 m.
    e.update(totalDistanceMeters: 2400, totalActiveSeconds: 620);
    expect(e.currentStep?.repetitionIndex, 2);
    expect(e.openingPaceSecPerKm, isNull,
        reason: 'il passo della ripetuta prima non vale per questa');
    ev = e.update(totalDistanceMeters: 2700, totalActiveSeconds: 692);
    expect(ev.any((WorkoutEvent x) => x.type == WorkoutEventType.openingPace),
        isTrue);
  });

  test('sui 400 non si dice: i primi 300 sono quasi tutta la ripetuta', () {
    expect(
      WorkoutEngine.isLongWorkStep(WorkoutStep(
        type: StepType.interval,
        goalType: StepGoalType.distance,
        goalDistanceMeters: 400,
      )),
      isFalse,
    );
    expect(
      WorkoutEngine.isLongWorkStep(WorkoutStep(
        type: StepType.interval,
        goalType: StepGoalType.distance,
        goalDistanceMeters: 2000,
      )),
      isTrue,
    );
    expect(
      WorkoutEngine.isLongWorkStep(WorkoutStep(
        type: StepType.recovery,
        goalType: StepGoalType.distance,
        goalDistanceMeters: 2000,
      )),
      isFalse,
    );
  });

  test('la frase: il passo, e l\'obiettivo solo se serve', () {
    final CoachPhrases frasi = CoachPhrases(CoachPersonality.normal);
    expect(
      frasi.openingPace(meters: 300, paceLabel: '4 e 03 al chilometro'),
      'Primi 300 metri a 4 e 03 al chilometro. Tieni questo passo.',
    );
    expect(
      frasi.openingPace(
        meters: 300,
        paceLabel: '4 e 20 al chilometro',
        targetLabel: '4 minuti netti al chilometro',
      ),
      'Primi 300 metri a 4 e 20 al chilometro. '
      'Obiettivo 4 minuti netti al chilometro.',
    );
  });
}
