import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/tokens.dart';
import '../models/training_plan.dart';
import '../models/weekly_availability.dart';
import '../providers/activity_provider.dart';
import '../models/estimate.dart';
import '../providers/plan_provider.dart';
import '../providers/settings_provider.dart';
import '../services/plan_service.dart';
import '../services/run_index_engine.dart';
import '../services/stats_service.dart';
import '../widgets/app_card.dart';
import '../widgets/day_time_row.dart';
import '../widgets/inset_list.dart';
import '../l10n/lingua.dart';

/// Impostazione di un nuovo piano: obiettivo, durata, giorni, punto di
/// partenza.
class PlanSetupScreen extends StatefulWidget {
  const PlanSetupScreen({super.key, this.goal});

  /// L'obiettivo da proporre; `null` = 10 km.
  final RaceGoal? goal;

  @override
  State<PlanSetupScreen> createState() => _PlanSetupScreenState();
}

class _PlanSetupScreenState extends State<PlanSetupScreen> {
  static const PlanService _planService = PlanService();

  late RaceGoal _goal = widget.goal ?? RaceGoal.tenK;
  late int _weeks = _goal.defaultWeeks;
  double _startKm = 25;
  bool _startKmTouched = false;

  /// Da quale fase parte il piano. `null` = non l'ha ancora scelta, quindi
  /// vale la proposta dell'app.
  PlanPhase? _startPhaseChosen;
  bool _saving = false;

  /// Il metodo di allenamento. Si riparte da quello del piano precedente:
  /// chi l'ha scelto una volta, di solito lo rivuole.
  PlanMethod _method = PlanMethod.classic;

  /// I giorni e i tempi disponibili.
  ///
  /// Si parte da quelli del piano precedente, se c'e': la settimana di chi
  /// corre cambia raramente, e ridichiararla ogni volta sarebbe una tassa.
  WeeklyAvailability? _availabilityOrNull;

  WeeklyAvailability get _availability =>
      _availabilityOrNull ?? WeeklyAvailability.suggested();

  set _availability(WeeklyAvailability next) => _availabilityOrNull = next;

  bool _availabilityLoaded = false;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final ActivityProvider activities = context.watch<ActivityProvider>();
    final RunningStats stats = activities.stats;

    // I giorni si cercano in tre posti, in quest'ordine:
    //
    //  1. le impostazioni, dove vengono salvati alla creazione di un piano:
    //     e' la settimana dell'atleta, e resta anche senza piano;
    //  2. il piano attivo, per chi ne ha uno creato prima che i giorni
    //     finissero nelle impostazioni;
    //  3. la proposta standard, per chi non li ha mai dichiarati.
    //
    // Si aspetta che entrambi siano stati letti da disco: al primo disegno
    // della schermata possono non esserlo ancora, e marcare "caricato" li'
    // vorrebbe dire perdere i giorni per sempre.
    final SettingsProvider settingsForLoad = context.watch<SettingsProvider>();
    final PlanProvider plansForLoad = context.watch<PlanProvider>();
    if (!_availabilityLoaded &&
        settingsForLoad.isLoaded &&
        plansForLoad.isLoaded) {
      _availabilityLoaded = true;
      _method = plansForLoad.plan?.config.method ?? PlanMethod.classic;
      final WeeklyAvailability? salvata =
          settingsForLoad.settings.weeklyAvailability ??
              plansForLoad.plan?.config.availability;
      if (salvata != null && !salvata.isEmpty) {
        _availabilityOrNull = salvata;
      }
    }

    // Il calendario si vede mentre lo si costruisce: due sedute di qualita' e'
    // il caso piu' carico, quindi mostra dove finirebbero nel peggiore dei
    // casi. Ricalcolato a ogni tocco, cosi' si capisce subito l'effetto di
    // aggiungere o togliere un giorno.
    //
    // Nel norvegese il caso piu' carico puo' essere di tre sedute: si chiede
    // al generatore quante, con questi giorni.
    final WeekSchedule schedule = _planService.scheduleFor(
      _availability,
      qualityWanted: _method == PlanMethod.norwegian
          ? _planService.qualityWantedFor(
              phase: PlanPhase.build,
              dayCount: _availability.dayCount,
              isDownWeek: false,
              goal: _goal,
              method: _method,
            )
          : 2,
    );

    final PlanPhase suggerita = _suggestedStartPhase();
    final PlanPhase startPhase = _startPhaseChosen ?? suggerita;

