import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/routes.dart';
import '../app/tokens.dart';
import '../models/effort.dart';
import '../models/lap.dart';
import '../models/running_activity.dart';
import '../models/running_shoe.dart';
import '../models/workout_step.dart';
import '../providers/activity_provider.dart';
import '../providers/shoe_provider.dart';
import '../services/cadence.dart';
import '../services/calorie_estimate.dart';
import '../services/elevation_service.dart';
import '../services/heart_rate.dart';
import '../services/pace_zone_engine.dart';
import '../services/run_profile.dart';
import '../services/confronto_sedute.dart';
import '../services/records_service.dart';
import '../services/recupero_cuore.dart';
import '../services/session_classifier.dart';
import '../utils/formatters.dart';
import '../services/warmup_check.dart';
import '../widgets/app_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/faccine.dart';
import '../widgets/heart_zones_view.dart';
import '../widgets/inset_list.dart';
import '../widgets/lap_table.dart';
import '../widgets/metric_card.dart';
import '../widgets/run_profile_chart.dart';
import '../providers/settings_provider.dart';
import '../services/map_tile_service.dart';
import '../widgets/route_map.dart';
import '../widgets/route_shape.dart';
import '../widgets/workout_blocks.dart';
import 'activity_history_screen.dart' show intensityColor;
import '../l10n/lingua.dart';

/// Dettaglio di una attivita' salvata.
class ActivityDetailScreen extends StatelessWidget {
  const ActivityDetailScreen({super.key, required this.activityId});

  final String activityId;

