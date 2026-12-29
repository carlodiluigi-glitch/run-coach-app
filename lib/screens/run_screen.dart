import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app/routes.dart';
import '../app/tokens.dart';
import '../models/running_activity.dart';
import '../models/running_shoe.dart';
import '../models/user_settings.dart';
import '../models/workout.dart';
import '../models/workout_step.dart';
import '../providers/activity_provider.dart';
import '../providers/heart_strap_provider.dart';
import '../providers/plan_provider.dart';
import '../providers/running_provider.dart';
import '../providers/shoe_provider.dart';
import '../services/heart_rate.dart';
import '../services/permission_service.dart';
import '../services/tapis.dart';
import '../services/workout_engine.dart';
import '../utils/formatters.dart';
import '../utils/units.dart';
import '../l10n/lingua.dart';
import '../widgets/app_card.dart';
import '../widgets/effort_sheet.dart';
import '../widgets/heart_zones_view.dart';
import '../widgets/lap_table.dart';
import '../widgets/metric_display.dart';
import '../widgets/pace_indicator.dart';
import '../widgets/run_control_buttons.dart';
import '../widgets/workout_blocks.dart';

/// Schermata di registrazione della corsa (libera o con allenamento).
///
/// Durante la corsa la schermata e' sempre nera, in qualunque tema: si legge
/// al sole, consuma meno e non acceca di notte.
class RunScreen extends StatefulWidget {
  const RunScreen({super.key, this.workout});

  /// Allenamento programmato da eseguire. `null` = corsa libera.
  final Workout? workout;

  @override
  State<RunScreen> createState() => _RunScreenState();
}

class _RunScreenState extends State<RunScreen> {
  bool _saving = false;

  /// Riferimento catturato all'avvio: serve nel dispose, dove non e' piu'
  /// sicuro leggere il provider dal context.
  late final RunningProvider _run;

