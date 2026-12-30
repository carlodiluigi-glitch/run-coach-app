import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/routes.dart';
import '../app/tokens.dart';
import '../l10n/lingua.dart';
import '../models/training_plan.dart';
import '../models/weekly_availability.dart';
import '../models/workout.dart';
import '../models/workout_step.dart';
import '../providers/plan_provider.dart';
import '../utils/formatters.dart';
import '../utils/units.dart';
import '../widgets/workout_blocks.dart';

/// Una seduta del piano, per intero: com'e' fatta, passo per passo.
///
/// Si apre toccando la seduta di oggi o un giorno della settimana. In cima
/// la forma della seduta (i blocchi), sotto i passi, con le ripetizioni
/// raccolte in un riquadro "ripeti N volte": e' cosi' che la si legge prima di
/// uscire, ed e' cosi' che la voce la dira' durante la corsa.
class SessionScreen extends StatelessWidget {
  const SessionScreen({super.key, required this.session});

  final PlannedSession session;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final PlanProvider plans = context.watch<PlanProvider>();
    final Workout? w = session.workout;
    final PlanWeek? settimana = plans.weekFor(session.date);
    final int? totale = plans.plan?.weeks.length;
    final Color colore = WorkoutColors.forKind(session.kind);

    final double? metri = session.distanceMeters ?? w?.estimatedMeters;
    final int? secondi = session.durationSeconds ?? w?.estimatedSeconds;
    final double? passoLavoro = _passoDelLavoro(w);

    final String giorno = WeeklyAvailability.dayName(session.date.weekday);
    final String data = Lingua.inglese
        ? '$giorno, ${nomeMese(session.date.month)} ${session.date.day}'
        : '$giorno ${session.date.day} ${nomeMese(session.date.month)}';
    final String quando = data +
        (settimana == null
            ? ''
            : totale == null
                ? tr(' · settimana {n}', <String, Object?>{'n': settimana.number})
                : tr(' · settimana {n} di {totale}', <String, Object?>{
                    'n': settimana.number,
                    'totale': totale,
                  }));

