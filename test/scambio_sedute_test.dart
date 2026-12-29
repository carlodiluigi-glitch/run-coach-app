import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/running_activity.dart';
import 'package:run_coach_app/models/training_plan.dart';
import 'package:run_coach_app/models/weekly_availability.dart';
import 'package:run_coach_app/services/plan_service.dart';
import 'package:run_coach_app/services/scambio_sedute.dart';
import 'package:run_coach_app/utils/giorni.dart';

/// La qualita' corsa il giorno prima, al posto del lento (2.28).
void main() {
  const WeeklyAvailability seiGiorni = WeeklyAvailability(<int, int>{
    1: 60,
    2: 60,
    3: 60,
    4: 60,
    5: 60,
    7: 120,
  });
  final TrainingPlan piano = const PlanService().generate(PlanConfig(
    id: 'scambio',
    goal: RaceGoal.tenK,
    startDate: DateTime(2026, 9, 28),
    weeks: 12,
    daysPerWeek: seiGiorni.dayCount,
    availability: seiGiorni,
    startWeeklyKm: 45,
    vdot: 48,
  ))!;

  // Una qualita' che ha il giorno prima un facile, nella stessa settimana.
  late PlannedSession qualita;
  late PlannedSession facile;
  bool trovata = false;
  for (final PlanWeek w in piano.weeks) {
    for (final PlannedSession s in w.sessions) {
      if (trovata || !s.isQuality || s.kind == SessionKind.race) continue;
      final DateTime ieri = piuGiorni(s.date, -1);
      if (giorniFra(w.startDate, ieri) < 0) continue;
      final List<PlannedSession> prima = piano.sessionsOn(ieri);
      if (prima.length == 1 && !prima.first.isQuality) {
        qualita = s;
        facile = prima.first;
        trovata = true;
      }
    }
  }

  RunningActivity corsa(DateTime giorno) => RunningActivity(
        startTime: DateTime(giorno.year, giorno.month, giorno.day, 7),
        name: 'Corsa',
        type: ActivityType.free,
        durationSeconds: 3000,
        distanceMeters: 10000,
      );

  DateTime oggi() => DateTime(
      qualita.date.year, qualita.date.month, qualita.date.day, 10);
  late final DateTime ieri = piuGiorni(qualita.date, -1);

  test('nel piano c\'è il caso da provare', () {
    expect(trovata, isTrue);
  });

  test('qualità ieri al posto del lento: si propone lo scambio', () {
    final PropostaScambio? p = ScambioSeduteService.proponi(
      piano: piano,
      corse: <RunningActivity>[corsa(ieri)],
      eraQualita: (_) => true,
      scambi: const <ScambioSedute>[],
      adesso: oggi(),
    );
    expect(p, isNotNull);
    expect(p!.qualita.title, qualita.title);
    expect(p.facile?.title, facile.title);
  });

  test('se ieri era un lento vero, niente', () {
    expect(
      ScambioSeduteService.proponi(
        piano: piano,
        corse: <RunningActivity>[corsa(ieri)],
        eraQualita: (_) => false,
        scambi: const <ScambioSedute>[],
        adesso: oggi(),
      ),
      isNull,
    );
  });

  test('se oggi si è già corso, niente', () {
    expect(
      ScambioSeduteService.proponi(
        piano: piano,
        corse: <RunningActivity>[corsa(ieri), corsa(qualita.date)],
        eraQualita: (_) => true,
        scambi: const <ScambioSedute>[],
        adesso: oggi(),
      ),
      isNull,
    );
  });

  test('lo scambio sposta le due sedute', () {
    final ScambioSedute s =
        ScambioSedute(giornoFatto: ieri, giornoPrevisto: soloGiorno(qualita.date));
    final TrainingPlan scambiato =
        ScambioSeduteService.applica(piano, <ScambioSedute>[s])!;
    expect(scambiato.sessionsOn(qualita.date).single.title, facile.title);
    expect(scambiato.sessionsOn(ieri).single.title, qualita.title);
    // e dopo lo scambio non si propone piu'
    expect(
      ScambioSeduteService.proponi(
        piano: scambiato,
        corse: <RunningActivity>[corsa(ieri)],
        eraQualita: (_) => true,
        scambi: <ScambioSedute>[s],
        adesso: oggi(),
      ),
      isNull,
    );
  });

  test('un no non sposta niente e non si richiede', () {
    final ScambioSedute no = ScambioSedute(
      giornoFatto: ieri,
      giornoPrevisto: soloGiorno(qualita.date),
      rifiutato: true,
    );
    final TrainingPlan uguale =
        ScambioSeduteService.applica(piano, <ScambioSedute>[no])!;
    expect(uguale.sessionsOn(qualita.date).single.title, qualita.title);
    expect(
      ScambioSeduteService.proponi(
        piano: piano,
        corse: <RunningActivity>[corsa(ieri)],
        eraQualita: (_) => true,
        scambi: <ScambioSedute>[no],
        adesso: oggi(),
      ),
      isNull,
    );
  });

  test('lo scambio si salva e si rilegge', () {
    final ScambioSedute s = ScambioSedute(
      giornoFatto: DateTime(2026, 12, 28),
      giornoPrevisto: DateTime(2026, 12, 29),
      rifiutato: true,
    );
    final ScambioSedute letto = ScambioSedute.fromJson(s.toJson())!;
    expect(letto.giornoFatto, DateTime(2026, 12, 28));
    expect(letto.giornoPrevisto, DateTime(2026, 12, 29));
    expect(letto.rifiutato, isTrue);
  });
}