    // Il punto di partenza si propone dai chilometri che stai gia' facendo:
    // costruire un piano dal nulla e' il modo migliore per abbandonarlo.
    // Ma si propone solo se l'archivio ne sa abbastanza: vedi
    // _propostaKmSettimanali.
    final double? propostaKm = stats.suggestedWeeklyKm;
    if (!_startKmTouched && propostaKm != null) {
      // Nel mantenimento si parte da circa due terzi del volume abituale:
      // e' la riduzione che la ricerca dice reggere la forma per mesi.
      _startKm = double.parse(
        (_goal == RaceGoal.maintenance ? propostaKm * 0.7 : propostaKm)
            .toStringAsFixed(0),
      );
    }
    final bool archivioCorto = propostaKm == null;

    // I passi del piano devono venire dallo STESSO indice che si vede nella
    // schermata Forma.
    //
    // Prima questa schermata usava una stima vecchia, ricavata solo dai
    // record misurati col GPS: non sapeva niente dei personali dichiarati a
    // mano ne' delle gare. Risultato: la Forma diceva 45,4 e il piano veniva
    // costruito su 36, cioe' con i ritmi di un altro atleta. Due numeri per
    // la stessa cosa nella stessa app, e quello sbagliato era proprio quello
    // che decideva gli allenamenti.
    final RunIndexResult forma = activities.runIndex;
    final Estimate<double>? indice = forma.index;

