import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/tokens.dart';
import '../providers/activity_provider.dart';
import '../services/period_stats.dart';
import '../services/stats_service.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/workout_blocks.dart';
import '../l10n/lingua.dart';

/// Statistiche di running e primo indicatore di miglioramento.
///
/// In alto si sceglie il periodo (settimana, mese, anno, sempre); la scheda
/// scura mostra i chilometri del periodo in corso e il grafico di quelli
/// prima, la barra di adesso in lime. Sotto i numeri del periodo, poi
/// l'andamento e i totali di sempre.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  StatsPeriod _period = StatsPeriod.week;

  @override
  Widget build(BuildContext context) {
    final ActivityProvider provider = context.watch<ActivityProvider>();
    final RunningStats stats = provider.stats;
    final AppPalette p = AppPalette.of(context);

    if (stats.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Statistiche'))),
        body: EmptyState(
          icon: Icons.insights,
          title: tr('Nessun dato disponibile'),
          message: tr('Registra la tua prima corsa per vedere le statistiche.'),
        ),
      );
    }

    // La forma, non il passo medio: vedi StatsService.indexTrend.
    final ImprovementResult pace = provider.indexTrend;
    final ImprovementResult volume = provider.volumeTrend;
    final PeriodSummary periodo =
        PeriodStats.summarize(provider.activities, _period);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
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
            Text(
              tr('FALCATA  ·  I TUOI NUMERI'),
              style: AppText.label.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 2),
            Text(
              tr('STATISTICHE'),
              style: AppText.largeTitle.copyWith(color: p.ink),
            ),
            const SizedBox(height: 14),

            // ---------------------------------------------------- periodo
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
            const SizedBox(height: 14),

            // --------------------------------------------- la scheda scura
            PeriodVolumeCard(summary: periodo),
            const SizedBox(height: 12),

            // ------------------------------------------- i numeri del periodo
            Row(
              children: <Widget>[
                Expanded(
                  child: _Tile(
                    label: tr('CORSE'),
                    value: '${periodo.runs}',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Tile(
                    label: tr('TEMPO DI CORSA'),
                    value: _ore(periodo.seconds),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: _Tile(
                    label: tr('PASSO MEDIO'),
                    value: periodo.paceSecPerKm == null
                        ? kEmptyValue
                        : formatPace(periodo.paceSecPerKm),
                    unit: periodo.paceSecPerKm == null ? null : '/km',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Tile(
                    label: tr('CORSA PIÙ LUNGA'),
                    value: periodo.longestMeters <= 0
                        ? kEmptyValue
                        : formatDistance(periodo.longestMeters),
                    unit: periodo.longestMeters <= 0 ? null : 'km',
                  ),
                ),
              ],
            ),

            SectionTitle(tr('Andamento')),
            _TrendRow(
              icon: Icons.speed_rounded,
              color: WorkoutColors.work,
              text: pace.message,
            ),
            const SizedBox(height: 8),
            _TrendRow(
              icon: Icons.stacked_line_chart_rounded,
              color: WorkoutColors.easy,
              text: volume.message,
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                tr('Le indicazioni sono confronti statistici sui tuoi dati di allenamento. '
                    'Non sono valutazioni mediche.'),
                style: AppText.caption.copyWith(color: p.inkFaint),
              ),
            ),

            SectionTitle(tr('In totale')),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: <Widget>[
                  _Riga(
                    label: tr('Distanza'),
                    value: '${stats.totalKm.toStringAsFixed(1)} km',
                  ),
                  _Riga(
                    label: tr('Corse registrate'),
                    value: '${stats.totalActivities}',
                  ),
                  _Riga(
                    label: tr('Ultima corsa'),
                    value: stats.lastActivity == null
                        ? kEmptyValue
                        : formatDateShort(stats.lastActivity!.startTime),
                    last: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _ore(int secondi) {
    final int h = secondi ~/ 3600;
    final int m = (secondi % 3600) ~/ 60;
    if (h == 0) return '$m min';
    return '$h h ${m.toString().padLeft(2, '0')}';
  }
}

class PeriodChip extends StatelessWidget {
  const PeriodChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Material(
      color: selected ? p.ink : p.surface,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: AppText.body.copyWith(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? p.background : p.inkSoft,
            ),
          ),
        ),
      ),
    );
  }
}

/// La scheda scura: i chilometri del periodo in corso e le barre di quelli
/// prima.
class PeriodVolumeCard extends StatelessWidget {
  const PeriodVolumeCard({required this.summary});

  final PeriodSummary summary;

  @override
  Widget build(BuildContext context) {
    double massimo = 0;
    for (final PeriodBar b in summary.bars) {
      if (b.km > massimo) massimo = b.km;
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: WorkoutColors.card,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            summary.period.chartLabel,
            style: AppText.label.copyWith(color: WorkoutColors.cardInkFaint),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                summary.km.toStringAsFixed(1).replaceAll('.', Lingua.virgola),
                style: AppText.number(60, color: WorkoutColors.work).copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.0,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  tr('km {currentLabel}', <String, Object?>{'currentLabel': summary.period.currentLabel}),
                  style: AppText.number(22, color: WorkoutColors.cardInkSoft),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (massimo <= 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                tr('Nessun chilometro in questo periodo.'),
                textAlign: TextAlign.center,
                style: AppText.caption.copyWith(
                  color: WorkoutColors.cardInkFaint,
                ),
              ),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                for (int i = 0; i < summary.bars.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: _Barra(
                      bar: summary.bars[i],
                      fill: summary.bars[i].km / massimo,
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

class _Barra extends StatelessWidget {
  const _Barra({required this.bar, required this.fill});

  final PeriodBar bar;
  final double fill;

  @override
  Widget build(BuildContext context) {
    const double alto = 110;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          height: 14,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              bar.km <= 0 ? '' : bar.km.toStringAsFixed(0),
              style: TextStyle(
                fontSize: 10,
                color: bar.current
                    ? WorkoutColors.work
                    : WorkoutColors.cardInkFaint,
              ),
            ),
          ),
        ),
        const SizedBox(height: 3),
        SizedBox(
          height: alto,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: bar.km <= 0 ? 3 : (alto * fill).clamp(4.0, alto),
              decoration: BoxDecoration(
                color: bar.current ? WorkoutColors.work : WorkoutColors.recovery,
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        SizedBox(
          height: 14,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              bar.label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: bar.current ? FontWeight.w800 : FontWeight.w500,
                color: bar.current
                    ? WorkoutColors.work
                    : WorkoutColors.cardInkFaint,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value, this.unit});

  final String label;
  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppText.label.copyWith(color: p.inkSoft)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Text(value, style: AppText.number(32, color: p.ink)),
                if (unit != null) ...<Widget>[
                  const SizedBox(width: 3),
                  Text(
                    unit!,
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

class _TrendRow extends StatelessWidget {
  const _TrendRow({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: WorkoutColors.card, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: AppText.body.copyWith(color: p.ink, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _Riga extends StatelessWidget {
  const _Riga({required this.label, required this.value, this.last = false});

  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(bottom: BorderSide(color: p.separator, width: 1)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(label, style: AppText.body.copyWith(color: p.inkSoft)),
          ),
          Text(value, style: AppText.number(20, color: p.ink)),
        ],
      ),
    );
  }
}
