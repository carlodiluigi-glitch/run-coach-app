import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/routes.dart';
import '../app/tokens.dart';
import '../models/estimate.dart';
import '../models/forza.dart';
import '../models/running_activity.dart';
import '../models/training_plan.dart';
import '../models/weekly_availability.dart';
import '../providers/activity_provider.dart';
import '../providers/forza_provider.dart';
import '../providers/plan_provider.dart';
import '../services/forza_service.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/corridore.dart';
import '../widgets/empty_state.dart';
import '../widgets/fumetto.dart';
import '../widgets/inset_list.dart';
import '../widgets/metric_display.dart';
import '../widgets/pausa_piano.dart';
import '../widgets/plan_week_view.dart';
import '../widgets/workout_blocks.dart';
import 'plan_setup_screen.dart' show metodoAvviso;
import '../l10n/lingua.dart';

/// Il piano di allenamento: settimana per settimana, seduta per seduta.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  /// Settimana mostrata. `null` = quella di oggi.
  int? _shownWeek;

  /// L'elenco di tutte le settimane e' aperto.
  bool _tutte = false;

  @override
  Widget build(BuildContext context) {
    final PlanProvider plans = context.watch<PlanProvider>();
    final AppPalette p = AppPalette.of(context);
    final TrainingPlan? plan = plans.plan;

    if (plan == null || plan.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Piano'))),
        body: EmptyState(
          icon: Icons.calendar_month_outlined,
          title: tr('Nessun piano attivo'),
          message: tr('Un piano ti dice cosa fare ogni giorno, con i passi calcolati sulla tua '
                       'forma di adesso.'),
          actionLabel: tr('Crea un piano'),
          onAction: () => Navigator.of(context).pushNamed(AppRoutes.planSetup),
        ),
      );
    }

    final DateTime today = DateTime.now();
    final int currentNumber = plan.currentWeekNumber(today) ?? 1;
    final int shown = (_shownWeek ?? currentNumber)
        .clamp(1, plan.weeks.length);
    final PlanWeek week = plan.weeks[shown - 1];

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: <Widget>[
          // La prima volta un fumetto indica quest'icona: da soli non la
          // trova quasi nessuno.
          FumettoAllApertura(
            fumetto: Fumetti.piano,
            builder: (BuildContext _, GlobalKey bersaglio) => IconButton(
              key: bersaglio,
              tooltip: tr('Parla col coach'),
              icon: Icon(Icons.forum_outlined, color: p.blue),
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.coach),
            ),
          ),
          IconButton(
            tooltip: tr('Aggiungi una gara'),
            icon: Icon(Icons.flag_outlined, color: p.blue),
            onPressed: () => _addRace(context, plans),
          ),
          IconButton(
            tooltip: tr('Elimina il piano'),
            icon: Icon(Icons.delete_outline, color: p.red),
            onPressed: () => _confirmDelete(context, plans),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenSide,
            0,
            AppSpacing.screenSide,
            32,
          ),
          children: <Widget>[
            // IL TUO PIANO
            //
            // L'obiettivo come riga piccola, il numero della settimana in
            // grande: e' quello che si viene a cercare qui. Sotto, tutte le
            // settimane in una riga colorata per fase.
            Text(
              plan.config.method == PlanMethod.classic
                  ? tr('IL TUO PIANO · {obiettivo}', <String, Object?>{
                      'obiettivo': plan.config.goal.label.toUpperCase(),
                    })
                  : tr('IL TUO PIANO · {obiettivo} · METODO {metodo}',
                      <String, Object?>{
                        'obiettivo': plan.config.goal.label.toUpperCase(),
                        'metodo': plan.config.method.label.toUpperCase(),
                      }),
              style: AppText.label.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 2),
            Text(
              tr('SETTIMANA {currentNumber}', <String, Object?>{'currentNumber': currentNumber}),
              style: AppText.number(52, color: p.ink).copyWith(
                fontWeight: FontWeight.w700,
                height: 1.0,
              ),
            ),
            Text(
              tr('di {plan}  ·  {daysPerWeek} giorni a settimana  ·  {plan2}', <String, Object?>{'plan': plan.weeks.length, 'daysPerWeek': plan.config.daysPerWeek, 'plan2': plan.weeks[(currentNumber - 1).clamp(0, plan.weeks.length - 1)].phase.labelFor(plan.config.goal)}),
              style: AppText.caption.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 12),
            PlanPhaseBar(
              plan: plan,
              current: currentNumber,
              shown: shown,
              onTapWeek: (int n) => setState(() => _shownWeek = n),
            ),
            const SizedBox(height: 16),

            _PaceUpdateCard(plan: plan),

            _WeekHeader(
              goal: plan.config.goal,
              week: week,
              isCurrent: week.number == currentNumber,
              total: plan.weeks.length,
              isChanged: plan.config.isWeekChanged(week.number),
              onPrevious: shown > 1
                  ? () => setState(() => _shownWeek = shown - 1)
                  : null,
              onNext: shown < plan.weeks.length
                  ? () => setState(() => _shownWeek = shown + 1)
                  : null,
              onEditDays: () => Navigator.of(context).pushNamed(
                AppRoutes.weekEdit,
                arguments: week.number,
              ),
            ),

            const SizedBox(height: 14),
            WeekVolumeCard(
              week: week,
              activities: context.watch<ActivityProvider>().activities,
            ),
            const SizedBox(height: 14),
            // LA SETTIMANA, GIORNO PER GIORNO
            //
            // Sette righe corte, una per giorno, anche quelli di riposo: si
            // legge la settimana con un'occhiata. Il colore e' quello della
            // seduta, la spunta dice che quel giorno hai corso. Solo la
            // seduta di oggi resta grande, con il pulsante per partire.
            _GiorniSettimana(
              week: week,
              activities: context.watch<ActivityProvider>().activities,
              today: today,
              forza: context
                  .watch<ForzaProvider>()
                  .slotsFor(plan, week, pausa: plans.pausa),
              forzaFatta: (DateTime d) =>
                  context.read<ForzaProvider>().fattaIl(d) != null,
              onForza: (SlotForza s) => Navigator.of(context).pushNamed(
                AppRoutes.forza,
                arguments: context.read<ForzaProvider>().sedutaPer(s),
              ),
              onOpen: (PlannedSession s) => Navigator.of(context).pushNamed(
                AppRoutes.seduta,
                arguments: s,
              ),
              onStart: (PlannedSession s) => s.hasWorkout
                  ? Navigator.of(context).pushNamed(
                      AppRoutes.run,
                      arguments: s.workout,
                    )
                  : Navigator.of(context).pushNamed(AppRoutes.run),
            ),
            const SizedBox(height: 12),

            // Le cose che prima stavano solo nelle icone in alto, dove non le
            // trovava nessuno.
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: _Scorciatoia(
                      icon: Icons.repeat_rounded,
                      color: p.blue,
                      title: tr('Allenamenti'),
                      subtitle: tr('Ripetute e sedute salvate'),
                      onTap: () => Navigator.of(context)
                          .pushNamed(AppRoutes.workoutLibrary),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Scorciatoia(
                      icon: Icons.flag_rounded,
                      color: p.orange,
                      title: tr('Una gara'),
                      subtitle: tr('Mettila in calendario'),
                      onTap: () => _addRace(context, plans),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _Scorciatoia(
              icon: Icons.tune_rounded,
              color: p.accent,
              title: tr('Metodo: {label}', <String, Object?>{'label': plan.config.method.label}),
              subtitle: tr('Classico, Norvegese o 80/20: cambialo qui'),
              onTap: () => _cambiaMetodo(context, plans, plan.config),
            ),
            const SizedBox(height: 10),
            if (!plans.inPausa)
              _Scorciatoia(
                icon: Icons.healing_rounded,
                color: p.red,
                title: tr('Mi sono fermato'),
                subtitle: tr('Malattia o infortunio: il piano aspetta, poi rientri piano'),
                onTap: () => apriPausa(context),
              ),
            const PausaCard(),
            const SizedBox(height: 4),

            if (plan.config.races.isNotEmpty) ...<Widget>[
              SectionTitle(tr('Gare in calendario')),
              InsetList(
                children: <Widget>[
                  for (final RaceEvent race in plan.config.races)
                    AppListRow(
                      title: race.name,
                      subtitle:
                          '${formatDistanceAuto(race.meters)}  ·  ${formatDateShort(race.date)}',
                      showChevron: false,
                      trailing: IconButton(
                        tooltip: tr('Togli'),
                        icon: Icon(Icons.close, size: 18, color: p.inkFaint),
                        onPressed: () => plans.removeRace(race.id),
                      ),
                    ),
                ],
              ),
            ],

            // TUTTO IL PIANO, CHIUSO
            //
            // Dodici o sedici righe bianche in fondo alla pagina si leggevano
            // male e allungavano tutto. Adesso sono chiuse: la barra delle
            // fasi in alto basta per orientarsi, e l'elenco si apre se serve.
            SectionTitle(tr('Tutto il piano')),
            Material(
              color: p.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.card),
                onTap: () => setState(() => _tutte = !_tutte),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          tr('{plan} settimane  ·  {plan2} km in tutto', <String, Object?>{'plan': plan.weeks.length, 'plan2': plan.totalKm.toStringAsFixed(0)}),
                          style: AppText.row.copyWith(color: p.ink),
                        ),
                      ),
                      Text(
                        _tutte ? tr('Chiudi') : tr('Apri'),
                        style: AppText.caption.copyWith(
                          color: p.blue,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Icon(
                        _tutte
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: p.blue,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_tutte) ...<Widget>[
              const SizedBox(height: 8),
              InsetList(
                children: <Widget>[
                  for (final PlanWeek w in plan.weeks)
                    AppListRow(
                      title: tr('Settimana {number}  ·  {labelFor}', <String, Object?>{'number': w.number, 'labelFor': w.phase.labelFor(plan.config.goal)}),
                      subtitle: w.note ??
                          tr('{w} sedute, {qualityCount} di qualità', <String, Object?>{'w': w.sessions.length, 'qualityCount': w.qualityCount}),
                      value: w.plannedKm.toStringAsFixed(0),
                      valueColor:
                          w.number == currentNumber ? p.accent : p.inkSoft,
                      onTap: () => setState(() => _shownWeek = w.number),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 8),
                child: Text(
                  tr('I numeri a destra sono i chilometri della settimana. Totale del piano: '
                      '{plan} km.', <String, Object?>{'plan': plan.totalKm.toStringAsFixed(0)}),
                  style: AppText.caption.copyWith(color: p.inkFaint),
                ),
              ),
            ],

            // Le eccezioni si accumulano senza farsi notare: dopo tre mesi di
            // turni ce ne sono otto, e nessuna si ricorda piu' perche'. Quindi
            // si contano, e c'e' un modo per togliere tutto in un colpo.
            if (plan.config.changedWeekCount > 0)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        plan.config.changedWeekCount == 1
                            ? tr('Una settimana ha giorni cambiati a mano.')
                            : tr('{changedWeekCount} settimane hanno giorni cambiati a mano.', <String, Object?>{'changedWeekCount': plan.config.changedWeekCount}),
                        style: AppText.caption.copyWith(color: p.inkSoft),
                      ),
                    ),
                    TextButton(
                      onPressed: () => plans.resetAllWeeks(),
                      child: Text(
                        tr('Rimetti tutte'),
                        style: AppText.caption.copyWith(
                          color: p.blue,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 16),
            AppCard(
              padding: const EdgeInsets.fromLTRB(14, 13, 15, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(Icons.info_outline, size: 18, color: p.inkFaint),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr("Il piano è un'ipotesi scritta il {formatDateShort}: va corretto in corsa. "
                          'Se una seduta ti trova stanco, spostala o accorciala. Se salta fuori una '
                          'gara, aggiungila con la bandierina qui sopra: il piano alleggerisce prima '
                          'e recupera dopo.', <String, Object?>{'formatDateShort': formatDateShort(plan.config.createdAt)}),
                      style: AppText.caption.copyWith(color: p.inkFaint),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _confirmDelete(
    BuildContext context,
    PlanProvider plans,
  ) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr('Eliminare il piano?')),
        content: Text(
            tr('Le corse che hai già registrato restano: si cancella solo il programma.')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('Annulla')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Elimina')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await plans.clear();
  }

  Future<void> _cambiaMetodo(
    BuildContext context,
    PlanProvider plans,
    PlanConfig config,
  ) async {
    final PlanMethod? scelto = await showModalBottomSheet<PlanMethod>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext ctx) => _FoglioMetodo(config: config),
    );
    if (scelto == null || scelto == config.method) return;
    final bool ok = await plans.cambiaMetodo(scelto);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? tr('Piano rifatto con il metodo {label}.', <String, Object?>{'label': scelto.label})
              : tr('Non sono riuscito a cambiare il metodo.'),
        ),
      ),
    );
    if (ok) setState(() => _shownWeek = null);
  }

  Future<void> _addRace(BuildContext context, PlanProvider plans) async {
    final RaceEvent? race = await showDialog<RaceEvent>(
      context: context,
      builder: (BuildContext ctx) => const _AddRaceDialog(),
    );
    if (race == null) return;
    await plans.addRace(race);
    if (!mounted) return;
    setState(() => _shownWeek = null);
  }
}