  @override
  Widget build(BuildContext context) {
    final ActivityProvider provider = context.watch<ActivityProvider>();
    final ShoeProvider shoes = context.watch<ShoeProvider>();

    final RunningActivity? activity = provider.byId(activityId);
    final AppPalette p = AppPalette.of(context);

    if (activity == null) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Attivita'))),
        body: EmptyState(
          icon: Icons.search_off,
          title: tr('Attivita non trovata'),
          message: tr('Potrebbe essere stata eliminata.'),
        ),
      );
    }

    final RunningShoe? shoe = shoes.byId(activity.shoeId);
    final List<DistanceRecord> held = provider.recordsHeldBy(activity.id);
    final double? carico = provider.loadOf(activity);
    // Un allenamento avviato e poi non fatto si legge come corsa libera: i
    // suoi parziali non sono ripetute, e "solo lavoro" non vuol dire niente.
    final bool isWorkout = activity.isStructuredWorkout;

    // Il passo dei soli tratti di lavoro. In una seduta a fasi e' il numero
    // che conta: il passo medio mescola ripetute e recuperi e non dice ne'
    // l'uno ne' l'altro. Nella soglia 2 x 1,6 km di prova: 6:05 di media,
    // 4:32 sul lavoro.
    double metriLavoro = 0;
    int secondiLavoro = 0;
    for (final Lap l in activity.laps) {
      if (!isWorkout) break;
      if (l.stepKind != StepType.interval.storageKey) continue;
      metriLavoro += l.distanceMeters;
      secondiLavoro += l.durationSeconds;
    }
    final double? passoLavoro = (metriLavoro >= 200 && secondiLavoro > 0)
        ? secondiLavoro / (metriLavoro / 1000.0)
        : null;

    // Cosa e' stata davvero questa seduta, guardando i passi corsi e non il
    // nome che aveva sul programma.
    final ElevationSummary dislivello =
        const ElevationService().of(activity.route);
    final List<ProfileSample> profilo = RunProfile.of(
      activity.route,
      heartRate: activity.heartRateSamples,
    );

    // Il battito: media, massimo e tempo nelle zone, se c'era la fascia.
    final HeartZones? zoneCardio = provider.heartZones;
    final List<int>? tempoNelleZone =
        (zoneCardio == null || activity.heartRateSamples.isEmpty)
            ? null
            : HeartRateStats.secondsInZones(
                activity.heartRateSamples, zoneCardio);
    final double? cadenza = Cadence.average(activity.route);
    final int? passiTotali = Cadence.totalSteps(activity.route);

    // Le calorie: servono il peso e la salita. Sul tapis roulant la salita
    // non c'e' (non c'e' tracciato), e va bene cosi'.
    final double? peso = provider.athleteProfile.weightKg;
    final int? calorie = CalorieEstimate.kcal(
      weightKg: peso,
      meters: activity.distanceMeters,
      seconds: activity.durationSeconds,
      climbMeters: dislivello.isKnown ? dislivello.gainMeters : 0,
    );

    final SessionAnalysis? analysis = provider.analysisOf(activity);
    final WarmupReading? riscaldamento = provider.warmupFor(activity);
    final RecuperoSeduta? recupero = provider.recuperoDi(activity);
    final ConfrontoSedute? confronto = provider.confrontoDi(activity);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 44,
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: <Widget>[
          IconButton(
            tooltip: tr('Condividi'),
            icon: Icon(Icons.ios_share, color: p.blue),
            onPressed: () => Navigator.of(context).pushNamed(
              AppRoutes.share,
              arguments: activity.id,
            ),
          ),
          IconButton(
            tooltip: tr('Elimina'),
            icon: Icon(Icons.delete_outline, color: p.red),
            onPressed: () => _confirmDelete(context, provider, activity),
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
            // Che seduta e' stata davvero, col suo colore: lo stesso tratto
            // dello storico.
            if (analysis != null) ...<Widget>[
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: intensityColor(analysis.intensity),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    analysis.intensity.label.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: WorkoutColors.card,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(
              activity.nomeMostrato,
              style: AppText.largeTitle.copyWith(color: p.ink),
            ),
            const SizedBox(height: 5),
            Text(
              tr('{formatDateLong}, ore {formatTimeShort}', <String, Object?>{'formatDateLong': formatDateLong(activity.startTime), 'formatTimeShort': formatTimeShort(activity.startTime)}),
              style: AppText.caption.copyWith(color: p.inkFaint),
            ),
            if (activity.workoutSkipped) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                tr('Era previsto: {skippedWorkoutName} - non fatto', <String, Object?>{'skippedWorkoutName': activity.skippedWorkoutName}),
                style: AppText.caption.copyWith(color: p.orange),
              ),
            ],
            const SizedBox(height: 16),

            // ------------------------------------------------- numeri chiave
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: MetricCard(
                    label: tr('Distanza'),
                    value: formatDistance(activity.distanceMeters),
                    unit: 'km',
                    valueFontSize: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MetricCard(
                    label: tr('Durata'),
                    value: formatDuration(activity.duration),
                    valueFontSize: 28,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: MetricCard(
                    label: tr('Passo medio'),
                    value: formatPace(activity.averagePaceSecondsPerKm),
                    unit: '/km',
                    valueFontSize: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: passoLavoro != null
                      ? MetricCard(
                          label: tr('Solo lavoro'),
                          value: formatPace(passoLavoro),
                          unit: '/km',
                          valueFontSize: 28,
                          valueColor: p.accent,
                        )
                      : MetricCard(
                          label: isWorkout ? tr('Parziali') : tr('Giri'),
                          value: '${activity.laps.length}',
                          valueFontSize: 28,
                        ),
                ),
              ],
            ),

            // ------------------------------------------------- le calorie
            //
            // Senza peso non c'e' un numero da dare: il riquadro c'e' lo
            // stesso e porta al profilo, cosi' si capisce cosa manca invece
            // di non vedere niente.
            const SizedBox(height: 12),
            MetricCard(
              label: tr('Calorie'),
              value: calorie == null ? '--' : formatThousands(calorie),
              unit: calorie == null ? null : 'kcal',
              secondary: calorie == null
                  ? tr('Inserisci il tuo peso nel profilo')
                  : tr('Stima dal peso e dalla salita'),
              valueFontSize: 28,
              onTap: calorie == null
                  ? () => Navigator.of(context).pushNamed(AppRoutes.profile)
                  : null,
            ),

            // ------------------------------------------------- la cadenza
            //
            // Quanti appoggi al minuto. Non dice se si andava forte - dice COME
            // si correva: due persone allo stesso passo, una a 155 e una a 175,
            // stanno facendo due cose diverse.
            //
            // Compare solo se c'e': i telefoni senza sensore di passo esistono,
            // il permesso si puo' negare, e le corse registrate prima di questa
            // versione non ce l'hanno. Un riquadro con "--" dentro sarebbe
            // peggio di nessun riquadro.
            if (cadenza != null) ...<Widget>[
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: MetricCard(
                      label: tr('Cadenza'),
                      value: '${cadenza.round()}',
                      unit: tr('passi/min'),
                      valueFontSize: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: MetricCard(
                      label: tr('Passi'),
                      value: passiTotali == null
                          ? '--'
                          : formatThousands(passiTotali),
                      valueFontSize: 28,
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 8),
                child: Text(
                  tr("I passi li conta il sensore del telefono, non il GPS: è l'unica misura "
                      'qui dentro che i satelliti non possono sbagliare. Ne conta qualcuno in '
                      'meno del vero, e quanto in meno dipende da dove tieni il telefono - in '
                      'mano, in tasca, in fascia. Quindi guarda come cambia fra le tue corse, '
                      "non il confronto con l'orologio di un altro."),
                  style: AppText.caption.copyWith(color: p.inkFaint),
                ),
              ),
            ],

            // ------------------------------------- com'e' andata, metro per metro
            //
            // La tabella dei giri dice il passo di ogni chilometro, e va bene
            // per un lento regolare. Non serve per capire DENTRO un
            // chilometro: una ripetuta da 400 metri sparisce nella media del
            // suo chilometro, e un calo negli ultimi due minuti pure.
            if (RunProfile.canDraw(profilo)) ...<Widget>[
              SectionTitle(tr('Come è andata')),
              AppCard(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                child: RunProfileChart(profile: profilo),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 8),
                child: Text(
                  RunProfile.mostlyFromSpeed(profilo)
                      ? tr('In alto si corre forte. Tieni il dito sul grafico per leggere un punto '
                            'preciso. Dove la linea si interrompe il passo non si poteva dire: una '
                            'sosta, o un buco di segnale.')
                      : tr('In alto si corre forte. Questa corsa è stata registrata prima che Falcata '
                            'ricavasse il passo dalla velocità del chip, quindi qui viene dalle '
                            "posizioni: la linea è più mossa di com'eri tu, e gran parte di quei "
                            'picchi sono il GPS che balla. Le corse nuove hanno la linea pulita.'),
                  style: AppText.caption.copyWith(color: p.inkFaint),
                ),
              ),
            ],

            // ----------------------------------------------------- il battito
            if (activity.heartRateAverage != null) ...<Widget>[
              SectionTitle(tr('Battito')),
              Row(
                children: <Widget>[
                  Expanded(
                    child: MetricCard(
                      label: tr('Medio'),
                      value: '${activity.heartRateAverage}',
                      unit: 'bpm',
                      valueFontSize: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: MetricCard(
                      label: tr('Massimo'),
                      value: activity.heartRateMax == null
                          ? '--'
                          : '${activity.heartRateMax}',
                      unit: 'bpm',
                      valueFontSize: 28,
                    ),
                  ),
                ],
              ),
              if (riscaldamento != null) ...<Widget>[
                const SizedBox(height: 12),
                _WarmupCard(reading: riscaldamento),
              ],
              if (recupero != null) ...<Widget>[
                const SizedBox(height: 12),
                _RecuperoCard(
                  recupero: recupero,
                  dalSolito: provider.recuperoDalSolito(activity),
                ),
              ],
              if (tempoNelleZone != null && zoneCardio != null) ...<Widget>[
                const SizedBox(height: 12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        tr('TEMPO NELLE ZONE'),
                        style: AppText.label.copyWith(color: p.inkFaint),
                      ),
                      const SizedBox(height: 10),
                      HeartZonesBars(
                        secondsInZones: tempoNelleZone,
                        zones: zoneCardio,
                      ),
                    ],
                  ),
                ),
              ],
              if (zoneCardio != null &&
                  provider.heartBasics?.maxMeasured != true)
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 8),
                  child: Text(
                    tr("Zone calcolate su un massimo stimato ({max}): dall'età, alzato se nelle "
                        'corse hai toccato di più. Se conosci il tuo, scrivilo in Impostazioni > '
                        'Fascia cardio.', <String, Object?>{'max': zoneCardio.max}),
                    style: AppText.caption.copyWith(color: p.inkFaint),
                  ),
                ),
            ],

            // ------------------------------- rispetto alle sedute uguali
            if (confronto != null) ...<Widget>[
              SectionTitle(tr('Rispetto alle sedute uguali')),
              _ConfrontoCard(confronto: confronto),
            ],

            // ----------------------------------------- percorso e dislivello
            //
            // La traccia GPS veniva registrata e salvata da sempre, e non si
            // vedeva da nessuna parte. Riconoscere il proprio giro e' il primo
            // motivo per cui si riapre una corsa di tre mesi fa.
            if (RouteShape.canDraw(activity.route)) ...<Widget>[
              SectionTitle(tr('Il giro')),
              AppCard(
                padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
                child: Column(
                  children: <Widget>[
                    // Il disegno del giro, oppure la mappa vera se l'hai
                    // accesa (e se questa build ha la chiave TomTom). Il
                    // disegno non usa rete e c'e' sempre; la mappa parte
                    // da li' e ci aggiunge i riquadri quando arrivano.
                    if (context.watch<SettingsProvider>().settings.mapEnabled &&
                        MapTileService.disponibile)
                      RouteMap(route: activity.route)
                    else
                      RouteShape(route: activity.route),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(Icons.circle, size: 9, color: p.green),
                        const SizedBox(width: 5),
                        Text(tr('Partenza'),
                            style:
                                AppText.caption.copyWith(color: p.inkFaint)),
                        const SizedBox(width: 14),
                        Icon(Icons.circle_outlined, size: 9, color: p.ink),
                        const SizedBox(width: 5),
                        Text(tr('Arrivo'),
                            style:
                                AppText.caption.copyWith(color: p.inkFaint)),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            if (dislivello.isKnown) ...<Widget>[
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: MetricCard(
                      label: tr('Salita'),
                      value: dislivello.isFlat
                          ? '--'
                          : '${dislivello.gainMeters.round()}',
                      unit: dislivello.isFlat ? tr('pianeggiante') : 'm',
                      valueFontSize: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: MetricCard(
                      label: tr('Discesa'),
                      value: dislivello.isFlat
                          ? '--'
                          : '${dislivello.lossMeters.round()}',
                      unit: dislivello.isFlat ? '' : 'm',
                      valueFontSize: 28,
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 8),
                child: Text(
                  tr('Il dislivello viene dal GPS, non da un barometro: è un numero indicativo. '
                      "Le oscillazioni sotto i tre metri sono scartate, altrimenti un'ora in "
                      'pianura risulterebbe una salita di seicento metri fatta solo di errore.'),
                  style: AppText.caption.copyWith(color: p.inkFaint),
                ),
              ),
            ],

            // ------------------------------------------------------ record
            if (held.isNotEmpty) ...<Widget>[
              const SizedBox(height: 14),
              _RecordsHeld(records: held),
            ],

            // ---------------------------------------------------- parziali
            SectionTitle(isWorkout ? tr('Parziali') : tr('Giri')),
            LapTable(laps: activity.laps, showStepColumn: isWorkout),

            // ------------------------------------------------------- note
            //
            // Quello che i numeri non dicono: perche' e' andata cosi'. Si
            // scrive a fine corsa, ma si puo' aggiungere o correggere qui in
            // qualunque momento. Arriva intero nel testo per il coach.
            SectionTitle(tr('Note')),
            AppCard(
              onTap: () => _editNote(context, provider, activity),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        if (activity.satisfaction != null) ...<Widget>[
                          Row(
                            children: <Widget>[
                              Icon(
                                iconaFaccina(activity.satisfaction!),
                                size: 22,
                                color: coloreFaccina(activity.satisfaction!, p),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                activity.satisfaction!.label,
                                style: AppText.row.copyWith(color: p.ink),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (activity.temperature != null) ...<Widget>[
                          Text(
                            tr('Tempo: {tempo}', <String, Object?>{'tempo': activity.temperature!.label.toLowerCase()}),
                            style: AppText.caption.copyWith(color: p.inkFaint),
                          ),
                          const SizedBox(height: 4),
                        ],
                        if (activity.coachSummary != null) ...<Widget>[
                          Text(
                            tr('Riepilogo del coach (AI)'),
                            style: AppText.caption.copyWith(color: p.inkFaint),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            activity.coachSummary!,
                            style: AppText.body.copyWith(color: p.inkSoft),
                          ),
                          const SizedBox(height: 10),
                        ],
                        Text(
                          _haNote(activity)
                              ? _testoNote(activity)
                              : tr("Tocca per scrivere com'è andata e che tempo faceva."),
                          style: AppText.body.copyWith(
                            color: _haNote(activity) ? p.ink : p.inkFaint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.edit_outlined, size: 18, color: p.inkFaint),
                ],
              ),
            ),

            // ------------------------------------------------ informazioni
            SectionTitle(tr('Informazioni')),
            InsetList(
              children: <Widget>[
                AppListRow(
                  title: tr('Tipo'),
                  value: activity.workoutSkipped
                      ? ActivityType.free.label
                      : activity.type.label,
                  showChevron: false,
                ),
                // Il caso vero: avvii il 4 x 1000, a meta' capisci che non e'
                // giornata e finisci piano. Si dice qui (o a fine corsa), e
                // la corsa smette di contare come una seduta di ripetute.
                if (activity.type == ActivityType.workout)
                  AppListRow(
                    title: tr('Il lavoro previsto'),
                    subtitle: activity.workoutSkipped
                        ? tr("Contata come corsa libera. Tocca se invece l'hai fatto.")
                        : tr("Tocca se non l'hai fatto: la conto come corsa libera."),
                    value: activity.workoutSkipped ? tr('Non fatto') : tr('Fatto'),
                    valueColor: activity.workoutSkipped ? p.orange : p.ink,
                    onTap: () => _toggleWorkoutDone(context, provider, activity),
                  ),
                AppListRow(
                  title: tr('Scarpa'),
                  subtitle: shoe == null ? tr('Tocca per assegnarla') : null,
                  value: shoe?.displayName ?? tr('Nessuna'),
                  onTap: () => _changeShoe(context, provider, shoes, activity),
                ),
                if (analysis != null)
                  AppListRow(
                    title: tr('Intensità reale'),
                    subtitle: analysis.explanation,
                    value: analysis.intensity.label,
                    valueColor: analysis.intensity.countsAsQuality
                        ? p.accent
                        : p.ink,
                    showChevron: false,
                  ),
                AppListRow(
                  title: tr('Era una gara o un test'),
                  subtitle: activity.declared == null
                      ? tr('Se lo era, dillo: pesa più del doppio nella stima della forma')
                      : activity.declared!.description,
                  value: activity.declared?.label ?? tr('No'),
                  valueColor:
                      activity.declared == null ? null : p.accent,
                  onTap: () => _changeDeclared(context, provider, activity),
                ),
                if (activity.feedback != null)
                  AppListRow(
                    title: tr('Fatica percepita'),
                    subtitle: activity.feedback!.rpeLabel,
                    value: '${activity.rpe}/10',
                    showChevron: false,
                  ),
                if (activity.feedback?.legs != null)
                  AppListRow(
                    title: tr('Gambe'),
                    value: activity.feedback!.legs!.label,
                    showChevron: false,
                  ),
                if (activity.reportedPain)
                  AppListRow(
                    title: tr('Dolore segnalato'),
                    subtitle: tr('Il motore non propone qualità finché non passa.'),
                    value: tr('sì'),
                    valueColor: p.red,
                    showChevron: false,
                  ),
                // IL CARICO
                //
                // Il motore lo calcola per decidere la prontezza, ma finche'
                // non si vede e' un numero che nessuno puo' contestare. Qui
                // sta accanto alla distanza e al tempo, che e' il suo posto:
                // sono tre modi di dire quanto e' costata la stessa corsa.
                if (carico != null)
                  AppListRow(
                    title: tr('Carico'),
                    subtitle: tr("100 punti = un'ora a ritmo soglia. Conta l'intensità, non i chilometri."),
                    value: carico.round().toString(),
                    showChevron: false,
                  ),
                // "Punti GPS: 0" su una corsa inserita a mano sembra un
                // guasto, non una scelta. Su quelle la riga sparisce e al suo
                // posto c'e' la spiegazione, piu' sotto.
                if (!activity.distanzaDalNastro)
                  AppListRow(
                    title: tr('Punti GPS registrati'),
                    value: '${activity.route.length}',
                    showChevron: false,
                  ),
                if (activity.tapis)
                  AppListRow(
                    title: tr('Sul tapis roulant'),
                    subtitle: tr('Tempo e battito li ha misurati Falcata, la '
                        'distanza viene dalla velocità del nastro. Questi '
                        'chilometri contano nel volume della settimana, nel '
                        'carico e sul consumo delle scarpe. Non contano per '
                        "l'indice di forma, per i passi del piano e per i "
                        'record: un nastro tarato male non si può smascherare '
                        'da qui.'),
                    showChevron: false,
                  ),
                if (activity.type.isManual)
                  AppListRow(
                    title: tr('Inserita a mano'),
                    subtitle: tr('Durata e distanza le hai scritte tu, leggendole dal display. Questi '
                                  'chilometri contano nel volume della settimana, nel carico e sul consumo '
                                  "delle scarpe. Non contano per l'indice di forma, per i passi del piano e "
                                  'per i record sulle distanze: la distanza la dichiara il nastro, e un '
                                  'nastro tarato male non si può smascherare da qui.'),
                    showChevron: false,
                  ),
                if (activity.dynamics?.cadenceSpm != null)
                  AppListRow(
                    title: tr('Cadenza'),
                    value: tr('{cadenceSpm} passi/min', <String, Object?>{'cadenceSpm': activity.dynamics!.cadenceSpm}),
                    showChevron: false,
                  ),
              ],
            ),

            if (activity.heartRateAverage == null &&
                !activity.type.isManual) ...<Widget>[
              const SizedBox(height: 14),
              AppCard(
                padding: const EdgeInsets.fromLTRB(14, 13, 15, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.favorite_border, size: 18, color: p.inkFaint),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tr('Niente battito in questa corsa. Con una fascia cardio collegata '
                            '(Impostazioni > Fascia cardio) qui trovi battito medio, massimo e tempo '
                            'nelle zone.'),
                        style: AppText.caption.copyWith(color: p.inkFaint),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    ActivityProvider provider,
    RunningActivity activity,
  ) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr("Eliminare l'attivita?")),
        content: Text(
            tr('I chilometri verranno scalati anche dalla scarpa associata.')),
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
    await provider.remove(activity.id);
    if (!context.mounted) return;
    Navigator.of(context).pop();
  }

  /// Chiede se questa uscita era una gara, un test, o niente di speciale.
  ///
  /// E' una dichiarazione, non una deduzione: il motore non prova a
  /// indovinarlo dai dati. Una corsa tirata puo' essere una gara o solo una
  /// giornata buona, e la differenza la sa solo chi l'ha corsa.
  Future<void> _changeDeclared(
    BuildContext context,
    ActivityProvider provider,
    RunningActivity activity,
  ) async {
    final String? choice = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => SimpleDialog(
        title: Text(tr("Cos'era questa uscita?")),
        children: <Widget>[
          for (final EffortKind kind in EffortKind.values)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(kind.storageKey),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(kind.label),
                subtitle: Text(kind.description),
                trailing: activity.declared == kind
                    ? const Icon(Icons.check)
                    : null,
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop('__none__'),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Niente di speciale')),
              subtitle: Text(
                  tr("Un'uscita normale: conta come tutte le altre.")),
              trailing:
                  activity.declared == null ? const Icon(Icons.check) : null,
            ),
          ),
        ],
      ),
    );

    if (choice == null) return;
    if (choice == '__none__') {
      await provider.update(activity.copyWith(clearDeclared: true));
      return;
    }
    final EffortKind? kind = EffortKindInfo.fromStorage(choice);
    if (kind == null) return;
    await provider.update(activity.copyWith(declared: kind));
  }

  Future<void> _changeShoe(
    BuildContext context,
    ActivityProvider provider,
    ShoeProvider shoes,
    RunningActivity activity,
  ) async {
    final List<RunningShoe> available = shoes.activeShoes;
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(tr('Nessuna scarpa disponibile: aggiungila da Scarpe.'))),
      );
      return;
    }

    final String? selected = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr('Quali scarpe hai usato?')),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: available.length,
            itemBuilder: (BuildContext c, int index) {
              final RunningShoe shoe = available[index];
              return ListTile(
                leading: const Icon(Icons.directions_walk_rounded),
                title: Text(shoe.displayName),
                subtitle: Text('${shoe.totalKm.toStringAsFixed(0)} km'),
                selected: shoe.id == activity.shoeId,
                onTap: () => Navigator.of(ctx).pop(shoe.id),
              );
            },
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('__none__'),
            child: Text(tr('Nessuna')),
          ),
        ],
      ),
    );

    if (selected == null) return;
    if (selected == '__none__') {
      await provider.update(activity.copyWith(clearShoe: true));
    } else {
      await provider.update(activity.copyWith(shoeId: selected));
    }
  }
}