  @override
  void initState() {
    super.initState();
    _run = context.read<RunningProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _run.prepare();
    });
  }

  @override
  void dispose() {
    // Se si esce senza aver avviato la corsa, si spegne il GPS di anteprima.
    _run.stopPreview();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final RunningProvider run = context.watch<RunningProvider>();
    final bool active = run.isActive;

    if (!active) {
      return PopScope(
        canPop: true,
        child: Scaffold(
          appBar: AppBar(title: Text(widget.workout?.name ?? tr('Corsa libera'))),
          body: SafeArea(child: _buildPreStart(context, run)),
        ),
      );
    }

    return PopScope(
      canPop: false,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: AppPalette.run.background,
          body: SafeArea(child: _buildActive(context, run)),
        ),
      ),
    );
  }

  // ----------------------------------------------------------- prima dello
  Widget _buildPreStart(BuildContext context, RunningProvider run) {
    final AppPalette p = AppPalette.of(context);
    final GpsAvailability availability = run.gpsAvailability;
    // Sul tapis il GPS non serve: si parte anche senza.
    final bool ready = availability.isReady || run.tapis;
    final bool gpsPronto = availability.isReady;
    final Workout? workout = widget.workout;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenSide,
        8,
        AppSpacing.screenSide,
        32,
      ),
      children: <Widget>[
        // La prova in auto si accende tenendo premuto qui.
        //
        // PERCHE' UN GESTO NASCOSTO E NON UN INTERRUTTORE
        // -----------------------------------------------
        // Perche' non e' una funzione per chi corre: e' uno strumento per
        // verificare la misura su un tragitto noto. Un interruttore nelle
        // impostazioni verrebbe acceso per curiosita' e dimenticato acceso, e
        // da quel momento ogni corsa accetterebbe come buona qualunque
        // velocita' il chip riporti - compresi gli errori. Tenere premuto non
        // si fa per sbaglio, e il riquadro poi lo dice a chiare lettere.
        // IL TAPIS ROULANT
        //
        // In cima, prima del GPS: chi e' in palestra deve vederlo subito, e
        // acceso toglie di mezzo tutto quello che riguarda il segnale.
        _TapisScelta(run: run),
        const SizedBox(height: 12),
        if (run.tapis)
          _TapisVelocita(run: run, palette: p)
        else
        GestureDetector(
          onLongPress: () => run.impostaProvaInAuto(!run.provaInAuto),
          child: AppCard(
            child: Row(
              children: <Widget>[
                Icon(
                  gpsPronto ? Icons.gps_fixed_rounded : Icons.gps_off_rounded,
                  size: 28,
                  color: gpsPronto ? p.green : p.red,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        gpsPronto ? tr('Stato GPS') : tr('GPS non disponibile'),
                        style: AppText.title.copyWith(
                          color: gpsPronto ? p.ink : p.red,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        gpsPronto ? _gpsQualityLabel(run) : availability.message,
                        style: AppText.body.copyWith(color: p.inkSoft),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!ready) ...<Widget>[
          const SizedBox(height: 12),
          if (availability == GpsAvailability.serviceDisabled)
            OutlinedButton.icon(
              onPressed: () async {
                await run.openLocationSettings();
                if (!mounted) return;
                await run.prepare();
              },
              icon: const Icon(Icons.settings),
              label: Text(tr('Attiva la localizzazione')),
            )
          else if (availability == GpsAvailability.deniedForever)
            OutlinedButton.icon(
              onPressed: () async {
                await run.openAppSettings();
                if (!mounted) return;
                await run.prepare(request: false);
              },
              icon: const Icon(Icons.app_settings_alt),
              label: Text(tr('Apri impostazioni app')),
            )
          else
            OutlinedButton.icon(
              onPressed: () => run.prepare(),
              icon: const Icon(Icons.lock_open),
              label: Text(tr('Concedi il permesso posizione')),
            ),
        ],
        if (run.gpsError != null && !run.tapis) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            run.gpsError!,
            style: AppText.caption.copyWith(color: p.red),
          ),
        ],

        // LA FASCIA CARDIO
        //
        // Si vede solo se ne e' stata scelta una. Mentre si aspetta il GPS si
        // aspetta anche lei: cosi' allo START si sa gia' se il battito c'e'.
        if (run.usesHeartStrap) ...<Widget>[
          const SizedBox(height: 12),
          _StrapCard(),
        ],

        if (workout != null) ...<Widget>[
          SectionTitle(tr('Allenamento')),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(workout.name, style: AppText.title.copyWith(color: p.ink)),
                const SizedBox(height: 4),
                Text(
                  tr('{totalSteps} fasi  ·  stima {formatDistanceWithUnit} in '
                      '{formatDurationShort}', <String, Object?>{'totalSteps': workout.totalSteps, 'formatDistanceWithUnit': formatDistanceWithUnit(workout.estimatedMeters, decimals: 1), 'formatDurationShort': formatDurationShort(workout.estimatedSeconds)}),
                  style: AppText.caption.copyWith(color: p.inkFaint),
                ),
                const SizedBox(height: 12),
                for (final ResolvedStep step in workout.expand().take(6))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            step.label,
                            style: AppText.body.copyWith(color: p.inkSoft),
                          ),
                        ),
                        Text(
                          step.step.goalLabel,
                          style: AppText.row.copyWith(color: p.ink),
                        ),
                      ],
                    ),
                  ),
                if (workout.totalSteps > 6)
                  Text(
                    tr('e altre {workout} fasi', <String, Object?>{'workout': workout.totalSteps - 6}),
                    style: AppText.caption.copyWith(color: p.inkFaint),
                  ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 26),

        Center(
          child: SizedBox(
            width: 92,
            height: 92,
            child: FilledButton(
              onPressed: ready ? () => _start(context, run) : null,
              style: FilledButton.styleFrom(
                backgroundColor: p.green,
                foregroundColor: p.on(p.green),
                disabledBackgroundColor: p.separator,
                disabledForegroundColor: p.inkFaint,
                padding: EdgeInsets.zero,
                shape: const CircleBorder(),
                minimumSize: const Size(92, 92),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const Icon(Icons.play_arrow_rounded, size: 36),
                  const SizedBox(height: 1),
                  Text(tr('START'), style: AppText.label),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(
              run.tapis
                  ? Icons.light_mode_outlined
                  : run.backgroundTrackingRequested
                      ? Icons.phone_android
                      : Icons.screen_lock_portrait,
              size: 17,
              color: p.inkFaint,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                run.tapis
                    ? tr('Sul tapis lo schermo resta acceso: appoggia il telefono '
                        'sul leggio. Quando cambi la velocità del nastro, cambiala '
                        'anche qui con + e −.')
                    : run.backgroundTrackingRequested
                    ? tr('Puoi mettere il telefono in tasca e spegnere lo schermo: la corsa '
                          'continua a registrarsi e resta una notifica attiva.')
                    : tr("Registrazione in background disattivata: tieni l'app aperta e lo schermo "
                          'acceso, altrimenti la corsa si interrompe.'),
                style: AppText.caption.copyWith(color: p.inkFaint),
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _gpsQualityLabel(RunningProvider run) {
    final String segnale = _gpsSignalLabel(run);
    if (!run.provaInAuto) return segnale;
    return tr('{segnale}\nPROVA IN AUTO: limite di velocità spento. Si spegne da solo '
               "alla chiusura dell'app.", <String, Object?>{'segnale': segnale});
  }

  String _gpsSignalLabel(RunningProvider run) {
    switch (run.gpsQuality) {
      case 3:
        return tr('Segnale ottimo (precisione {run} m).', <String, Object?>{'run': run.accuracy?.round()});
      case 2:
        return tr('Segnale buono (precisione {run} m).', <String, Object?>{'run': run.accuracy?.round()});
      case 1:
        return tr("Segnale debole (precisione {run} m). Attendi qualche secondo all'aperto.", <String, Object?>{'run': run.accuracy?.round()});
      default:
        return tr('In attesa del segnale GPS...');
    }
  }

  // ------------------------------------------------------ durante la corsa
  Widget _buildActive(BuildContext context, RunningProvider run) {
    final AppPalette p = AppPalette.run;
    final WorkoutEngine? engine = run.engine;
    final bool hasWorkout = engine != null && !engine.isEmpty;

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screenSide, 10,
              AppSpacing.screenSide, 0),
          child: _TopBar(run: run),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenSide,
              14,
              AppSpacing.screenSide,
              8,
            ),
            children: <Widget>[
              // IL CUORE E' STANCO: lento o seduta? La scelta sta in cima,
              // grande, perche' arriva mentre si corre.
              if (run.warmupChoicePending) ...<Widget>[
                _WarmupChoice(run: run),
                const SizedBox(height: 18),
              ],
              // La condizione va scritta per esteso qui dentro: e' cosi' che
              // Dart capisce che dentro il blocco `engine` non e' piu' nullo.
              if (engine != null && !engine.isEmpty) ...<Widget>[
                _StepProgress(run: run, engine: engine),
                const SizedBox(height: 22),
              ],

              // LA VELOCITA' DEL NASTRO
              //
              // Sul tapis e' la cosa da toccare: sta sopra al passo, grande,
              // con i tasti come quelli del nastro.
              if (run.tapis) ...<Widget>[
                _TapisVelocita(run: run, palette: p),
                const SizedBox(height: 18),
              ],

              // IL NUMERO GRANDE
              //
              // Nella corsa libera e' il passo attuale. In un allenamento e' il
              // passo della fase in corso: quello attuale salta di dieci
              // secondi a ogni curva, mentre quello della fase e' il numero su
              // cui si chiude la ripetuta, ed e' su quello che ci si regola.
              // Tutti e due si colorano rispetto al target.
              BigMetric(
                label: hasWorkout ? tr('Passo fase') : tr('Passo attuale'),
                value: formatPace(hasWorkout
                    ? engine?.stepAveragePaceSecPerKm
                    : run.currentPaceSecPerKm),
                unit: activeUnits.paceUnit,
                size: hasWorkout ? 96 : 74,
                color: _paceColor(run, p),
                footnote: hasWorkout
                    ? PaceIndicator(
                        status: run.paceStatus,
                        currentPaceSecPerKm: run.currentPaceSecPerKm,
                        target: run.currentPaceTarget,
                      )
                    : null,
              ),

              const SizedBox(height: 24),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: BigMetric(
                      label: tr('Tempo'),
                      value: formatDuration(run.elapsed),
                      size: 34,
                    ),
                  ),
                  Expanded(
                    child: BigMetric(
                      label: tr('Distanza'),
                      value: formatDistance(run.distanceMeters),
                      unit: activeUnits.distanceUnit,
                      size: 34,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: BigMetric(
                      label: hasWorkout ? tr('Questa fase') : tr('Giro in corso'),
                      value: formatDuration(
                        Duration(seconds: run.currentLapSeconds),
                      ),
                      size: 24,
                    ),
                  ),
                  // Durante un allenamento a fasi il passo medio di tutta la
                  // corsa mescola riscaldamento, recuperi e ripetute: non dice
                  // niente. In basso va il passo di questo momento.
                  Expanded(
                    child: BigMetric(
                      label: hasWorkout ? tr('Passo attuale') : tr('Passo medio'),
                      value: formatPace(hasWorkout
                          ? run.currentPaceSecPerKm
                          : run.averagePaceSecPerKm),
                      unit: activeUnits.paceUnit,
                      size: 24,
                    ),
                  ),
                ],
              ),

              // IL BATTITO
              //
              // Solo con una fascia scelta. Il numero prende il colore della
              // zona, e accanto c'e' la zona per esteso: in corsa si guarda
              // il colore, da fermi si legge il nome.
              if (run.usesHeartStrap) ...<Widget>[
                const SizedBox(height: 20),
                _HeartRow(run: run),
              ],

              // IL TELEFONO HA SOSPESO LA REGISTRAZIONE
              //
              // Diverso dal "segnale assente" qui sotto: li' e' un sottopasso,
              // qui e' Android che ha messo l'app a dormire. Va detto forte e
              // subito, perche' e' l'unico momento in cui si puo' rimediare -
              // a fine corsa restano solo i chilometri che mancano.
              if (run.isGpsStalled) ...<Widget>[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
                  decoration: BoxDecoration(
                    color: p.red.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(AppRadius.small + 2),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(Icons.warning_amber_rounded,
                          size: 18, color: p.red),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          tr('Il telefono ha smesso di mandare la posizione da {stalledSeconds} '
                              "secondi. Tieni l'app aperta e controlla il risparmio energetico: da qui "
                              'in avanti i chilometri non si contano.', <String, Object?>{'stalledSeconds': run.stalledSeconds}),
                          style: AppText.caption
                              .copyWith(color: p.red, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (!run.hasGpsFix && !run.tapis) ...<Widget>[
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Icon(Icons.gps_off_rounded, size: 17, color: p.orange),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tr('Segnale GPS assente: la distanza non si aggiorna.'),
                        style: AppText.caption.copyWith(color: p.orange),
                      ),
                    ),
                  ],
                ),
              ],

              if (run.laps.isNotEmpty) ...<Widget>[
                const SizedBox(height: 26),
                Text(
                  tr('PARZIALI'),
                  style: AppText.label.copyWith(color: p.inkFaint),
                ),
                const SizedBox(height: 8),
                LapTable(
                  laps: run.laps.reversed.toList(),
                  showStepColumn: run.hasWorkout,
                  dark: true,
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: RunControlButtons(
            isRunning: run.isRunning,
            isPaused: run.isPaused,
            onPause: run.pause,
            onResume: run.resume,
            onStop: _saving ? () {} : () => _confirmStop(context, run),
            onLap: run.manualLap,
            onSkipStep: run.hasWorkout ? run.skipStep : null,
          ),
        ),
      ],
    );
  }

  /// Il passo si colora solo quando c'e' un obiettivo da rispettare: nella
  /// corsa libera resta bianco, perche' non esiste un "giusto".
  Color _paceColor(RunningProvider run, AppPalette p) {
    switch (run.paceStatus) {
      case PaceStatus.onTarget:
        return p.green;
      case PaceStatus.tooFast:
      case PaceStatus.tooSlow:
        return p.orange;
      case PaceStatus.unknown:
        return p.ink;
    }
  }

  // ------------------------------------------------------------- azioni
  Future<void> _start(BuildContext context, RunningProvider run) async {
    final bool ok = await run.start(
      workout: widget.workout,
      heart: context.read<ActivityProvider>().heartModel,
    );
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(run.gpsAvailability.message)),
      );
    }
  }

  Future<void> _confirmStop(BuildContext context, RunningProvider run) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr('Terminare la corsa?')),
        content: Text(
            tr("La registrazione verra chiusa e potrai salvare l'attivita.")),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('Annulla')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('Termina')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _finishAndSave(context, run);
  }

  Future<void> _finishAndSave(BuildContext context, RunningProvider run) async {
    setState(() => _saving = true);

    final RunningActivity? activity = await run.finish();
    if (!mounted || activity == null) {
      if (mounted) setState(() => _saving = false);
      return;
    }

    // Attivita' troppo corta: si propone di scartarla.
    if (activity.distanceMeters < 50 && activity.durationSeconds < 30) {
      final bool? keep = await showDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          title: Text(tr('Attivita molto breve')),
          content: Text(
              tr('Hai registrato pochissimi dati. Vuoi salvarla comunque?')),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(tr('Scarta')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(tr('Salva')),
            ),
          ],
        ),
      );
      if (keep != true) {
        await run.reset();
        if (!mounted) return;
        Navigator.of(context).pop();
        return;
      }
    }

    // ================= PRIMA SU DISCO, POI LE DOMANDE =================
    //
    // PERCHE' QUEST'ORDINE, CHE SEMBRA SCOMODO
    // ----------------------------------------
    // Perche' prima era il contrario, e una corsa vera e' andata persa.
    //
    // Fra lo stop e il salvataggio l'app faceva due domande - le scarpe e come
    // e' andata - e in quei secondi la corsa esisteva **solo nella memoria**
    // del telefono. Chiunque chiuda l'app in quel momento, per qualunque
    // motivo, la perde: e un motivo per chiudere l'app arrabbiati puo' sempre
    // esserci. E' successo esattamente cosi'.
    //
    // Adesso la corsa va su disco appena si schiaccia stop, quando non c'e'
    // ancora niente da chiedere. Le scarpe e la fatica diventano una
    // **modifica** di una corsa che esiste gia': se l'app muore mentre
    // rispondi, al massimo quella corsa resta senza scarpe - non sparisce.
    //
    // E il file di recupero si butta **solo a salvataggio riuscito**. Prima lo
    // si buttava comunque: cioe' si distruggeva l'unica copia rimasta proprio
    // nel caso in cui serviva.
    if (!mounted) return;
    final ActivityProvider activities = context.read<ActivityProvider>();
    RunningActivity appenaFinita = activity.copyWith(
      plannedSessionKey: _plannedSessionKey(context),
    );
    final bool saved = await activities.add(appenaFinita);

    if (saved) {
      // Adesso la corsa e' al sicuro su disco: il file di recupero ha finito
      // il suo lavoro.
      await run.reset();
    }
    if (!mounted) return;
    setState(() => _saving = false);

    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(activities.errorMessage ??
              tr('Salvataggio non riuscito: controlla lo spazio disponibile.')),
        ),
      );
      // Niente reset: il file di recupero resta, ed e' l'unica copia della
      // corsa. Alla prossima apertura l'app la ripropone.
      Navigator.of(context).pop();
      return;
    }

    // --------------------------------- adesso si puo' chiedere con calma
    // Sul tapis per prima cosa la distanza del nastro, finche' il display la
    // mostra ancora: se c'e', vince lei.
    if (appenaFinita.tapis) {
      if (!mounted) return;
      final double? metriNastro = await _chiediDistanzaNastro(
        context,
        appenaFinita.distanceMeters,
      );
      final RunningActivity? corretta = metriNastro == null
          ? null
          : Tapis.correggi(appenaFinita, metriNastro);
      if (corretta != null) {
        await activities.update(corretta);
        appenaFinita = corretta;
      } else if (metriNastro != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('Quella distanza è troppo diversa da quella '
              'calcolata: forse un errore di battitura, ho tenuto la mia.')),
        ));
      }
    }

    if (!mounted) return;
    final String? shoeId = await _askShoe(context);

    // La fatica percepita si chiede subito dopo, finche' la sensazione e'
    // fresca: chiederla il giorno dopo darebbe un numero inventato.
    if (!mounted) return;
    final bool eraAFasi = appenaFinita.type == ActivityType.workout;
    final EndOfRunAnswers? risposte = await askSessionFeedback(
      context,
      workoutName: eraAFasi ? appenaFinita.name : null,
    );

    // "Il lavoro non l'ho fatto": diventa una corsa libera, ma il nome
    // dell'allenamento resta, per sapere cosa era previsto.
    final bool lavoroSaltato = eraAFasi && (risposte?.workoutSkipped ?? false);

    if (shoeId != null || risposte != null) {
      await activities.update(appenaFinita.copyWith(
        shoeId: shoeId,
        feedback: risposte?.feedback,
        note: risposte?.note,
        temperature: risposte?.temperature,
        satisfaction: risposte?.satisfaction,
        name: lavoroSaltato ? tr('Corsa libera') : null,
        skippedWorkoutName: lavoroSaltato ? appenaFinita.name : null,
      ));
    }
    if (!mounted) return;

    Navigator.of(context).pushReplacementNamed(
      AppRoutes.activityDetail,
      arguments: appenaFinita.id,
    );
  }

  /// Chiede la distanza che segna il nastro. `null` se non la si scrive.
  Future<double?> _chiediDistanzaNastro(
    BuildContext context,
    double calcolati,
  ) async {
    final UnitSystem unita = activeUnits;
    final TextEditingController campo = TextEditingController();
    final String? scritto = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr('Quanto segna il tapis?')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(tr('Io ho calcolato {distanza}. Se il display del nastro dice '
                'altro, scrivilo: vince il nastro.', <String, Object?>{
              'distanza': formatDistanceWithUnit(calcolati, decimals: 2),
            })),
            const SizedBox(height: 12),
            TextField(
              controller: campo,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                suffixText: unita.distanceUnit,
                hintText: formatDistance(calcolati, decimals: 2),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(tr('Va bene così')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(campo.text),
            child: Text(tr('Correggi')),
          ),
        ],
      ),
    );
    // Il campo non si chiude qui: la finestra sta ancora sparendo e lo usa.
    if (scritto == null) return null;
    final double? valore =
        double.tryParse(scritto.trim().replaceAll(',', '.'));
    if (valore == null || valore <= 0) return null;
    return unita.distanceToMeters(valore);
  }

  /// A quale seduta del piano corrisponde la corsa appena finita.
  ///
  /// Si usa la data invece di un identificatore perche' il piano viene
  /// ricalcolato a ogni avvio: gli id interni cambiano, la data no. Serve al
  /// motore per confrontare quello che era previsto con quello che e' stato
  /// davvero corso.
  String? _plannedSessionKey(BuildContext context) {
    final PlanProvider plans = context.read<PlanProvider>();
    if (!plans.hasPlan) return null;
    final DateTime today = DateTime.now();
    if (plans.sessionsOn(today).isEmpty) return null;
    final String month = today.month.toString().padLeft(2, '0');
    final String day = today.day.toString().padLeft(2, '0');
    return '${today.year}-$month-$day';
  }

  /// Chiede quali scarpe sono state usate.
  Future<String?> _askShoe(BuildContext context) async {
    final ShoeProvider shoes = context.read<ShoeProvider>();
    final List<RunningShoe> available = shoes.activeShoes;

    if (available.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          title: Text(tr('Nessuna scarpa')),
          content: Text(
              tr('Non hai ancora inserito nessuna scarpa. Puoi aggiungerla dalla sezione '
                  'Scarpe e assegnarla in seguito.')),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(tr('Ho capito')),
            ),
          ],
        ),
      );
      return null;
    }

    return showDialog<String>(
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
                onTap: () => Navigator.of(ctx).pop(shoe.id),
              );
            },
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(tr('Nessuna')),
          ),
        ],
      ),
    );
  }
}

