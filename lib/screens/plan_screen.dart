import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/routes.dart';
import '../app/tokens.dart';
import '../models/estimate.dart';
import '../models/training_plan.dart';
import '../providers/activity_provider.dart';
import '../providers/plan_provider.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/fumetto.dart';
import '../widgets/inset_list.dart';
import '../widgets/metric_display.dart';
import '../widgets/plan_week_view.dart';
import '../widgets/workout_blocks.dart';

/// Il piano di allenamento: settimana per settimana, seduta per seduta.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  /// Settimana mostrata. `null` = quella di oggi.
  int? _shownWeek;

  @override
  Widget build(BuildContext context) {
    final PlanProvider plans = context.watch<PlanProvider>();
    final AppPalette p = AppPalette.of(context);
    final TrainingPlan? plan = plans.plan;

    if (plan == null || plan.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Piano')),
        body: EmptyState(
          icon: Icons.calendar_month_outlined,
          title: 'Nessun piano attivo',
          message: 'Un piano ti dice cosa fare ogni giorno, con i passi '
              'calcolati sulla tua forma di adesso.',
          actionLabel: 'Crea un piano',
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
              tooltip: 'Parla col coach',
              icon: Icon(Icons.forum_outlined, color: p.blue),
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.coach),
            ),
          ),
          IconButton(
            tooltip: 'Aggiungi una gara',
            icon: Icon(Icons.flag_outlined, color: p.blue),
            onPressed: () => _addRace(context, plans),
          ),
          IconButton(
            tooltip: 'Elimina il piano',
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
              'IL TUO PIANO · ${plan.config.goal.label.toUpperCase()}',
              style: AppText.label.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 2),
            Text(
              'SETTIMANA $currentNumber',
              style: AppText.number(52, color: p.ink).copyWith(
                fontWeight: FontWeight.w700,
                height: 1.0,
              ),
            ),
            Text(
              'di ${plan.weeks.length}  ·  '
              '${plan.config.daysPerWeek} giorni a settimana  ·  '
              '${plan.weeks[(currentNumber - 1).clamp(0, plan.weeks.length - 1)].phase.label}',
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
            for (final PlannedSession session in week.sessions)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _SessionCard(
                  session: session,
                  isToday: _sameDay(session.date, today),
                  onOpen: () => Navigator.of(context).pushNamed(
                    AppRoutes.seduta,
                    arguments: session,
                  ),
                  onStart: session.hasWorkout
                      ? () => Navigator.of(context).pushNamed(
                            AppRoutes.run,
                            arguments: session.workout,
                          )
                      : () => Navigator.of(context).pushNamed(AppRoutes.run),
                ),
              ),

            if (plan.config.races.isNotEmpty) ...<Widget>[
              const SectionTitle('Gare in calendario'),
              InsetList(
                children: <Widget>[
                  for (final RaceEvent race in plan.config.races)
                    AppListRow(
                      title: race.name,
                      subtitle:
                          '${formatDistanceAuto(race.meters)}  ·  ${formatDateShort(race.date)}',
                      showChevron: false,
                      trailing: IconButton(
                        tooltip: 'Togli',
                        icon: Icon(Icons.close, size: 18, color: p.inkFaint),
                        onPressed: () => plans.removeRace(race.id),
                      ),
                    ),
                ],
              ),
            ],

            const SectionTitle('Tutto il piano'),
            InsetList(
              children: <Widget>[
                for (final PlanWeek w in plan.weeks)
                  AppListRow(
                    title: 'Settimana ${w.number}  ·  ${w.phase.label}',
                    subtitle: w.note ??
                        '${w.sessions.length} sedute, '
                            '${w.qualityCount} di qualita\'',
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
                'I numeri a destra sono i chilometri della settimana. '
                'Totale del piano: ${plan.totalKm.toStringAsFixed(0)} km.',
                style: AppText.caption.copyWith(color: p.inkFaint),
              ),
            ),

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
                            ? 'Una settimana ha giorni cambiati a mano.'
                            : '${plan.config.changedWeekCount} settimane hanno '
                                'giorni cambiati a mano.',
                        style: AppText.caption.copyWith(color: p.inkSoft),
                      ),
                    ),
                    TextButton(
                      onPressed: () => plans.resetAllWeeks(),
                      child: Text(
                        'Rimetti tutte',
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
                      'Il piano e\' un\'ipotesi scritta il '
                      '${formatDateShort(plan.config.createdAt)}: va corretto '
                      'in corsa. Se una seduta ti trova stanco, spostala o '
                      'accorciala. Se salta fuori una gara, aggiungila con la '
                      'bandierina qui sopra: il piano alleggerisce prima e '
                      'recupera dopo.',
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
        title: const Text('Eliminare il piano?'),
        content: const Text(
            'Le corse che hai gia\' registrato restano: si cancella solo il '
            'programma.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await plans.clear();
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
                        ? 'Adesso vali ${adesso.value.toStringAsFixed(1)}, il '
                            'piano e\' costruito su '
                            '${vecchio.toStringAsFixed(1)}.'
                        : 'Il tuo indice e\' sceso a '
                            '${adesso.value.toStringAsFixed(1)}: il piano e\' '
                            'costruito su ${vecchio.toStringAsFixed(1)}.',
                    style: AppText.body.copyWith(color: p.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              salito
                  ? 'Le sedute stanno ancora usando i passi di allora. '
                      'Aggiornandoli il calendario non cambia: stessi giorni, '
                      'stesse settimane, stessa progressione. Cambiano i '
                      'ritmi e il numero di ripetizioni.'
                  : 'Puoi allineare i passi a quello che vali adesso. Se lo '
                      'scarto viene da un periodo storto piu\' che da un calo '
                      'vero, lascia stare: il piano non scende da solo.',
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
                    child: const Text('Aggiorna i ritmi'),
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
            ? 'Ritmi aggiornati su indice ${vdot.toStringAsFixed(1)}.'
            : plans.errorMessage ?? 'Aggiornamento non riuscito.'),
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
  });

  final PlanWeek week;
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
                          ? 'Questa settimana'
                          : 'Settimana ${week.number} di $total',
                      style: AppText.title.copyWith(color: p.ink, fontSize: 17),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${week.phase.label}  ·  '
                      '${week.plannedKm.toStringAsFixed(0)} km',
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
                        ? 'Giorni cambiati - rivedi'
                        : 'Cambia i giorni di questa settimana',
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

  static const List<String> _weekdays = <String>[
    'LUN',
    'MAR',
    'MER',
    'GIO',
    'VEN',
    'SAB',
    'DOM',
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
                            'OGGI',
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
                                ? 'Esegui questa seduta'
                                : 'Parti con una corsa libera',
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
                                ? 'Esegui questa seduta'
                                : 'Parti con una corsa libera',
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
  double _meters = 10000;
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);

    return AlertDialog(
      title: const Text('Aggiungi una gara'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nome della gara',
                hintText: 'es. Corrida di paese',
              ),
            ),
            const SizedBox(height: 18),
            Text('Distanza', style: AppText.label.copyWith(color: p.inkFaint)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final double meters in _distances)
                  ChoiceChip(
                    label: Text(formatDistanceAuto(meters)),
                    selected: _meters == meters,
                    onSelected: (_) => setState(() => _meters = meters),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text('Data', style: AppText.label.copyWith(color: p.inkFaint)),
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
          child: const Text('Annulla'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            RaceEvent(
              name: _name.text.trim().isEmpty
                  ? 'Gara ${formatDistanceAuto(_meters)}'
                  : _name.text.trim(),
              date: _date,
              meters: _meters,
            ),
          ),
          child: const Text('Aggiungi'),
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