/// Intestazione della settimana mostrata, con le frecce per scorrere.
/// "Vali piu' di quando hai creato il piano: aggiorno i ritmi?"
///
/// L'indice del piano e' congelato apposta (vedi PlanProvider.updatePaces).
/// Questa scheda e' il modo di scongelarlo senza che succeda alle spalle
/// dell'atleta: compare solo quando lo scarto e' abbastanza grande da
/// cambiare davvero i passi, e aggiorna solo se glielo si chiede.
class _PaceUpdateCard extends StatelessWidget {
  const _PaceUpdateCard({required this.plan});

  final TrainingPlan plan;

  /// Sotto un punto di indice i passi cambiano di pochi secondi al
  /// chilometro: non vale la pena disturbare.
  static const double sogliaPunti = 1.0;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final Estimate<double>? adesso =
        context.watch<ActivityProvider>().runIndex.index;

    if (adesso == null) return const SizedBox.shrink();

    final double vecchio = plan.config.vdot;
    final double scarto = adesso.value - vecchio;
    if (scarto.abs() < sogliaPunti) return const SizedBox.shrink();

    // Con una stima debole non si riscrive un piano: si aspetta che si
    // consolidi.
    if (adesso.isWeak) return const SizedBox.shrink();

    final bool salito = scarto > 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  salito ? Icons.trending_up : Icons.trending_down,
                  size: 20,
                  color: salito ? p.green : p.orange,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    salito
                        ? tr('Adesso vali {adesso}, il piano è costruito su {vecchio}.', <String, Object?>{'adesso': adesso.value.toStringAsFixed(1), 'vecchio': vecchio.toStringAsFixed(1)})
                        : tr('Il tuo indice è sceso a {adesso}: il piano è costruito su {vecchio}.', <String, Object?>{'adesso': adesso.value.toStringAsFixed(1), 'vecchio': vecchio.toStringAsFixed(1)}),
                    style: AppText.body.copyWith(color: p.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              salito
                  ? tr('Le sedute stanno ancora usando i passi di allora. Aggiornandoli il '
                        'calendario non cambia: stessi giorni, stesse settimane, stessa '
                        'progressione. Cambiano i ritmi e il numero di ripetizioni.')
                  : tr('Puoi allineare i passi a quello che vali adesso. Se lo scarto viene da un '
                        'periodo storto più che da un calo vero, lascia stare: il piano non scende '
                        'da solo.'),
              style: AppText.caption.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton(
                    onPressed: () => _aggiorna(context, adesso.value),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: p.onAccent,
                    ),
                    child: Text(tr('Aggiorna i ritmi')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _aggiorna(BuildContext context, double vdot) async {
    final PlanProvider plans = context.read<PlanProvider>();
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool ok = await plans.updatePaces(vdot);
    messenger.showSnackBar(
      SnackBar(
        content: Text(ok
            ? tr('Ritmi aggiornati su indice {vdot}.', <String, Object?>{'vdot': vdot.toStringAsFixed(1)})
            : plans.errorMessage ?? tr('Aggiornamento non riuscito.')),
      ),
    );
  }
}

class _WeekHeader extends StatelessWidget {
  const _WeekHeader({
    required this.week,
    required this.isCurrent,
    required this.total,
    required this.isChanged,
    required this.onPrevious,
    required this.onNext,
    required this.onEditDays,
    this.goal = RaceGoal.fitness,
  });

  final PlanWeek week;
  final RaceGoal goal;
  final bool isCurrent;
  final int total;

  /// `true` se i giorni di questa settimana sono stati cambiati a mano.
  final bool isChanged;

  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onEditDays;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 14),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              IconButton(
                onPressed: onPrevious,
                icon: const Icon(Icons.chevron_left),
                color: p.inkSoft,
                disabledColor: p.separator,
              ),
              Expanded(
                child: Column(
                  children: <Widget>[
                    Text(
                      isCurrent
                          ? tr('Questa settimana')
                          : tr('Settimana {number} di {total}', <String, Object?>{'number': week.number, 'total': total}),
                      style: AppText.title.copyWith(color: p.ink, fontSize: 17),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tr('{labelFor}  ·  {week} km', <String, Object?>{'labelFor': week.phase.labelFor(goal), 'week': week.plannedKm.toStringAsFixed(0)}),
                      style: AppText.caption.copyWith(color: p.inkFaint),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onNext,
                icon: const Icon(Icons.chevron_right),
                color: p.inkSoft,
                disabledColor: p.separator,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              children: <Widget>[
                Text(
                  week.phase.description,
                  textAlign: TextAlign.center,
                  style: AppText.caption.copyWith(color: p.inkSoft),
                ),
                if (week.note != null) ...<Widget>[
                  const SizedBox(height: 8),
                  StatusPill(
                    text: week.note!,
                    dotColor: p.orange,
                    background: p.surfaceElevated,
                    textColor: p.inkSoft,
                  ),
                ],

                // I TURNI CAMBIANO, IL PIANO DEVE POTER CAMBIARE CON LORO.
                //
                // Il pulsante sta qui, sulla settimana aperta, e non sepolto
                // nelle impostazioni: il momento in cui serve e' quando si
                // guarda la settimana e si vede il lungo nel giorno del
                // doppio turno. Se per cambiarlo bisogna cercarlo, non lo
                // cerca nessuno e la settimana si salta.
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: onEditDays,
                  icon: Icon(
                    isChanged ? Icons.edit : Icons.event_repeat_outlined,
                    size: 17,
                    color: p.blue,
                  ),
                  label: Text(
                    isChanged
                        ? tr('Giorni cambiati - rivedi')
                        : tr('Cambia i giorni di questa settimana'),
                    style: AppText.caption.copyWith(
                      color: p.blue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Una seduta del piano.
///
/// Una riga con il tratto del colore della seduta a sinistra (lo stesso
/// codice dei blocchi), la forma della seduta in piccolo e il pulsante per
/// partire. Quella di oggi e' scura, come sulla Home: si trova subito.
/// Toccandola si apre la seduta per intero, passo per passo.
class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.session,
    required this.isToday,
    required this.onOpen,
    required this.onStart,
  });

  final PlannedSession session;
  final bool isToday;
  final VoidCallback onOpen;
  final VoidCallback onStart;

  /// I nomi dei giorni nella lingua dell'app (LUN, MON...).
  static List<String> get _weekdays => <String>[
        for (int d = 1; d <= 7; d++)
          WeeklyAvailability.dayShort(d).toUpperCase(),
      ];

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final Color tone = WorkoutColors.forKind(session.kind);

    final Color sfondo = isToday ? WorkoutColors.card : p.surface;
    final Color testo = isToday ? WorkoutColors.cardInk : p.ink;
    final Color testoSoft =
        isToday ? WorkoutColors.cardInkSoft : p.inkSoft;
    final Color testoFaint =
        isToday ? WorkoutColors.cardInkFaint : p.inkFaint;

    return Material(
      color: sfondo,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Container(
                      width: 6,
                      decoration: BoxDecoration(
                        color: tone,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 38,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Text(
                            _weekdays[(session.date.weekday - 1).clamp(0, 6)],
                            style: AppText.label.copyWith(
                              color: testoFaint,
                              fontSize: 10,
                            ),
                          ),
                          Text(
                            '${session.date.day}',
                            style: AppText.number(26, color: testo),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Text(
                            session.title,
                            style: AppText.row.copyWith(
                              color: testo,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${session.kind.label}'
                            '${session.distanceMeters == null ? '' : '  ·  ${formatDistanceAuto(session.distanceMeters!)}'}',
                            style: AppText.caption.copyWith(color: testoFaint),
                          ),
                        ],
                      ),
                    ),
                    if (isToday)
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: WorkoutColors.work,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            tr('OGGI'),
                            style: AppText.label.copyWith(
                              color: WorkoutColors.card,
                            ),
                          ),
                        ),
                      )
                    else
                      Center(
                        child: Icon(
                          Icons.chevron_right_rounded,
                          color: testoFaint,
                        ),
                      ),
                  ],
                ),
              ),
              if (session.workout != null &&
                  !session.workout!.isEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  decoration: BoxDecoration(
                    color: isToday
                        ? const Color(0xFF1C1E21)
                        : WorkoutColors.card,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: WorkoutBlocksBar(
                    workout: session.workout!,
                    kind: session.kind,
                    height: 26,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                session.detail,
                style: AppText.caption.copyWith(color: testoSoft),
              ),
              if (session.kind != SessionKind.race) ...<Widget>[
                const SizedBox(height: 12),
                SizedBox(
                  height: 44,
                  child: isToday
                      ? FilledButton.icon(
                          onPressed: onStart,
                          style: FilledButton.styleFrom(
                            backgroundColor: WorkoutColors.work,
                            foregroundColor: WorkoutColors.card,
                          ),
                          icon: Icon(
                            session.hasWorkout
                                ? Icons.play_arrow_rounded
                                : Icons.directions_run_rounded,
                            size: 20,
                          ),
                          label: Text(
                            session.hasWorkout
                                ? tr('Esegui questa seduta')
                                : tr('Parti con una corsa libera'),
                          ),
                        )
                      : OutlinedButton.icon(
                          onPressed: onStart,
                          icon: Icon(
                            session.hasWorkout
                                ? Icons.play_arrow_rounded
                                : Icons.directions_run_rounded,
                            size: 20,
                          ),
                          label: Text(
                            session.hasWorkout
                                ? tr('Esegui questa seduta')
                                : tr('Parti con una corsa libera'),
                          ),
                        ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Finestra per aggiungere una gara al calendario.
class _AddRaceDialog extends StatefulWidget {
  const _AddRaceDialog();

  @override
  State<_AddRaceDialog> createState() => _AddRaceDialogState();
}

class _AddRaceDialogState extends State<_AddRaceDialog> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _altra = TextEditingController();
  double _meters = 10000;

  /// Le gare vere non sono sempre 5 o 10 km: la corsa del paese e' di 8, la
  /// stracittadina di 12. "Altra" apre il campo per scrivere i km.
  bool _altraDistanza = false;

  /// I km scritti a mano, in metri. Null finche' non sono un numero sensato
  /// (fra 1 e 100 km).
  double? get _metriAltra {
    final double? km =
        double.tryParse(_altra.text.trim().replaceAll(',', '.'));
    if (km == null || km < 1 || km > 100) return null;
    return km * 1000;
  }

  double? get _metriScelti => _altraDistanza ? _metriAltra : _meters;
  DateTime _date = DateTime.now().add(const Duration(days: 14));

  static const List<double> _distances = <double>[
    5000,
    10000,
    21097.5,
    42195,
  ];

  @override
  void dispose() {
    _name.dispose();
    _altra.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final double? metri = _metriScelti;

    return AlertDialog(
      title: Text(tr('Aggiungi una gara')),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: tr('Nome della gara'),
                hintText: tr('es. Corrida di paese'),
              ),
            ),
            const SizedBox(height: 18),
            Text(tr('Distanza'), style: AppText.label.copyWith(color: p.inkFaint)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final double meters in _distances)
                  ChoiceChip(
                    label: Text(formatDistanceAuto(meters)),
                    selected: !_altraDistanza && _meters == meters,
                    onSelected: (_) => setState(() {
                      _altraDistanza = false;
                      _meters = meters;
                    }),
                  ),
                ChoiceChip(
                  label: Text(tr('Altra')),
                  selected: _altraDistanza,
                  onSelected: (_) => setState(() => _altraDistanza = true),
                ),
              ],
            ),
            if (_altraDistanza) ...<Widget>[
              const SizedBox(height: 10),
              TextField(
                controller: _altra,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: tr('Chilometri'),
                  hintText: tr('es. 8 oppure 12,5'),
                  suffixText: 'km',
                  errorText: _altra.text.trim().isNotEmpty && _metriAltra == null
                      ? tr('Fra 1 e 100 km')
                      : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
            const SizedBox(height: 18),
            Text(tr('Data'), style: AppText.label.copyWith(color: p.inkFaint)),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(formatDateShort(_date)),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('Annulla')),
        ),
        FilledButton(
          onPressed: metri == null
              ? null
              : () => Navigator.of(context).pop(
                    RaceEvent(
                      name: _name.text.trim().isEmpty
                          ? tr('Gara {formatDistanceAuto}', <String, Object?>{'formatDistanceAuto': formatDistanceAuto(metri)})
                          : _name.text.trim(),
                      date: _date,
                      meters: metri,
                    ),
                  ),
          child: Text(tr('Aggiungi')),
        ),
      ],
    );
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() => _date = picked);
  }
}

/// La settimana in sette righe, da lunedi' a domenica.
///
/// Ogni giorno ha la sua riga, anche il riposo: cosi' si vede subito dove
/// stanno il lungo e la qualita', e quanti giorni liberi ci sono in mezzo.
/// Un giorno in cui hai corso ha la spunta verde e i chilometri fatti. La
/// seduta di oggi non ancora fatta resta la scheda grande, con il pulsante.
class _GiorniSettimana extends StatelessWidget {
  const _GiorniSettimana({
    required this.week,
    required this.activities,
    required this.today,
    required this.onOpen,
    required this.onStart,
    this.forza = const <SlotForza>[],
    this.forzaFatta,
    this.onForza,
  });

