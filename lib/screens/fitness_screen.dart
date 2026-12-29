import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/routes.dart';
import '../app/tokens.dart';
import '../models/estimate.dart';
import '../providers/activity_provider.dart';
import '../services/fitness_service.dart';
import '../services/pace_zone_engine.dart';
import '../services/run_index_engine.dart';
import '../services/training_load_engine.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/fumetto.dart';
import '../widgets/inset_list.dart';
import '../widgets/load_chart.dart';
import '../widgets/workout_blocks.dart';
import '../l10n/lingua.dart';

/// Forma attuale: indice, zone di allenamento, previsioni di gara.
class FitnessScreen extends StatelessWidget {
  const FitnessScreen({super.key});

  static const FitnessService _fitness = FitnessService();

  @override
  Widget build(BuildContext context) {
    final ActivityProvider activities = context.watch<ActivityProvider>();
    final AppPalette p = AppPalette.of(context);

    final RunIndexResult result = activities.runIndex;
    final TrainingZones? zones = activities.trainingZones;
    final Estimate<double>? index = result.index;

    if (index == null || zones == null) {
      return _shell(
        context,
        children: <Widget>[
        AppCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.timeline, size: 22, color: p.inkFaint),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      tr('Stima non disponibile'),
                      style: AppText.title
                          .copyWith(color: p.ink, fontSize: 17),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      result.explanation,
                      style: AppText.body.copyWith(color: p.inkSoft),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const _MethodCard(),
        ],
      );
    }

