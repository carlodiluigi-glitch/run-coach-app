import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/routes.dart';
import '../app/tokens.dart';
import '../models/estimate.dart';
import '../providers/activity_provider.dart';
import '../providers/forza_provider.dart';
import '../providers/heart_strap_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/shoe_provider.dart';
import '../services/run_index_engine.dart';
import '../services/stats_service.dart';
import '../widgets/corridore.dart';
import '../widgets/guida_veloce.dart';
import '../widgets/workout_blocks.dart';
import '../l10n/lingua.dart';

/// LA SCHEDA "TU"
/// ==============
///
/// Tutto quello che riguarda te e l'app, a riquadri: in cima la forma (il
/// numero che dice come stai andando), sotto una griglia di voci colorate.
/// Prima queste voci stavano in fondo alla Home, in un elenco bianco di nove
/// righe da leggere una per una; qui si trovano con l'occhio, dal colore e
/// dall'icona.
class YouScreen extends StatelessWidget {
  const YouScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final ActivityProvider activities = context.watch<ActivityProvider>();
    final HeartStrapProvider fascia = context.watch<HeartStrapProvider>();
    final ShoeProvider shoes = context.watch<ShoeProvider>();
    final ForzaProvider forza = context.watch<ForzaProvider>();

    final String nome = settings.settings.hasUserName
        ? settings.settings.userName.trim()
        : tr('Tu');
    final int corse = activities.activities.length;
    final int scarpe = shoes.activeShoes.length;
    final bool voce = settings.settings.audioCoachEnabled;

