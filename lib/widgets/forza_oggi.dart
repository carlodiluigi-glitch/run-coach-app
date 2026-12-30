import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/routes.dart';
import '../app/tokens.dart';
import '../models/forza.dart';
import '../models/training_plan.dart';
import '../providers/forza_provider.dart';
import '../providers/plan_provider.dart';
import '../utils/formatters.dart';
import 'corridore.dart';
import 'workout_blocks.dart';
import '../l10n/lingua.dart';

/// La forza di oggi nella scheda Oggi: compare solo se il piano la mette
/// oggi. Viola, con il corridore che fa il primo esercizio.
class ForzaOggiCard extends StatelessWidget {
  const ForzaOggiCard({super.key});

  @override
  Widget build(BuildContext context) {
    final ForzaProvider forza = context.watch<ForzaProvider>();
    final PlanProvider plans = context.watch<PlanProvider>();
    final DateTime oggi = DateTime.now();
    final SlotForza? slot = forza.slotIl(plans.plan, oggi, pausa: plans.pausa);
    if (slot == null) return const SizedBox.shrink();
    final SedutaForza seduta = forza.sedutaPer(slot);
    final bool fatta = forza.fattaIl(oggi) != null;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: WorkoutColors.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: () => Navigator.of(context)
              .pushNamed(AppRoutes.forza, arguments: seduta),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 84,
                  height: 76,
                  child: CorridoreAnimato(
                    esercizio: seduta.blocchi.first.esercizio,
                    fantasma: false,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        slot.dopoUnaCorsa
                            ? tr('DOPO LA CORSA · FORZA')
                            : tr('OGGI · FORZA PER CORRERE'),
                        style: AppText.label
                            .copyWith(color: forzaViola, letterSpacing: 1.2),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        tr('{nome} · {minuti} min', <String, Object?>{'nome': seduta.tipo.nome, 'minuti': seduta.minuti}),
                        style: AppText.title
                            .copyWith(color: WorkoutColors.cardInk, fontSize: 18),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        fatta
                            ? tr('Fatta. Il piano la conta.')
                            : tr('{seduta} esercizi a corpo libero, guidati dalla voce.', <String, Object?>{'seduta': seduta.blocchi.length}),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption
                            .copyWith(color: WorkoutColors.cardInkFaint),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: forzaViola,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    fatta ? Icons.check_rounded : Icons.play_arrow_rounded,
                    color: WorkoutColors.card,
                    size: 26,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Alla fine di un piano verso una gara: passi al mantenimento?
///
/// Compare nell'ultima settimana del piano e nelle due dopo. Un piano di
/// mantenimento o senza gara non la mostra.
class MantenimentoCard extends StatelessWidget {
  const MantenimentoCard({super.key});

  /// Pubblica per i test: se mostrare la scheda per questo piano, oggi.
  static bool daMostrare(TrainingPlan? plan, DateTime oggi) {
    if (plan == null || plan.weeks.isEmpty) return false;
    final RaceGoal g = plan.config.goal;
    if (g == RaceGoal.fitness || g == RaceGoal.maintenance) return false;
    final DateTime fine = plan.weeks.last.endDate;
    final DateTime o = DateTime(oggi.year, oggi.month, oggi.day);
    final int giorni =
        DateTime(fine.year, fine.month, fine.day).difference(o).inHours ~/ 24;
    return giorni <= 6 && giorni >= -14;
  }

  @override
  Widget build(BuildContext context) {
    final PlanProvider plans = context.watch<PlanProvider>();
    final TrainingPlan? plan = plans.plan;
    if (!daMostrare(plan, DateTime.now())) return const SizedBox.shrink();
    final AppPalette p = AppPalette.of(context);
    final bool finito = plan!.weeks.last.endDate.isBefore(DateTime.now());

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: () => Navigator.of(context)
              .pushNamed(AppRoutes.planSetup, arguments: RaceGoal.maintenance),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(
              children: <Widget>[
                Icon(Icons.wb_sunny_rounded, color: p.orange, size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        tr('Passi al mantenimento?'),
                        style: AppText.title.copyWith(color: p.ink, fontSize: 17),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        finito
                            ? tr('Il piano è finito. Se hai altre gare, il mantenimento tiene la forma con '
                                  'meno km.')
                            : tr('Il piano finisce il {formatDateShort}. Dopo, per le gare che restano: '
                                  'meno km, stessa intensità.', <String, Object?>{'formatDateShort': formatDateShort(plan.weeks.last.endDate)}),
                        style: AppText.caption.copyWith(color: p.inkFaint),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: p.inkFaint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
