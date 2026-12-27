import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/routes.dart';
import '../app/tokens.dart';
import '../models/running_activity.dart';
import '../models/running_shoe.dart';
import '../providers/activity_provider.dart';
import '../providers/shoe_provider.dart';
import '../services/period_stats.dart';
import '../services/session_classifier.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';
import '../widgets/workout_blocks.dart';
import 'stats_screen.dart';
import '../l10n/lingua.dart';

/// Storico di tutte le attivita' salvate.
///
/// Raggruppate per mese: in testa a ogni mese una scheda scura con i
/// chilometri, le corse e le ore; sotto una riga per corsa, con il tratto
/// del colore della seduta che e' stata davvero (non di quella che doveva
/// essere).
class ActivityHistoryScreen extends StatelessWidget {
  const ActivityHistoryScreen({super.key});

  static const List<String> _mesi = <String>[
    'GENNAIO', 'FEBBRAIO', 'MARZO', 'APRILE', 'MAGGIO', 'GIUGNO', 'LUGLIO',
    'AGOSTO', 'SETTEMBRE', 'OTTOBRE', 'NOVEMBRE', 'DICEMBRE',
  ];

  @override
  Widget build(BuildContext context) {
    final ActivityProvider provider = context.watch<ActivityProvider>();
    final ShoeProvider shoes = context.watch<ShoeProvider>();
    final List<RunningActivity> activities = provider.activities;
    final AppPalette p = AppPalette.of(context);

    // Le righe della lista: un'intestazione per mese, poi le sue corse.
    final List<Object> righe = <Object>[];
    _Mese? mese;
    for (final RunningActivity a in activities) {
      final DateTime t = a.startTime.toLocal();
      if (mese == null || mese.year != t.year || mese.month != t.month) {
        mese = _Mese(t.year, t.month);
        righe.add(mese);
      }
      mese.km += a.distanceMeters / 1000;
      mese.runs++;
      mese.seconds += a.durationSeconds;
      righe.add(a);
    }
    final int annoCorrente = DateTime.now().year;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 48,
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: <Widget>[
          // AGGIUNGERE UNA CORSA A MANO.
          //
          // Sta qui, nello storico, e non nella schermata della corsa: non e'
          // un modo di correre, e' un modo di RACCONTARE una corsa gia' fatta.
          // Metterlo accanto al pulsante di avvio avrebbe invitato a sbagliare
          // proprio chi ha fretta.
          IconButton(
            tooltip: 'Aggiungi una corsa a mano',
            icon: const Icon(Icons.add),
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.manualRun),
          ),
          IconButton(
            tooltip: 'Statistiche',
            icon: const Icon(Icons.insights),
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.stats),
          ),
        ],
      ),
      body: activities.isEmpty
          ? const EmptyState(
              icon: Icons.history,
              title: 'Nessuna corsa salvata',
              message:
                  'Le corse registrate compariranno qui, con lap, passo e '
                  'scarpa utilizzata. Con il + in alto puoi aggiungerne una a '
                  'mano: il tapis roulant, o un\'uscita fatta senza telefono.',
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenSide,
                0,
                AppSpacing.screenSide,
                32,
              ),
              itemCount: righe.length + 1,
              itemBuilder: (BuildContext context, int index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          provider.activities.length == 1
                              ? '1 CORSA'
                              : '${provider.activities.length} CORSE',
                          style: AppText.label.copyWith(color: p.inkSoft),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'LE TUE CORSE',
                          style: AppText.largeTitle.copyWith(color: p.ink),
                        ),
                        const SizedBox(height: 12),
                        // Statistiche e record: prima stavano nell'elenco
                        // della Home, adesso sono qui, dove si guardano le
                        // corse.
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _Scorciatoia(
                                icon: Icons.insights_rounded,
                                color: p.green,
                                title: 'Statistiche',
                                subtitle: 'Settimana, mese, anno',
                                onTap: () => Navigator.of(context)
                                    .pushNamed(AppRoutes.stats),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _Scorciatoia(
                                icon: Icons.emoji_events_rounded,
                                color: p.orange,
                                title: 'Record',
                                subtitle: '5 km, 10 km, mezza...',
                                onTap: () => Navigator.of(context)
                                    .pushNamed(AppRoutes.records),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        // I chilometri del periodo, con le barre: la prima
                        // cosa che si guarda delle proprie corse.
                        const _RiepilogoPeriodo(),
                      ],
                    ),
                  );
                }
                final Object riga = righe[index - 1];
                if (riga is _Mese) {
                  return Padding(
                    padding: EdgeInsets.only(top: index == 1 ? 0 : 10, bottom: 8),
                    child: _MonthHeader(
                      mese: riga,
                      label: riga.year == annoCorrente
                          ? _mesi[riga.month - 1]
                          : '${_mesi[riga.month - 1]} ${riga.year}',
                    ),
                  );
                }
                final RunningActivity activity = riga as RunningActivity;
                final RunningShoe? shoe = shoes.byId(activity.shoeId);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _ActivityTile(
                    activity: activity,
                    shoe: shoe,
                    analysis: provider.analysisOf(activity),
                  ),
                );
              },
            ),
    );
  }
}