/// Targhetta con le distanze per cui questa corsa detiene il record.
///
/// Non compare nulla se la corsa non detiene nessun primato: e' un premio,
/// non una sezione fissa.
bool _haNote(RunningActivity a) =>
    (a.note?.trim().isNotEmpty ?? false) ||
    (a.feedback?.note?.trim().isNotEmpty ?? false);

/// Le note della corsa. Quelle scritte a fine corsa stanno nell'attivita';
/// quelle delle corse inserite a mano, nella fatica dichiarata: si mostrano
/// tutte e due, senza perderne nessuna.
String _testoNote(RunningActivity a) => <String>[
      if (a.feedback?.note?.trim().isNotEmpty ?? false) a.feedback!.note!.trim(),
      if (a.note?.trim().isNotEmpty ?? false) a.note!.trim(),
    ].join('\n\n');

/// "Il lavoro non l'ho fatto", o il contrario, dopo la corsa.
///
/// Non si butta via niente: il nome dell'allenamento resta nell'attivita',
/// e un secondo tocco rimette tutto com'era.
Future<void> _toggleWorkoutDone(
  BuildContext context,
  ActivityProvider provider,
  RunningActivity activity,
) async {
  final bool saltato = activity.workoutSkipped;
  final String previsto = activity.skippedWorkoutName ?? activity.name;
  final bool? conferma = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(saltato ? tr("L'hai fatto, invece?") : tr('Non hai fatto "{previsto}"?', <String, Object?>{'previsto': previsto})),
      content: Text(
        saltato
            ? tr('Torna a essere "{previsto}": i tratti di lavoro contano di nuovo come '
                  "ripetute, anche per l'indice di forma.", <String, Object?>{'previsto': previsto})
            : tr('La conto come corsa libera. I tratti di lavoro non vengono letti come '
                  "ripetute, quindi non abbassano l'indice di forma, e il coach sa che il "
                  "lavoro previsto non c'è stato. Si può sempre tornare indietro."),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(tr('Annulla')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(saltato ? tr("Sì, l'ho fatto") : tr("Non l'ho fatto")),
        ),
      ],
    ),
  );
  if (conferma != true) return;
  await provider.update(saltato
      ? activity.copyWith(name: previsto, clearSkippedWorkout: true)
      : activity.copyWith(name: tr('Corsa libera'), skippedWorkoutName: previsto));
}

