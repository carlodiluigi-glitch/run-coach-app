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
import '../services/scambio_sedute.dart';
import '../services/session_classifier.dart';
import '../services/stats_service.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/forza_oggi.dart';
import '../widgets/guida_veloce.dart';
import '../widgets/metric_display.dart';
import '../widgets/pausa_piano.dart';
import '../widgets/workout_blocks.dart';
import 'activity_history_screen.dart';
import 'main_shell.dart';
import '../l10n/lingua.dart';

/// LA SCHEDA "OGGI"
/// ================
///
/// Risponde a una domanda sola, cosa faccio oggi, e sotto dice in quattro
/// riquadri come stai: prontezza, ultima corsa, passi, forma.
///
/// Prima qui c'era tutto: due pulsanti di partenza, la prontezza a tutta
/// larghezza, i passi, l'ultima uscita, e in fondo un elenco "Vai a" di nove
/// voci. Adesso si parte dal pulsante CORRI in basso, e le altre pagine hanno
/// la loro scheda (Piano, Corse, Tu).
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
    final String nome = settings.settings.hasUserName
        ? settings.settings.userName.trim()
        : RunCoachApp.appName;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenSide,
            8,
            AppSpacing.screenSide,
            28,
          ),
          children: <Widget>[
            // ------------------------------------------------ intestazione
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        formatDateLong(DateTime.now()).toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.label.copyWith(color: p.inkSoft),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        settings.settings.greeting.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.number(42, color: p.ink).copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.0,
                        ),
                      ),
                      if (plans.hasPlan &&
                          plans.weekFor(DateTime.now()) != null)
                        Text(
                          tr('SETTIMANA {weekFor} DI {plans}  ·  {weekFor2}', <String, Object?>{'weekFor': plans.weekFor(DateTime.now())!.number, 'plans': plans.plan!.weeks.length, 'weekFor2': plans.weekFor(DateTime.now())!.phase.labelFor(plans.plan!.config.goal).toUpperCase()}),
                          style: AppText.label.copyWith(color: p.inkFaint),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                // Il cerchio con l'iniziale porta alla scheda Tu: profilo,
                // forma, impostazioni.
                Semantics(
                  button: true,
                  label: tr('Tu e impostazioni'),
                  child: InkResponse(
                    radius: 28,
                    onTap: () {
                      final MainShellState? shell = MainShell.of(context);
                      if (shell != null) {
                        shell.goTo(MainShell.tu);
                      } else {
                        Navigator.of(context).pushNamed(AppRoutes.settings);
                      }
                    },
                    child: Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: WorkoutColors.card,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        nome.characters.first.toUpperCase(),
                        style: AppText.number(20, color: WorkoutColors.work)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // ------------------------------------------- i sette giorni
            const _WeekStrip(),
            const SizedBox(height: 14),

            // ------------------------------- una corsa che non si e' persa
            const _RecoveryCard(),

            // ------------------- la qualita' fatta ieri al posto del facile
            const _ScambioCard(),

            // ------------------------------------------------------- OGGI
            _OggiCard(session: today),
            const PausaCard(),
            const ForzaOggiCard(),
            const MantenimentoCard(),
            const SizedBox(height: 14),

            // ------------------------------------------- quattro riquadri
            const _QuattroRiquadri(),
            const SizedBox(height: 14),

            // -------------------------------------------- questa settimana
            _WeekCard(
              stats: stats,
              obiettivoKm: plans.weekFor(DateTime.now())?.targetKm,
            ),

            // ---------------- "ti piace Falcata?", dopo cinque corse, una volta
            PassaparolaCard(corse: activities.activities.length),
          ],
        ),
      ),
    );
  }
}

/// I quattro riquadri di Oggi, due per riga, della stessa altezza.
class _QuattroRiquadri extends StatelessWidget {
  const _QuattroRiquadri();

  @override
  Widget build(BuildContext context) {
    Widget riga(Widget a, Widget b) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: a),
              const SizedBox(width: 10),
              Expanded(child: b),
            ],
          ),
        );
    return Column(
      children: <Widget>[
        riga(const _RiquadroProntezza(), const _RiquadroUltima()),
        const SizedBox(height: 10),
        riga(const _RiquadroPassi(), const _RiquadroForma()),
      ],
    );
  }
}

