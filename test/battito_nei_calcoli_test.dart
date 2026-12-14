import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/athlete_profile.dart';
import 'package:run_coach_app/models/effort.dart';
import 'package:run_coach_app/models/estimate.dart';
import 'package:run_coach_app/models/health_data.dart';
import 'package:run_coach_app/models/running_activity.dart';
import 'package:run_coach_app/services/heart_model.dart';
import 'package:run_coach_app/services/pace_zone_engine.dart';
import 'package:run_coach_app/services/readiness_engine.dart';
import 'package:run_coach_app/services/records_service.dart';
import 'package:run_coach_app/services/run_index_engine.dart';
import 'package:run_coach_app/services/session_classifier.dart';
import 'package:run_coach_app/services/training_load_engine.dart';

/// Il battito dentro i calcoli: carico, prontezza, indice di forma e
/// classificazione delle sedute.
///
/// Le corse di prova hanno un battito "di libro": 60 + 25 battiti per ogni
/// metro al secondo, cioe' la retta che il modello deve ritrovare.
void main() {
  final TrainingZones zones = const PaceZoneEngine().zonesFor(
    Estimate<double>(
      value: 46.5,
      confidence: 0.8,
      source: EstimateSource.race,
      updatedAt: DateTime(2026, 12, 1),
    ),
  )!;
  final double vSoglia = 1000.0 / zones[TrainingZone.threshold].centre;
  final DateTime adesso = DateTime.now();

  /// [minuti] di corsa a [v] m/s, battito [fc] (o 60 + 25 v).
  RunningActivity corsa({
    required String id,
    required int giorniFa,
    required double v,
    int minuti = 40,
    int? fc,
    bool battito = true,
  }) {
    final int punti = minuti * 30; // uno ogni 2 secondi
    final List<RoutePoint> route = <RoutePoint>[
      for (int i = 0; i <= punti; i++)
        RoutePoint(
          latitude: 45.0 + (i * 2 * v) / 111195.0,
          longitude: 9.0,
          elapsedSeconds: i * 2,
        ),
    ];
    final int bpm = fc ?? (60 + 25 * v).round();
    final List<HeartRateSample> samples = battito
        ? <HeartRateSample>[
            for (int i = 0; i <= punti; i++)
              HeartRateSample(elapsedSeconds: i * 2, bpm: bpm),
          ]
        : <HeartRateSample>[];
    return RunningActivity(
      id: id,
      startTime: adesso.subtract(Duration(days: giorniFa, hours: 2)),
      name: 'Corsa',
      type: ActivityType.free,
      durationSeconds: punti * 2,
      distanceMeters: punti * 2 * v,
      route: route,
      heartRateSamples: samples,
      heartRateAverage: battito ? bpm : null,
    );
  }

  final AthleteProfile conMassimo = const AthleteProfile(maxHeartRate: 185);

  group('il cuore dell\'atleta', () {
    test('il massimo: scritto vince, stimato si alza con le corse', () {
      expect(HeartModel.basic(const <RunningActivity>[], conMassimo)?.max,
          185);
      expect(
          HeartModel.basic(const <RunningActivity>[], conMassimo)?.maxMeasured,
          isTrue);

      final AthleteProfile eta =
          AthleteProfile(birthYear: adesso.year - 40); // stima 180
      expect(HeartModel.basic(const <RunningActivity>[], eta)?.max, 180);
      expect(
        HeartModel.basic(<RunningActivity>[
          corsa(id: 'a', giorniFa: 3, v: 3.0, fc: 188),
        ], eta)?.max,
        188,
        reason: 'visto nelle corse piu\' alto della stima: si alza',
      );
      expect(
        HeartModel.basic(<RunningActivity>[
          corsa(id: 'a', giorniFa: 3, v: 3.0, fc: 150),
        ], eta)?.max,
        180,
        reason: 'mai abbassato da chi corre piano',
      );
      expect(
        HeartModel.basic(const <RunningActivity>[], const AthleteProfile()),
        isNull,
      );
    });

    test('la soglia: stimata, poi imparata dalle corse', () {
      final HeartModel? senza =
          HeartModel.build(const <RunningActivity>[], conMassimo, zones);
      expect(senza?.thresholdLearned, isFalse);
      expect(senza?.threshold, (185 * 0.88).round());

      final List<RunningActivity> storia = <RunningActivity>[
        corsa(id: 'a', giorniFa: 9, v: 2.6),
        corsa(id: 'b', giorniFa: 7, v: 2.9),
        corsa(id: 'c', giorniFa: 5, v: 3.2),
        corsa(id: 'd', giorniFa: 3, v: 3.5),
      ];
      final HeartModel m = HeartModel.build(storia, conMassimo, zones)!;
      expect(m.slope!, closeTo(25, 1.5));
      expect(m.thresholdLearned, isTrue);
      expect(m.threshold, closeTo(60 + 25 * vSoglia, 2));
      expect(m.expectedAt(3.0)!, closeTo(135, 2));
    });

    test('il cuore a parita\' di passo: +10 battiti si vedono', () {
      final List<RunningActivity> storia = <RunningActivity>[
        corsa(id: 'a', giorniFa: 9, v: 2.6),
        corsa(id: 'b', giorniFa: 7, v: 2.9),
        corsa(id: 'c', giorniFa: 5, v: 3.2),
        corsa(id: 'd', giorniFa: 3, v: 3.5),
      ];
      final HeartModel m = HeartModel.build(storia, conMassimo, zones)!;
      final RunningActivity stanca =
          corsa(id: 'e', giorniFa: 1, v: 3.0, fc: 145); // di solito 135
      expect(m.driftOf(stanca)!, closeTo(10, 1.5));
      expect(m.driftOf(corsa(id: 'f', giorniFa: 1, v: 3.0))!,
          closeTo(0, 1.5));
    });
  });

  group('il carico', () {
    const TrainingLoadEngine engine = TrainingLoadEngine();
    const HeartModel cuore = HeartModel(max: 185, learnedThreshold: 160);

    test('un lento al caldo costa di piu\' col battito', () {
      // 5:45 al km, ma a battito di soglia.
      final RunningActivity caldo =
          corsa(id: 'h', giorniFa: 1, v: 2.9, fc: 160);
      final double senza = engine.loadOf(caldo, zones)!;
      final double con = engine.loadOf(caldo, zones, heart: cuore)!;
      expect(con, greaterThan(senza * 1.5));
      // Un'ora a soglia = 100: quaranta minuti a battito di soglia ~ 67.
      expect(con, closeTo(66.7, 4));
    });

    test('a battito basso il passo non perde niente', () {
      final RunningActivity lento = corsa(id: 'l', giorniFa: 1, v: 2.9, fc: 110);
      expect(
        engine.loadOf(lento, zones, heart: cuore),
        closeTo(engine.loadOf(lento, zones)!, 0.01),
        reason: 'si tiene la piu\' alta delle due intensita\'',
      );
    });

    test('senza battito tutto come prima', () {
      final RunningActivity muta =
          corsa(id: 'm', giorniFa: 1, v: 2.9, battito: false);
      expect(engine.loadOf(muta, zones, heart: cuore),
          engine.loadOf(muta, zones));
    });
  });

  group('la classificazione', () {
    const SessionClassifier c = SessionClassifier();
    // Massimo scritto dall'atleta: soglia affidabile.
    const HeartModel cuore =
        HeartModel(max: 185, learnedThreshold: 160, maxMeasured: true);
    // Solo stimato e poche corse: soglia incerta.
    const HeartModel incerto = HeartModel(max: 174, learnedThreshold: 143);

    RunningActivity conFatica(RunningActivity a, int rpe) => RunningActivity(
          id: a.id,
          startTime: a.startTime,
          name: a.name,
          type: a.type,
          durationSeconds: a.durationSeconds,
          distanceMeters: a.distanceMeters,
          route: a.route,
          heartRateSamples: a.heartRateSamples,
          heartRateAverage: a.heartRateAverage,
          feedback: SessionFeedback(rpe: rpe),
        );

    test('un lento a battito di soglia: un livello sopra, duro se lo senti',
        () {
      final RunningActivity caldo =
          corsa(id: 'h', giorniFa: 1, v: 2.9, fc: 160);
      final SessionIntensity dalPasso = c.analyse(caldo, zones).intensity;
      expect(dalPasso, SessionIntensity.easy);

      final SessionAnalysis a = c.analyse(caldo, zones, heart: cuore);
      expect(a.intensity, SessionIntensity.steady);
      expect(a.explanation, contains('Col battito'));

      final SessionAnalysis dura =
          c.analyse(conFatica(caldo, 8), zones, heart: cuore);
      expect(dura.intensity, SessionIntensity.hard);
    });

    test('lento sentito facile: conta quello che hai sentito', () {
      // Il caso vero: 5:44, fatica 3, battito al 90% e passa della soglia
      // (128 su 143). Qui con la soglia a 160: 150 battiti.
      final RunningActivity lento =
          corsa(id: 'l', giorniFa: 0, v: 1000 / 344, fc: 150);
      expect(c.analyse(lento, zones, heart: cuore).intensity,
          SessionIntensity.steady,
          reason: 'senza la fatica segnata il battito alza di un livello');
      final SessionAnalysis a =
          c.analyse(conFatica(lento, 3), zones, heart: cuore);
      expect(a.intensity, SessionIntensity.easy);
      expect(a.explanation, contains('conta quello che hai sentito'));
    });

    test('soglia incerta: il battito non cambia il giudizio', () {
      final RunningActivity lento =
          corsa(id: 'l', giorniFa: 0, v: 1000 / 344, fc: 130);
      final SessionAnalysis a = c.analyse(lento, zones, heart: incerto);
      expect(a.intensity, SessionIntensity.easy);
      expect(a.explanation, contains('ancora incerta'));
    });

    test('il battito non rende piu\' facile quello che il passo dice duro',
        () {
      final RunningActivity forte =
          corsa(id: 'f', giorniFa: 1, v: vSoglia, minuti: 30, fc: 110);
      expect(c.analyse(forte, zones, heart: cuore).intensity,
          c.analyse(forte, zones).intensity);
    });
  });

  group('la prontezza', () {
    const ReadinessEngine r = ReadinessEngine();
    final TrainingLoadState vuoto = TrainingLoadState.empty(adesso);

    test('cuore piu\' alto del solito: giu\' di dieci, e lo dice per primo',
        () {
      final Readiness base = r.compute(load: vuoto, now: adesso);
      final Readiness stanco =
          r.compute(load: vuoto, now: adesso, heartDrift: 10);
      expect(stanco.score, base.score - 10);
      expect(stanco.reasons.first, contains('battito'));
    });

    test('un po\' piu\' alto: giu\' di cinque; piu\' basso: su di tre', () {
      final int base = r.compute(load: vuoto, now: adesso).score;
      expect(r.compute(load: vuoto, now: adesso, heartDrift: 6).score,
          base - 5);
      expect(r.compute(load: vuoto, now: adesso, heartDrift: -5).score,
          base + 3);
      expect(r.compute(load: vuoto, now: adesso, heartDrift: 2).score, base,
          reason: 'due battiti sono la variabilita\' di tutti i giorni');
    });
  });

  group('l\'indice di forma', () {
    test('il peso dello sforzo col battito', () {
      expect(
        RunIndexEngine.effortWeightFor(EstimateSource.runSegment, null,
            heartFraction: 0.92),
        1.0,
      );
      expect(
        RunIndexEngine.effortWeightFor(EstimateSource.runSegment, null,
            heartFraction: 0.70),
        0.1,
        reason: 'veloce a battito da lento: discesa o GPS, non uno sforzo',
      );
      expect(
        RunIndexEngine.effortWeightFor(EstimateSource.runSegment, 9,
            heartFraction: 0.70),
        closeTo(0.55, 0.001),
      );
      expect(
        RunIndexEngine.effortWeightFor(EstimateSource.race, null,
            heartFraction: 0.70),
        1.0,
        reason: 'una gara dichiarata resta una gara',
      );
      expect(
        RunIndexEngine.effortWeightFor(EstimateSource.runSegment, null),
        0.6,
        reason: 'senza battito e senza fatica, come prima',
      );
    });

    test('i tratti di una corsa si portano dietro il loro battito', () {
      const RunIndexEngine engine = RunIndexEngine();
      final RunningActivity a = corsa(id: 's', giorniFa: 2, v: 3.3, fc: 140);
      final List<PerformanceSample> con = engine.samplesFromActivities(
        <RunningActivity>[a],
        heart: const HeartModel(max: 185),
      );
      expect(con, isNotEmpty);
      for (final PerformanceSample s in con) {
        expect(s.heartFraction, closeTo(140 / 185, 0.01));
      }
      final List<PerformanceSample> senza =
          engine.samplesFromActivities(<RunningActivity>[a]);
      expect(senza.first.heartFraction, isNull);
      expect(
        engine.weightOf(con.first, now: adesso),
        lessThan(engine.weightOf(senza.first, now: adesso)),
      );
    });

    test('il tratto piu\' veloce sa dove sta', () {
      final RunningActivity a = corsa(id: 'r', giorniFa: 2, v: 3.0);
      final FastestSegment t =
          const RecordsService().fastestSegment(a.route, 3000)!;
      expect(t.endSeconds - t.startSeconds, closeTo(t.seconds, 1));
      expect(t.seconds, closeTo(1000, 3));
    });
  });
}
