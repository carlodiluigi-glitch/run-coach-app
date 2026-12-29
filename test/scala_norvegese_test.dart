import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/training_plan.dart';
import 'package:run_coach_app/models/weekly_availability.dart';
import 'package:run_coach_app/services/plan_service.dart';

/// LA SCALA DEL NORVEGESE (2.28)
///
/// Con la quota sui km della settimana, a 55-65 km i 1000 sotto soglia si
/// fermavano a 4-5 per tutto il piano. Per un 10 km il traguardo e' il
/// 10 x 1000: adesso si parte da 4 e si sale con le settimane di lavoro.
void main() {
  const PlanService service = PlanService();

  group('la scala', () {
    test('si parte da 4 x 1000 e 3 x 2000', () {
      expect(
          PlanService.scalaNorvegese(
              forma: 0, settimaneDiLavoro: 0, scarico: false),
          4);
      expect(
          PlanService.scalaNorvegese(
              forma: 2, settimaneDiLavoro: 0, scarico: false),
          3);
    });

    test('un 1000 in più ogni due settimane, fino a 10', () {
      final List<int> scala = <int>[
        for (int w = 0; w < 16; w++)
          PlanService.scalaNorvegese(
              forma: 0, settimaneDiLavoro: w, scarico: false)!,
      ];
      expect(scala.take(6).toList(), <int>[4, 4, 5, 5, 6, 6]);
      expect(scala.last, 10);
      for (int i = 1; i < scala.length; i++) {
        expect(scala[i] >= scala[i - 1], isTrue);
      }
    });

    test('i 2000 salgono piano, fino a 6', () {
      expect(
          PlanService.scalaNorvegese(
              forma: 2, settimaneDiLavoro: 4, scarico: false),
          4);
      expect(
          PlanService.scalaNorvegese(
              forma: 2, settimaneDiLavoro: 40, scarico: false),
          6);
    });

    test('nelle settimane di scarico si scende, mai sotto la partenza', () {
      expect(
          PlanService.scalaNorvegese(
              forma: 0, settimaneDiLavoro: 10, scarico: true),
          7);
      expect(
          PlanService.scalaNorvegese(
              forma: 0, settimaneDiLavoro: 1, scarico: true),
          4);
      expect(
          PlanService.scalaNorvegese(
              forma: 2, settimaneDiLavoro: 0, scarico: true),
          3);
    });

    test('i 3000 restano sui km della settimana', () {
      expect(
          PlanService.scalaNorvegese(
              forma: 1, settimaneDiLavoro: 10, scarico: false),
          isNull);
    });
  });

  test('in un piano vero i 1000 crescono fino alla gara', () {
    // Due ore a disposizione ogni giorno: il tempo non taglia niente.
    const WeeklyAvailability tempoLargo = WeeklyAvailability(<int, int>{
      1: 120,
      2: 120,
      3: 120,
      4: 120,
      5: 120,
      7: 150,
    });
    final TrainingPlan piano = service.generate(PlanConfig(
      id: 'scala',
      goal: RaceGoal.tenK,
      startDate: DateTime(2026, 12, 28),
      weeks: 25,
      daysPerWeek: tempoLargo.dayCount,
      availability: tempoLargo,
      startWeeklyKm: 55,
      vdot: 47,
      method: PlanMethod.norwegian,
    ))!;
    final List<int> mille = <int>[];
    for (final PlanWeek w in piano.weeks) {
      for (final PlannedSession s in w.sessions) {
        if (s.title.startsWith('Sotto soglia') && s.title.endsWith('x 1000 m')) {
          mille.add(int.parse(s.title.split(' ')[2]));
        }
      }
    }
    expect(mille, isNotEmpty);
    expect(mille.first, 4);
    expect(mille.reduce((int a, int b) => a > b ? a : b), greaterThanOrEqualTo(8));
  });
}