/// Il riquadro tipo: etichetta e icona colorata in alto, il numero grande,
/// una riga sotto. A sinistra, se serve, una striscia colorata (l'intensita'
/// dell'ultima corsa).
class _Riquadro extends StatelessWidget {
  const _Riquadro({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.sub,
    this.subColor,
    this.stripe,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final String value;
  final String sub;
  final Color? subColor;
  final Color? stripe;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final bool chiaro = iconColor == WorkoutColors.work;
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: stripe == null
              ? null
              : BoxDecoration(
                  border: Border(left: BorderSide(color: stripe!, width: 6)),
                ),
          padding: EdgeInsets.fromLTRB(stripe == null ? 14 : 10, 12, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label.copyWith(color: p.inkSoft),
                    ),
                  ),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: iconColor,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      icon,
                      size: 17,
                      color: chiaro ? WorkoutColors.card : Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: AppText.number(36, color: p.ink)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                sub,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(
                  color: subColor ?? p.inkFaint,
                  fontWeight: subColor == null ? null : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Prontezza: il punteggio e la banda. Tocca per il check-in.
class _RiquadroProntezza extends StatelessWidget {
  const _RiquadroProntezza();

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final ActivityProvider activities = context.watch<ActivityProvider>();
    final bool haCarico = activities.trainingZones != null &&
        !activities.trainingLoad.isEmpty;
    final DailyCheckIn? oggi = activities.todayCheckIn;
    void apri() => Navigator.of(context).pushNamed(AppRoutes.checkIn);

    if (!haCarico && oggi == null) {
      return _Riquadro(
        label: tr('PRONTEZZA'),
        icon: Icons.favorite_rounded,
        iconColor: p.green,
        value: '--',
        sub: tr('Fai il check-in di stamattina'),
        subColor: p.accent,
        onTap: apri,
      );
    }
    final Readiness r = activities.readiness;
    final Color c = coloreBanda(r.band, p);
    return _Riquadro(
      label: tr('PRONTEZZA'),
      icon: Icons.favorite_rounded,
      iconColor: c,
      value: '${r.score}',
      sub: oggi == null
          ? tr('{label} · fai il check-in', <String, Object?>{'label': r.band.label})
          : r.band.label,
      subColor: c,
      onTap: apri,
    );
  }
}

/// L'ultima corsa: distanza grande, passo e battito sotto, la striscia del
/// colore dell'intensita'.
class _RiquadroUltima extends StatelessWidget {
  const _RiquadroUltima();

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final ActivityProvider activities = context.watch<ActivityProvider>();
    final RunningActivity? last = activities.stats.lastActivity;

    if (last == null) {
      return _Riquadro(
        label: tr('ULTIMA CORSA'),
        icon: Icons.show_chart_rounded,
        iconColor: p.blue,
        value: '--',
        sub: tr('Nessuna corsa: premi CORRI'),
      );
    }
    final SessionIntensity? intensita =
        activities.analysisOf(last)?.intensity;
    final int? fc = last.heartRateAverage;
    return _Riquadro(
      label: formatRelativeDay(last.startTime).toUpperCase(),
      icon: Icons.show_chart_rounded,
      iconColor: p.blue,
      value: formatDistanceWithUnit(last.distanceMeters),
      sub: '${formatPaceWithUnit(last.averagePaceSecondsPerKm)}'
          '${fc == null ? '' : ' · ♥ $fc'}'
          '${intensita == null ? '' : ' · ${intensita.label.toLowerCase()}'}',
      stripe: intensita == null ? null : intensityColor(intensita),
      onTap: () => Navigator.of(context)
          .pushNamed(AppRoutes.activityDetail, arguments: last.id),
    );
  }
}

/// I passi di oggi, con quelli di ieri sotto. Tocca per aggiornare.
class _RiquadroPassi extends StatelessWidget {
  const _RiquadroPassi();

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final DailyStepsProvider steps = context.watch<DailyStepsProvider>();
    const Color verde = Color(0xFF5C7A00);