    return _shell(
      context,
      children: <Widget>[
        // La prima volta, il fumetto che spiega da dove viene il numero.
        FumettoAllApertura(
          fumetto: Fumetti.forma,
          builder: (BuildContext _, GlobalKey bersaglio) => KeyedSubtree(
            key: bersaglio,
            child: _IndexCard(result: result, index: index),
          ),
        ),

        SectionTitle(tr('I tuoi ritmi')),
        // Una riga per zona, col tratto del suo colore: lo stesso codice
        // dei blocchi delle sedute (azzurro facile, arancio medio, lime
        // soglia, rosso e viola veloci).
        for (final ZonePace zone in zones.all)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _ZoneRow(zone: zone),
          ),
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 8),
          child: Text(
            index.isStrong
                ? tr('Le fasce sono strette perché ci sono abbastanza dati.')
                : tr('Le fasce sono larghe di proposito: con pochi dati una stima precisa '
                      'sarebbe finta. Si stringono da sole man mano che corri.'),
            style: AppText.caption.copyWith(color: p.inkFaint),
          ),
        ),

        SectionTitle(tr('Previsioni di gara')),
        _PredictionGrid(
          predictions: _fitness.predictions(
            index.value,
            result.samples.isEmpty
                ? 5000
                : result.samples.first.sample.meters,
          ),
        ),

        if (!activities.trainingLoad.isEmpty) ...<Widget>[
          SectionTitle(tr('Carico e freschezza')),
          _LoadCard(load: activities.trainingLoad),
        ],

        // IL NUMERO DI OGGI NON BASTA.
        //
        // "Condizione 48" dopo essere stato a 30 e "condizione 48" dopo essere
        // stato a 65 sono la stessa riga e due situazioni opposte. Il grafico
        // e' l'unico modo di far vedere quale delle due.
        //
        // Il grafico finisce esattamente sul numero scritto sopra, perche' e'
        // lo stesso conto: l'ultimo punto della serie E' lo stato di oggi.
        if (LoadChart.canDraw(activities.loadSeries())) ...<Widget>[
          SectionTitle(tr('Gli ultimi mesi')),
          AppCard(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
            child: LoadChart(points: activities.loadSeries()),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 8),
            child: Text(
              tr('La linea spessa sale piano e scende piano: è quanto sei allenato. La '
                  'sottile sale subito dopo una seduta dura e scende in pochi giorni: è la '
                  'fatica. Quando la sottile sta sopra per settimane, stai portando più '
                  'carico di quanto il corpo riesca a trasformare in allenamento.'),
              style: AppText.caption.copyWith(color: p.inkFaint),
            ),
          ),
        ],

        if (result.samples.isNotEmpty) ...<Widget>[
          SectionTitle(tr('Su cosa è basato')),
          _EvidenceList(samples: result.samples),
        ],

        if (result.profileBias != null) ...<Widget>[
          SectionTitle(tr('Che tipo di corridore sei')),
          _BiasCard(bias: result.profileBias!),
        ],

        const SizedBox(height: 14),
        const _MethodCard(),

        const SizedBox(height: 14),
        SizedBox(
          height: 54,
          child: FilledButton.icon(
            onPressed: () =>
                Navigator.of(context).pushNamed(AppRoutes.plan),
            style: FilledButton.styleFrom(
              backgroundColor: WorkoutColors.card,
              foregroundColor: WorkoutColors.work,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.calendar_month_rounded),
            label: Text(tr('COSTRUISCI UN PIANO CON QUESTI RITMI')),
          ),
        ),
      ],
    );
  }

  /// Struttura comune della schermata: barra, titolo, lista.
  Widget _shell(BuildContext context, {required List<Widget> children}) {
    final AppPalette p = AppPalette.of(context);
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
              tr('FALCATA  ·  LA TUA FORMA'),
              style: AppText.label.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 2),
            Text(tr('FORMA'), style: AppText.largeTitle.copyWith(color: p.ink)),
            const SizedBox(height: 16),
            ...children,

            // Sempre in fondo, anche quando la stima non c'e': se l'indice
            // e' piu' basso di quello che l'atleta sa di valere, questa e'
            // la strada per dirlo al motore.
            const SizedBox(height: 18),
            InsetList(
              children: <Widget>[
                AppListRow(
                  title: tr('Profilo e personali'),
                  subtitle: tr("L'indice non ti rende giustizia? Dichiara le tue gare: pesano più di "
                                'qualsiasi corsa registrata.'),
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.profile),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _IndexCard extends StatelessWidget {
  const _IndexCard({required this.result, required this.index});

  final RunIndexResult result;
  final Estimate<double> index;

  @override
  Widget build(BuildContext context) {
    Color confidenceColor() {
      if (index.isStrong) return WorkoutColors.long;
      if (index.isWeak) return WorkoutColors.steady;
      return WorkoutColors.easy;
    }

    // LA SCHEDA SCURA: il numero che si viene a cercare qui, in grande.
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: WorkoutColors.card,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  tr('INDICE DI FORMA'),
                  style: AppText.label
                      .copyWith(color: WorkoutColors.cardInkFaint),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: confidenceColor(),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  tr('FIDUCIA {toUpperCase}', <String, Object?>{'toUpperCase': index.confidenceLabel.toUpperCase()}),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: WorkoutColors.card,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            index.value.toStringAsFixed(1).replaceAll('.', Lingua.virgola),
            style: AppText.number(88, color: WorkoutColors.work).copyWith(
              fontWeight: FontWeight.w700,
              height: 1.0,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            result.explanation,
            style: AppText.caption.copyWith(
              color: WorkoutColors.cardInkSoft,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

}

/// Quanto stai caricando e quanto sei fresco.
///
/// PERCHE' STA QUI
/// ---------------
/// L'indice di forma dice quanto vai forte. Questi due numeri dicono quanto ti
/// sta costando arrivarci, ed e' l'altra meta' della stessa domanda: si puo'
/// essere in forma e cotti nello stesso momento, ed e' il momento in cui ci si
/// fa male.
///
/// Come per l'indice, nessun numero compare senza una riga che lo spiega.
class _LoadCard extends StatelessWidget {
  const _LoadCard({required this.load});

  final TrainingLoadState load;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final double? rapporto = load.loadRatio;

    // La scala delle barrette: il piu' alto dei due numeri, con un po' di
    // margine, cosi' nessuna barra e' mai piena per sbaglio.
    final double scala = [load.fatigue, load.fitness, 1.0]
            .reduce((double a, double b) => a > b ? a : b) *
        1.25;

    Color tono() {
      if (!load.isReliable || rapporto == null) return p.inkFaint;
      if (rapporto >= 1.35) return p.red;
      if (rapporto >= 1.15) return p.orange;
      if (rapporto <= 0.75) return p.blue;
      return p.green;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Tre riquadri come quelli della seduta, ognuno con la sua
        // barretta: a colpo d'occhio si vede se la fatica sta sopra la
        // condizione.
        Row(
          children: <Widget>[
            Expanded(
              child: _LoadTile(
                label: tr('FATICA'),
                value: load.fatigue.toStringAsFixed(0),
                note: tr('ultimi 7 giorni'),
                fill: load.fatigue / scala,
                color: WorkoutColors.steady,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _LoadTile(
                label: tr('CONDIZIONE'),
                value: load.fitness.toStringAsFixed(0),
                note: tr('ultimi 28 giorni'),
                fill: load.fitness / scala,
                color: WorkoutColors.easy,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _LoadTile(
                label: tr('FRESCHEZZA'),
                value: load.freshness >= 0
                    ? '+${load.freshness.toStringAsFixed(0)}'
                    : load.freshness.toStringAsFixed(0),
                note: tr('la differenza'),
                fill: (0.5 + load.freshness / (2 * scala)).clamp(0.0, 1.0),
                color: tono(),
                valueColor: tono(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AppCard(
          child: Text(load.headline, style: AppText.body.copyWith(color: p.ink)),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 8),
          child: Text(
            tr('Il carico di ogni seduta si misura in sforzo, non in chilometri: 100 '
                "punti sono un'ora a ritmo soglia. La fatica è la media degli ultimi sette "
                'giorni, la condizione quella degli ultimi ventotto. Positiva vuol dire '
                'riposato rispetto al tuo solito, negativa vuol dire che stai portando più '
                'carico del normale - che è giusto in carico e sbagliato prima di una gara.'),
            style: AppText.caption.copyWith(color: p.inkFaint),
          ),
        ),
      ],
    );
  }
}

/// L'elenco delle prestazioni su cui l'indice e' costruito.
///
/// PERCHE' ESISTE QUESTA SEZIONE
/// -----------------------------
/// Un numero senza le sue prove e' un oracolo, e un oracolo non si puo'
/// correggere. Se l'indice dice 45,4 e l'atleta pensa di valere 47, l'unica
/// domanda utile e' "su cosa ti stai basando?". Qui c'e' la risposta, riga per
/// riga: la prestazione, quando, quanto pesa, e che indice suggerirebbe da
/// sola.
///
/// Toccando una riga si apre la corsa da cui viene, quando ce n'e' una: i
/// personali dichiarati a mano non hanno una corsa dietro.
class _EvidenceList extends StatelessWidget {
  const _EvidenceList({required this.samples});

  final List<WeightedSample> samples;

  /// Quante righe mostrare. Oltre la decima si entra nella coda di
  /// prestazioni che pesano quasi zero: allungare la lista non informa, fa
  /// solo scorrere.
  static const int maxRighe = 10;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final List<WeightedSample> mostrate =
        samples.length > maxRighe ? samples.sublist(0, maxRighe) : samples;

    final int nascoste = samples.length - mostrate.length;
    final String coda = nascoste == 0
        ? ''
        : tr('Ci sono anche {nascoste} prove più leggere, non elencate. ', <String, Object?>{'nascoste': nascoste});

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        InsetList(
          children: <Widget>[
            for (final WeightedSample s in mostrate)
              AppListRow(
                title: s.sample.label ??
                    formatDistanceWithUnit(s.sample.meters),
                subtitle: '${formatDuration(Duration(seconds: s.sample.seconds))}'
                    '  ·  ${s.sample.source.label}  ·  '
                    '${quandoACalendario(s.sample.date)}',
                onTap: s.sample.activityId == null
                    ? null
                    : () => Navigator.of(context).pushNamed(
                          AppRoutes.activityDetail,
                          arguments: s.sample.activityId,
                        ),
                showChevron: s.sample.activityId != null,
                trailing: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      s.rawIndex.toStringAsFixed(1),
                      style: AppText.number(16, color: p.ink),
                    ),
                    const SizedBox(height: 5),
                    _WeightBar(weight: s.weight),
                  ],
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 8),
          child: Text(
            tr("Il numero è l'indice che quella prova, da sola, suggerirebbe. La barra "
                "sotto è quanto pesa: scende con il tempo e con l'incertezza di come è "
                "stata misurata. {coda}L'indice non è la media di questi numeri: è dove "
                'sono arrivate, una conferma alla volta.', <String, Object?>{'coda': coda}),
            style: AppText.caption.copyWith(color: p.inkFaint),
          ),
        ),
      ],
    );
  }
}

/// Barretta che mostra il peso di una prestazione, da 0 a 1.
class _WeightBar extends StatelessWidget {
  const _WeightBar({required this.weight});

  final double weight;

  static const double fullWidth = 46;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final double fraction = weight.clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: fullWidth,
          height: 4,
          child: Stack(
            children: <Widget>[
              Container(
                decoration: BoxDecoration(
                  color: p.separator,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              FractionallySizedBox(
                widthFactor: fraction < 0.04 ? 0.04 : fraction,
                child: Container(
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 3),
        Text(
          tr('peso {fraction}%', <String, Object?>{'fraction': (fraction * 100).round()}),
          style: AppText.caption.copyWith(color: p.inkFaint, fontSize: 11),
        ),
      ],
    );
  }
}

class _BiasCard extends StatelessWidget {
  const _BiasCard({required this.bias});

  final Estimate<double> bias;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);

    // La posizione sulla barra: -6 punti = velocista puro, +6 = fondista.
    final double position = ((bias.value + 6) / 12).clamp(0.0, 1.0);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            bias.note ?? '',
            style: AppText.body.copyWith(color: p.ink),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double width = constraints.maxWidth;
              return SizedBox(
                height: 26,
                child: Stack(
                  children: <Widget>[
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 10,
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          gradient: LinearGradient(
                            colors: <Color>[p.blue, p.separator, p.accent],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: (width - 14) * position,
                      top: 4,
                      child: Container(
                        width: 14,
                        height: 18,
                        decoration: BoxDecoration(
                          color: p.ink,
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Text(tr('Velocista'),
                  style: AppText.caption.copyWith(color: p.inkFaint)),
              const Spacer(),
              Text(tr('Fondista'),
                  style: AppText.caption.copyWith(color: p.inkFaint)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            tr('Fiducia {confidenceLabel}. Serve molta più evidenza per dire che tipo sei '
                'che per stimare il tuo ritmo: finché non ci sono prove su distanze '
                'diverse, questa riga vale poco.', <String, Object?>{'confidenceLabel': bias.confidenceLabel}),
            style: AppText.caption.copyWith(color: p.inkFaint),
          ),
        ],
      ),
    );
  }
}

class _MethodCard extends StatelessWidget {
  const _MethodCard();

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 13, 15, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline, size: 18, color: p.inkFaint),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              tr("L'indice nasce dalle tue prestazioni, pesate per quanto sono affidabili: "
                  'una gara conta più di un tratto veloce dentro una corsa normale, e una '
                  'corsa che hai dichiarato facile non conta quasi niente. Nessuna singola '
                  'giornata può spostarlo di molto: serve conferma. E non scende perché hai '
                  'corso piano, ma solo se passano settimane senza prove.'),
              style: AppText.caption.copyWith(color: p.inkFaint),
            ),
          ),
        ],
      ),
    );
  }
}


/// Un riquadro del carico: etichetta, numero, barretta colorata.
class _LoadTile extends StatelessWidget {
  const _LoadTile({
    required this.label,
    required this.value,
    required this.note,
    required this.fill,
    required this.color,
    this.valueColor,
  });

  final String label;
  final String value;
  final String note;
  final double fill;
  final Color color;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppText.label.copyWith(color: p.inkSoft)),
          const SizedBox(height: 2),
          Text(value, style: AppText.number(30, color: valueColor ?? p.ink)),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: fill.clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: p.surfaceElevated,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            note,
            style: AppText.caption.copyWith(color: p.inkFaint, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

/// Il colore di una zona di passo: lo stesso codice dei blocchi.
Color zoneColor(TrainingZone z) {
  switch (z) {
    case TrainingZone.recovery:
      return WorkoutColors.recovery;
    case TrainingZone.easy:
      return WorkoutColors.easy;
    case TrainingZone.steady:
      return WorkoutColors.long;
    case TrainingZone.marathon:
      return WorkoutColors.steady;
    case TrainingZone.threshold:
      return WorkoutColors.work;
    case TrainingZone.tenK:
    case TrainingZone.fiveK:
      return WorkoutColors.race;
    case TrainingZone.interval:
    case TrainingZone.repetition:
      return const Color(0xFFB14BFF);
  }
}

/// Una zona di passo: tratto colorato, nome, a cosa serve, il ritmo.
class _ZoneRow extends StatelessWidget {
  const _ZoneRow({required this.zone});

  final ZonePace zone;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              width: 8,
              decoration: BoxDecoration(
                color: zoneColor(zone.zone),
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
                    zone.label,
                    style: AppText.body.copyWith(
                      color: p.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    zone.purpose,
                    style: AppText.caption.copyWith(color: p.inkSoft),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Center(
              child: Text(
                '${formatPace(zone.range.low)}–${formatPace(zone.range.high)}',
                style: AppText.number(20, color: p.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Le previsioni di gara a quadretti, due per riga.
class _PredictionGrid extends StatelessWidget {
  const _PredictionGrid({required this.predictions});

  final List<RacePrediction> predictions;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final List<Widget> righe = <Widget>[];
    for (int i = 0; i < predictions.length; i += 2) {
      righe.add(Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: _tile(p, predictions[i])),
            const SizedBox(width: 8),
            Expanded(
              child: i + 1 < predictions.length
                  ? _tile(p, predictions[i + 1])
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ));
    }
    return Column(children: righe);
  }

  Widget _tile(AppPalette p, RacePrediction r) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            r.distance.label.toUpperCase(),
            style: AppText.label.copyWith(color: p.inkSoft),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatDuration(Duration(seconds: r.seconds)),
              style: AppText.number(32, color: p.ink),
            ),
          ),
          Text(
            formatPaceWithUnit(r.paceSecPerKm),
            style: AppText.caption.copyWith(color: p.inkSoft),
          ),
          Text(
            tr('fra {formatDuration} e {formatDuration2}', <String, Object?>{'formatDuration': formatDuration(Duration(seconds: r.bestCaseSeconds)), 'formatDuration2': formatDuration(Duration(seconds: r.worstCaseSeconds))}),
            style: AppText.caption.copyWith(color: p.inkFaint, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
