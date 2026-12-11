import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/app.dart';
import '../app/routes.dart';
import '../app/tokens.dart';
import '../models/daily_checkin.dart';
import '../models/run_snapshot.dart';
import '../models/running_activity.dart';
import '../models/training_plan.dart';
import '../providers/activity_provider.dart';
import '../providers/daily_steps_provider.dart';
import '../providers/plan_provider.dart';
import '../providers/settings_provider.dart';
import '../services/daily_steps.dart';
import '../services/readiness_engine.dart';
import '../services/stats_service.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/inset_list.dart';
import '../widgets/metric_display.dart';
import '../widgets/workout_blocks.dart';

/// Schermata iniziale: a che punto sei questa settimana, come si parte, dove
/// si va.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final ActivityProvider activities = context.watch<ActivityProvider>();
    final PlanProvider plans = context.watch<PlanProvider>();
    final RunningStats stats = activities.stats;
    final AppPalette p = AppPalette.of(context);

    final List<PlannedSession> todaySessions = plans.sessionsOn(DateTime.now());
    final PlannedSession? today =
        todaySessions.isEmpty ? null : todaySessions.first;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenSide,
            8,
            AppSpacing.screenSide,
            32,
          ),
          children: <Widget>[
            // ------------------------------------------------ intestazione
            //
            // La data, il saluto in grande e la settimana del piano: tre
            // righe che dicono "oggi, tu, a che punto sei". Il saluto e' grande
            // ma corto, e sotto c'e' subito la striscia dei giorni.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${RunCoachApp.appName.toUpperCase()}  ·  '
                        '${formatDateLong(DateTime.now()).toUpperCase()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.label.copyWith(color: p.inkSoft),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        settings.settings.greeting.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.number(44, color: p.ink).copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.0,
                        ),
                      ),
                      if (plans.hasPlan &&
                          plans.weekFor(DateTime.now()) != null)
                        Text(
                          'SETTIMANA ${plans.weekFor(DateTime.now())!.number}'
                          ' DI ${plans.plan!.weeks.length}  ·  '
                          '${plans.weekFor(DateTime.now())!.phase.label.toUpperCase()}',
                          style: AppText.label.copyWith(color: p.inkFaint),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () =>
                      Navigator.of(context).pushNamed(AppRoutes.settings),
                  icon: Icon(Icons.settings_outlined, size: 24, color: p.inkSoft),
                  tooltip: 'Impostazioni',
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 14),

            // ------------------------------------------- i sette giorni
            const _WeekStrip(),
            const SizedBox(height: 14),

            // ------------------------------- una corsa che non si e' persa
            const _RecoveryCard(),

            // ------------------------------------------------------- OGGI
            //
            // IL BLOCCO CHE C'E' SEMPRE.
            //
            // Si apre l'app per rispondere a una domanda: cosa faccio oggi.
            // Prima quella risposta compariva solo se in calendario c'era una
            // seduta, e stava al quarto posto - sotto il saluto, la prontezza e
            // una settimana che diceva zero tre volte. Quando non c'era, non
            // c'era niente al suo posto: e il vuoto non e' una risposta.
            _OggiCard(session: today),

            // --------------------------------------------- prossimi giorni
            const _ProssimiGiorni(),

            const SizedBox(height: 14),

            // ------------------------------------------------- come partire
            Row(
              children: <Widget>[
                Expanded(
                  child: _StartTile(
                    background: p.accent,
                    foreground: p.onAccent,
                    overline: 'Parti subito',
                    title: 'Corsa libera',
                    icon: Icons.directions_run_rounded,
                    onTap: () =>
                        Navigator.of(context).pushNamed(AppRoutes.run),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  // UN SOLO ACCENTO PER SCHERMATA.
                  //
                  // Prima questo era rosso e "Corsa libera" nero: l'occhio
                  // cadeva sull'azione secondaria. Il rosso adesso sta su
                  // quella che si usa davvero.
                  child: _StartTile(
                    background: p.surfaceElevated,
                    foreground: p.ink,
                    overline: 'Programmato',
                    title: 'Allenamenti',
                    icon: Icons.repeat_rounded,
                    onTap: () => Navigator.of(context)
                        .pushNamed(AppRoutes.workoutLibrary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // -------------------------------------------- questa settimana
            _WeekCard(
              stats: stats,
              obiettivoKm: plans.weekFor(DateTime.now())?.targetKm,
            ),

            // ------------------------------------------------- prontezza
            const SizedBox(height: 14),
            const _ReadinessCard(),

            // ---------------------------------------- passi della giornata
            const SizedBox(height: 14),
            const _StepsCard(),

            // ------------------------------------------------ ultima uscita
            const SectionTitle('Ultima uscita'),
            _LastActivityCard(activity: stats.lastActivity),

            // -------------------------------------------------------- vai a
            const SectionTitle('Vai a'),
            InsetList(
              separatorIndent: 58,
              children: <Widget>[
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.calendar_month_rounded,
                    color: p.accent,
                  ),
                  title: 'Piano di allenamento',
                  subtitle: plans.hasPlan
                      ? plans.config!.goal.label
                      : 'Nessun piano attivo',
                  onTap: () => Navigator.of(context).pushNamed(AppRoutes.plan),
                ),
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.speed_rounded,
                    color: p.blue,
                  ),
                  title: 'Forma e previsioni',
                  subtitle: 'Passi di allenamento e tempi di gara',
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.fitness),
                ),
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.person_rounded,
                    color: p.green,
                  ),
                  title: 'Profilo e personali',
                  subtitle: 'Cosa sai fare: serve al motore per non sbagliare',
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.profile),
                ),
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.emoji_events_rounded,
                    color: p.orange,
                  ),
                  title: 'Record personali',
                  subtitle: 'Quelli misurati dall\'app durante le corse',
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.records),
                ),
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.format_list_bulleted_rounded,
                    color: p.inkSoft,
                  ),
                  title: 'Storico',
                  subtitle: stats.totalActivities == 0
                      ? null
                      : '${stats.totalActivities} attivita registrate',
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.history),
                ),
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.show_chart_rounded,
                    color: p.green,
                  ),
                  title: 'Statistiche',
                  onTap: () => Navigator.of(context).pushNamed(AppRoutes.stats),
                ),
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.directions_walk_rounded,
                    color: p.blue,
                  ),
                  title: 'Scarpe',
                  onTap: () => Navigator.of(context).pushNamed(AppRoutes.shoes),
                ),
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.settings_rounded,
                    color: p.inkFaint,
                  ),
                  title: 'Impostazioni',
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.settings),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Riepilogo della settimana in corso, confrontato con le quattro precedenti.
///
/// Il confronto con la media e' piu' utile di un totale secco: dice se stai
/// facendo piu' o meno del solito, che e' la domanda vera.
/// "Ho trovato una corsa interrotta."
///
/// Compare quando l'app e' stata chiusa mentre si correva - risparmio
/// energetico, memoria finita, un crash - e sul disco e' rimasta la corsa
/// scritta fino a quel momento.
///
/// Non la salva da sola: mostra cosa ha trovato e lascia decidere. Salvare di
/// nascosto una corsa che magari era un avvio per sbaglio significherebbe
/// sporcare l'archivio, e l'archivio e' la base di ogni stima che l'app fa.
class _RecoveryCard extends StatelessWidget {
  const _RecoveryCard();

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final ActivityProvider activities = context.watch<ActivityProvider>();
    final RunSnapshot? corsa = activities.pendingRecovery;
    if (corsa == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(Icons.restore, size: 20, color: p.orange),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Ho trovato una corsa interrotta',
                    style: AppText.title.copyWith(color: p.ink, fontSize: 17),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${formatDateShort(corsa.startTime)}  ·  '
              '${formatDistanceWithUnit(corsa.distanceMeters)}  ·  '
              '${formatDuration(Duration(seconds: corsa.elapsedSeconds))}',
              style: AppText.body.copyWith(color: p.ink),
            ),
            const SizedBox(height: 6),
            Text(
              'L\'app si e\' chiusa mentre registravi. Questo e\' quello che '
              'era stato misurato fino a quel momento: gli ultimi secondi '
              'prima della chiusura non ci sono.',
              style: AppText.caption.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: FilledButton(
                      onPressed: () => activities.keepRecovered(),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: p.onAccent,
                      ),
                      child: const Text('Salvala'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 46,
                  child: TextButton(
                    onPressed: () => activities.discardRecovered(),
                    child: Text(
                      'Butta',
                      style: TextStyle(color: p.inkFaint),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Quanto sei pronto oggi, e cosa vuol dire per la seduta in programma.
///
/// PERCHE' STA IN CIMA ALLA HOME
/// -----------------------------
/// Perche' e' la domanda che uno si fa aprendo l'app la mattina. E perche' se
/// il motore ha qualcosa da dire - "ieri hai tirato, oggi tieniti facile" -
/// deve dirlo prima che tu esca di casa, non dopo.
///
/// Il numero non compare mai da solo: sotto c'e' sempre il primo motivo per
/// cui e' quello che e'. Un punteggio che non si puo' contestare e' un
/// oracolo, e un oracolo non si corregge.
class _ReadinessCard extends StatelessWidget {
  const _ReadinessCard();

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final ActivityProvider activities = context.watch<ActivityProvider>();

    // Senza zone non c'e' carico, e senza carico la prontezza sarebbe solo il
    // check-in: si mostra lo stesso, ma solo se il check-in c'e'.
    final bool haCarico = activities.trainingZones != null &&
        !activities.trainingLoad.isEmpty;
    final DailyCheckIn? oggi = activities.todayCheckIn;
    if (!haCarico && oggi == null) return const SizedBox.shrink();

    final Readiness r = activities.readiness;

    Color colore() => coloreBanda(r.band, p);

    return AppCard(
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.checkIn),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Text(
                  'PRONTEZZA',
                  style: AppText.label.copyWith(color: p.inkFaint),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                _AnelloProntezza(score: r.score, colore: colore()),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        r.band.label.toUpperCase(),
                        style: AppText.number(26, color: colore()).copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'su 100  ·  fiducia ${r.confidenceLabel}',
                        style: AppText.caption.copyWith(color: p.inkFaint),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (activities.todayRun != null) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                'Com\'eri prima di correre oggi. Quella di domani terra\' '
                'conto della seduta.',
                style: AppText.caption.copyWith(color: p.inkFaint),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              r.reasons.first,
              style: AppText.body.copyWith(
                color: r.blockedByPain ? p.red : p.inkSoft,
              ),
            ),
            if (r.reasons.length > 1) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                r.reasons[1],
                style: AppText.caption.copyWith(color: p.inkFaint),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Icon(
                  oggi == null ? Icons.add_circle_outline : Icons.edit_outlined,
                  size: 16,
                  color: p.accent,
                ),
                const SizedBox(width: 6),
                Text(
                  oggi == null
                      ? 'Fai il check-in di stamattina'
                      : 'Modifica il check-in di oggi',
                  style: AppText.caption.copyWith(
                    color: p.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
    );
  }
}

/// Cosa si fa oggi. Il blocco che c'e' sempre.
///
/// PERCHE' STA IN CIMA E PERCHE' NON SPARISCE MAI
/// ----------------------------------------------
/// Si apre un'app di allenamento per rispondere a una domanda sola: **cosa
/// faccio oggi**. Nella Home di prima quella risposta compariva solo se in
/// calendario c'era una seduta, e stava al quarto posto - sotto il saluto, la
/// prontezza, e una settimana che diceva zero tre volte.
///
/// Quando la seduta non c'era, al suo posto non c'era niente. Ma **il vuoto non
/// e' una risposta**: "oggi riposo" e "non hai un piano" sono due risposte
/// diverse, utili tutte e due, e nessuna delle due si legge da un'assenza.
///
/// Quindi questo blocco ha quattro facce e non puo' essere vuoto:
///
///  - c'e' una seduta -> la seduta, con il pulsante che fa partire proprio
///    quella;
///  - c'e' il piano ma oggi no -> riposo, e perche' conta;
///  - non c'e' un piano -> si puo' farlo, da qui;
///  - nessuna delle tre -> si corre e basta, che va benissimo.
class _OggiCard extends StatelessWidget {
  const _OggiCard({required this.session});

  final PlannedSession? session;

  @override
  Widget build(BuildContext context) {
    final PlanProvider plans = context.watch<PlanProvider>();

    if (session != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _OggiIntestazione(),
          const SizedBox(height: 8),
          _TodayCard(session: session!),
        ],
      );
    }

    final AppPalette p = AppPalette.of(context);
    final bool conPiano = plans.hasPlan;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _OggiIntestazione(),
        const SizedBox(height: 8),
        AppCard(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          onTap: conPiano
              ? null
              : () => Navigator.of(context).pushNamed(AppRoutes.planSetup),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    conPiano ? Icons.hotel_rounded : Icons.calendar_month_rounded,
                    size: 19,
                    color: conPiano ? p.blue : p.accent,
                  ),
                  const SizedBox(width: 9),
                  Text(
                    conPiano ? 'Riposo' : 'Non hai un piano',
                    style: AppText.title.copyWith(color: p.ink),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                conPiano
                    ? 'Il riposo e\' quando il corpo trasforma in allenamento '
                        'quello che hai corso. Saltarlo non ti rende piu\' '
                        'allenato: ti rende piu\' stanco alla prossima seduta.'
                    : 'Falcata puo\' scriverti le settimane sui giorni e sul '
                        'tempo che hai davvero, con i passi calcolati sulla tua '
                        'forma di adesso.',
                style: AppText.body.copyWith(color: p.inkSoft),
              ),
              if (!conPiano) ...<Widget>[
                const SizedBox(height: 13),
                SizedBox(
                  height: 46,
                  child: FilledButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pushNamed(AppRoutes.planSetup),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: p.onAccent,
                    ),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Crea un piano'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// "OGGI", con il verdetto della prontezza accanto.
///
/// La prontezza era una scheda grande per conto suo, prima di tutto il resto.
/// Ma il suo verdetto - pronto, normale, solo facile, riposa - serve **mentre
/// si guarda la seduta**, non dieci centimetri piu' su: e' li' che decide se
/// uscire. Il numero e i motivi restano nella scheda piu' in basso, per chi li
/// vuole.
class _OggiIntestazione extends StatelessWidget {
  const _OggiIntestazione();

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final ActivityProvider activities = context.watch<ActivityProvider>();

    final bool haCarico = activities.trainingZones != null &&
        !activities.trainingLoad.isEmpty;
    final bool mostraProntezza =
        haCarico || activities.todayCheckIn != null;
    final Readiness r = activities.readiness;

    return Row(
      children: <Widget>[
        Text('OGGI', style: AppText.label.copyWith(color: p.inkFaint)),
        const Spacer(),
        if (mostraProntezza)
          GestureDetector(
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.checkIn),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: coloreBanda(r.band, p).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                '${r.band.label} · ${r.score}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: coloreBanda(r.band, p),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Il colore di una banda di prontezza.
///
/// Sta qui fuori perche' lo usano sia la pillola in cima sia la scheda in
/// fondo: due copie dello stesso switch finirebbero per divergere, e si
/// vedrebbe - lo stesso stato con due colori nella stessa schermata.
Color coloreBanda(ReadinessBand banda, AppPalette p) {
  switch (banda) {
    case ReadinessBand.ready:
      return p.green;
    case ReadinessBand.normal:
      return p.blue;
    case ReadinessBand.easy:
      return p.orange;
    case ReadinessBand.rest:
      return p.red;
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.stats, this.obiettivoKm});

  final RunningStats stats;

  /// I chilometri che il piano prevede per questa settimana.
  ///
  /// PERCHE' CAMBIA TUTTO
  /// --------------------
  /// Senza, la scheda diceva "0.0 km - 0 uscite - Nessuna corsa questa
  /// settimana": tre modi di dire che non hai fatto niente, in prima pagina,
  /// con un anello vuoto a fianco. Non e' neutro, e' un rimprovero.
  ///
  /// Uno zero **accanto a un bersaglio** - 0 di 42 km, con l'anello che si
  /// riempie man mano - e' un invito. Lo stesso numero, e si legge al
  /// contrario.
  final double? obiettivoKm;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    // IL CONFRONTO SI FA CON LE SETTIMANE VERE
    //
    // Prima si divideva per quattro il totale delle ultime quattro settimane,
    // anche quando in tre di quelle l'app non era installata. A un atleta da
    // 60 km a settimana diceva "sopra la tua media di 10,5 km": un confronto
    // con un numero che non e' mai esistito.
    //
    // E' lo stesso difetto del punto di partenza del piano, quindi si usa la
    // stessa identica regola - mediana delle settimane intere, niente
    // confronto sotto le tre - invece di riscriverla qui. Due strade che
    // calcolano la stessa cosa finiscono sempre per divergere.
    // Il bersaglio del piano viene prima: e' una cosa che hai deciso tu, non
    // una media ricavata. Senza piano si ripiega sul confronto con il solito.
    final double? riferimento = stats.suggestedWeeklyKm;
    final double? bersaglio = obiettivoKm;
    final bool hasHistory = riferimento != null;

    final double ratio;
    final String note;
    if (bersaglio != null && bersaglio > 0) {
      ratio = stats.weekKm / bersaglio;
      final double restano = bersaglio - stats.weekKm;
      note = restano <= 0.5
          ? 'Settimana completata: ${bersaglio.toStringAsFixed(0)} km fatti'
          : 'di ${bersaglio.toStringAsFixed(0)} km previsti  ·  '
              'restano ${restano.toStringAsFixed(0)}';
    } else if (hasHistory) {
      ratio = stats.weekKm / riferimento;
      note = stats.weekKm >= riferimento
          ? 'Sopra le tue ${riferimento.toStringAsFixed(0)} km di solito'
          : 'Di solito fai ${riferimento.toStringAsFixed(0)} km a settimana';
    } else {
      ratio = stats.weekKm > 0 ? 1.0 : 0.0;
      note = stats.weekKm > 0
          ? 'Ancora poche settimane per un confronto'
          : 'La prima corsa della settimana la decidi tu';
    }

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      child: Row(
        children: <Widget>[
          ProgressRing(
            value: ratio,
            color: p.accent,
            trackColor: p.surfaceElevated,
            size: 64,
            thickness: 9,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'QUESTA SETTIMANA',
                  style: AppText.label.copyWith(color: p.inkFaint),
                ),
                const SizedBox(height: 7),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    Text(
                      stats.weekKm.toStringAsFixed(1),
                      style: AppText.number(34, color: p.ink),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'km',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: p.inkFaint,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      stats.weekActivities == 1
                          ? '1 uscita'
                          : '${stats.weekActivities} uscite',
                      style: AppText.caption.copyWith(color: p.inkFaint),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  note,
                  style: AppText.caption.copyWith(color: p.inkFaint),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Uno dei due riquadri colorati per iniziare a correre.
class _StartTile extends StatelessWidget {
  const _StartTile({
    required this.background,
    required this.foreground,
    required this.overline,
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final Color background;
  final Color foreground;
  final String overline;
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      overline.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label.copyWith(
                        color: foreground.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                  Icon(icon, size: 19, color: foreground.withValues(alpha: 0.9)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: AppText.title.copyWith(color: foreground),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LastActivityCard extends StatelessWidget {
  const _LastActivityCard({this.activity});

  final RunningActivity? activity;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final RunningActivity? last = activity;

    if (last == null) {
      return AppCard(
        child: Row(
          children: <Widget>[
            Icon(Icons.flag_outlined, color: p.inkFaint),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Nessuna attivita registrata. Premi Corsa libera per iniziare.',
                style: AppText.body.copyWith(color: p.inkSoft),
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      onTap: () => Navigator.of(context)
          .pushNamed(AppRoutes.activityDetail, arguments: last.id),
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  last.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title.copyWith(color: p.ink),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatRelativeDay(last.startTime),
                style: AppText.caption.copyWith(color: p.inkFaint),
              ),
              Icon(Icons.chevron_right, size: 20, color: p.separator),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              _MiniMetric(
                label: 'Distanza',
                value: formatDistanceWithUnit(last.distanceMeters),
              ),
              _MiniMetric(
                label: 'Tempo',
                value: formatDuration(last.duration),
              ),
              _MiniMetric(
                label: 'Passo',
                value: formatPaceWithUnit(last.averagePaceSecondsPerKm),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// La seduta prevista dal piano per oggi, con il pulsante per eseguirla.
class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.session});

  final PlannedSession session;

  /// L'avviso da mostrare sulla seduta di oggi, se ce n'e' uno.
  ///
  /// Due sole regole, le piu' nette:
  ///
  ///  - **dolore dichiarato** -> la qualita' non si fa. Non e' un consiglio.
  ///  - **prontezza bassa** -> la qualita' si sposta di un giorno, che costa
  ///    quasi niente e cambia parecchio.
  ///
  /// Su una seduta facile non si dice niente: un lento si corre anche stanchi,
  /// ed e' anzi il modo giusto di passare una giornata storta.
  String? _avviso(BuildContext context) {
    if (!session.isQuality) return null;
    // Gia' corsa: un consiglio su una seduta finita non serve a niente.
    if (context.watch<ActivityProvider>().todayRun != null) return null;
    final Readiness r = context.watch<ActivityProvider>().readiness;

    if (r.blockedByPain) {
      return 'Hai dichiarato un dolore. Oggi era in programma una seduta di '
          'qualita\': falla diventare un lento, o riposa. Le ripetute su un '
          'fastidio fanno un danno che nessun allenamento ripaga.';
    }
    if (!r.band.allowsQuality) {
      return 'Prontezza ${r.score} su 100: ${r.reasons.first.toLowerCase()}. '
          'Se puoi, sposta questa seduta a domani e oggi corri facile: un '
          'giorno di ritardo non cambia niente, una qualita\' fatta male '
          'costa una settimana.';
    }
    return null;
  }

  bool _avvisoGrave(BuildContext context) =>
      context.watch<ActivityProvider>().readiness.blockedByPain;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final Color tone = WorkoutColors.forKind(session.kind);
    final RunningActivity? fatta =
        context.watch<ActivityProvider>().todayRun;
    final String? avviso = _avviso(context);
    final bool grave = _avvisoGrave(context);

    final double? metri =
        session.distanceMeters ?? session.workout?.estimatedMeters;
    final int? secondi =
        session.durationSeconds ?? session.workout?.estimatedSeconds;
    final List<String> meta = <String>[
      if (metri != null) formatDistanceWithUnit(metri, decimals: 1),
      if (secondi != null) 'circa ${(secondi / 60).round()} min',
    ];

    // LA SCHEDA SCURA
    //
    // La seduta di oggi e' l'unica cosa scura della Home: l'occhio ci
    // cade per prima. Dentro c'e' la forma della seduta a blocchi - larghi
    // quanto durano, alti quanto sono duri - e il pulsante per partire.
    // Toccando la scheda si apre la seduta passo per passo.
    return Material(
      color: WorkoutColors.card,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).pushNamed(
          AppRoutes.seduta,
          arguments: session,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: tone,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      session.kind.label.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: WorkoutColors.card,
                      ),
                    ),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: WorkoutColors.cardInkFaint,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                session.title.toUpperCase(),
                style: AppText.number(46, color: WorkoutColors.cardInk)
                    .copyWith(fontWeight: FontWeight.w700, height: 1.0),
              ),
              if (meta.isNotEmpty) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  meta.join('  ·  '),
                  style: AppText.body.copyWith(
                    color: WorkoutColors.cardInkSoft,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (session.workout != null && !session.workout!.isEmpty) ...<Widget>[
                WorkoutBlocksBar(
                  workout: session.workout!,
                  kind: session.kind,
                  height: 54,
                ),
                const SizedBox(height: 8),
                WorkoutBlocksLegend(
                  workout: session.workout!,
                  kind: session.kind,
                ),
              ] else
                SessionBlockBar(kind: session.kind, height: 40),
              const SizedBox(height: 10),
              Text(
                session.detail,
                style: AppText.caption.copyWith(
                  color: WorkoutColors.cardInkFaint,
                  height: 1.35,
                ),
              ),

              // OGGI SI E' GIA' CORSO
              //
              // La scheda resta - e' il piano di oggi - ma dice che e' fatto,
              // e non propone piu' di partire ne' di spostare la seduta.
              // Quello che conta adesso e' il recupero; la fatica di oggi
              // entra nella prontezza di domani mattina.
              if (fatta != null) ...<Widget>[
                const SizedBox(height: 12),
                InkWell(
                  onTap: () => Navigator.of(context)
                      .pushNamed(AppRoutes.activityDetail, arguments: fatta.id),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
                    decoration: BoxDecoration(
                      color: WorkoutColors.long.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(Icons.check_circle_rounded,
                            size: 18, color: WorkoutColors.long),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Fatto: ${fatta.name}, '
                            '${formatDistanceWithUnit(fatta.distanceMeters)} in '
                            '${formatDuration(fatta.duration)}. Adesso recupera: '
                            'la fatica di oggi entra nella prontezza di domani.',
                            style: AppText.caption.copyWith(
                              color: WorkoutColors.cardInk,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              // LA REAZIONE DEL MOTORE
              //
              // Il programma e' stato scritto settimane fa. Se oggi non sei
              // nelle condizioni di farlo, dirlo QUI - sulla scheda della
              // seduta, prima che tu esca - e' l'unico momento in cui serve.
              //
              // Non cambia il piano e non toglie il pulsante: l'ultima parola
              // e' dell'atleta. Dice quello che sa e lascia decidere.
              if (avviso != null) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
                  decoration: BoxDecoration(
                    color: grave
                        ? p.red.withValues(alpha: 0.2)
                        : WorkoutColors.steady.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        grave
                            ? Icons.report_gmailerrorred_outlined
                            : Icons.info_outline,
                        size: 17,
                        color: grave
                            ? const Color(0xFFFF6B5E)
                            : WorkoutColors.steady,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          avviso,
                          style: AppText.caption.copyWith(
                            color: grave
                                ? const Color(0xFFFF8A80)
                                : WorkoutColors.steady,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (session.kind != SessionKind.race && fatta == null) ...<Widget>[
                const SizedBox(height: 14),
                SizedBox(
                  height: 54,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(context).pushNamed(
                      AppRoutes.run,
                      arguments: session.workout,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: WorkoutColors.work,
                      foregroundColor: WorkoutColors.card,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('INIZIA'),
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

/// I sette giorni della settimana in una striscia.
///
/// Oggi e' pieno, gli altri sono contorni. Sotto ogni giorno un puntino del
/// colore della seduta in programma; un segno di spunta verde dove si e'
/// corso. Toccando un giorno con una seduta, la seduta si apre.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip();

  static const List<String> _iniziali = <String>[
    'L', 'M', 'M', 'G', 'V', 'S', 'D',
  ];

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final PlanProvider plans = context.watch<PlanProvider>();
    final ActivityProvider activities = context.watch<ActivityProvider>();

    final DateTime adesso = DateTime.now();
    final DateTime oggi = DateTime(adesso.year, adesso.month, adesso.day);
    final DateTime lunedi =
        DateTime(oggi.year, oggi.month, oggi.day - (oggi.weekday - 1));

    final Set<int> corsi = <int>{};
    for (final RunningActivity a in activities.activities) {
      final DateTime g =
          DateTime(a.startTime.year, a.startTime.month, a.startTime.day);
      final int d = (g.difference(lunedi).inHours / 24).round();
      if (d >= 0 && d < 7) corsi.add(d);
    }

    return Row(
      children: <Widget>[
        for (int d = 0; d < 7; d++) ...<Widget>[
          if (d > 0) const SizedBox(width: 6),
          Expanded(
            child: Builder(builder: (BuildContext _) {
              final DateTime giorno =
                  DateTime(lunedi.year, lunedi.month, lunedi.day + d);
              final List<PlannedSession> sedute = plans.sessionsOn(giorno);
              final PlannedSession? seduta =
                  sedute.isEmpty ? null : sedute.first;
              final bool eOggi = giorno == oggi;
              final bool corso = corsi.contains(d);

              final Color fondo = eOggi ? p.ink : p.surface;
              final Color testo = eOggi ? p.background : p.ink;

              return GestureDetector(
                onTap: seduta == null
                    ? null
                    : () => Navigator.of(context).pushNamed(
                          AppRoutes.seduta,
                          arguments: seduta,
                        ),
                child: Container(
                  height: 70,
                  decoration: BoxDecoration(
                    color: fondo,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        _iniziali[d],
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: eOggi
                              ? p.background.withValues(alpha: 0.7)
                              : p.inkFaint,
                        ),
                      ),
                      Text(
                        '${giorno.day}',
                        style: AppText.number(22, color: testo),
                      ),
                      const SizedBox(height: 3),
                      SizedBox(
                        height: 10,
                        child: corso
                            ? const Icon(
                                Icons.check_rounded,
                                size: 12,
                                color: WorkoutColors.long,
                              )
                            : seduta == null
                                ? null
                                : Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: WorkoutColors.forKind(
                                        seduta.kind,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }
}

/// Le prossime sedute del piano, una per riga, con il tratto del loro colore.
///
/// Solo le prossime tre, nei prossimi sette giorni: quanto basta per
/// organizzarsi la settimana senza aprire il piano.
class _ProssimiGiorni extends StatelessWidget {
  const _ProssimiGiorni();

  static const List<String> _giorni = <String>[
    'Lun', 'Mar', 'Mer', 'Gio', 'Ven', 'Sab', 'Dom',
  ];

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final PlanProvider plans = context.watch<PlanProvider>();
    if (!plans.hasPlan) return const SizedBox.shrink();

    final DateTime adesso = DateTime.now();
    final DateTime oggi = DateTime(adesso.year, adesso.month, adesso.day);
    final List<PlannedSession> prossime = <PlannedSession>[];
    for (int d = 1; d <= 7 && prossime.length < 3; d++) {
      prossime.addAll(plans.sessionsOn(oggi.add(Duration(days: d))));
    }
    if (prossime.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SectionTitle('Prossimi giorni'),
        for (final PlannedSession s in prossime.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).pushNamed(
                  AppRoutes.seduta,
                  arguments: s,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 6,
                        height: 38,
                        decoration: BoxDecoration(
                          color: WorkoutColors.forKind(s.kind),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 40,
                        child: Column(
                          children: <Widget>[
                            Text(
                              _giorni[(s.date.weekday - 1).clamp(0, 6)]
                                  .toUpperCase(),
                              style: AppText.label.copyWith(
                                color: p.inkFaint,
                                fontSize: 10,
                              ),
                            ),
                            Text(
                              '${s.date.day}',
                              style: AppText.number(22, color: p.ink),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              s.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body.copyWith(
                                color: p.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${s.kind.label}'
                              '${s.distanceMeters == null ? '' : '  ·  ${formatDistanceAuto(s.distanceMeters!)}'}',
                              style: AppText.caption.copyWith(
                                color: p.inkSoft,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: p.inkFaint),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// L'anello della prontezza: pieno quanto il punteggio, del colore della
/// banda, con il numero in mezzo.
class _AnelloProntezza extends StatelessWidget {
  const _AnelloProntezza({required this.score, required this.colore});

  final int score;
  final Color colore;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return SizedBox(
      width: 76,
      height: 76,
      child: CustomPaint(
        painter: _AnelloPainter(
          quota: (score / 100).clamp(0.0, 1.0),
          colore: colore,
          traccia: p.separator,
        ),
        child: Center(
          child: Text('$score', style: AppText.number(30, color: p.ink)),
        ),
      ),
    );
  }
}

class _AnelloPainter extends CustomPainter {
  _AnelloPainter({
    required this.quota,
    required this.colore,
    required this.traccia,
  });

  final double quota;
  final Color colore;
  final Color traccia;

  @override
  void paint(Canvas canvas, Size size) {
    const double spessore = 8;
    final Rect r = Offset.zero & size;
    final Rect dentro = r.deflate(spessore / 2);
    final Paint base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = spessore
      ..color = traccia;
    canvas.drawArc(dentro, 0, math.pi * 2, false, base);
    if (quota <= 0) return;
    final Paint arco = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = spessore
      ..strokeCap = StrokeCap.round
      ..color = colore;
    canvas.drawArc(dentro, -math.pi / 2, math.pi * 2 * quota, false, arco);
  }

  @override
  bool shouldRepaint(_AnelloPainter old) =>
      old.quota != quota || old.colore != colore || old.traccia != traccia;
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label.toUpperCase(),
            style: AppText.label.copyWith(color: p.inkFaint),
          ),
          const SizedBox(height: 4),
          Text(value, style: AppText.number(17, color: p.ink)),
        ],
      ),
    );
  }
}


/// I passi di oggi, fuori dalla corsa: quanto si e' stati in piedi.
///
/// Un turno di lavoro in piedi e' un carico che la corsa non vede. Qui si
/// mostra; il testo per il coach lo riceve giorno per giorno.
class _StepsCard extends StatelessWidget {
  const _StepsCard();

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final DailyStepsProvider steps = context.watch<DailyStepsProvider>();

    if (!steps.available) {
      return AppCard(
        onTap: () => steps.askPermission(),
        child: Row(
          children: <Widget>[
            IconSquare(icon: Icons.directions_walk_rounded, color: p.inkFaint),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Passi della giornata: tocca per dare il permesso al '
                'contapassi.',
                style: AppText.body.copyWith(color: p.inkSoft),
              ),
            ),
          ],
        ),
      );
    }

    final DateTime oggi = DateTime.now();
    final DaySteps? diOggi = steps.stepsOn(oggi);
    final DaySteps? diIeri =
        steps.stepsOn(DateTime(oggi.year, oggi.month, oggi.day - 1));
    final DateTime? ultima = steps.lastReadingAt;

    final List<String> righe = <String>[
      if (diIeri != null) 'ieri ${formatThousands(diIeri.steps)}',
      if (diOggi != null && !diOggi.fromMidnight && diOggi.coveredFrom != null)
        'contati dalle ${_ora(diOggi.coveredFrom!)}',
      if (ultima != null) 'aggiornato alle ${_ora(ultima)}',
    ];

    return AppCard(
      onTap: () => steps.refresh(),
      child: Row(
        children: <Widget>[
          IconSquare(icon: Icons.directions_walk_rounded, color: p.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Passi oggi',
                  style: AppText.caption.copyWith(color: p.inkFaint),
                ),
                const SizedBox(height: 2),
                Text(
                  diOggi == null ? '--' : formatThousands(diOggi.steps),
                  style: AppText.number(26, color: p.ink),
                ),
                if (righe.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    righe.join(' · '),
                    style: AppText.caption.copyWith(color: p.inkFaint),
                  ),
                ],
                if (diOggi == null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    'Il conto parte da adesso: riapri l\'app piu\' tardi.',
                    style: AppText.caption.copyWith(color: p.inkFaint),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _ora(DateTime d) =>
      '${d.hour}:${d.minute.toString().padLeft(2, '0')}';
}