    if (!steps.available) {
      return _Riquadro(
        label: tr('PASSI'),
        icon: Icons.directions_walk_rounded,
        iconColor: verde,
        value: '--',
        sub: tr('Tocca per dare il permesso al contapassi'),
        subColor: p.accent,
        onTap: () => steps.askPermission(),
      );
    }
    final DateTime oggi = DateTime.now();
    final DaySteps? diOggi = steps.stepsOn(oggi);
    final DaySteps? diIeri =
        steps.stepsOn(DateTime(oggi.year, oggi.month, oggi.day - 1));
    return _Riquadro(
      label: tr('PASSI'),
      icon: Icons.directions_walk_rounded,
      iconColor: verde,
      value: diOggi == null ? '--' : formatThousands(diOggi.steps),
      sub: diOggi == null
          ? tr('Il conto parte da adesso')
          : diIeri == null
              ? tr('oggi')
              : tr('ieri {formatThousands}', <String, Object?>{'formatThousands': formatThousands(diIeri.steps)}),
      onTap: () => steps.refresh(),
    );
  }
}

/// L'indice di forma, con la tendenza. Tocca per forma e previsioni.
class _RiquadroForma extends StatelessWidget {
  const _RiquadroForma();

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final ActivityProvider activities = context.watch<ActivityProvider>();
    final double? indice = activities.runIndex.index?.value;
    final ImprovementResult trend = activities.indexTrend;
    final double? cambio = trend.hasEnoughData ? trend.percentChange : null;
    const Color viola = Color(0xFF6E5BD8);