    void apri(String route) => Navigator.of(context).pushNamed(route);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenSide,
            14,
            AppSpacing.screenSide,
            28,
          ),
          children: <Widget>[
            // ------------------------------------------------ chi sei
            Row(
              children: <Widget>[
                Container(
                  width: 58,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: WorkoutColors.card,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    nome.characters.first.toUpperCase(),
                    style: AppText.number(26, color: WorkoutColors.work)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        nome.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.number(36, color: p.ink).copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.0,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        corse == 1 ? tr('1 corsa registrata') : tr('{corse} corse registrate', <String, Object?>{'corse': corse}),
                        style: AppText.caption.copyWith(color: p.inkSoft),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ---------------------------------------------------- forma
            _FormaCard(
              result: activities.runIndex,
              trend: activities.indexTrend,
              onTap: () => apri(AppRoutes.fitness),
            ),
            const SizedBox(height: 14),

            // --------------------------------------------- le voci a riquadri
            _Griglia(
              children: <Widget>[
                _Riquadro(
                  icon: Icons.fitness_center_rounded,
                  color: forzaViola,
                  title: tr('Potenziamento'),
                  subtitle: forza.attiva
                      ? tr('Nel piano · {fatteNegliUltimi} in 4 settimane', <String, Object?>{'fatteNegliUltimi': forza.fatteNegliUltimi(28)})
                      : tr('Fuori dal piano'),
                  onTap: () => apri(AppRoutes.forza),
                ),
                _Riquadro(
                  icon: Icons.person_rounded,
                  color: p.green,
                  title: tr('Profilo'),
                  subtitle: tr('Età, peso, i tuoi personali'),
                  onTap: () => apri(AppRoutes.profile),
                ),
                _Riquadro(
                  icon: Icons.emoji_events_rounded,
                  color: p.orange,
                  title: tr('Record'),
                  subtitle: tr('Quelli misurati in corsa'),
                  onTap: () => apri(AppRoutes.records),
                ),
                _Riquadro(
                  icon: Icons.directions_walk_rounded,
                  color: const Color(0xFF2BB3A3),
                  title: tr('Scarpe'),
                  subtitle: scarpe == 0
                      ? tr('Aggiungi le tue scarpe')
                      : scarpe == 1
                          ? tr('1 paio in uso')
                          : tr('{scarpe} paia in uso', <String, Object?>{'scarpe': scarpe}),
                  onTap: () => apri(AppRoutes.shoes),
                ),
                _Riquadro(
                  icon: Icons.favorite_rounded,
                  color: p.red,
                  title: tr('Fascia cardio'),
                  subtitle: fascia.hasStrap
                      ? (fascia.strapName ?? tr('Scelta'))
                      : tr('Nessuna scelta'),
                  onTap: () => apri(AppRoutes.fascia),
                ),
                _Riquadro(
                  icon: Icons.record_voice_over_rounded,
                  color: p.orange,
                  title: tr('Voce del coach'),
                  subtitle: voce ? tr('Attiva') : tr('Spenta'),
                  onTap: () => apri(AppRoutes.voce),
                ),
                _Riquadro(
                  icon: Icons.forum_rounded,
                  color: const Color(0xFF6E5BD8),
                  title: tr('Parla col coach'),
                  subtitle: tr('Le ultime settimane per una chat'),
                  onTap: () => apri(AppRoutes.coach),
                ),
                _Riquadro(
                  icon: Icons.swap_vert_rounded,
                  color: p.blue,
                  title: tr('Importa ed esporta'),
                  subtitle: tr('Garmin, Strava, GPX, FIT'),
                  onTap: () => apri(AppRoutes.importa),
                ),
                _Riquadro(
                  icon: Icons.save_rounded,
                  color: p.green,
                  title: tr('Copia di sicurezza'),
                  subtitle: tr('Per non perdere le corse'),
                  onTap: () => apri(AppRoutes.backup),
                ),
                _Riquadro(
                  icon: Icons.settings_rounded,
                  color: p.inkSoft,
                  title: tr('Impostazioni'),
                  subtitle: tr('Tema, unità, registrazione'),
                  onTap: () => apri(AppRoutes.settings),
                ),
                _Riquadro(
                  icon: Icons.workspace_premium_rounded,
                  color: WorkoutColors.work,
                  title: tr('Falcata completa'),
                  subtitle: tr('Cosa è gratis e cosa no'),
                  onTap: () => apri(AppRoutes.unlock),
                ),
                // Suggerimenti dei tester (dicembre 2026): la guida, il
                // pulsante per la recensione e quello per consigliarla.
                _Riquadro(
                  icon: Icons.help_outline_rounded,
                  color: WorkoutColors.easy,
                  title: tr('Guida veloce'),
                  subtitle: tr('Dove sono le cose, in un minuto'),
                  onTap: () => mostraGuidaVeloce(context),
                ),
                _Riquadro(
                  icon: Icons.star_rounded,
                  color: WorkoutColors.steady,
                  title: tr('Valuta Falcata'),
                  subtitle: tr('Una recensione sincera sul Play Store'),
                  onTap: () => valutaFalcata(),
                ),
                _Riquadro(
                  icon: Icons.share_rounded,
                  color: WorkoutColors.long,
                  title: tr('Consiglia Falcata'),
                  subtitle: tr('Mandala a chi corre con te'),
                  onTap: () => consigliaFalcata(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Il riquadro scuro della forma: il numero grande, la tendenza accanto.
class _FormaCard extends StatelessWidget {
  const _FormaCard({
    required this.result,
    required this.trend,
    required this.onTap,
  });

  final RunIndexResult result;
  final ImprovementResult trend;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Estimate<double>? index = result.index;
    final double? cambio = trend.hasEnoughData ? trend.percentChange : null;
    final Color coloreCambio = cambio == null
        ? WorkoutColors.cardInkFaint
        : cambio >= 0
            ? WorkoutColors.long
            : WorkoutColors.race;

    return Material(
      color: WorkoutColors.card,
      borderRadius: BorderRadius.circular(AppRadius.card + 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card + 4),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 14, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      tr('FORMA E PREVISIONI'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: WorkoutColors.cardInkFaint,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: WorkoutColors.cardInkFaint,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (index == null)
                Text(
                  tr('Ancora qualche corsa e qui compare il tuo indice di forma, con i tempi '
                      'che puoi fare in gara.'),
                  style: AppText.body.copyWith(color: WorkoutColors.cardInkSoft),
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    Text(
                      index.value.toStringAsFixed(1).replaceAll('.', Lingua.virgola),
                      style: AppText.number(52, color: WorkoutColors.work)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        cambio == null
                            ? tr('indice di forma')
                            : tr('indice di forma  ·  {cambio} {cambio2}%', <String, Object?>{'cambio': cambio >= 0 ? '▲' : '▼', 'cambio2': cambio.abs().toStringAsFixed(1).replaceAll('.', Lingua.virgola)}),
                        style: AppText.caption.copyWith(color: coloreCambio),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 4),
              Text(
                tr('Passi di allenamento e tempi di gara'),
                style: TextStyle(fontSize: 13, color: WorkoutColors.cardInkSoft),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Due colonne di riquadri della stessa altezza per riga.
class _Griglia extends StatelessWidget {
  const _Griglia({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final List<Widget> righe = <Widget>[];
    for (int i = 0; i < children.length; i += 2) {
      if (i > 0) righe.add(const SizedBox(height: 10));
      righe.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(child: children[i]),
              const SizedBox(width: 10),
              Expanded(
                child: i + 1 < children.length
                    ? children[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }
    return Column(children: righe);
  }
}

/// Un riquadro: icona colorata in alto, il nome, una riga sotto.
class _Riquadro extends StatelessWidget {
  const _Riquadro({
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
    final bool chiaro = color == WorkoutColors.work || color == forzaViola;
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: chiaro ? WorkoutColors.card : Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.row.copyWith(
                  color: p.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(color: p.inkFaint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