  final PlanWeek week;
  final List<RunningActivity> activities;
  final DateTime today;
  final ValueChanged<PlannedSession> onOpen;
  final ValueChanged<PlannedSession> onStart;

  /// I giorni della forza in questa settimana.
  final List<SlotForza> forza;
  final bool Function(DateTime)? forzaFatta;
  final ValueChanged<SlotForza>? onForza;

  static int _giorno(DateTime inizio, DateTime t) {
    final DateTime g = DateTime(t.year, t.month, t.day);
    return (g.difference(inizio).inHours / 24).round();
  }

  @override
  Widget build(BuildContext context) {
    final DateTime inizio = DateTime(
      week.startDate.year,
      week.startDate.month,
      week.startDate.day,
    );
    final List<double> fatti = List<double>.filled(7, 0);
    for (final RunningActivity a in activities) {
      final int d = _giorno(inizio, a.startTime);
      if (d >= 0 && d < 7) fatti[d] += a.distanceMeters / 1000.0;
    }
    final List<PlannedSession?> sedute = List<PlannedSession?>.filled(7, null);
    for (final PlannedSession s in week.sessions) {
      final int d = _giorno(inizio, s.date);
      if (d >= 0 && d < 7 && sedute[d] == null) sedute[d] = s;
    }
    final int oggi = _giorno(inizio, today);
    final List<SlotForza?> forzaDi = List<SlotForza?>.filled(7, null);
    for (final SlotForza f in forza) {
      final int d = _giorno(inizio, f.data);
      if (d >= 0 && d < 7) forzaDi[d] = f;
    }

    final List<Widget> righe = <Widget>[];
    for (int d = 0; d < 7; d++) {
      final PlannedSession? s = sedute[d];
      final SlotForza? f = forzaDi[d];
      final DateTime data = DateTime(inizio.year, inizio.month, inizio.day + d);
      final bool fattaF = f != null && (forzaFatta?.call(data) ?? false);
      final bool eOggi = d == oggi;
      if (righe.isNotEmpty) righe.add(const SizedBox(height: 6));
      if (s != null && eOggi && fatti[d] <= 0) {
        righe.add(
          _SessionCard(
            session: s,
            isToday: true,
            onOpen: () => onOpen(s),
            onStart: () => onStart(s),
          ),
        );
        if (f != null) {
          righe.add(const SizedBox(height: 6));
          righe.add(_RigaForza(
            slot: f,
            fatta: fattaF,
            dopoLaCorsa: true,
            onTap: onForza == null ? null : () => onForza!(f),
          ));
        }
        continue;
      }
      // Un giorno di riposo con la forza diventa il giorno della forza.
      if (s == null && f != null && fatti[d] <= 0.05) {
        righe.add(_RigaForza(
          slot: f,
          fatta: fattaF,
          giorno: data,
          oggi: eOggi,
          onTap: onForza == null ? null : () => onForza!(f),
        ));
        continue;
      }
      righe.add(
        _RigaGiorno(
          data: data,
          session: s,
          fattiKm: fatti[d],
          oggi: eOggi,
          passato: d < oggi,
          onTap: s == null ? null : () => onOpen(s),
          forza: f,
          forzaFatta: fattaF,
          onForza: f == null || onForza == null ? null : () => onForza!(f),
        ),
      );
    }
    return Column(children: righe);
  }
}

class _RigaGiorno extends StatelessWidget {
  const _RigaGiorno({
    required this.data,
    required this.session,
    required this.fattiKm,
    required this.oggi,
    required this.passato,
    required this.onTap,
    this.forza,
    this.forzaFatta = false,
    this.onForza,
  });