Future<void> _editNote(
  BuildContext context,
  ActivityProvider provider,
  RunningActivity activity,
) async {
  final TextEditingController testo =
      TextEditingController(text: activity.note ?? '');
  FeltTemperature? tempo = activity.temperature;
  RunSatisfaction? faccina = activity.satisfaction;
  final AppPalette p = AppPalette.of(context);

  final bool? salva = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext ctx) => StatefulBuilder(
      builder: (BuildContext ctx, StateSetter setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenSide,
          20,
          AppSpacing.screenSide,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(tr('Note'), style: AppText.title.copyWith(color: p.ink)),
            const SizedBox(height: 14),
            Text(tr("COM'È ANDATA"),
                style: AppText.label.copyWith(color: p.inkFaint)),
            const SizedBox(height: 4),
            FaccineRow(
              selected: faccina,
              onChanged: (RunSatisfaction? s) => setSheet(() => faccina = s),
            ),
            const SizedBox(height: 12),
            Text(tr('IL TEMPO'), style: AppText.label.copyWith(color: p.inkFaint)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final FeltTemperature t in FeltTemperature.values)
                  ChoiceChip(
                    label: Text(t.label),
                    selected: tempo == t,
                    onSelected: (bool on) =>
                        setSheet(() => tempo = on ? t : null),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: testo,
              minLines: 3,
              maxLines: 8,
              maxLength: 600,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: tr("Com'è andata, cosa ti ha limitato..."),
                filled: true,
                fillColor: p.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.small),
                  borderSide: BorderSide.none,
                ),
              ),
              style: AppText.body.copyWith(color: p.ink),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 50,
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                ),
                child: Text(tr('Salva')),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  final String pulito = testo.text.trim();
  testo.dispose();
  if (salva != true) return;
  await provider.update(activity.copyWith(
    note: pulito.isEmpty ? null : pulito,
    clearNote: pulito.isEmpty,
    temperature: tempo,
    clearTemperature: tempo == null,
    satisfaction: faccina,
    clearSatisfaction: faccina == null,
  ));
}

