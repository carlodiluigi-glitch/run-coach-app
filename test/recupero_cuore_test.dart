import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/health_data.dart';
import 'package:run_coach_app/models/lap.dart';
import 'package:run_coach_app/services/readiness_engine.dart';
import 'package:run_coach_app/services/recupero_cuore.dart';
import 'package:run_coach_app/services/training_load_engine.dart';

/// Il recupero del cuore nelle ripetute (HRR60, 2.25).
///
/// Una seduta finta: 10 minuti di riscaldamento, poi ripetute da 1000 m in
/// 4 minuti con [recupero] secondi di corsa piano, poi il defaticamento. Il
/// battito sale durante la ripetuta fino a [picchi][i] e nel recupero scende
/// di [cali][i] battiti in 60 secondi (in linea retta, poi resta li').
class _Seduta {
  _Seduta({
    required List<int> picchi,
    required List<int> cali,
    int recupero = 90,
    bool ultimaConDefaticamento = true,
    List<double>? passi,
    List<double>? metriRecupero,
  }) {
    int t = 0;
    int numero = 1;
    void giro(int secondi, String tipo, {double metri = 0}) {
      t += secondi;
      giri.add(Lap(
        number: numero++,
        distanceMeters: metri,
        durationSeconds: secondi,
        totalTimeSeconds: t,
        stepKind: tipo,
      ));
    }

    giro(600, 'warmup', metri: 1800);
    for (int s = 0; s <= 600; s += 2) {
      campioni.add(HeartRateSample(elapsedSeconds: s, bpm: 130));
    }
    for (int i = 0; i < picchi.length; i++) {
      final int inizio = t;
      final double passo = passi == null ? 240 : passi[i];
      giro(passo.round(), 'interval', metri: 1000);
      final int fine = t;
      for (int s = inizio + 2; s <= fine; s += 2) {
        final double f = (s - inizio) / (fine - inizio);
        campioni.add(HeartRateSample(
            elapsedSeconds: s, bpm: (135 + (picchi[i] - 135) * f).round()));
      }
      final bool ultima = i == picchi.length - 1;
      final int dopo = ultima && ultimaConDefaticamento ? 600 : recupero;
      giro(dopo, ultima && ultimaConDefaticamento ? 'cooldown' : 'recovery',
          metri: metriRecupero == null ? 200 : metriRecupero[i]);
      for (int s = fine + 2; s <= t; s += 2) {
        final double f = ((s - fine) / 60).clamp(0.0, 1.0);
        campioni.add(HeartRateSample(
            elapsedSeconds: s, bpm: (picchi[i] - cali[i] * f).round()));
      }
    }
  }

  final List<Lap> giri = <Lap>[];
  final List<HeartRateSample> campioni = <HeartRateSample>[];

  RecuperoSeduta? analizza() => RecuperoCuore.analizzaDati(giri, campioni);
}