class _Mese {
  _Mese(this.year, this.month);

  final int year;
  final int month;
  double km = 0;
  int runs = 0;
  int seconds = 0;
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({required this.mese, required this.label});

  final _Mese mese;
  final String label;

  @override
  Widget build(BuildContext context) {
    final int h = mese.seconds ~/ 3600;
    final int m = (mese.seconds % 3600) ~/ 60;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: WorkoutColors.card,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: AppText.label
                      .copyWith(color: WorkoutColors.cardInkFaint),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    Text(
                      mese.km.toStringAsFixed(1).replaceAll('.', Lingua.virgola),
                      style: AppText.number(38, color: WorkoutColors.work)
                          .copyWith(fontWeight: FontWeight.w700, height: 1.0),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'km',
                      style: AppText.number(18,
                          color: WorkoutColors.cardInkSoft),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Text(
            '${mese.runs} ${mese.runs == 1 ? 'corsa' : 'corse'}\n'
            '${h > 0 ? '$h h ' : ''}$m min',
            textAlign: TextAlign.right,
            style: AppText.caption.copyWith(
              color: WorkoutColors.cardInkSoft,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// Il colore di quello che una corsa e' stata davvero.
Color intensityColor(SessionIntensity? i) {
  switch (i) {
    case SessionIntensity.recovery:
      return const Color(0xFF9AA0A6);
    case SessionIntensity.easy:
      return WorkoutColors.easy;
    case SessionIntensity.steady:
      return WorkoutColors.long;
    case SessionIntensity.moderate:
      return WorkoutColors.steady;
    case SessionIntensity.hard:
      return WorkoutColors.work;
    case null:
      return const Color(0xFFC9CCD1);
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.activity, this.shoe, this.analysis});

  final RunningActivity activity;
  final RunningShoe? shoe;
  final SessionAnalysis? analysis;

  static const List<String> _giorni = <String>[
    'LUN', 'MAR', 'MER', 'GIO', 'VEN', 'SAB', 'DOM',
  ];

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final DateTime t = activity.startTime.toLocal();
    final SessionIntensity? intensita = analysis?.intensity;
    final int? fc = activity.heartRateAverage;

    final List<String> dettagli = <String>[
      formatDuration(activity.duration),
      formatPaceWithUnit(activity.averagePaceSecondsPerKm),
      if (fc != null) '♥ $fc',
      if (activity.type == ActivityType.treadmill) 'tapis roulant',
      if (shoe != null) shoe!.displayName,
    ];

    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context)
            .pushNamed(AppRoutes.activityDetail, arguments: activity.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  width: 6,
                  decoration: BoxDecoration(
                    color: intensityColor(intensita),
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
                        _giorni[t.weekday - 1],
                        style: AppText.label
                            .copyWith(color: p.inkFaint, fontSize: 10),
                      ),
                      Text('${t.day}', style: AppText.number(24, color: p.ink)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              activity.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body.copyWith(
                                color: p.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatDistance(activity.distanceMeters),
                            style: AppText.number(24, color: p.ink),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'km',
                            style: AppText.caption.copyWith(color: p.inkSoft),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dettagli.join('   '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(color: p.inkSoft),
                      ),
                      if (intensita != null)
                        Text(
                          intensita.label,
                          style: AppText.caption.copyWith(
                            color: p.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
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


/// Un riquadro colorato in cima alle corse: Statistiche, Record.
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
                      maxLines: 1,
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


/// Settimana, mese, anno o sempre: i chilometri del periodo e le barre di
/// quelli prima. La stessa scheda scura delle Statistiche, qui in cima alle
/// corse.
class _RiepilogoPeriodo extends StatefulWidget {
  const _RiepilogoPeriodo();

  @override
  State<_RiepilogoPeriodo> createState() => _RiepilogoPeriodoState();
}

class _RiepilogoPeriodoState extends State<_RiepilogoPeriodo> {
  StatsPeriod _period = StatsPeriod.month;

  @override
  Widget build(BuildContext context) {
    final PeriodSummary periodo = PeriodStats.summarize(
      context.watch<ActivityProvider>().activities,
      _period,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (final StatsPeriod per in StatsPeriod.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PeriodChip(
                    label: per.label,
                    selected: per == _period,
                    onTap: () => setState(() => _period = per),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        PeriodVolumeCard(summary: periodo),
      ],
    );
  }
}