class _RecordsHeld extends StatelessWidget {
  const _RecordsHeld({required this.records});

  final List<DistanceRecord> records;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);

    return Container(
      // Tinta unita: la sfumatura rosso-arancio era del tema di prima.
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        color: p.accent,
      ),
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.emoji_events_rounded,
                  size: 22, color: p.onAccent),
              const SizedBox(width: 10),
              Text(
                records.length == 1
                    ? tr('Record personale')
                    : tr('Record personali'),
                style: AppText.title.copyWith(
                  color: p.onAccent,
                  fontSize: 17,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final DistanceRecord record in records)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      record.distance.label,
                      style: AppText.row.copyWith(color: p.onAccent),
                    ),
                  ),
                  Text(
                    formatDuration(Duration(seconds: record.seconds)),
                    style: AppText.number(19, color: p.onAccent),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}


/// Il controllo nel riscaldamento di questa corsa.
class _WarmupCard extends StatelessWidget {
  const _WarmupCard({required this.reading});

  final WarmupReading reading;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final WarmupVerdictKind? esito = reading.verdict;
    final Color colore;
    final String titolo;
    switch (esito) {
      case WarmupVerdictKind.tired:
        colore = WorkoutColors.race;
        titolo = tr('Cuore stanco');
        break;
      case WarmupVerdictKind.attention:
        colore = WorkoutColors.steady;
        titolo = tr("Un segnale da tenere d'occhio");
        break;
      case WarmupVerdictKind.ok:
        colore = WorkoutColors.long;
        titolo = tr('Cuore nella norma');
        break;
      case WarmupVerdictKind.learning:
      case null:
        colore = WorkoutColors.easy;
        titolo = tr('Sto imparando il tuo riscaldamento');
        break;
    }
    final List<String> confronto = <String>[
      if (reading.hrRise != null)
        tr('battito {reading}{reading2} rispetto al solito', <String, Object?>{'reading': reading.hrRise! >= 0 ? '+' : '', 'reading2': reading.hrRise!.round()}),
      if (reading.alphaDrop != null)
        tr('variabilità {reading} del solito', <String, Object?>{'reading': reading.alphaDrop! > 0 ? tr('più bassa') : tr('come o più alta')}),
    ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: colore, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr('CONTROLLO DEL RISCALDAMENTO'),
                  style: AppText.label.copyWith(color: p.inkSoft),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            titolo,
            style: AppText.body.copyWith(
              color: p.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _Valore(
                  label: tr('ALFA1 (HRV)'),
                  value: reading.alpha1.toStringAsFixed(2).replaceAll('.', Lingua.virgola),
                ),
              ),
              Expanded(
                child: _Valore(
                  label: tr('BATTITO'),
                  value: '${reading.heartRate.round()}',
                ),
              ),
              Expanded(
                child: _Valore(
                  label: tr('PASSO'),
                  value: formatPace(1000 / reading.speed),
                ),
              ),
            ],
          ),
          if (confronto.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              '${confronto.join(', ')}.',
              style: AppText.caption.copyWith(color: p.inkSoft),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            tr('Misurato fra il terzo minuto e la fine del riscaldamento: quanto il '
                'battito è "ordinato" (alfa1) e quanto è alto a quel passo, confrontati '
                'con i tuoi riscaldamenti allo stesso passo.'),
            style: AppText.caption.copyWith(color: p.inkFaint),
          ),
        ],
      ),
    );
  }
}