    return _Riquadro(
      label: tr('FORMA'),
      icon: Icons.speed_rounded,
      iconColor: viola,
      value: indice == null
          ? '--'
          : indice.toStringAsFixed(1).replaceAll('.', Lingua.virgola),
      sub: indice == null
          ? tr("Servono ancora un po' di corse")
          : cambio == null
              ? tr('indice di forma')
              : tr('{cambio} {cambio2}% indice di forma', <String, Object?>{'cambio': cambio >= 0 ? '▲' : '▼', 'cambio2': cambio.abs().toStringAsFixed(1).replaceAll('.', Lingua.virgola)}),
      subColor: cambio == null ? null : (cambio >= 0 ? p.green : p.red),
      onTap: () => Navigator.of(context).pushNamed(AppRoutes.fitness),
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
                    tr('Ho trovato una corsa interrotta'),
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
              tr("L'app si è chiusa mentre registravi. Questo è quello che era stato "
                  'misurato fino a quel momento: gli ultimi secondi prima della chiusura non '
                  'ci sono.'),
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
                      child: Text(tr('Salvala')),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 46,
                  child: TextButton(
                    onPressed: () => activities.discardRecovered(),
                    child: Text(
                      tr('Butta'),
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
                    conPiano ? tr('Riposo') : tr('Non hai un piano'),
                    style: AppText.title.copyWith(color: p.ink),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                conPiano
                    ? tr('Il riposo è quando il corpo trasforma in allenamento quello che hai '
                          'corso. Saltarlo non ti rende più allenato: ti rende più stanco alla '
                          'prossima seduta.')
                    : tr('Falcata può scriverti le settimane sui giorni e sul tempo che hai '
                          'davvero, con i passi calcolati sulla tua forma di adesso.'),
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
                    label: Text(tr('Crea un piano')),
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
        Text(tr('OGGI'), style: AppText.label.copyWith(color: p.inkFaint)),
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
          ? tr('Settimana completata: {bersaglio} km fatti', <String, Object?>{'bersaglio': bersaglio.toStringAsFixed(0)})
          : tr('di {bersaglio} km previsti  ·  restano {restano}', <String, Object?>{'bersaglio': bersaglio.toStringAsFixed(0), 'restano': restano.toStringAsFixed(0)});
    } else if (hasHistory) {
      ratio = stats.weekKm / riferimento;
      note = stats.weekKm >= riferimento
          ? tr('Sopra le tue {riferimento} km di solito', <String, Object?>{'riferimento': riferimento.toStringAsFixed(0)})
          : tr('Di solito fai {riferimento} km a settimana', <String, Object?>{'riferimento': riferimento.toStringAsFixed(0)});
    } else {
      ratio = stats.weekKm > 0 ? 1.0 : 0.0;
      note = stats.weekKm > 0
          ? tr('Ancora poche settimane per un confronto')
          : tr('La prima corsa della settimana la decidi tu');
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
                  tr('QUESTA SETTIMANA'),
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
                          ? tr('1 uscita')
                          : tr('{weekActivities} uscite', <String, Object?>{'weekActivities': stats.weekActivities}),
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
      return tr('Hai dichiarato un dolore. Oggi era in programma una seduta di qualità: '
                 'falla diventare un lento, o riposa. Le ripetute su un fastidio fanno un '
                 'danno che nessun allenamento ripaga.');
    }
    if (!r.band.allowsQuality) {
      return tr('Prontezza {score} su 100: {toLowerCase}. Se puoi, sposta questa seduta a '
                 'domani e oggi corri facile: un giorno di ritardo non cambia niente, una '
                 'qualità fatta male costa una settimana.', <String, Object?>{'score': r.score, 'toLowerCase': r.reasons.first.toLowerCase()});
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
      if (secondi != null) tr('circa {secondi} min', <String, Object?>{'secondi': (secondi / 60).round()}),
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
                            tr('Fatto: {name}, {formatDistanceWithUnit} in {formatDuration}. Adesso '
                                'recupera: la fatica di oggi entra nella prontezza di domani.', <String, Object?>{'name': fatta.nomeMostrato, 'formatDistanceWithUnit': formatDistanceWithUnit(fatta.distanceMeters), 'formatDuration': formatDuration(fatta.duration)}),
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
                    label: Text(tr('INIZIA')),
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


/// "Ieri hai gia' fatto la qualita'": propone di scambiare i due giorni.
///
/// Vedi services/scambio_sedute.dart. Compare solo la mattina dopo una
/// qualita' corsa al posto di un facile (o del riposo), se oggi il piano ha
/// un'altra qualita'.
class _ScambioCard extends StatelessWidget {
  const _ScambioCard();

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final ActivityProvider activities = context.watch<ActivityProvider>();
    final PlanProvider plans = context.watch<PlanProvider>();
    final PropostaScambio? proposta = ScambioSeduteService.proponi(
      piano: plans.plan,
      corse: activities.activities,
      eraQualita: (RunningActivity a) =>
          activities.analysisOf(a)?.intensity.countsAsQuality ?? false,
      scambi: plans.scambi,
    );
    if (proposta == null) return const SizedBox.shrink();

    final PlannedSession? facile = proposta.facile;
    final String testo = facile == null
        ? tr('Ieri era riposo e hai corso una seduta di qualità. Rifare oggi '
            '{qualita} vorrebbe dire due sedute dure di fila. Scambio i giorni? '
            'La qualità di oggi conta come fatta, e oggi riposi.',
            <String, Object?>{'qualita': proposta.qualita.title})
        : tr('Ieri c\'era {facile} e hai corso una seduta di qualità. Rifare '
            'oggi {qualita} vorrebbe dire due sedute dure di fila. Scambio i '
            'giorni? La qualità di oggi conta come fatta, e oggi corri {facile}.',
            <String, Object?>{
              'facile': facile.title,
              'qualita': proposta.qualita.title,
            });

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(Icons.swap_horiz_rounded, size: 20, color: p.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tr('Ieri hai già fatto la qualità'),
                    style: AppText.title.copyWith(color: p.ink, fontSize: 17),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(testo, style: AppText.body.copyWith(color: p.inkSoft)),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: FilledButton(
                      onPressed: () => plans.scambia(proposta.scambio),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: p.onAccent,
                      ),
                      child: Text(tr('Sì, scambia')),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 46,
                  child: TextButton(
                    onPressed: () => plans.rifiutaScambio(proposta.scambio),
                    child: Text(
                      tr('No, la faccio'),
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
