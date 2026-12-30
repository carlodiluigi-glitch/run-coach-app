import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import '../l10n/lingua.dart';
import '../models/user_settings.dart';
import '../providers/settings_provider.dart';
import 'routes.dart';
import 'theme.dart';

/// Widget radice dell'applicazione.
class RunCoachApp extends StatelessWidget {
  const RunCoachApp({super.key});

  static const String appName = 'Falcata';

  /// Riga di paternita'. Sta in fondo alle impostazioni, non all'avvio:
  /// la prima pagina e' tutta del marchio.
  static const String credit = 'Creata da Carlo Di Luigi';

  static const String version = '2.31.0';

  /// Da quale scelta dell'utente dipende il tema.
  ///
  /// Si legge con `watch` perche' cambiare questa impostazione deve ridipingere
  /// l'app intera subito: un tema che cambia solo alla riapertura sembra un
  /// interruttore rotto.
  static ThemeMode _modo(ThemeChoice scelta) {
    switch (scelta) {
      case ThemeChoice.sistema:
        return ThemeMode.system;
      case ThemeChoice.chiaro:
        return ThemeMode.light;
      case ThemeChoice.scuro:
        return ThemeMode.dark;
    }
  }

  @override
  Widget build(BuildContext context) {
    final UserSettings impostazioni = context.watch<SettingsProvider>().settings;
    final ThemeChoice scelta = impostazioni.theme;
    // La lingua si decide qui, prima di disegnare qualsiasi cosa: tutte le
    // frasi dell'app la leggono da Lingua.
    Lingua.applica(impostazioni.lingua);
    return MaterialApp(
      // Quando la lingua cambia, l'app si ricostruisce da capo: le frasi
      // stanno anche in schermate che non si ridisegnerebbero da sole.
      key: ValueKey<String>(Lingua.codice),
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _modo(scelta),

      // I pezzi di interfaccia che arrivano da Flutter (il calendario, i
      // pulsanti Annulla/OK, i nomi dei mesi) seguono la lingua dell'app.
      // Questi tre delegati fanno parte dell'SDK: nessuna dipendenza
      // esterna in piu'.
      locale: Locale(Lingua.codice),
      supportedLocales: const <Locale>[Locale('it'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      initialRoute: AppRoutes.splash,
      onGenerateRoute: AppRoutes.onGenerateRoute,
    );
  }
}