/// Riga in cima alla schermata di corsa: fase in corso a sinistra, stato del
/// segnale a destra.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.run});

  final RunningProvider run;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.run;
    final ResolvedStep? step = run.currentStep;
    final bool paused = run.isPaused;

    final String pillText;
    final Color dotColor;
    if (paused) {
      pillText = tr('In pausa');
      dotColor = p.orange;
    } else if (step != null) {
      pillText = step.label;
      dotColor = p.accent;
    } else {
      pillText = tr('Corsa libera');
      dotColor = p.green;
    }

    return Row(
      children: <Widget>[
        Flexible(
          child: StatusPill(
            text: pillText,
            dotColor: dotColor,
            background: p.surfaceElevated,
            textColor: p.ink,
          ),
        ),
        const Spacer(),
        if (run.tapis) ...<Widget>[
          Icon(Icons.directions_run_rounded, size: 15, color: p.green),
          const SizedBox(width: 6),
          Text(
            tr('TAPIS'),
            style: AppText.label.copyWith(color: p.green),
          ),
        ] else ...<Widget>[
          Icon(
            run.hasGpsFix ? Icons.gps_fixed_rounded : Icons.gps_off_rounded,
            size: 15,
            color: run.hasGpsFix ? p.green : p.orange,
          ),
          const SizedBox(width: 6),
          Text(
            _signalLabel(run),
            style: AppText.label.copyWith(
              color: run.hasGpsFix ? p.green : p.orange,
            ),
          ),
        ],
      ],
    );
  }

  String _signalLabel(RunningProvider run) {
    switch (run.gpsQuality) {
      case 3:
        return tr('GPS OTTIMO');
      case 2:
        return tr('GPS BUONO');
      case 1:
        return tr('GPS DEBOLE');
      default:
        return tr('GPS ASSENTE');
    }
  }
}

