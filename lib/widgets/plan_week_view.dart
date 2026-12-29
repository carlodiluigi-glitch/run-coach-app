import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/tokens.dart';
import '../models/running_activity.dart';
import '../models/training_plan.dart';
import '../utils/formatters.dart';
import 'workout_blocks.dart';
import '../l10n/lingua.dart';

/// Il colore di una fase del piano, per la barra delle settimane.
Color phaseColor(PlanPhase phase) {
  switch (phase) {
    case PlanPhase.base:
      return WorkoutColors.easy;
    case PlanPhase.build:
      return WorkoutColors.steady;
    case PlanPhase.peak:
      return WorkoutColors.work;
    case PlanPhase.taper:
      return WorkoutColors.long;
    case PlanPhase.recovery:
      return WorkoutColors.recovery;
  }
}

/// Tutte le settimane del piano in una riga: un segmento per settimana, del
/// colore della sua fase. Quelle passate piene, quella mostrata segnata,
/// quelle da venire chiare. Si vede in un colpo dove si e' del percorso.
class PlanPhaseBar extends StatelessWidget {
  const PlanPhaseBar({
    super.key,
    required this.plan,
    required this.current,
    required this.shown,
    this.onTapWeek,
  });

  final TrainingPlan plan;

  /// La settimana di oggi.
  final int current;

  /// La settimana che si sta guardando.
  final int shown;

  final ValueChanged<int>? onTapWeek;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: 30,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (int i = 0; i < plan.weeks.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 3),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTapWeek == null
                        ? null
                        : () => onTapWeek!(plan.weeks[i].number),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        height: plan.weeks[i].number == shown ? 18 : 10,
                        decoration: BoxDecoration(
                          color: plan.weeks[i].number <= current
                              ? phaseColor(plan.weeks[i].phase)
                              : phaseColor(plan.weeks[i].phase)
                                  .withValues(alpha: 0.32),
                          borderRadius: BorderRadius.circular(3),
                          border: plan.weeks[i].number == shown
                              ? Border.all(color: p.ink, width: 1.5)
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: <Widget>[
            for (final PlanPhase f in _fasiPresenti())
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: phaseColor(f),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    f.label,
                    style: AppText.caption.copyWith(
                      fontSize: 11,
                      color: p.inkSoft,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  List<PlanPhase> _fasiPresenti() {
    final List<PlanPhase> out = <PlanPhase>[];
    for (final PlanWeek w in plan.weeks) {
      if (!out.contains(w.phase)) out.add(w.phase);
    }
    return out;
  }
}

/// I chilometri della settimana: fatti su previsti, giorno per giorno.
///
/// Scheda scura come la seduta di oggi: e' il "quanto manca" della
/// settimana. Ogni giorno ha una barretta: il contorno e' quanto era in
/// programma, il pieno quanto si e' corso davvero.
class WeekVolumeCard extends StatelessWidget {
  const WeekVolumeCard({
    super.key,
    required this.week,
    required this.activities,
  });

  final PlanWeek week;
  final List<RunningActivity> activities;

  static const List<String> _iniziali = <String>[
    'L', 'M', 'M', 'G', 'V', 'S', 'D',
  ];

  @override
  Widget build(BuildContext context) {
    final DateTime inizio = DateTime(
      week.startDate.year,
      week.startDate.month,
      week.startDate.day,
    );
    final List<double> fatti = List<double>.filled(7, 0);
    final List<double> previsti = List<double>.filled(7, 0);

    for (final RunningActivity a in activities) {
      final DateTime g = DateTime(
        a.startTime.year,
        a.startTime.month,
        a.startTime.day,
      );
      final int d = (g.difference(inizio).inHours / 24).round();
      if (d >= 0 && d < 7) fatti[d] += a.distanceMeters / 1000.0;
    }
    for (final PlannedSession s in week.sessions) {
      final DateTime g = DateTime(s.date.year, s.date.month, s.date.day);
      final int d = (g.difference(inizio).inHours / 24).round();
      if (d < 0 || d >= 7) continue;
      final double? m = s.distanceMeters ?? s.workout?.estimatedMeters;
      if (m != null) previsti[d] += m / 1000.0;
    }

    final double totFatti = fatti.fold(0.0, (double a, double b) => a + b);
    // Le sedute a passi spesso non hanno una distanza scritta: si conta la
    // stima dei loro passi, cosi' totale e barrette dicono la stessa cosa.
    final double totPrevisti = math.max(
      week.plannedKm,
      previsti.fold(0.0, (double a, double b) => a + b),
    );
    final double massimo = math.max(
      1.0,
      <double>[...fatti, ...previsti].reduce(math.max),
    );
    final DateTime oggi = DateTime.now();
    final int indiceOggi = (DateTime(oggi.year, oggi.month, oggi.day)
                .difference(inizio)
                .inHours /
            24)
        .round();
    final double quota =
        totPrevisti <= 0 ? 0 : (totFatti / totPrevisti).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: WorkoutColors.card,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            tr('VOLUME DELLA SETTIMANA'),
            style: AppText.label.copyWith(color: WorkoutColors.cardInkFaint),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                formatDistance(totFatti * 1000, decimals: 0),
                style: AppText.number(48, color: WorkoutColors.work),
              ),
              const SizedBox(width: 6),
              Text(
                '/ ${formatDistanceWithUnit(totPrevisti * 1000, decimals: 0)}',
                style: AppText.number(24, color: WorkoutColors.cardInkSoft),
              ),
              const Spacer(),
              Text(
                '${(quota * 100).round()}%',
                style: AppText.number(22, color: WorkoutColors.cardInk),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: quota,
              minHeight: 5,
              backgroundColor: WorkoutColors.recovery,
              color: WorkoutColors.work,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (int d = 0; d < 7; d++) ...<Widget>[
                if (d > 0) const SizedBox(width: 8),
                Expanded(
                  child: _Giorno(
                    previsto: previsti[d] / massimo,
                    fatto: fatti[d] / massimo,
                    iniziale: _iniziali[d],
                    oggi: d == indiceOggi,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Giorno extends StatelessWidget {
  const _Giorno({
    required this.previsto,
    required this.fatto,
    required this.iniziale,
    required this.oggi,
  });

  final double previsto;
  final double fatto;
  final String iniziale;
  final bool oggi;

  @override
  Widget build(BuildContext context) {
    const double alto = 44;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          height: alto,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: <Widget>[
              if (previsto > 0)
                Container(
                  height: math.max(4.0, alto * previsto),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: WorkoutColors.cardInkFaint,
                      width: 1,
                    ),
                  ),
                ),
              if (fatto > 0)
                Container(
                  height: math.max(4.0, alto * fatto),
                  decoration: BoxDecoration(
                    color: WorkoutColors.work,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              if (previsto <= 0 && fatto <= 0)
                Container(
                  height: 3,
                  decoration: BoxDecoration(
                    color: WorkoutColors.recovery,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Text(
          iniziale,
          style: TextStyle(
            fontSize: 11,
            fontWeight: oggi ? FontWeight.w800 : FontWeight.w500,
            color: oggi ? WorkoutColors.work : WorkoutColors.cardInkFaint,
          ),
        ),
      ],
    );
  }
}
