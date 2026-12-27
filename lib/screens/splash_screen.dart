import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app/app.dart';
import '../app/routes.dart';
import '../app/tokens.dart';
import '../providers/settings_provider.dart';
import '../l10n/lingua.dart';

/// Schermata di apertura: il nome dell'app e il saluto, poi si entra.
///
/// Non e' solo decorazione. I dati locali (impostazioni, attivita', scarpe)
/// vengono letti da file all'avvio: questa schermata copre quel momento, che
/// altrimenti si vedrebbe come uno sfarfallio bianco.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  /// Quanto resta visibile. Abbastanza per leggere il saluto, non tanto da
  /// diventare un'attesa.
  static const Duration duration = Duration(milliseconds: 1600);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _visible = false;
  Timer? _timer;

  /// Evita che un doppio tocco (o un tocco proprio mentre scade il tempo)
  /// faccia cambiare schermata due volte.
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    // La comparsa parte al primo fotogramma utile, cosi' l'animazione si
    // vede davvero invece di essere gia' finita quando lo schermo si accende.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _visible = true);
    });
    _timer = Timer(SplashScreen.duration, _goOn);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _goOn() {
    if (!mounted || _leaving) return;
    _leaving = true;
    _timer?.cancel();
    final SettingsProvider settings = context.read<SettingsProvider>();
    // Chi apre Falcata per la prima volta fa il primo avvio: sei tocchi dal
    // nome al piano. Chi aggiorna da una versione senza guida la vede una
    // volta sola, con i suoi dati gia' scritti dentro.
    final String dove;
    if (!settings.settings.welcomeDone) {
      dove = AppRoutes.primoAvvio;
    } else if (!settings.settings.guideDone) {
      dove = AppRoutes.guide;
    } else {
      dove = AppRoutes.home;
    }
    Navigator.of(context).pushReplacementNamed(dove);
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.run;
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final bool hasName = settings.settings.hasUserName;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: p.background,
        body: GestureDetector(
          // Toccando si salta l'attesa: chi apre l'app per partire non deve
          // aspettare un'animazione.
          behavior: HitTestBehavior.opaque,
          onTap: _goOn,
          child: SafeArea(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) {
                // IL MARCHIO PRENDE LA PAGINA
                // ---------------------------
                // Tutto si misura sulla larghezza dello schermo, non in
                // punti fissi: su un telefono piccolo e su uno grande il
                // segno occupa la stessa parte della pagina.
                final double largo = math.min(c.maxWidth, c.maxHeight * 0.62);
                final double segno = largo * 0.78;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
                  child: Column(
                    children: <Widget>[
                      Expanded(
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              // Il segno dell'app, lo stesso dell'icona: tre
                              // falcate che si allungano, una dopo l'altra.
                              _Segno(
                                larghezza: segno,
                                colore: p.accent,
                                acceso: _visible,
                              ),
                              SizedBox(height: segno * 0.16),
                              AnimatedOpacity(
                                opacity: _visible ? 1 : 0,
                                duration: const Duration(milliseconds: 600),
                                curve: Curves.easeOut,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    RunCoachApp.appName.toUpperCase(),
                                    // Come le prime versioni (Inter, 42,
                                    // spaziato), un filo piu' grande e
                                    // molto piu' sottile: il segno sopra fa
                                    // gia' la parte forte.
                                    style: TextStyle(
                                      fontSize: 46,
                                      fontWeight: FontWeight.w400,
                                      letterSpacing: 12,
                                      height: 1,
                                      color: p.ink,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      AnimatedOpacity(
                        opacity: _visible ? 1 : 0,
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOut,
                        child: Text(
                          hasName
                              ? settings.settings.greeting
                              : tr('Allenati meglio'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.2,
                            color: p.inkSoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Le tre falcate dell'icona, in grande, che si allungano una dopo l'altra
/// come tre passi che prendono velocita'.
class _Segno extends StatelessWidget {
  const _Segno({
    required this.larghezza,
    required this.colore,
    required this.acceso,
  });

  final double larghezza;
  final Color colore;
  final bool acceso;

  @override
  Widget build(BuildContext context) {
    // Proporzioni dell'icona: 18, 32 e 46 su 46, spessore 8.
    final double spessore = larghezza * 0.17;
    final double spazio = spessore * 0.7;
    const List<double> quote = <double>[0.39, 0.70, 1.0];
    return SizedBox(
      width: larghezza,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (int i = 0; i < quote.length; i++) ...<Widget>[
            if (i > 0) SizedBox(height: spazio),
            AnimatedContainer(
              duration: Duration(milliseconds: 520 + i * 160),
              curve: Curves.easeOutCubic,
              width: acceso ? larghezza * quote[i] : spessore,
              height: spessore,
              decoration: BoxDecoration(
                color: colore,
                borderRadius: BorderRadius.circular(spessore / 2),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
