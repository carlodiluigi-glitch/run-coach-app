import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/training_plan.dart';
import 'package:run_coach_app/services/batteria_corsa.dart';
import 'package:run_coach_app/services/plan_service.dart';
import 'package:run_coach_app/services/rientro_service.dart';
import 'package:run_coach_app/utils/giorni.dart';

/// La pausa del piano, il rientro graduale e la batteria in corsa.
void main() {
  const RientroService rientro = RientroService();
  const PlanService planService = PlanService();
  final DateTime lunedi = DateTime(2027, 1, 4);

  TrainingPlan piano() => planService.generate(PlanConfig(
        id: 'rientro',
        goal: RaceGoal.tenK,
        startDate: lunedi,
        weeks: 16,
        daysPerWeek: 4,
        startWeeklyKm: 35,
        vdot: 50,
      ))!;

  List<PlannedSession> fra(TrainingPlan p, DateTime da, DateTime a) =>
      <PlannedSession>[
        for (final PlanWeek w in p.weeks)
          for (final PlannedSession s in w.sessions)
            if (giorniFra(da, s.date) >= 0 && giorniFra(s.date, a) > 0) s,
      ];

  group('lo schema del rientro', () {
    test('più lungo lo stop, più lungo il rientro', () {
      expect(rientro.schema(2, MotivoPausa.malattia), isEmpty);
      expect(rientro.schema(5, MotivoPausa.malattia).length, 1);
      expect(rientro.schema(10, MotivoPausa.malattia).length, 2);
      expect(rientro.schema(20, MotivoPausa.malattia).length, 3);
      expect(rientro.schema(40, MotivoPausa.malattia).length, 4);
    });

    test('il volume sale e la qualità torna solo alla fine', () {
      for (final int g in <int>[5, 10, 20, 40]) {
        final List<SettimanaRientro> s =
            rientro.schema(g, MotivoPausa.malattia);
        expect(s.first.qualita, 0, reason: '$g giorni');
        for (int i = 1; i < s.length; i++) {
          expect(s[i].volume, greaterThan(s[i - 1].volume));
        }
        expect(s.every((SettimanaRientro x) => x.volume < 1), isTrue);
      }
    });

    test('dopo un infortunio c\'è una settimana in più, la più leggera', () {
      final List<SettimanaRientro> m =
          rientro.schema(10, MotivoPausa.malattia);
      final List<SettimanaRientro> i =
          rientro.schema(10, MotivoPausa.infortunio);
      expect(i.length, m.length + 1);
      expect(i.first.volume, lessThan(m.first.volume));
      expect(i.first.qualita, 0);
      expect(rientro.schema(2, MotivoPausa.infortunio), isEmpty);
    });
  });

  group('la pausa sul piano', () {
    test('mentre sei fermo le sedute spariscono, prima restano', () {
      final TrainingPlan p = piano();
      final DateTime dal = piuGiorni(lunedi, 21);
      final TrainingPlan fermo = rientro.applica(
          p, PausaPiano(dal: dal, motivo: MotivoPausa.malattia));
      expect(fra(fermo, dal, piuGiorni(lunedi, 16 * 7)), isEmpty);
      expect(fra(fermo, lunedi, dal).length, fra(p, lunedi, dal).length);
    });

    test('al rientro: niente qualità e meno chilometri, poi torna il piano',
        () {
      final TrainingPlan p = piano();
      final DateTime dal = piuGiorni(lunedi, 21);
      final DateTime al = piuGiorni(dal, 10); // 10 giorni: 2 settimane
      final PausaPiano pausa =
          PausaPiano(dal: dal, motivo: MotivoPausa.malattia).riprendi(al);
      expect(pausa.giorniDiStop(al), 10);
      final TrainingPlan r = rientro.applica(p, pausa);

      // In mezzo: niente.
      expect(fra(r, dal, al), isEmpty);

      // Prima settimana di rientro: solo lenti e lunghi, piu' corti.
      final List<PlannedSession> prima = fra(r, al, piuGiorni(al, 7));
      expect(prima, isNotEmpty);
      expect(prima.any((PlannedSession s) => s.isQuality), isFalse);
      final List<PlannedSession> primaPrima = fra(p, al, piuGiorni(al, 7));
      double km(List<PlannedSession> l) => l.fold<double>(
          0, (double t, PlannedSession s) => t + (s.distanceMeters ?? 0));
      if (km(primaPrima) > 0) {
        expect(km(prima), lessThan(km(primaPrima)));
      }

      // Seconda: al massimo una qualita'.
      final List<PlannedSession> seconda =
          fra(r, piuGiorni(al, 7), piuGiorni(al, 14));
      expect(seconda.where((PlannedSession s) => s.isQuality).length,
          lessThanOrEqualTo(1));

      // Dopo il rientro il piano e' quello di prima.
      final DateTime dopo = piuGiorni(al, 14);
      final DateTime fine = piuGiorni(lunedi, 16 * 7);
      final List<PlannedSession> a = fra(r, dopo, fine);
      final List<PlannedSession> b = fra(p, dopo, fine);
      expect(a.length, b.length);
      for (int i = 0; i < a.length; i++) {
        expect(a[i].title, b[i].title);
      }
      expect(rientro.fineRientro(pausa), dopo);
    });

    test('tre giorni di stop non cambiano niente dopo la ripresa', () {
      final TrainingPlan p = piano();
      final DateTime dal = piuGiorni(lunedi, 30);
      final DateTime al = piuGiorni(dal, 3);
      final TrainingPlan r = rientro.applica(p,
          PausaPiano(dal: dal, motivo: MotivoPausa.altro).riprendi(al));
      final DateTime fine = piuGiorni(lunedi, 16 * 7);
      expect(fra(r, al, fine).length, fra(p, al, fine).length);
      expect(rientro.fineRientro(
              PausaPiano(dal: dal, motivo: MotivoPausa.altro).riprendi(al)),
          isNull);
    });

    test('niente forza da fermo e nella prima settimana di rientro', () {
      final DateTime dal = DateTime(2027, 2, 1);
      final PausaPiano fermo =
          PausaPiano(dal: dal, motivo: MotivoPausa.infortunio);
      expect(rientro.senzaForza(fermo, piuGiorni(dal, 20)), isTrue);
      expect(rientro.senzaForza(fermo, piuGiorni(dal, -1)), isFalse);
      final PausaPiano ripreso = fermo.riprendi(piuGiorni(dal, 10));
      expect(rientro.senzaForza(ripreso, piuGiorni(dal, 12)), isTrue);
      expect(rientro.senzaForza(ripreso, piuGiorni(dal, 18)), isFalse);
      expect(rientro.senzaForza(null, dal), isFalse);
    });

    test('la pausa si salva e si rilegge uguale', () {
      final PausaPiano p = PausaPiano(
        dal: DateTime(2027, 3, 2),
        motivo: MotivoPausa.infortunio,
      ).riprendi(DateTime(2027, 3, 15, 18, 30));
      final PausaPiano back = PausaPiano.fromJson(p.toJson())!;
      expect(back.dal, DateTime(2027, 3, 2));
      expect(back.al, DateTime(2027, 3, 15));
      expect(back.motivo, MotivoPausa.infortunio);
      expect(back.inCorso, isFalse);
      final PausaPiano aperta = PausaPiano.fromJson(
          PausaPiano(dal: DateTime(2027, 3, 2), motivo: MotivoPausa.malattia)
              .toJson())!;
      expect(aperta.inCorso, isTrue);
    });
  });

  group('la batteria in corsa', () {
    test('si avvisa a 15 e a 5, una volta sola', () {
      expect(avvisoBatteria(60, 101), isNull);
      final AvvisoBatteria? a = avvisoBatteria(14, 101);
      expect(a!.soglia, 15);
      expect(a.salvaSubito, isFalse);
      expect(avvisoBatteria(13, 15), isNull);
      final AvvisoBatteria? b = avvisoBatteria(5, 15);
      expect(b!.soglia, 5);
      expect(b.salvaSubito, isTrue);
      expect(avvisoBatteria(4, 5), isNull);
      expect(avvisoBatteria(null, 101), isNull);
      // Se si parte gia' scarichi, si dice subito la cosa piu' seria.
      expect(avvisoBatteria(3, 101)!.soglia, 5);
    });
  });
}
