import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/training_plan.dart';
import 'package:run_coach_app/models/weekly_availability.dart';
import 'package:run_coach_app/models/workout_step.dart';
import 'package:run_coach_app/screens/plan_setup_screen.dart';
import 'package:run_coach_app/services/fitness_service.dart';
import 'package:run_coach_app/services/plan_service.dart';

/// I tre metodi di allenamento (2.24): Classico, Norvegese, 80/20.
///
/// Quello che conta:
/// - il Classico resta IDENTICO a prima, e i piani salvati prima della 2.24
///   si riaprono come Classici;
/// - il Norvegese mette piu' sedute, tutte SOTTO la soglia, mai ripetute da
///   VO2max;
/// - l'80/20 mette lavoro davvero forte e niente soglia "di mezzo";
/// - le regole del calendario valgono per tutti: mai due qualita' attaccate,
///   mai il giorno prima del lungo.
void main() {
  const PlanService service = PlanService();
  final DateTime lunedi = DateTime(2026, 9, 28);

  /// Lunedi'-venerdi' un'ora, domenica due: sei giorni, lungo la domenica.
  const WeeklyAvailability seiGiorni = WeeklyAvailability(<int, int>{
    1: 60,
    2: 60,
    3: 60,
    4: 60,
    5: 60,
    7: 120,
  });

  PlanConfig config({
    PlanMethod method = PlanMethod.classic,
    RaceGoal goal = RaceGoal.tenK,
    WeeklyAvailability? availability,
    int weeks = 12,
    double km = 45,
  }) =>
      PlanConfig(
        id: 'metodi',
        goal: goal,
        startDate: lunedi,
        weeks: weeks,
        daysPerWeek: (availability ?? seiGiorni).dayCount,
        availability: availability ?? seiGiorni,
        startWeeklyKm: km,
        vdot: 48,
        method: method,
      );

  List<PlannedSession> qualita(PlanWeek w) =>
      w.sessions.where((PlannedSession s) => s.isQuality).toList();

  group('il Classico non cambia', () {
    test('un piano senza metodo e uno Classico sono identici', () {
      final PlanConfig vecchio = PlanConfig(
        id: 'metodi',
        goal: RaceGoal.tenK,
        startDate: lunedi,
        weeks: 12,
        daysPerWeek: 6,
        availability: seiGiorni,
        startWeeklyKm: 45,
        vdot: 48,
      );
      final TrainingPlan a = service.generate(vecchio)!;
      final TrainingPlan b = service.generate(config())!;
      for (int i = 0; i < a.weeks.length; i++) {
        expect(
          a.weeks[i].sessions.map((PlannedSession s) => s.title).toList(),
          b.weeks[i].sessions.map((PlannedSession s) => s.title).toList(),
          reason: 'settimana ${i + 1}',
        );
      }
    });

    test('un piano salvato prima della 2.24 si riapre Classico', () {
      final Map<String, dynamic> json = config().toJson()..remove('method');
      expect(PlanConfig.fromJson(json).method, PlanMethod.classic);
    });

    test('il metodo si salva e si rilegge', () {
      for (final PlanMethod m in PlanMethod.values) {
        final PlanConfig c = PlanConfig.fromJson(config(method: m).toJson());
        expect(c.method, m);
        expect(c.copyWith(weeks: 10).method, m);
      }
      expect(PlanMethodInfo.fromStorage('boh'), PlanMethod.classic);
    });
  });

  group('il Norvegese', () {
    final TrainingPlan piano =
        service.generate(config(method: PlanMethod.norwegian))!;
    final TrainingPaces passi = const FitnessService().pacesFor(48)!;

    test('in Sviluppo tre sedute, se i giorni ci sono', () {
      final PlanWeek sviluppo = piano.weeks.firstWhere((PlanWeek w) =>
          w.phase == PlanPhase.build &&
          !service.isDownWeek(w.number - 1, w.phase));
      expect(qualita(sviluppo).length, 3);
    });

    test('tutte sotto soglia, mai ripetute da VO2max', () {
      for (final PlanWeek w in piano.weeks) {
        for (final PlannedSession s in qualita(w)) {
          expect(
            s.title.startsWith('Sotto soglia') ||
                s.title.startsWith('Passo gara'),
            isTrue,
            reason: 'settimana ${w.number}: ${s.title}',
          );
          expect(s.kind == SessionKind.intervals, isFalse,
              reason: s.title);
        }
      }
    });

    test('il passo è davvero sotto la soglia', () {
      int viste = 0;
      for (final PlanWeek w in piano.weeks) {
        for (final PlannedSession s in qualita(w)) {
          if (!s.title.startsWith('Sotto soglia')) continue;
          final WorkoutStep lavoro = s.workout!.blocks[1].steps.first;
          final PaceTarget t = lavoro.paceTarget!;
          // piu' secondi al km = piu' piano
          expect(t.fastestSecPerKm, greaterThan(passi.threshold.secondsPerKm),
              reason: s.title);
          viste++;
        }
      }
      expect(viste, greaterThan(10));
    });

    test('le tre forme ruotano nella settimana', () {
      final PlanWeek sviluppo = piano.weeks.firstWhere((PlanWeek w) =>
          w.phase == PlanPhase.build && qualita(w).length == 3);
      final Set<String> forme = qualita(sviluppo)
          .map((PlannedSession s) => s.title.split(' x ').last)
          .toSet();
      expect(forme.length, 3, reason: forme.toString());
    });

    test('con quattro giorni al massimo due, con tre una', () {
      expect(
        service.qualityWantedFor(
          phase: PlanPhase.build,
          dayCount: 4,
          isDownWeek: false,
          method: PlanMethod.norwegian,
        ),
        2,
      );
      expect(
        service.qualityWantedFor(
          phase: PlanPhase.build,
          dayCount: 3,
          isDownWeek: false,
          method: PlanMethod.norwegian,
        ),
        1,
      );
    });

    test('nello scarico di fine piano una sola, corta', () {
      final PlanWeek ultima = piano.weeks.last;
      expect(ultima.phase, PlanPhase.taper);
      final List<PlannedSession> q = qualita(ultima);
      expect(q.length, 1);
      expect(q.first.title, contains('1000 m'));
    });
  });

  group('l\'80/20', () {
    final TrainingPlan piano =
        service.generate(config(method: PlanMethod.polarized))!;

    test('in Sviluppo e nello Specifico niente soglia di mezzo', () {
      for (final PlanWeek w in piano.weeks) {
        if (w.phase != PlanPhase.build && w.phase != PlanPhase.peak) continue;
        for (final PlannedSession s in qualita(w)) {
          expect(s.kind == SessionKind.threshold, isFalse,
              reason: 'settimana ${w.number}: ${s.title}');
        }
      }
    });

    test('ci sono le ripetute da 4 e da 8 minuti', () {
      final List<String> titoli = <String>[
        for (final PlanWeek w in piano.weeks)
          for (final PlannedSession s in qualita(w)) s.title,
      ];
      expect(titoli.any((String t) => t.endsWith('x 4 minuti')), isTrue);
      expect(titoli.any((String t) => t.endsWith('x 8 minuti')), isTrue);
    });

    test('i lenti lo dicono', () {
      final PlannedSession lento = piano.weeks.first.sessions
          .firstWhere((PlannedSession s) => s.kind == SessionKind.easy);
      expect(lento.detail, contains('80%'));
    });
  });

  group('le regole del calendario valgono per tutti', () {
    for (final PlanMethod m in PlanMethod.values) {
      test('${m.label}: mai attaccate, mai prima del lungo', () {
        final TrainingPlan piano = service.generate(config(method: m))!;
        for (final PlanWeek w in piano.weeks) {
          final List<int> giorni = qualita(w)
              .map((PlannedSession s) => s.date.weekday)
              .toList()
            ..sort();
          for (int i = 1; i < giorni.length; i++) {
            expect(giorni[i] - giorni[i - 1] > 1, isTrue,
                reason: 'settimana ${w.number}: $giorni');
          }
          // il lungo e' la domenica: il sabato niente qualita'
          expect(giorni.contains(6), isFalse,
              reason: 'settimana ${w.number}');
        }
      });
    }

    test('tre sedute: si trovano anche quando la scelta golosa non basta',
        () {
      final WeekSchedule s =
          service.scheduleFor(seiGiorni, qualityWanted: 3);
      expect(s.qualityDays, <int>[1, 3, 5]);
    });

    test('con due sedute il calendario resta quello di sempre', () {
      final WeekSchedule s =
          service.scheduleFor(seiGiorni, qualityWanted: 2);
      expect(s.qualityDays, <int>[2, 4]);
    });
  });

  group('l\'avviso nella scelta', () {
    test('solo per il norvegese, e solo quando serve', () {
      expect(metodoAvviso(PlanMethod.classic, dayCount: 3, startKm: 15),
          isNull);
      expect(metodoAvviso(PlanMethod.polarized, dayCount: 3, startKm: 15),
          isNull);
      expect(metodoAvviso(PlanMethod.norwegian, dayCount: 5, startKm: 45),
          isNull);
      expect(metodoAvviso(PlanMethod.norwegian, dayCount: 3, startKm: 45),
          contains('quattro giorni'));
      expect(metodoAvviso(PlanMethod.norwegian, dayCount: 5, startKm: 20),
          contains('30'));
    });
  });
}