/// Avanzamento della fase corrente: barra sottile, obiettivo a sinistra,
/// quanto manca a destra.
/// La scelta dopo il controllo nel riscaldamento: il cuore e' stanco, si fa
/// il lento o la seduta? L'ultima parola e' di chi corre.
class _WarmupChoice extends StatelessWidget {
  const _WarmupChoice({required this.run});

  final RunningProvider run;

  @override
  Widget build(BuildContext context) {
    final String testo = run.warmupVerdict?.message ??
        tr('Oggi il cuore è stanco: ti consiglio un lento.');
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: const Color(0xFF2A1F0A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: WorkoutColors.steady, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.favorite_rounded,
                  color: WorkoutColors.steady, size: 20),
              const SizedBox(width: 8),
              Text(
                tr('CONTROLLO DEL RISCALDAMENTO'),
                style: AppText.label.copyWith(color: WorkoutColors.steady),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            testo,
            style: AppText.body.copyWith(
              color: WorkoutColors.cardInk,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: FilledButton(
                    onPressed: run.chooseEasy,
                    style: FilledButton.styleFrom(
                      backgroundColor: WorkoutColors.easy,
                      foregroundColor: WorkoutColors.card,
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: Text(tr('FACCIO IL LENTO')),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: OutlinedButton(
                    onPressed: run.keepWorkout,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: WorkoutColors.cardInk,
                      side: const BorderSide(color: WorkoutColors.cardInkFaint),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(tr('FACCIO LA SEDUTA')),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.run, required this.engine});

  final RunningProvider run;
  final WorkoutEngine engine;

  /// Le righe del tempo della ripetuta: obiettivo, proiezione, primi 300 m.
  /// Vuote fuori dalle fasi di lavoro lunghe.
  List<Widget> _righeRipetuta(WorkoutEngine engine, AppPalette p) {
    final ResolvedStep? step = engine.currentStep;
    if (step == null || !WorkoutEngine.isLongWorkStep(step.step)) {
      return const <Widget>[];
    }
    final List<Widget> righe = <Widget>[];

    final int? obiettivo = engine.stepTargetSeconds;
    final int? previsto = engine.stepProjectedSeconds;
    final double? avvio = engine.openingPaceSecPerKm;

    if (obiettivo != null) {
      righe.add(_riga(
        tr('Obiettivo'),
        tr('{goalLabel} in {formatDuration}', <String, Object?>{'goalLabel': step.step.goalLabel, 'formatDuration': formatDuration(Duration(seconds: obiettivo))}),
        p.inkSoft,
      ));
    }
    if (previsto != null) {
      // Verde se si chiude entro il 3% dell'obiettivo, arancione se no.
      // Senza obiettivo resta bianco: non c'e' un giusto.
      Color colore = p.ink;
      if (obiettivo != null && obiettivo > 0) {
        final double scarto = (previsto - obiettivo).abs() / obiettivo;
        colore = scarto <= 0.03 ? p.green : p.orange;
      }
      righe.add(_riga(
        tr('A questo passo'),
        '${formatDuration(Duration(seconds: previsto))}  ·  '
            '${formatPaceWithUnit(engine.stepAveragePaceSecPerKm)}',
        colore,
      ));
    }
    if (avvio != null) {
      righe.add(_riga(
        tr('Primi {WorkoutEngine} m', <String, Object?>{'WorkoutEngine': WorkoutEngine.openingMeters.round()}),
        formatPaceWithUnit(avvio),
        p.accent,
      ));
    }
    return righe;
  }

  Widget _riga(String etichetta, String valore, Color colore) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              etichetta.toUpperCase(),
              style: AppText.label.copyWith(color: AppPalette.run.inkFaint),
            ),
          ),
          Text(
            valore,
            style: AppText.number(17, color: colore),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.run;
    final ResolvedStep? step = engine.currentStep;

    if (step == null || engine.isFinished) {
      return Row(
        children: <Widget>[
          Icon(Icons.check_circle_rounded, size: 20, color: p.green),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              tr('Allenamento completato. Metti in pausa per terminare.'),
              style: AppText.body.copyWith(color: p.green),
            ),
          ),
        ],
      );
    }

    final double? metersLeft = engine.remainingMeters;
    final int? secondsLeft = engine.remainingSeconds;
    final ResolvedStep? next = engine.nextStep;

    final String remaining = metersLeft != null
        ? tr('mancano {metersLeft} m', <String, Object?>{'metersLeft': metersLeft.round()})
        : tr('mancano {formatDuration}', <String, Object?>{'formatDuration': formatDuration(Duration(seconds: secondsLeft ?? 0))});
    final String fatto = metersLeft != null && step.step.isDistanceBased
        ? tr('{step} m di {goalLabel}', <String, Object?>{'step': (step.step.goalDistanceMeters - metersLeft).clamp(0, step.step.goalDistanceMeters).round(), 'goalLabel': step.step.goalLabel})
        : step.step.goalLabel;
    final Color colore = WorkoutColors.forStep(step.step.type);
    final List<Widget> righe = _righeRipetuta(engine, p);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // DOVE SEI NELL'ALLENAMENTO
        //
        // Il nome della fase in grande ("RIPETUTA 2/3"), e sotto tutta la
        // seduta in blocchi: quelli fatti pieni, quello in corso che si
        // riempie, quelli da fare spenti. Si capisce quanto manca senza
        // contare.
        Text(
          step.label.toUpperCase(),
          style: AppText.number(30, color: colore).copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        WorkoutBlocksBar(
          workout: engine.workout,
          height: 16,
          flat: true,
          currentIndex: engine.currentIndex,
          currentProgress: engine.stepProgress,
        ),
        const SizedBox(height: 14),
        ThinProgressBar(
          value: engine.stepProgress,
          color: colore == WorkoutColors.recovery ? p.inkSoft : colore,
          trackColor: p.surfaceElevated,
        ),
        const SizedBox(height: 9),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                fatto.toUpperCase(),
                style: AppText.label.copyWith(color: p.inkFaint),
              ),
            ),
            Text(
              remaining.toUpperCase(),
              style: AppText.label.copyWith(color: p.ink),
            ),
          ],
        ),
        // IL TEMPO DELLA RIPETUTA
        //
        // Su una ripetuta lunga si corre guardando un numero solo: il tempo
        // a cui si chiude. Qui c'e' quello che si dovrebbe fare (2000 m in
        // 8:00) e quello a cui si sta andando col passo tenuto finora, piu'
        // il passo dei primi 300 metri, che e' il riferimento da tenere.
        if (righe.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 9),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(children: righe),
          ),
        ],
        if (next != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            tr('poi {toLowerCase} · {goalLabel}', <String, Object?>{'toLowerCase': next.label.toLowerCase(), 'goalLabel': next.step.goalLabel}),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.caption.copyWith(color: p.inkFaint),
          ),
        ],
      ],
    );
  }
}