void main() {
  group('la misura', () {
    test('sei ripetute uguali: calo di 35 ogni volta, fatta bene', () {
      final RecuperoSeduta r = _Seduta(
        picchi: <int>[170, 170, 171, 171, 172, 172],
        cali: <int>[35, 35, 35, 35, 35, 35],
      ).analizza()!;
      expect(r.finestraSecondi, 60);
      expect(r.sigla, 'HRR60');
      expect(r.ripetute.length, 6);
      for (final RecuperoRipetuta x in r.ripetute) {
        expect(x.calo, inInclusiveRange(33, 37), reason: 'rip ${x.numero}');
      }
      expect(r.giudizio, GiudizioSeduta.bene);
    });

    test('l\'ultima ripetuta conta anche se dopo c\'è il defaticamento', () {
      final RecuperoSeduta r = _Seduta(
        picchi: <int>[170, 170, 170],
        cali: <int>[35, 35, 35],
      ).analizza()!;
      expect(r.ripetute.map((RecuperoRipetuta x) => x.numero),
          <int>[1, 2, 3]);
    });

    test('recuperi da 30 secondi: si misura a 30, e si dice', () {
      final RecuperoSeduta r = _Seduta(
        picchi: <int>[165, 166, 167, 168],
        cali: <int>[30, 30, 30, 30],
        recupero: 30,
        ultimaConDefaticamento: false,
      ).analizza()!;
      expect(r.finestraSecondi, 30);
      expect(r.sigla, 'HRR30');
    });

    test('recuperi sotto i 30 secondi: niente misura', () {
      expect(
        _Seduta(
          picchi: <int>[165, 166, 167],
          cali: <int>[30, 30, 30],
          recupero: 20,
          ultimaConDefaticamento: false,
        ).analizza(),
        isNull,
      );
    });

    test('senza fascia niente', () {
      final _Seduta s = _Seduta(picchi: <int>[170, 170], cali: <int>[30, 30]);
      expect(RecuperoCuore.analizzaDati(s.giri, <HeartRateSample>[]), isNull);
    });

    test('un "recupero" in cui il cuore sale è la fascia, e si scarta', () {
      final _Seduta s = _Seduta(
        picchi: <int>[170, 170, 170, 170],
        cali: <int>[35, 35, 35, 35],
      );
      // Rovina il minuto dopo la seconda ripetuta: 200 battiti.
      final int fine = s.giri
          .where((Lap l) => l.stepKind == 'interval')
          .elementAt(1)
          .totalTimeSeconds;
      for (int i = 0; i < s.campioni.length; i++) {
        final HeartRateSample c = s.campioni[i];
        if (c.elapsedSeconds >= fine + 50 && c.elapsedSeconds <= fine + 70) {
          s.campioni[i] =
              HeartRateSample(elapsedSeconds: c.elapsedSeconds, bpm: 200);
        }
      }
      final RecuperoSeduta r = s.analizza()!;
      expect(r.ripetute.map((RecuperoRipetuta x) => x.numero),
          <int>[1, 3, 4]);
    });

    test('con due ripetute si misura ma non si giudica', () {
      final RecuperoSeduta r = _Seduta(
        picchi: <int>[170, 170],
        cali: <int>[35, 35],
      ).analizza()!;
      expect(r.ripetute.length, 2);
      expect(r.giudizio, isNull);
    });
  });

  group('il giudizio', () {
    test('il recupero crolla nelle ultime: troppo dura', () {
      final RecuperoSeduta r = _Seduta(
        picchi: <int>[170, 171, 172, 173, 174, 175],
        cali: <int>[36, 35, 33, 28, 24, 22],
      ).analizza()!;
      expect(r.giudizio, GiudizioSeduta.troppoDura);
      expect(r.motivi.first, contains('il cuore è sceso'));
    });

    test('il recupero cala un po\': al limite', () {
      final RecuperoSeduta r = _Seduta(
        picchi: <int>[170, 170, 170, 170, 170, 170],
        cali: <int>[36, 35, 34, 33, 30, 29],
      ).analizza()!;
      expect(r.giudizio, GiudizioSeduta.alLimite);
    });

    test('il cuore a fine ripetuta sale di 10: al limite', () {
      final RecuperoSeduta r = _Seduta(
        picchi: <int>[165, 166, 168, 171, 174, 176],
        cali: <int>[35, 35, 35, 35, 35, 35],
      ).analizza()!;
      expect(r.giudizio, GiudizioSeduta.alLimite);
      expect(r.motivi.join(' '), contains('è salito'));
    });

    test('il passo cala del 5% e il recupero del 20%: troppo dura', () {
      final RecuperoSeduta r = _Seduta(
        picchi: <int>[170, 170, 170, 170, 170, 170],
        cali: <int>[35, 35, 33, 31, 28, 28],
        passi: <double>[240, 240, 244, 248, 252, 252],
      ).analizza()!;
      expect(r.giudizio, GiudizioSeduta.troppoDura);
      expect(r.motivi.join(' '), contains('passo'));
    });
  });

  group('ripetute in crescendo e recuperi più lenti (la seduta di Carlo)', () {
    // Ripetute sempre più veloci, battito a fine ripetuta da 149 a 156,
    // recuperi sempre più lenti, cuore che scende di 15 ogni volta.
    final RecuperoSeduta r = _Seduta(
      picchi: <int>[149, 153, 155, 156, 156, 156],
      cali: <int>[15, 13, 17, 15, 15, 14],
      passi: <double>[240, 240, 236, 234, 230, 230],
      metriRecupero: <double>[220, 220, 210, 200, 190, 180],
      ultimaConDefaticamento: false,
    ).analizza()!;

    test('il giudizio resta "fatta bene"', () {
      expect(r.giudizio, GiudizioSeduta.bene);
    });

    test('dice che era in crescendo', () {
      expect(r.motivi.join(' '), contains('in crescendo'));
    });

    test('dice che i recuperi sono rallentati, e perché conta', () {
      final String m = r.motivi.join(' ');
      expect(m, contains('Nei recuperi sei andato sempre più piano'));
      expect(m, contains('come all\'inizio'));
    });

    test('il battito che sale con il passo non è "deriva"', () {
      expect(r.motivi.join(' '), isNot(contains('è salito')));
    });
  });

  group('rispetto al solito', () {
    RecuperoSeduta seduta(int picco, int calo) => _Seduta(
          picchi: <int>[picco, picco, picco],
          cali: <int>[calo, calo, calo],
        ).analizza()!;

    test('servono almeno tre sedute simili', () {
      final RecuperoSeduta oggi = seduta(170, 28);
      expect(
        RecuperoCuore.differenzaDalSolito(
            oggi, <RecuperoSeduta>[seduta(170, 35), seduta(171, 35)]),
        isNull,
      );
    });

    test('le sedute a un\'intensità diversa non contano', () {
      final RecuperoSeduta oggi = seduta(170, 28);
      expect(
        RecuperoCuore.differenzaDalSolito(oggi, <RecuperoSeduta>[
          seduta(170, 35),
          seduta(171, 35),
          seduta(185, 45),
          seduta(150, 20),
        ]),
        isNull,
      );
    });

    test('sette battiti meno del solito', () {
      final RecuperoSeduta oggi = seduta(170, 28);
      final double d = RecuperoCuore.differenzaDalSolito(oggi,
          <RecuperoSeduta>[seduta(170, 35), seduta(169, 34), seduta(172, 36)])!;
      expect(d, closeTo(-7, 1.5));
      expect(RecuperoCuore.raccontaDifferenza(d), contains('in meno'));
    });

    test('scendere di più non è per forza freschezza, e lo dice', () {
      expect(RecuperoCuore.raccontaDifferenza(8), contains('carico'));
      expect(RecuperoCuore.raccontaDifferenza(2), contains('come'));
      expect(RecuperoCuore.raccontaDifferenza(null), isNull);
    });
  });

  group('nella prontezza', () {
    const ReadinessEngine engine = ReadinessEngine();
    final DateTime oggi = DateTime(2026, 12, 22, 8);
    final TrainingLoadState vuoto = TrainingLoadState.empty(oggi);

    test('recuperare meno del solito toglie cinque punti, con il motivo', () {
      final Readiness senza = engine.compute(load: vuoto, now: oggi);
      final Readiness con =
          engine.compute(load: vuoto, now: oggi, recuperoCuore: -8);
      expect(con.score, senza.score - 5);
      expect(con.reasons.join(' '), contains('battiti meno del solito'));
    });

    test('recuperare di più non regala punti', () {
      final Readiness senza = engine.compute(load: vuoto, now: oggi);
      final Readiness con =
          engine.compute(load: vuoto, now: oggi, recuperoCuore: 9);
      expect(con.score, senza.score);
    });

    test('una differenza piccola è rumore', () {
      final Readiness senza = engine.compute(load: vuoto, now: oggi);
      final Readiness con =
          engine.compute(load: vuoto, now: oggi, recuperoCuore: -4);
      expect(con.score, senza.score);
    });
  });
}
