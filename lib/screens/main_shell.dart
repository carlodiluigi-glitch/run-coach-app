import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app/routes.dart';
import '../app/tokens.dart';
import '../models/training_plan.dart';
import '../providers/plan_provider.dart';
import '../widgets/corridore.dart';
import '../widgets/guida_veloce.dart';
import '../widgets/rapporto_errore.dart';
import '../widgets/workout_blocks.dart';
import 'activity_history_screen.dart';
import 'home_screen.dart';
import 'plan_screen.dart';
import 'you_screen.dart';
import '../l10n/lingua.dart';

/// FALCATA A SCHEDE
/// ================
///
/// Prima l'app era una Home lunghissima che finiva con un elenco di nove voci
/// ("Vai a"): per trovare una cosa bisognava scorrere e leggere. Adesso ogni
/// cosa ha la sua casa, a due tocchi al massimo:
///
///  - **Oggi**: cosa faccio oggi, e quattro riquadri su come sto;
///  - **Piano**: la settimana e il percorso verso l'obiettivo;
///  - **Corse**: lo storico, le statistiche, i record;
///  - **Tu**: forma, profilo, scarpe, fascia, voce, impostazioni.
///
/// In mezzo, sempre raggiungibile, il pulsante CORRI: da qualunque scheda si
/// parte con un tocco.
///
/// LE SCHEDE RESTANO VIVE
/// ----------------------
/// Le quattro schede stanno in un IndexedStack: passando da una all'altra non
/// si perde il punto in cui si era (lo scorrimento dello storico, il mese
/// scelto nelle statistiche).
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialTab = 0});

  final int initialTab;

  static const int oggi = 0;
  static const int piano = 1;
  static const int corse = 2;
  static const int tu = 3;

  /// La barra delle schede piu' vicina, per cambiare scheda da dentro una
  /// pagina (il cerchio con l'iniziale in Oggi porta a Tu).
  static MainShellState? of(BuildContext context) =>
      context.findAncestorStateOfType<MainShellState>();

  @override
  State<MainShell> createState() => MainShellState();
}

class MainShellState extends State<MainShell> {
  late int _tab = _valida(widget.initialTab);

  static int _valida(int t) => t < 0 ? 0 : (t > 3 ? 3 : t);

  int get tab => _tab;

  @override
  void initState() {
    super.initState();
    // Dopo il primo disegno: se l'ultima volta l'app si e' chiusa per un
    // errore, si chiede se mandare il rapporto (vedi rapporto_errore.dart).
    //
    // Poi, una volta sola, la guida veloce (suggerimento dei tester).
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await proponiRapportoErrore(context);
      if (!mounted) return;
      await guidaSeMaiVista(context);
    });
  }

  /// Quando si e' premuto Indietro l'ultima volta, sulla scheda Oggi.
  DateTime? _ultimoIndietro;

  /// Il tasto Indietro di Android: dalle altre schede riporta a Oggi; da
  /// Oggi chiede conferma (suggerimento dei tester): il primo tocco avvisa,
  /// il secondo entro due secondi chiude.
  void _indietro() {
    if (_tab != MainShell.oggi) {
      goTo(MainShell.oggi);
      return;
    }
    final DateTime ora = DateTime.now();
    final DateTime? prima = _ultimoIndietro;
    if (prima != null && ora.difference(prima) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _ultimoIndietro = ora;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(tr('Premi di nuovo Indietro per uscire')),
          duration: Duration(seconds: 2),
        ),
      );
  }

  void goTo(int tab) {
    if (tab == _tab) return;
    setState(() => _tab = _valida(tab));
  }

  @override
  Widget build(BuildContext context) {
    // Il tasto indietro di Android: vedi [_indietro].
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) _indietro();
      },
      child: Scaffold(
        body: IndexedStack(
          index: _tab,
          children: const <Widget>[
            HomeScreen(),
            PlanScreen(),
            ActivityHistoryScreen(),
            YouScreen(),
          ],
        ),
        bottomNavigationBar: _BarraSchede(
          tab: _tab,
          onTab: goTo,
          onCorri: () => showCorriSheet(context),
        ),
      ),
    );
  }
}

/// La barra in basso: quattro schede e il pulsante CORRI in mezzo.
class _BarraSchede extends StatelessWidget {
  const _BarraSchede({
    required this.tab,
    required this.onTab,
    required this.onCorri,
  });