  final DateTime data;
  final PlannedSession? session;
  final double fattiKm;
  final bool oggi;
  final bool passato;
  final VoidCallback? onTap;

  /// La forza dopo la corsa di questo giorno: una pillola "+ FORZA".
  final SlotForza? forza;
  final bool forzaFatta;
  final VoidCallback? onForza;

  /// I nomi dei giorni nella lingua dell'app.
  static List<String> get _nomi => <String>[
        for (int d = 1; d <= 7; d++) WeeklyAvailability.dayShort(d),
      ];

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final PlannedSession? s = session;
    final bool corso = fattiKm > 0.05;
    final bool riposo = s == null;
    final Color tono = s == null
        ? (corso ? WorkoutColors.easy : p.separator)
        : WorkoutColors.forKind(s.kind);
    final String titolo =
        s == null ? (corso ? tr('Corsa in più') : tr('Riposo')) : s.title;
    final String km = corso
        ? tr('{fattiKm} km', <String, Object?>{'fattiKm': fattiKm.toStringAsFixed(1).replaceAll('.', Lingua.virgola)})
        : (s?.distanceMeters == null
            ? ''
            : formatDistanceAuto(s!.distanceMeters!));
    // Una seduta passata senza corsa e' saltata: si vede, senza drammi.
    final bool saltata = !riposo && passato && !corso;