/// Il battito durante la corsa: il numero e la zona.
class _HeartRow extends StatelessWidget {
  const _HeartRow({required this.run});

  final RunningProvider run;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.run;
    final int? bpm = run.currentBpm;
    final HeartZones? zone = context.watch<ActivityProvider>().heartZones;
    final int? z = (bpm != null && zone != null) ? zone.zoneOf(bpm) : null;
    final Color colore = z != null ? heartZoneColor(z, p) : p.ink;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: BigMetric(
            label: tr('Battito'),
            value: bpm == null ? '--' : '$bpm',
            unit: 'bpm',
            size: 34,
            color: bpm == null ? p.inkFaint : colore,
          ),
        ),
        Expanded(
          child: BigMetric(
            label: tr('Zona'),
            value: z == null ? '--' : 'Z$z',
            size: 34,
            color: z == null ? p.inkFaint : colore,
            footnote: Text(
              bpm == null
                  ? tr('la fascia non manda il battito')
                  : (z == null
                      ? tr('zone: scrivi il massimo nella pagina della fascia')
                      : HeartZones.nameOf(z)),
              style: AppText.caption.copyWith(color: p.inkSoft),
            ),
          ),
        ),
      ],
    );
  }
}

/// Prima dello START: la fascia si sta collegando, e' collegata, o no.
class _StrapCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final HeartStrapProvider strap = context.watch<HeartStrapProvider>();
    final int? bpm = strap.liveBpm;

    final String testo;
    final Color colore;
    if (bpm != null) {
      testo = tr('{strap} collegata: {bpm} bpm.', <String, Object?>{'strap': strap.strapName ?? tr('Fascia'), 'bpm': bpm});
      colore = p.green;
    } else if (strap.state == StrapState.connected) {
      testo = strap.skinContact
          ? tr('Fascia collegata, aspetto il battito...')
          : tr('Fascia collegata ma non sente la pelle: inumidisci gli elettrodi.');
      colore = p.orange;
    } else if (strap.state == StrapState.connecting ||
        strap.state == StrapState.lost) {
      testo = tr('Cerco la fascia... Indossala: si accende a contatto con la pelle. Se non '
                  'arriva puoi partire lo stesso.');
      colore = p.inkSoft;
    } else {
      testo = tr('Fascia non collegata (Bluetooth spento o permesso mancante). Puoi partire '
                  'lo stesso, o sistemarla in Impostazioni > Fascia cardio.');
      colore = p.inkSoft;
    }

    return AppCard(
      child: Row(
        children: <Widget>[
          Icon(
            bpm != null ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            size: 24,
            color: bpm != null ? p.red : p.inkFaint,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(testo, style: AppText.body.copyWith(color: colore)),
          ),
        ],
      ),
    );
  }
}