  final int tab;
  final ValueChanged<int> onTab;
  final VoidCallback onCorri;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Material(
      color: p.surface,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.separator, width: 0.6)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(
              children: <Widget>[
                _Scheda(
                  icon: Icons.home_outlined,
                  iconOn: Icons.home_rounded,
                  label: tr('Oggi'),
                  on: tab == MainShell.oggi,
                  onTap: () => onTab(MainShell.oggi),
                ),
                _Scheda(
                  icon: Icons.calendar_month_outlined,
                  iconOn: Icons.calendar_month_rounded,
                  label: tr('Piano'),
                  on: tab == MainShell.piano,
                  onTap: () => onTab(MainShell.piano),
                ),
                Expanded(
                  child: Semantics(
                    button: true,
                    label: tr('Corri'),
                    child: InkResponse(
                      onTap: onCorri,
                      radius: 34,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Container(
                            width: 46,
                            height: 46,
                            decoration: const BoxDecoration(
                              color: WorkoutColors.work,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              size: 30,
                              color: WorkoutColors.card,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            tr('CORRI'),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: p.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                _Scheda(
                  icon: Icons.bar_chart_rounded,
                  iconOn: Icons.bar_chart_rounded,
                  label: tr('Corse'),
                  on: tab == MainShell.corse,
                  onTap: () => onTab(MainShell.corse),
                ),
                _Scheda(
                  icon: Icons.person_outline_rounded,
                  iconOn: Icons.person_rounded,
                  label: tr('Tu'),
                  on: tab == MainShell.tu,
                  onTap: () => onTab(MainShell.tu),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Scheda extends StatelessWidget {
  const _Scheda({
    required this.icon,
    required this.iconOn,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final IconData icon;
  final IconData iconOn;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final Color c = on ? p.ink : p.inkFaint;
    return Expanded(
      child: Semantics(
        selected: on,
        button: true,
        label: label,
        child: InkResponse(
          onTap: onTap,
          radius: 34,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(on ? iconOn : icon, size: 25, color: c),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                  color: c,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Il foglio che si apre col pulsante CORRI: come vuoi correre adesso.
///
/// Se oggi il piano ha una seduta, e' la prima voce: e' quasi sempre quella
/// che si cerca. Poi la corsa libera, un allenamento salvato, e la corsa
/// fatta senza telefono da scrivere a mano.
Future<void> showCorriSheet(BuildContext context) {
  final List<PlannedSession> oggi =
      context.read<PlanProvider>().sessionsOn(DateTime.now());
  final PlannedSession? seduta = oggi.isEmpty ? null : oggi.first;
  final NavigatorState nav = Navigator.of(context);

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (BuildContext ctx) {
      final AppPalette p = AppPalette.of(ctx);
      Widget voce({
        required IconData icon,
        required Color color,
        required String title,
        required String subtitle,
        required VoidCallback onTap,
        bool forte = false,
      }) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: forte ? WorkoutColors.card : p.surfaceElevated,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () {
                Navigator.of(ctx).pop();
                onTap();
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        icon,
                        color: color == WorkoutColors.work || color == forzaViola
                            ? WorkoutColors.card
                            : Colors.white,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            title,
                            style: AppText.row.copyWith(
                              fontWeight: FontWeight.w700,
                              color: forte ? WorkoutColors.cardInk : p.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(
                              color: forte
                                  ? WorkoutColors.cardInkSoft
                                  : p.inkFaint,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: forte ? WorkoutColors.cardInkFaint : p.inkFaint,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 12),
                child: Text(
                  tr('COME CORRI ADESSO?'),
                  style: AppText.label.copyWith(color: p.inkSoft),
                ),
              ),
              if (seduta != null)
                voce(
                  icon: Icons.flag_rounded,
                  color: WorkoutColors.work,
                  title: tr('La seduta di oggi'),
                  subtitle: seduta.title,
                  forte: true,
                  onTap: () =>
                      nav.pushNamed(AppRoutes.seduta, arguments: seduta),
                ),
              voce(
                icon: Icons.directions_run_rounded,
                color: p.blue,
                title: tr('Corsa libera'),
                subtitle: tr('Parti e basta: la voce ti dice passo e chilometri'),
                onTap: () => nav.pushNamed(AppRoutes.run),
              ),
              voce(
                icon: Icons.repeat_rounded,
                color: p.orange,
                title: tr('Un allenamento salvato'),
                subtitle: tr('Ripetute, progressivi, i tuoi allenamenti'),
                onTap: () => nav.pushNamed(AppRoutes.workoutLibrary),
              ),
              voce(
                icon: Icons.fitness_center_rounded,
                color: forzaViola,
                title: tr('Forza per correre'),
                subtitle: tr('A casa, a corpo libero, guidata dalla voce'),
                onTap: () => nav.pushNamed(AppRoutes.forza),
              ),
              voce(
                icon: Icons.edit_note_rounded,
                color: p.inkSoft,
                title: tr('Corsa fatta senza telefono'),
                subtitle: tr("Per quando il telefono non c'era: la scrivi a mano. Il tapis si registra da Corri"),
                onTap: () => nav.pushNamed(AppRoutes.manualRun),
              ),
            ],
          ),
        ),
      );
    },
  );
}