    // Sotto i tre giorni non c'e' un piano da costruire: non basta a mettere
    // insieme un lungo, una qualita' e un lento.
    final bool enoughDays = _availability.dayCount >= 3;
    final bool ready = indice != null && enoughDays;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Nuovo piano'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenSide,
            8,
            AppSpacing.screenSide,
            32,
          ),
          children: <Widget>[
            if (!ready) ...<Widget>[
              AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.warning_amber_rounded, size: 22, color: p.orange),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        forma.explanation,
                        style: AppText.body.copyWith(color: p.inkSoft),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],

            SectionTitle(tr('Obiettivo')),
            InsetList(
              children: <Widget>[
                for (final RaceGoal goal in RaceGoal.values)
                  AppListRow(
                    title: goal.label,
                    subtitle: goal == RaceGoal.fitness
                        ? tr('Senza gara: niente fasi, cicli di quattro settimane che crescono')
                        : goal == RaceGoal.maintenance
                            ? tr("Tra una gara e l'altra: meno km, stessa intensità, da 4 a 12 settimane")
                            : tr('Consigliate {defaultWeeks} settimane', <String, Object?>{'defaultWeeks': goal.defaultWeeks}),
                    showChevron: false,
                    trailing: Icon(
                      _goal == goal
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 22,
                      color: _goal == goal ? p.accent : p.separator,
                    ),
                    onTap: () => setState(() {
                      _goal = goal;
                      _weeks = goal.defaultWeeks;
                    }),
                  ),
              ],
            ),

            SectionTitle(tr('Metodo')),
            InsetList(
              children: <Widget>[
                for (final PlanMethod m in PlanMethod.values)
                  AppListRow(
                    title: m.label,
                    subtitle: m.hint,
                    showChevron: false,
                    trailing: Icon(
                      _method == m
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 22,
                      color: _method == m ? p.accent : p.separator,
                    ),
                    onTap: () => setState(() => _method = m),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 8),
              child: Text(
                _method.description,
                style: AppText.caption.copyWith(color: p.inkFaint),
              ),
            ),
            if (metodoAvviso(_method,
                    dayCount: _availability.dayCount, startKm: _startKm) !=
                null)
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 6),
                child: Text(
                  metodoAvviso(_method,
                      dayCount: _availability.dayCount, startKm: _startKm)!,
                  style: AppText.caption.copyWith(color: p.orange),
                ),
              ),

            SectionTitle(tr('Durata')),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          tr('{weeks} settimane', <String, Object?>{'weeks': _weeks}),
                          style: AppText.title.copyWith(color: p.ink),
                        ),
                      ),
                      Text(
                        tr('min {minWeeks}', <String, Object?>{'minWeeks': _goal.minWeeks}),
                        style: AppText.caption.copyWith(color: p.inkFaint),
                      ),
                    ],
                  ),
                  Slider(
                    value: _weeks
                        .clamp(_goal.minWeeks, _goal.maxWeeks)
                        .toDouble(),
                    min: _goal.minWeeks.toDouble(),
                    max: _goal.maxWeeks.toDouble(),
                    divisions: _goal.maxWeeks - _goal.minWeeks,
                    label: '$_weeks',
                    activeColor: p.accent,
                    onChanged: (double value) =>
                        setState(() => _weeks = value.round()),
                  ),
                ],
              ),
            ),

            SectionTitle(tr('Quando puoi correre')),
            AppCard(
              padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
              child: Column(
                children: <Widget>[
                  for (int day = 1; day <= 7; day++)
                    DayTimeRow(
                      weekday: day,
                      minutes: _availability.minutesOn(day),
                      isLong: schedule.longDay == day &&
                          _availability.runsOn(day),
                      isQuality: schedule.qualityDays.contains(day),
                      onChanged: (int minutes) => setState(() {
                        _availability = _availability.withDay(day, minutes);
                      }),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 8),
              child: Text(
                _scheduleExplanation(schedule),
                style: AppText.caption.copyWith(color: p.inkFaint),
              ),
            ),

            if (_goal != RaceGoal.fitness &&
                _goal != RaceGoal.maintenance) ...<Widget>[
              SectionTitle(tr('Da dove parti')),
              InsetList(
                children: <Widget>[
                  for (final PlanPhase phase in PlanPhaseInfo.startable)
                    AppListRow(
                      title: phase.label,
                      subtitle: phase.startHint,
                      showChevron: false,
                      trailing: Icon(
                        startPhase == phase
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        size: 22,
                        color: startPhase == phase ? p.accent : p.separator,
                      ),
                      onTap: () =>
                          setState(() => _startPhaseChosen = phase),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 8),
                child: Text(
                  _startPhaseNote(suggerita, startPhase),
                  style: AppText.caption.copyWith(color: p.inkFaint),
                ),
              ),
            ],

            if (_goal == RaceGoal.maintenance) ...<Widget>[
              const SizedBox(height: 18),
              AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.wb_sunny_outlined, size: 18, color: p.orange),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tr('Il mantenimento è il piano delle gare: meno chilometri, ma {method} ogni '
                            'settimana. La forma si tiene per mesi anche tagliando il volume di un '
                            "terzo, purché l'intensità resti. Il volume è piatto, ogni quarta "
                            'settimana più leggera. Aggiungi le gare dal piano: prima di ognuna lo '
                            'scarico si mette da solo.', <String, Object?>{'method': _method == PlanMethod.norwegian ? tr('due sedute sotto soglia') : tr('una seduta di qualità')}),
                        style: AppText.caption.copyWith(color: p.inkFaint),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (_goal == RaceGoal.fitness) ...<Widget>[
              const SizedBox(height: 18),
              AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.all_inclusive, size: 18, color: p.inkFaint),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tr('Senza una gara non ci sono fasi: tutte le settimane hanno la stessa '
                            'struttura, {method} e il lungo. Ogni quarta settimana si scarica. Non è '
                            'una versione ridotta del piano: è che una fase serve ad arrivare in forma '
                            "un giorno preciso, e quel giorno qui non c'è.", <String, Object?>{'method': _method == PlanMethod.norwegian ? tr('due o tre sedute sotto soglia') : tr('due qualità che ruotano')}),
                        style: AppText.caption.copyWith(color: p.inkFaint),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            SectionTitle(tr('Da quanti km parti')),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    tr('{clamp} km a settimana', <String, Object?>{'clamp': _startKm.clamp(10.0, 80.0).toStringAsFixed(0)}),
                    style: AppText.title.copyWith(color: p.ink),
                  ),
                  Slider(
                    value: _startKm.clamp(10.0, 80.0),
                    min: 10,
                    max: 80,
                    divisions: 70,
                    label: tr('{startKm} km', <String, Object?>{'startKm': _startKm.toStringAsFixed(0)}),
                    activeColor: p.accent,
                    onChanged: (double value) => setState(() {
                      _startKmTouched = true;
                      _startKm = value.roundToDouble();
                    }),
                  ),
                  Text(
                    archivioCorto
                        ? tr('Non ho abbastanza settimane registrate per proporti un numero, quindi '
                              'mettilo tu: quanti km corri di solito in una settimana. Da questo nascono '
                              'il volume del piano e quanto lavoro forte ci sta dentro, quindi vale la '
                              'pena pensarci un secondo.')
                        : _goal == RaceGoal.maintenance
                            ? tr('Proposto: circa due terzi delle tue settimane registrate. Nel '
                                  'mantenimento il volume resta questo, non cresce. Il carico lo decidi tu.')
                            : tr('Proposto dalle tue settimane registrate. Il piano cresce da qui, al '
                                  'massimo del 55% fino al picco. Metti quello che fai davvero adesso, non '
                                  'quello che vorresti fare.'),
                    style: AppText.caption.copyWith(
                      color: archivioCorto ? p.orange : p.inkFaint,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
            SizedBox(
              height: 54,
              child: FilledButton(
                onPressed: (ready && !_saving)
                    ? () => _create(indice!.value)
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                  disabledBackgroundColor: p.separator,
                  disabledForegroundColor: p.inkFaint,
                ),
                child: Text(tr('Crea il piano')),
              ),
            ),
            if (!enoughDays) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                tr('Servono almeno tre giorni con del tempo sopra. Con due non si tiene '
                    'insieme un piano: il lungo e la qualità finirebbero attaccati.'),
                style: AppText.caption.copyWith(color: p.orange),
              ),
            ],
            if (ready) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                tr('Le sedute useranno i passi del tuo indice di forma {indice} (fiducia '
                    '{confidenceLabel}). Se migliori, potrai rifare il piano con i passi '
                    'aggiornati.', <String, Object?>{'indice': indice!.value.toStringAsFixed(1), 'confidenceLabel': indice.confidenceLabel}),
                style: AppText.caption.copyWith(color: p.inkFaint),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Quale fase proporre, guardando i chilometri dichiarati.
  ///
  /// E' una PROPOSTA, non una decisione: i chilometri dicono che la base c'e'
  /// stata, non che c'e' adesso. Chi rientra da uno stop ne faceva altrettanti
  /// prima. Per questo la riga resta toccabile.
  PlanPhase _suggestedStartPhase() {
    if (_startKm >= 45) return PlanPhase.build;
    return PlanPhase.base;
  }

  String _startPhaseNote(PlanPhase suggerita, PlanPhase scelta) {
    if (scelta == PlanPhase.base) {
      return tr('La Costruzione serve a costruire il motore e la tolleranza al volume. Se '
                 "quella base ce l'hai già, è tempo tolto al lavoro che sposta i tempi.");
    }
    if (scelta == PlanPhase.build) {
      final String perche = suggerita == PlanPhase.build
          ? tr("Con i chilometri che fai, la base ce l'hai. ")
          : '';
      return tr('{perche}Le settimane di Costruzione non si perdono: vanno a Sviluppo, '
                 'cioè a soglia e ripetute.', <String, Object?>{'perche': perche});
    }
    return tr('Tutto sul passo della gara, con lo scarico finale. Ha senso solo se sei '
               'già in forma: qui non si costruisce niente, si affila.');
  }

  /// Spiega, in una riga, dove cadranno le sedute con i giorni scelti.
  ///
  /// Serve perche' la regola non e' ovvia: il lungo non va la domenica per
  /// tradizione, va dove c'e' piu' tempo. Vedendolo cambiare mentre si tocca
  /// il piu' e il meno, la regola si capisce senza spiegarla.
  String _scheduleExplanation(WeekSchedule schedule) {
    if (schedule.runDays.length < 3) {
      return tr('Metti il tempo che hai, giorno per giorno. Il tempo è quello per correre, '
                 'non il tempo libero.');
    }

    final String lungo = WeeklyAvailability.dayName(schedule.longDay);
    final String qualita = schedule.qualityDays.isEmpty
        ? tr('nessun giorno')
        : schedule.qualityDays
            .map(WeeklyAvailability.dayName)
            .join(tr(' e '));

    return tr('Il lungo cade {lungo}, dove hai più tempo. La qualità va {qualita}: mai '
               'attaccata fra loro, mai il giorno prima del lungo. Gli altri giorni sono '
               'lenti, lunghi in proporzione al tempo che hai.', <String, Object?>{'lungo': lungo, 'qualita': qualita});
  }

  Future<void> _create(double vdot) async {
    setState(() => _saving = true);

    final PlanProvider plans = context.read<PlanProvider>();
    final SettingsProvider settings = context.read<SettingsProvider>();
    final DateTime start = StatsService.startOfWeek(DateTime.now());

    // La settimana dichiarata si ricorda anche se il piano venisse poi
    // cancellato: la prossima volta non va ridichiarata.
    await settings.setWeeklyAvailability(_availability);

    final PlanConfig config = PlanConfig(
      goal: _goal,
      startDate: start,
      weeks: _weeks,
      daysPerWeek: _availability.dayCount,
      availability: _availability,
      startPhase: _startPhaseChosen ?? _suggestedStartPhase(),
      method: _method,
      startWeeklyKm: _startKm,
      vdot: vdot,
    );

    final bool ok = await plans.create(config);
    if (!mounted) return;
    setState(() => _saving = false);

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(plans.errorMessage ?? tr('Creazione non riuscita.')),
        ),
      );
      return;
    }
    Navigator.of(context).pop();
  }
}

/// L'avviso sotto la scelta del metodo, quando il metodo e' una scelta
/// possibile ma non la migliore per quei giorni o quei chilometri. `null` se
/// non c'e' niente da dire. Fuori dalla classe per poterlo provare.
String? metodoAvviso(
  PlanMethod method, {
  required int dayCount,
  required double startKm,
}) {
  if (method != PlanMethod.norwegian) return null;
  if (dayCount <= 3) {
    return tr("Con tre giorni c'è posto per una sola seduta sotto soglia: il norvegese "
               'rende con almeno quattro giorni, meglio cinque.');
  }
  if (startKm < 30) {
    return tr('Il norvegese rende di più con tanti chilometri. Sotto i 30 a settimana di '
               'solito porta più lontano far crescere il volume, e il Classico lo fa '
               'meglio. Puoi sceglierlo lo stesso.');
  }
  return null;
}