/// "Corri sul tapis roulant": l'interruttore prima dello START.
class _TapisScelta extends StatelessWidget {
  const _TapisScelta({required this.run});

  final RunningProvider run;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
      child: Row(
        children: <Widget>[
          Icon(Icons.directions_run_rounded, size: 26, color: p.inkSoft),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  tr('Sul tapis roulant'),
                  style: AppText.title.copyWith(color: p.ink, fontSize: 17),
                ),
                const SizedBox(height: 2),
                Text(
                  tr('Al chiuso, senza GPS: la distanza viene dalla velocità '
                      'del nastro.'),
                  style: AppText.caption.copyWith(color: p.inkFaint),
                ),
              ],
            ),
          ),
          Switch(
            value: run.tapis,
            onChanged: run.impostaTapis,
          ),
        ],
      ),
    );
  }
}

/// La velocita' del nastro, con i tasti per cambiarla: 0,1 e 0,5 alla
/// volta, come sul tapis.
class _TapisVelocita extends StatelessWidget {
  const _TapisVelocita({required this.run, required this.palette});

  final RunningProvider run;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = palette;
    final UnitSystem unita = activeUnits;

    Widget tasto(String testo, int tocchi) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: OutlinedButton(
              onPressed: () => run.impostaVelocitaTapis(
                  Tapis.cambia(run.tapisMps, tocchi, unita)),
              style: OutlinedButton.styleFrom(
                foregroundColor: p.ink,
                side: BorderSide(color: p.separator),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: Text(
                testo,
                style: AppText.title.copyWith(color: p.ink, fontSize: 17),
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadius.small + 6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            tr('VELOCITÀ DEL NASTRO'),
            textAlign: TextAlign.center,
            style: AppText.label.copyWith(color: p.inkFaint),
          ),
          const SizedBox(height: 4),
          Text(
            Tapis.etichetta(run.tapisMps, unita),
            textAlign: TextAlign.center,
            style: AppText.title.copyWith(
              color: p.ink,
              fontSize: 40,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              tasto(Lingua.inglese ? '−0.5' : '−0,5', -5),
              tasto(Lingua.inglese ? '−0.1' : '−0,1', -1),
              tasto(Lingua.inglese ? '+0.1' : '+0,1', 1),
              tasto(Lingua.inglese ? '+0.5' : '+0,5', 5),
            ],
          ),
        ],
      ),
    );
  }
}
