import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/running_activity.dart';
import 'package:run_coach_app/providers/heart_strap_provider.dart';
import 'package:run_coach_app/services/period_stats.dart';
import 'package:run_coach_app/services/readiness_engine.dart';
import 'package:run_coach_app/services/training_load_engine.dart';
import 'package:run_coach_app/services/warmup_check.dart';

/// Numeri "a caso" ma sempre uguali, cosi' i test non ballano.
class _Lcg {
  _Lcg(this._seme);
  int _seme;
  double next() {
    _seme = (_seme * 1103515245 + 12345) % 2147483648;
    return _seme / 2147483648;
  }
}

/// Intervalli di un battito "ordinato": una passeggiata lenta intorno a
/// [media], che e' come si comporta il cuore a passo facile (alfa1 alto).
List<int> _battitoOrdinato(int quanti, {double media = 420, int seme = 7}) {
  final _Lcg r = _Lcg(seme);
  final List<int> out = <int>[];
  double v = media;
  for (int i = 0; i < quanti; i++) {
    v += 6 * (r.next() - 0.5);
    v += (media - v) * 0.02;
    out.add(v.round());
  }
  return out;
}

WarmupReading _misura({
  required int giorniFa,
  double alfa = 1.0,
  double fc = 140,
  double v = 3.0,
}) =>
    WarmupReading(
      runStart: DateTime(2026, 12, 13, 18).subtract(Duration(days: giorniFa)),
      alpha1: alfa,
      heartRate: fc,
      speed: v,
      artifacts: 0.01,
      seconds: 400,
    );