    return Opacity(
      opacity: riposo && !corso ? 0.6 : 1,
      child: Material(
        color: oggi ? WorkoutColors.card : p.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 34,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          _nomi[(data.weekday - 1).clamp(0, 6)],
                          style: AppText.caption.copyWith(
                            fontSize: 11,
                            color: oggi
                                ? WorkoutColors.cardInkFaint
                                : p.inkFaint,
                          ),
                        ),
                        Text(
                          '${data.day}',
                          style: AppText.number(
                            18,
                            color: oggi ? WorkoutColors.cardInk : p.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 7,
                    height: 28,
                    decoration: BoxDecoration(
                      color: tono,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      titolo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.row.copyWith(
                        fontWeight: riposo ? FontWeight.w500 : FontWeight.w600,
                        color: oggi
                            ? WorkoutColors.cardInk
                            : (saltata ? p.inkFaint : p.ink),
                        decoration: saltata ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ),
                  if (forza != null)
                    GestureDetector(
                      onTap: onForza,
                      child: Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: forzaFatta
                              ? forzaViola
                              : forzaViola.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          forzaFatta ? tr('✓ FORZA') : tr('+ FORZA'),
                          style: AppText.label.copyWith(
                            color: forzaFatta
                                ? WorkoutColors.card
                                : (oggi ? forzaViola : p.ink),
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                  if (oggi && !corso)
                    Container(
                      margin: const EdgeInsets.only(left: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: WorkoutColors.work,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        tr('OGGI'),
                        style: AppText.label.copyWith(
                          color: WorkoutColors.card,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  if (corso)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Icon(
                        Icons.check_circle_rounded,
                        size: 20,
                        color: p.green,
                      ),
                    ),
                  if (km.isNotEmpty)
                    SizedBox(
                      width: 64,
                      child: Text(
                        km,
                        textAlign: TextAlign.right,
                        style: AppText.number(
                          18,
                          color: oggi
                              ? WorkoutColors.cardInk
                              : (corso ? p.ink : p.inkSoft),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Il giorno (o il dopo corsa) della forza: una riga viola.
class _RigaForza extends StatelessWidget {
  const _RigaForza({
    required this.slot,
    required this.fatta,
    required this.onTap,
    this.giorno,
    this.oggi = false,
    this.dopoLaCorsa = false,
  });

  final SlotForza slot;
  final bool fatta;
  final VoidCallback? onTap;

  /// Il giorno, quando la riga sta al posto di un riposo.
  final DateTime? giorno;
  final bool oggi;
  final bool dopoLaCorsa;

  /// I nomi dei giorni nella lingua dell'app.
  static List<String> get _nomi => <String>[
        for (int d = 1; d <= 7; d++) WeeklyAvailability.dayShort(d),
      ];

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final DateTime? g = giorno;
    final Color testo = oggi ? WorkoutColors.cardInk : p.ink;
    return Material(
      color: oggi ? WorkoutColors.card : p.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 34,
                  child: g == null
                      ? const Icon(Icons.add, size: 18, color: forzaViola)
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              _nomi[(g.weekday - 1).clamp(0, 6)],
                              style: AppText.caption.copyWith(
                                fontSize: 11,
                                color: oggi
                                    ? WorkoutColors.cardInkFaint
                                    : p.inkFaint,
                              ),
                            ),
                            Text(
                              '${g.day}',
                              style: AppText.number(18, color: testo),
                            ),
                          ],
                        ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 7,
                  height: 28,
                  decoration: BoxDecoration(
                    color: forzaViola,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    dopoLaCorsa
                        ? tr('Dopo la corsa: Forza per correre · {nome}',
                            <String, Object?>{'nome': slot.tipo.nome})
                        : tr('Forza per correre · {nome}',
                            <String, Object?>{'nome': slot.tipo.nome}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.row.copyWith(
                      fontWeight: FontWeight.w600,
                      color: testo,
                    ),
                  ),
                ),
                if (fatta)
                  const Icon(Icons.check_circle_rounded,
                      size: 20, color: forzaViola)
                else
                  Text(
                    tr('{const} min', <String, Object?>{'const': const ForzaService().seduta(slot.tipo, slot.livello, corta: slot.corta).minuti}),
                    style: AppText.number(
                      18,
                      color: oggi ? WorkoutColors.cardInk : p.inkSoft,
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

/// Un riquadro colorato: Allenamenti, Una gara.
/// La scelta del metodo per il piano in corso. Restituisce il metodo scelto
/// quando si conferma, `null` se si chiude.
class _FoglioMetodo extends StatefulWidget {
  const _FoglioMetodo({required this.config});

  final PlanConfig config;

  @override
  State<_FoglioMetodo> createState() => _FoglioMetodoState();
}

class _FoglioMetodoState extends State<_FoglioMetodo> {
  late PlanMethod _scelto = widget.config.method;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final String? avviso = metodoAvviso(
      _scelto,
      dayCount: widget.config.effectiveAvailability.dayCount,
      startKm: widget.config.startWeeklyKm,
    );
    final bool cambia = _scelto != widget.config.method;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              tr('Metodo di allenamento'),
              style: AppText.title.copyWith(color: p.ink),
            ),
            const SizedBox(height: 6),
            Text(
              tr('Cambia solo le sedute di qualità. Giorni, gare, lunghi, scarichi e forza '
                  'restano come sono.'),
              style: AppText.caption.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 12),
            InsetList(
              children: <Widget>[
                for (final PlanMethod m in PlanMethod.values)
                  AppListRow(
                    title: m.label,
                    subtitle: m.hint,
                    showChevron: false,
                    trailing: Icon(
                      _scelto == m
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 22,
                      color: _scelto == m ? p.accent : p.separator,
                    ),
                    onTap: () => setState(() => _scelto = m),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _scelto.description,
              style: AppText.caption.copyWith(color: p.inkFaint),
            ),
            if (avviso != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(avviso, style: AppText.caption.copyWith(color: p.orange)),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed:
                    cambia ? () => Navigator.of(context).pop(_scelto) : null,
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                ),
                child: Text(
                  cambia ? tr('Usa il metodo {label}', <String, Object?>{'label': _scelto.label}) : tr('È già il tuo metodo'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Scorciatoia extends StatelessWidget {
  const _Scorciatoia({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          child: Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 20, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.row.copyWith(
                        color: p.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption.copyWith(color: p.inkFaint),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