/// Il recupero del cuore nelle ripetute (HRR60): di quanto scendeva dopo
/// ognuna, e il giudizio della seduta. Si legge a fine corsa, mai durante
/// (vedi recupero_cuore.dart).
class _RecuperoCard extends StatelessWidget {
  const _RecuperoCard({required this.recupero, this.dalSolito});

  final RecuperoSeduta recupero;
  final double? dalSolito;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final GiudizioSeduta? g = recupero.giudizio;
    final Color colore;
    switch (g) {
      case GiudizioSeduta.bene:
        colore = WorkoutColors.long;
        break;
      case GiudizioSeduta.alLimite:
        colore = WorkoutColors.steady;
        break;
      case GiudizioSeduta.troppoDura:
        colore = WorkoutColors.race;
        break;
      case null:
        colore = WorkoutColors.easy;
        break;
    }
    final String? confronto = RecuperoCuore.raccontaDifferenza(dalSolito);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: colore, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr('RECUPERO DEL CUORE ({sigla})', <String, Object?>{'sigla': recupero.sigla}),
                  style: AppText.label.copyWith(color: p.inkSoft),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            g?.label ?? tr('Recupero nelle ripetute'),
            style: AppText.body.copyWith(
              color: p.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (g != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              g.spiegazione,
              style: AppText.caption.copyWith(color: p.inkSoft),
            ),
          ],
          const SizedBox(height: 10),
          for (final RecuperoRipetuta r in recupero.ripetute)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 64,
                    child: Text(
                      tr('Rip. {numero}', <String, Object?>{'numero': r.numero}),
                      style: AppText.caption.copyWith(color: p.inkFaint),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${r.bpmFine} → ${r.bpmDopo}',
                      style: AppText.body.copyWith(color: p.inkSoft),
                    ),
                  ),
                  Text(
                    '−${r.calo}',
                    style: AppText.body.copyWith(
                      color: p.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          if (recupero.motivi.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              '${recupero.motivi.join('. ')}.',
              style: AppText.caption.copyWith(color: p.inkSoft),
            ),
          ],
          if (confronto != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              confronto,
              style: AppText.caption.copyWith(color: p.inkSoft),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            tr('Di quanti battiti scende il cuore nei {finestraSecondi} secondi dopo ogni '
                'ripetuta. Si confronta con te stesso: le prime ripetute con le ultime, e '
                'questa seduta con le tue sedute simili. Recuperando di corsa il cuore '
                'scende meno che da fermi.', <String, Object?>{'finestraSecondi': recupero.finestraSecondi}),
            style: AppText.caption.copyWith(color: p.inkFaint),
          ),
        ],
      ),
    );
  }
}