void main() {
  group('pulizia dei battiti', () {
    test('scarta i battiti impossibili e quelli saltati', () {
      final CleanRr c = cleanRr(<int>[400, 402, 820, 398, 150, 401, 2500]);
      expect(c.beats, <double>[400, 402, 398, 401]);
      expect(c.total, 7);
      expect(c.rejected, 3);
    });

    test('un errore non si trascina dietro il battito dopo', () {
      // 820 e' un battito perso: il confronto continua con 402, non con 820.
      final CleanRr c = cleanRr(<int>[402, 820, 404]);
      expect(c.beats, <double>[402, 404]);
    });
  });

  group('DFA alfa1', () {
    test('un rumore casuale da\' circa 0,5', () {
      final _Lcg r = _Lcg(12345);
      final List<double> bianco = <double>[
        for (int i = 0; i < 1000; i++) 450 + 40 * (r.next() - 0.5),
      ];
      final double a = dfaAlpha1(bianco)!;
      expect(a, inInclusiveRange(0.4, 0.7));
    });

    test('un battito molto correlato da\' un valore alto', () {
      final _Lcg r = _Lcg(12345);
      double v = 450;
      final List<double> marrone = <double>[];
      for (int i = 0; i < 1000; i++) {
        v += 6 * (r.next() - 0.5);
        marrone.add(v);
      }
      expect(dfaAlpha1(marrone)!, inInclusiveRange(1.2, 1.6));
    });

    test('troppo pochi battiti: niente numero', () {
      expect(dfaAlpha1(<double>[for (int i = 0; i < 40; i++) 400.0 + i]),
          isNull);
    });
  });

  group('la misura del riscaldamento', () {
    WarmupRecorder registra({
      double velocita = 3.0,
      bool passoCostante = true,
      List<int>? battiti,
    }) {
      final WarmupRecorder w = WarmupRecorder();
      final List<int> rr = battiti ?? _battitoOrdinato(1700);
      int i = 0;
      double metri = 0;
      for (int t = 0; t <= 660; t++) {
        // Circa 2,4 battiti al secondo a 420 ms.
        final List<int> questi = <int>[];
        double ms = 0;
        while (ms < 1000 && i < rr.length) {
          questi.add(rr[i]);
          ms += rr[i];
          i++;
        }
        w.addRr(t, questi);
        final double v = passoCostante
            ? velocita
            : (t ~/ 30).isEven
                ? velocita * 1.4
                : velocita * 0.6;
        metri += v;
        w.addDistance(t, metri);
      }
      return w;
    }

    test('una corsa regolare da\' una misura', () {
      final WarmupRecorder w = registra();
      final WarmupReading? m = w.evaluate(
        runStart: DateTime(2026, 12, 13, 18),
        to: 600,
      );
      expect(m, isNotNull);
      expect(m!.speed, closeTo(3.0, 0.01));
      expect(m.heartRate, closeTo(60000 / 420, 6));
      expect(m.alpha1, greaterThan(0.9));
      expect(m.seconds, 420);
    });

    test('troppo corta: niente misura', () {
      final WarmupRecorder w = registra();
      expect(w.evaluate(runStart: DateTime(2026), to: 300), isNull);
      expect(w.lastProblem, WarmupProblem.tooShort);
    });

    test('passo che va e viene: niente misura', () {
      final WarmupRecorder w = registra(passoCostante: false);
      expect(w.evaluate(runStart: DateTime(2026), to: 600), isNull);
      expect(w.lastProblem, WarmupProblem.unsteady);
    });

    test('segnale sporco: niente misura', () {
      final List<int> sporchi = _battitoOrdinato(1700);
      for (int k = 0; k < sporchi.length; k += 10) {
        sporchi[k] = sporchi[k] * 2;
      }
      final WarmupRecorder w = registra(battiti: sporchi);
      expect(w.evaluate(runStart: DateTime(2026), to: 600), isNull);
      expect(w.lastProblem, WarmupProblem.noisy);
    });

    test('senza intervalli dalla fascia: niente misura', () {
      final WarmupRecorder w = WarmupRecorder();
      for (int t = 0; t <= 600; t++) {
        w.addDistance(t, 3.0 * t);
      }
      expect(w.evaluate(runStart: DateTime(2026), to: 600), isNull);
      expect(w.lastProblem, WarmupProblem.noRr);
    });
  });

  group('il giudizio', () {
    final List<WarmupReading> storia = <WarmupReading>[
      for (int g = 1; g <= 8; g++)
        _misura(
          giorniFa: g,
          alfa: g.isEven ? 1.02 : 0.98,
          fc: g.isEven ? 141 : 139,
        ),
    ];
    final WarmupReading oggi = _misura(giorniFa: 0);

    test('le prime corse servono a imparare', () {
      final WarmupVerdict v =
          WarmupJudge.judge(oggi, storia.take(4).toList());
      expect(v.kind, WarmupVerdictKind.learning);
      expect(v.comparable, 4);
    });

    test('tutto come al solito', () {
      expect(WarmupJudge.judge(oggi, storia).kind, WarmupVerdictKind.ok);
    });

    test('battito alto e variabilita\' bassa insieme: stanco', () {
      final WarmupVerdict v = WarmupJudge.judge(
        _misura(giorniFa: 0, alfa: 0.82, fc: 149),
        storia,
      );
      expect(v.kind, WarmupVerdictKind.tired);
      expect(v.hrRise, closeTo(9, 0.5));
      expect(v.alphaDrop, closeTo(0.18, 0.01));
      expect(v.message, contains('lento'));
    });

    test('un segnale solo: si avvisa e basta', () {
      expect(
        WarmupJudge.judge(_misura(giorniFa: 0, fc: 149), storia).kind,
        WarmupVerdictKind.attention,
      );
      expect(
        WarmupJudge.judge(_misura(giorniFa: 0, alfa: 0.85), storia).kind,
        WarmupVerdictKind.attention,
      );
    });

    test('un riscaldamento piu\' veloce non si confronta con quelli lenti',
        () {
      final WarmupVerdict v = WarmupJudge.judge(
        _misura(giorniFa: 0, v: 3.6, fc: 152, alfa: 0.85),
        storia,
      );
      expect(v.kind, WarmupVerdictKind.learning);
    });

    test('il battito si riporta al passo di oggi', () {
      // Storia a 2,9 m/s e 137: a 3,0 m/s con 25 battiti per m/s il solito
      // diventa 139,5. Oggi 140 e' normale, non "piu' 3".
      final List<WarmupReading> piuLenti = <WarmupReading>[
        for (int g = 1; g <= 8; g++)
          _misura(giorniFa: g, v: 2.9, fc: 137, alfa: g.isEven ? 1.02 : 0.98),
      ];
      final WarmupVerdict v = WarmupJudge.judge(oggi, piuLenti);
      expect(v.hrRise, closeTo(0.5, 0.01));
      expect(v.kind, WarmupVerdictKind.ok);
    });
  });

  test('la misura si salva e si rilegge', () {
    final WarmupReading r = _misura(giorniFa: 2, alfa: 0.91, fc: 143.4)
        .withVerdict(const WarmupVerdict(
      kind: WarmupVerdictKind.attention,
      message: 'x',
      alphaDrop: 0.11,
      hrRise: 3.2,
    ));
    final WarmupReading? b = WarmupReading.fromJson(r.toJson());
    expect(b, isNotNull);
    expect(b!.runStart, r.runStart);
    expect(b.alpha1, closeTo(0.91, 1e-9));
    expect(b.heartRate, closeTo(143.4, 1e-9));
    expect(b.verdict, WarmupVerdictKind.attention);
    expect(b.alphaDrop, closeTo(0.11, 1e-9));
    expect(b.hrRise, closeTo(3.2, 1e-9));
  });

  group('la fascia manda l\'HRV?', () {
    // Opzioni 0x10: seguono gli intervalli RR. 410/1024 s = 400 ms.
    const List<int> conRr = <int>[0x10, 150, 410 & 0xFF, 410 >> 8];
    const List<int> senzaRr = <int>[0x00, 150];

    test('si capisce dalle prime misure', () {
      final HeartStrapProvider con = HeartStrapProvider();
      expect(con.sendsRr, isNull);
      con.debugReceive(conRr);
      expect(con.sendsRr, isTrue);
      expect(con.takeRr(), <int>[400]);
      expect(con.takeRr(), isEmpty);

      final HeartStrapProvider senza = HeartStrapProvider();
      for (int i = 0; i < 9; i++) {
        senza.debugReceive(senzaRr);
      }
      expect(senza.sendsRr, isNull);
      senza.debugReceive(senzaRr);
      expect(senza.sendsRr, isFalse);
    });
  });

  test('la prontezza scende se il riscaldamento ha detto "stanco"', () {
    final DateTime adesso = DateTime(2026, 12, 13, 8);
    const ReadinessEngine r = ReadinessEngine();
    final TrainingLoadState vuoto = TrainingLoadState.empty(adesso);
    final Readiness base = r.compute(load: vuoto, now: adesso);
    final Readiness stanco =
        r.compute(load: vuoto, now: adesso, warmupTired: true);
    expect(stanco.score, base.score - 8);
    expect(stanco.reasons.first, contains('riscaldamento'));
  });

  test('battito basso dopo le ripetute: fatica, non freschezza', () {
    final DateTime adesso = DateTime(2026, 12, 13, 8);
    const ReadinessEngine r = ReadinessEngine();
    final TrainingLoadState vuoto = TrainingLoadState.empty(adesso);
    final int base = r.compute(load: vuoto, now: adesso).score;
    expect(r.compute(load: vuoto, now: adesso, heartDrift: -6).score, base + 3,
        reason: 'dopo un lento e\' un buon segno');
    final Readiness dopoRipetute = r.compute(
      load: vuoto,
      now: adesso,
      heartDrift: -6,
      heartDriftAfterQuality: true,
    );
    expect(dopoRipetute.score, base - 5);
    expect(dopoRipetute.reasons.join(' '), contains('non sale'));
  });

  group('statistiche per periodo', () {
    RunningActivity corsa(DateTime t, double km, {int minuti = 50}) =>
        RunningActivity(
          id: '${t.millisecondsSinceEpoch}',
          startTime: t,
          name: 'Corsa',
          type: ActivityType.free,
          durationSeconds: minuti * 60,
          distanceMeters: km * 1000,
        );

    // Domenica 13 dicembre 2026.
    final DateTime adesso = DateTime(2026, 12, 13, 20);
    final List<RunningActivity> corse = <RunningActivity>[
      corsa(DateTime(2026, 12, 13, 9), 10), // questa settimana
      corsa(DateTime(2026, 12, 8, 9), 8), // martedi', questa settimana
      corsa(DateTime(2026, 12, 6, 9), 16, minuti: 90), // settimana prima
      corsa(DateTime(2026, 11, 20, 9), 12), // mese prima
      corsa(DateTime(2025, 5, 1, 9), 21, minuti: 110), // anno prima
    ];

    test('settimana', () {
      final PeriodSummary s =
          PeriodStats.summarize(corse, StatsPeriod.week, now: adesso);
      expect(s.km, closeTo(18, 1e-9));
      expect(s.runs, 2);
      expect(s.longestMeters, 10000);
      expect(s.bars.length, 8);
      expect(s.bars.last.current, isTrue);
      expect(s.bars.last.km, closeTo(18, 1e-9));
      expect(s.bars[6].km, closeTo(16, 1e-9));
      expect(s.bars.last.label, '7/12');
    });

    test('mese', () {
      final PeriodSummary s =
          PeriodStats.summarize(corse, StatsPeriod.month, now: adesso);
      expect(s.km, closeTo(34, 1e-9));
      expect(s.bars.length, 12);
      expect(s.bars.last.label, 'dic');
      expect(s.bars[10].km, closeTo(12, 1e-9));
    });

    test('anno e sempre', () {
      final PeriodSummary anno =
          PeriodStats.summarize(corse, StatsPeriod.year, now: adesso);
      expect(anno.km, closeTo(46, 1e-9));
      expect(anno.bars.length, 5);
      expect(anno.bars[3].km, closeTo(21, 1e-9));

      final PeriodSummary sempre =
          PeriodStats.summarize(corse, StatsPeriod.all, now: adesso);
      expect(sempre.km, closeTo(67, 1e-9));
      expect(sempre.runs, 5);
      expect(sempre.bars.map((PeriodBar b) => b.label), <String>['2025', '2026']);
      expect(sempre.paceSecPerKm, closeTo(sempre.seconds / 67, 1e-9));
    });
  });
}