    return Scaffold(
      appBar: AppBar(
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.screenSide),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: colore,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  session.kind.label.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                    color: WorkoutColors.card,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenSide,
            0,
            AppSpacing.screenSide,
            24,
          ),
          children: <Widget>[
            Text(
              session.title,
              style: AppText.number(56, color: p.ink).copyWith(
                fontWeight: FontWeight.w700,
                height: 0.95,
              ),
            ),
            const SizedBox(height: 6),
            Text(quando, style: AppText.body.copyWith(color: p.inkSoft)),
            const SizedBox(height: 16),

            // ------------------------------------------------- tre numeri
            Row(
              children: <Widget>[
                Expanded(
                  child: _Numero(
                    etichetta: tr('DISTANZA'),
                    valore: metri == null ? '--' : formatDistance(metri, decimals: 1),
                    unita: metri == null ? null : activeUnits.distanceUnit,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Numero(
                    etichetta: tr('DURATA'),
                    valore: secondi == null ? '--' : '${(secondi / 60).round()}',
                    unita: secondi == null ? null : 'min',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Numero(
                    etichetta: tr('PASSO'),
                    valore: passoLavoro == null ? '--' : formatPace(passoLavoro),
                    unita: passoLavoro == null ? null : activeUnits.paceUnit,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // ------------------------------------------- la forma della seduta
            Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              decoration: BoxDecoration(
                color: WorkoutColors.card,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (w != null && !w.isEmpty)
                    WorkoutBlocksBar(workout: w, kind: session.kind, height: 72)
                  else
                    SessionBlockBar(kind: session.kind, height: 72),
                  const SizedBox(height: 8),
                  if (secondi != null)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        _asse('0'),
                        _asse('${(secondi / 120).round()} min'),
                        _asse('${(secondi / 60).round()} min'),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ----------------------------------------------------- i passi
            if (w == null || w.isEmpty)
              _Passo(
                colore: colore,
                nome: session.title,
                nota: session.detail,
              )
            else
              for (final WorkoutBlock b in w.blocks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: b.isRepeated
                      ? _Ripetizione(blocco: b, kind: session.kind)
                      : Column(
                          children: <Widget>[
                            for (final WorkoutStep s in b.steps)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _Passo.daStep(s, session.kind),
                              ),
                          ],
                        ),
                ),

            if (session.detail.isNotEmpty && w != null) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                session.detail,
                style: AppText.caption.copyWith(color: p.inkSoft),
              ),
            ],

            if (session.kind != SessionKind.race) ...<Widget>[
              const SizedBox(height: 18),
              SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pushNamed(
                    AppRoutes.run,
                    arguments: w,
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: WorkoutColors.card,
                    foregroundColor: WorkoutColors.work,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  child: Text(tr("INIZIA L'ALLENAMENTO")),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _asse(String t) => Text(
        t,
        style: AppText.caption.copyWith(
          fontSize: 11,
          color: WorkoutColors.cardInkFaint,
        ),
      );

  /// Il passo del lavoro: delle ripetute se ci sono, se no del tratto di
  /// corsa principale. E' il numero da avere in testa uscendo.
  static double? _passoDelLavoro(Workout? w) {
    if (w == null) return null;
    double? migliore;
    int peso = 0;
    for (final ResolvedStep r in w.expand()) {
      final double? c = r.step.paceTarget?.centerSecPerKm;
      if (c == null) continue;
      final int p = r.step.type == StepType.interval
          ? 3
          : r.step.type == StepType.run
              ? 2
              : 1;
      if (p > peso) {
        peso = p;
        migliore = c;
      }
    }
    return migliore;
  }
}

class _Numero extends StatelessWidget {
  const _Numero({required this.etichetta, required this.valore, this.unita});

  final String etichetta;
  final String valore;
  final String? unita;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(etichetta, style: AppText.label.copyWith(color: p.inkSoft)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Text(valore, style: AppText.number(28, color: p.ink)),
                if (unita != null) ...<Widget>[
                  const SizedBox(width: 3),
                  Text(
                    unita!,
                    style: AppText.caption.copyWith(color: p.inkSoft),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Un passo della seduta: il suo colore, cosa fare, a che passo.
class _Passo extends StatelessWidget {
  const _Passo({
    required this.colore,
    required this.nome,
    required this.nota,
    this.passo,
    this.interno = false,
  });

  factory _Passo.daStep(WorkoutStep s, SessionKind kind, {bool interno = false}) {
    final double? c = s.paceTarget?.centerSecPerKm;
    String nota = s.goalLabel;
    if (s.type == StepType.interval && s.isDistanceBased && c != null) {
      nota = tr('{goalLabel}, da chiudere in {formatDurationShort}', <String, Object?>{'goalLabel': s.goalLabel, 'formatDurationShort': formatDurationShort(s.estimatedSeconds)});
    } else if (s.type == StepType.recovery) {
      nota = tr('{goalLabel} di corsa lenta o al passo', <String, Object?>{'goalLabel': s.goalLabel});
    }
    return _Passo(
      colore: WorkoutColors.forStep(s.type, kind: kind),
      nome: s.type.label,
      nota: nota,
      passo: c,
      interno: interno,
    );
  }

  final Color colore;
  final String nome;
  final String nota;
  final double? passo;
  final bool interno;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(interno ? 14 : 18),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              width: 10,
              decoration: BoxDecoration(
                color: colore,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    nome,
                    style: AppText.body.copyWith(
                      color: p.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(nota, style: AppText.caption.copyWith(color: p.inkSoft)),
                ],
              ),
            ),
            if (passo != null)
              Center(
                child: Text(
                  formatPaceWithUnit(passo),
                  style: AppText.number(18, color: p.ink),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Un gruppo ripetuto: "RIPETI 3 VOLTE", con i suoi passi dentro.
class _Ripetizione extends StatelessWidget {
  const _Ripetizione({required this.blocco, required this.kind});

  final WorkoutBlock blocco;
  final SessionKind kind;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 2, 6, 8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    tr('RIPETI {repeat} VOLTE', <String, Object?>{'repeat': blocco.repeat}),
                    style: AppText.label.copyWith(
                      color: p.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '× ${blocco.repeat}',
                  style: AppText.number(20, color: p.ink),
                ),
              ],
            ),
          ),
          for (int i = 0; i < blocco.steps.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 6),
            _Passo.daStep(blocco.steps[i], kind, interno: true),
          ],
        ],
      ),
    );
  }
}