/// Questa seduta e le ultime uguali, in colonna, con una frase sopra (vedi
/// confronto_sedute.dart). Tutto qui: niente pagine in piu'.
class _ConfrontoCard extends StatelessWidget {
  const _ConfrontoCard({required this.confronto});

  final ConfrontoSedute confronto;

  static String _giorno(DateTime d) {
    final DateTime l = d.toLocal();
    return '${l.day}/${l.month}';
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final SedutaConfrontabile oggi = confronto.oggi;
    final bool rip = oggi.famiglia == FamigliaSeduta.ripetute;
    final List<SedutaConfrontabile> righe = <SedutaConfrontabile>[
      oggi,
      ...confronto.precedenti,
    ];
    final TextStyle testa = AppText.caption.copyWith(color: p.inkFaint);

    Widget cella(String t, {bool forte = false, bool destra = true}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            t,
            textAlign: destra ? TextAlign.right : TextAlign.left,
            style: AppText.body.copyWith(
              color: forte ? p.ink : p.inkSoft,
              fontWeight: forte ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            oggi.etichetta.toUpperCase(),
            style: AppText.label.copyWith(color: p.inkSoft),
          ),
          if (confronto.verdetto != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              confronto.verdetto!,
              style: AppText.body.copyWith(
                color: p.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Table(
            columnWidths: const <int, TableColumnWidth>{
              0: FlexColumnWidth(1.2),
              1: FlexColumnWidth(),
              2: FlexColumnWidth(),
              3: FlexColumnWidth(),
              4: FlexColumnWidth(),
            },
            children: <TableRow>[
              TableRow(
                children: <Widget>[
                  Text('', style: testa),
                  Text(rip ? tr('Rip.') : tr('Passo'),
                      textAlign: TextAlign.right, style: testa),
                  Text(rip ? tr('Passo') : tr('In piano'),
                      textAlign: TextAlign.right, style: testa),
                  Text(rip ? tr('In piano') : tr('Battito'),
                      textAlign: TextAlign.right, style: testa),
                  Text(rip ? tr('Battito') : tr('Salita'),
                      textAlign: TextAlign.right, style: testa),
                ],
              ),
              for (final SedutaConfrontabile s in righe)
                TableRow(
                  children: <Widget>[
                    cella(
                      identical(s, oggi) ? tr('Oggi') : _giorno(s.data),
                      forte: identical(s, oggi),
                      destra: false,
                    ),
                    if (rip) ...<Widget>[
                      cella('${s.ripetute ?? '–'}', forte: identical(s, oggi)),
                      cella(formatPace(s.passo), forte: identical(s, oggi)),
                      cella(formatPace(s.passoInPiano),
                          forte: identical(s, oggi)),
                      cella(s.battito == null ? '–' : '${s.battito!.round()}',
                          forte: identical(s, oggi)),
                    ] else ...<Widget>[
                      cella(formatPace(s.passo), forte: identical(s, oggi)),
                      cella(formatPace(s.passoInPiano),
                          forte: identical(s, oggi)),
                      cella(s.battito == null ? '–' : '${s.battito!.round()}',
                          forte: identical(s, oggi)),
                      cella(
                          s.dislivello == null
                              ? '–'
                              : '+${s.dislivello!.round()} m',
                          forte: identical(s, oggi)),
                    ],
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            rip
                ? tr('Passo e battito delle sole ripetute (il battito è quello a fine '
                      'ripetuta). "In piano" è il passo che avresti tenuto su strada piatta, '
                      'stimato da salite e discese: si confronta quello, così un giro collinare '
                      'non sembra una giornata storta.')
                : tr('Lenti di lunghezza simile (più o meno il 20%). "In piano" è il passo che '
                      'avresti tenuto su strada piatta, stimato da salite e discese: si '
                      'confronta quello, così il giro collinare e il lungomare si possono '
                      'mettere vicini.'),
            style: AppText.caption.copyWith(color: p.inkFaint),
          ),
        ],
      ),
    );
  }
}

class _Valore extends StatelessWidget {
  const _Valore({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: AppText.label.copyWith(color: p.inkFaint)),
        Text(value, style: AppText.number(24, color: p.ink)),
      ],
    );
  }
}
