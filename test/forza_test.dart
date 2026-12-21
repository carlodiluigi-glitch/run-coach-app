import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/data/esercizi_forza.dart';
import 'package:run_coach_app/models/forza.dart';
import 'package:run_coach_app/models/training_plan.dart';
import 'package:run_coach_app/screens/forza_guidata_screen.dart';
import 'package:run_coach_app/services/forza_service.dart';
import 'package:run_coach_app/services/forza_store.dart';
import 'package:run_coach_app/services/plan_service.dart';
import 'package:run_coach_app/widgets/corridore.dart';
import 'package:run_coach_app/widgets/forza_oggi.dart';

/// Il potenziamento: la libreria, le sedute, il loro posto nel piano.
void main() {
  const ForzaService forza = ForzaService();
  const PlanService planService = PlanService();
  final DateTime monday = DateTime(2026, 12, 28);

  PlanConfig config({
    RaceGoal goal = RaceGoal.tenK,
    int weeks = 24,
    int daysPerWeek = 4,
    double startWeeklyKm = 35,
    List<RaceEvent>? races,
  }) =>
      PlanConfig(
        id: 'forza',
        goal: goal,
        startDate: monday,
        weeks: weeks,
        daysPerWeek: daysPerWeek,
        startWeeklyKm: startWeeklyKm,
        vdot: 50,
        races: races,
      );

  int giorno(DateTime inizio, DateTime t) =>
      (DateTime(t.year, t.month, t.day).difference(inizio).inHours / 24)
          .round();

  group('la libreria', () {
    test('31 esercizi, nomi unici, tutte le famiglie', () {
      expect(eserciziForza.length, 31);
      final Set<String> ids = eserciziForza.map((Esercizio e) => e.id).toSet();
      expect(ids.length, eserciziForza.length);
      for (final Famiglia f in Famiglia.values) {
        expect(eserciziForza.any((Esercizio e) => e.famiglia == f), isTrue,
            reason: f.nome);
      }
    });

    test('ogni posa ha i punti del corpo, e il lavoro e\' sul corpo', () {
      for (final Esercizio e in eserciziForza) {
        for (final Posa p in <Posa>[e.a, e.b]) {
          for (final String k in <String>['testa', 'spalla', 'mano', 'anca', 'caviglia']) {
            expect(p[k], isNotNull, reason: '${e.id}: manca $k');
          }
          final Map<String, Offset> c = completaPosa(p.punti);
          for (final (String a, String b) in e.lavoro) {
            expect(c.containsKey(a) && c.containsKey(b), isTrue,
                reason: '${e.id}: $a-$b');
          }
          for (final Offset o in p.punti.values) {
            expect(o.dx >= 0 && o.dx <= 180, isTrue, reason: e.id);
            expect(o.dy >= -6 && o.dy <= 156, isTrue, reason: e.id);
          }
        }
        expect(e.come.isNotEmpty && e.cosa.isNotEmpty, isTrue, reason: e.id);
        expect(e.livello, inInclusiveRange(1, 3));
      }
    });

    test('le schede usano tutta la libreria, e solo quella', () {
      final Set<String> usati = <String>{};
      for (final List<List<String>> livelli in ForzaService.schede.values) {
        expect(livelli.length, 3);
        for (final List<String> l in livelli) {
          expect(l.length, 5);
          usati.addAll(l);
        }
      }
      final Set<String> ids = eserciziForza.map((Esercizio e) => e.id).toSet();
      expect(usati.difference(ids), isEmpty);
      expect(ids.difference(usati), isEmpty);
    });

    test('la dose si legge', () {
      expect(ForzaService.esercizio('ponte').dose, '3 × 12');
      expect(ForzaService.esercizio('plank').dose, '3 × 40 s');
      expect(ForzaService.esercizio('affondi_indietro').dose, '3 × 8 per gamba');
      expect(ForzaService.esercizio('plank_laterale').dose, '3 × 25 s per lato');
    });
  });

  group('le sedute', () {
    test('intera fra 15 e 25 minuti, corta fra 8 e 15', () {
      for (final TipoForza t in TipoForza.values) {
        for (int l = 1; l <= 3; l++) {
          final SedutaForza piena = forza.seduta(t, l);
          final SedutaForza corta = forza.seduta(t, l, corta: true);
          expect(piena.minuti, inInclusiveRange(15, 25), reason: '$t $l');
          expect(corta.minuti, inInclusiveRange(8, 15), reason: '$t $l corta');
          expect(piena.blocchi.length, 5);
          expect(corta.blocchi.length, 4);
        }
      }
    });

    test('la seduta guidata ha un passo di lavoro per serie e per lato', () {
      final SedutaForza s = forza.seduta(TipoForza.forza, 1);
      final List<(String, int)> passi = passiDellaSeduta(s);
      expect(passi.first.$1, 'riscaldamento');
      int attesi = 0;
      for (final BloccoForza b in s.blocchi) {
        attesi += b.serie * (b.esercizio.perLato ? 2 : 1);
      }
      expect(passi.where(((String, int) p) => p.$1 == 'lavoro').length, attesi);
      expect(passi.where(((String, int) p) => p.$1 == 'presenta').length,
          s.blocchi.length);
    });

    test('i salti veloci si contano di cinque in cinque', () {
      final Esercizio pogo = ForzaService.esercizio('pogo');
      final Esercizio ponte = ForzaService.esercizio('ponte');
      expect(siDiceIlNumero(pogo, 3), isFalse);
      expect(siDiceIlNumero(pogo, 10), isTrue);
      expect(siDiceIlNumero(ponte, 3), isTrue);
    });

    test('il movimento va, tiene, torna', () {
      expect(faseRipetizione(0), 0);
      expect(faseRipetizione(0.38), closeTo(1, 1e-9));
      expect(faseRipetizione(0.5), 1);
      expect(faseRipetizione(0.95), 0);
      expect(faseRipetizione(0.2), inExclusiveRange(0, 1));
      final Esercizio e = ForzaService.esercizio('ponte');
      final Posa meta = e.a.verso(e.b, 0.5);
      expect(meta['anca']!.dy, closeTo((e.a['anca']!.dy + e.b['anca']!.dy) / 2, 1e-9));
    });
  });

  group('la forza nel piano', () {
    test('mai il giorno prima di qualità, lungo e gara, mai insieme al lungo', () {
      final DateTime gara = DateTime(2027, 6, 12);
      final TrainingPlan plan = planService.generate(config(
        races: <RaceEvent>[
          RaceEvent(id: 'g', name: 'Gara', date: gara, meters: 10000, isGoal: true),
          RaceEvent(id: 'p', name: 'Paese', date: DateTime(2027, 4, 17), meters: 8000),
        ],
      ))!;
      int totale = 0;
      for (final PlanWeek w in plan.weeks) {
        final DateTime inizio =
            DateTime(w.startDate.year, w.startDate.month, w.startDate.day);
        final List<SlotForza> slots = forza.slotsFor(
          plan,
          w,
          scarico: planService.isDownWeek(w.number - 1, w.phase),
        );
        totale += slots.length;
        final List<PlannedSession> duri = <PlannedSession>[
          for (final PlanWeek x in plan.weeks)
            for (final PlannedSession s in x.sessions)
              if (s.kind != SessionKind.easy) s,
        ];
        for (final SlotForza f in slots) {
          for (final PlannedSession d in duri) {
            final int dist = giorno(
                DateTime(f.data.year, f.data.month, f.data.day), d.date);
            expect(dist == 1, isFalse,
                reason: 'forza ${f.data} il giorno prima di ${d.date}');
            if (d.kind == SessionKind.long || d.kind == SessionKind.race) {
              expect(dist == 0, isFalse,
                  reason: 'forza ${f.data} insieme a ${d.kind}');
            }
          }
          for (final RaceEvent r in plan.config.races) {
            final int prima = giorno(
                DateTime(f.data.year, f.data.month, f.data.day), r.date);
            expect(prima >= 0 && prima <= 5, isFalse,
                reason: 'forza ${f.data} a $prima giorni dalla gara');
          }
        }
        for (int i = 1; i < slots.length; i++) {
          expect(giorno(inizio, slots[i].data) - giorno(inizio, slots[i - 1].data),
              greaterThanOrEqualTo(2));
        }
        if (w.phase == PlanPhase.taper) expect(slots.length, lessThanOrEqualTo(1));
        expect(slots.length, lessThanOrEqualTo(2));
      }
      // Tutte le settimane, per tutta la preparazione: in media almeno una e
      // mezza a settimana.
      expect(totale, greaterThanOrEqualTo((plan.weeks.length * 1.3).floor()));
    });

    test('costruzione: forza e stabilita\', livello 1 poi 2', () {
      final TrainingPlan plan = planService.generate(config())!;
      final PlanWeek prima = plan.weeks.first;
      final List<SlotForza> s = forza.slotsFor(plan, prima);
      expect(prima.phase, PlanPhase.base);
      expect(s.map((SlotForza x) => x.tipo).toSet(),
          <TipoForza>{TipoForza.forza, TipoForza.stabilita});
      expect(s.every((SlotForza x) => x.livello == 1), isTrue);
      final PlanWeek sviluppo =
          plan.weeks.firstWhere((PlanWeek w) => w.phase == PlanPhase.build);
      expect(forza.livelloPer(plan, sviluppo), 2);
      expect(forza.livelloPer(plan, sviluppo, scelto: 3), 3);
    });
  });

  group('il mantenimento', () {
    test('volume piatto, una qualità a settimana, si chiama mantenimento', () {
      final TrainingPlan plan = planService.generate(config(
        goal: RaceGoal.maintenance,
        weeks: 8,
        startWeeklyKm: 30,
      ))!;
      expect(plan.weeks.length, 8);
      for (final PlanWeek w in plan.weeks) {
        expect(w.phase, PlanPhase.build);
        expect(w.phase.labelFor(RaceGoal.maintenance), 'Mantenimento');
        expect(w.qualityCount, lessThanOrEqualTo(1), reason: 'sett. ${w.number}');
      }
      expect(plan.weeks.first.targetKm, closeTo(30, 0.5));
      expect(plan.weeks[3].targetKm, closeTo(24, 0.5));
      expect(plan.weeks[5].targetKm, closeTo(30, 0.5));
    });

    test('da 4 a 12 settimane, senza distanza', () {
      expect(RaceGoal.maintenance.minWeeks, 4);
      expect(RaceGoal.maintenance.maxWeeks, 12);
      expect(RaceGoal.maintenance.meters, isNull);
      expect(RaceGoalInfo.fromStorage('maintenance'), RaceGoal.maintenance);
      expect(PlanPhase.build.labelFor(RaceGoal.tenK), 'Sviluppo');
    });

    test('la proposta compare a fine piano verso una gara', () {
      final TrainingPlan plan = planService.generate(config(weeks: 10))!;
      final DateTime fine = plan.weeks.last.endDate;
      expect(MantenimentoCard.daMostrare(plan, fine.subtract(const Duration(days: 3))), isTrue);
      expect(MantenimentoCard.daMostrare(plan, fine.add(const Duration(days: 10))), isTrue);
      expect(MantenimentoCard.daMostrare(plan, plan.weeks.first.startDate), isFalse);
      final TrainingPlan m = planService.generate(
          config(goal: RaceGoal.maintenance, weeks: 8))!;
      expect(MantenimentoCard.daMostrare(m, m.weeks.last.endDate), isFalse);
    });
  });

  group('l\'archivio', () {
    test('preferenze e sedute fatte tornano uguali', () {
      final ForzaDati d = ForzaDati(
        attiva: false,
        livello: 2,
        fatte: <ForzaFatta>[
          ForzaFatta(
            data: DateTime(2027, 1, 4, 18, 30),
            tipo: TipoForza.molla,
            livello: 2,
            secondi: 1210,
            fatica: 6,
          ),
        ],
      );
      final ForzaDati back = ForzaDati.fromJson(d.toJson());
      expect(back.attiva, isFalse);
      expect(back.livello, 2);
      expect(back.fatte.single.tipo, TipoForza.molla);
      expect(back.fatte.single.secondi, 1210);
      expect(back.fatte.single.fatica, 6);
      expect(ForzaDati.fromJson(<String, dynamic>{}).attiva, isTrue);
      expect(back.copyWith(livelloAutomatico: true).livello, isNull);
    });
  });

  group('il corridore', () {
    for (final Esercizio e in eserciziForza) {
      testWidgets('si disegna: ${e.id}', (WidgetTester tester) async {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 180,
                height: 162,
                child: CustomPaint(
                  painter: CorridorePainter(esercizio: e, fase: 0.5),
                ),
              ),
            ),
          ),
        ));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
