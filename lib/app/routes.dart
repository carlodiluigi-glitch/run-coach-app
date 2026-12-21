import 'package:flutter/material.dart';

import '../models/forza.dart';
import '../models/training_plan.dart';
import '../models/workout.dart';
import '../screens/backup_screen.dart';
import '../screens/battery_screen.dart';
import '../screens/voice_screen.dart';
import '../screens/checkin_screen.dart';
import '../screens/coach_import_screen.dart';
import '../screens/coach_screen.dart';
import '../screens/activity_detail_screen.dart';
import '../screens/activity_history_screen.dart';
import '../screens/manual_run_screen.dart';
import '../screens/fitness_screen.dart';
import '../screens/forza_guidata_screen.dart';
import '../screens/forza_libreria_screen.dart';
import '../screens/forza_screen.dart';
import '../screens/main_shell.dart';
import '../screens/primo_avvio_screen.dart';
import '../screens/import_screen.dart';
import '../screens/plan_screen.dart';
import '../screens/plan_setup_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/records_screen.dart';
import '../screens/run_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/share_screen.dart';
import '../screens/shoes_screen.dart';
import '../screens/splash_screen.dart';
import '../screens/stats_screen.dart';
import '../screens/unlock_screen.dart';
import '../screens/week_edit_screen.dart';
import '../screens/guide_screen.dart';
import '../screens/heart_strap_screen.dart';
import '../screens/session_screen.dart';
import '../screens/workout_builder_screen.dart';
import '../screens/workout_library_screen.dart';

/// Nomi delle rotte dell'app, in un unico posto.
class AppRoutes {
  AppRoutes._();

  /// Schermata di apertura: e' la prima cosa che parte.
  static const String splash = '/';

  /// Benvenuto del primo avvio (chiede il nome). Mostrato una volta sola.
  static const String welcome = '/welcome';

  /// La guida a vignette. Al primo avvio prende il posto del benvenuto; da
  /// Impostazioni si riapre passando `true` come argomento (alla fine torna
  /// indietro invece di andare alla Home).
  static const String guide = '/guida';

  static const String home = '/home';
  static const String run = '/run';
  static const String workoutLibrary = '/workouts';
  static const String workoutBuilder = '/workout-builder';
  static const String history = '/history';

  /// Aggiungere a mano una corsa che il GPS non ha visto: il tapis roulant,
  /// una gara corsa senza telefono, l'uscita in cui il segnale e' morto.
  static const String manualRun = '/corsa-a-mano';
  static const String activityDetail = '/activity';
  static const String shoes = '/shoes';
  static const String stats = '/stats';
  static const String records = '/records';
  static const String settings = '/settings';

  /// Forma attuale: indice, passi, previsioni.
  static const String fitness = '/fitness';

  /// Piano di allenamento attivo.
  static const String plan = '/plan';

  /// Creazione di un nuovo piano.
  static const String planSetup = '/plan-setup';

  /// Cambia i giorni di una settimana sola. Argomento: il numero (int).
  static const String weekEdit = '/settimana';

  /// Immagine della corsa da mandare. Argomento: l'id dell'attivita' (String).
  static const String share = '/condividi';

  /// Cosa e' gratis, cosa si paga, quanto.
  static const String unlock = '/sblocca';

  /// Profilo dell'atleta e personali dichiarati.
  static const String profile = '/profile';

  /// Il check-in del mattino: come stai, in tre domande.
  static const String checkIn = '/check-in';

  /// Perche' il telefono ferma le app, e cosa farci.
  static const String battery = '/batteria';

  /// Copia di sicurezza dell'archivio: salvare e rimettere.
  static const String backup = '/copia';

  /// Portare dentro le corse gia' fatte (GPX, TCX, FIT, zip) e portarle
  /// fuori tutte in GPX.
  static const String importa = '/importa';

  /// Il primo avvio: in sei tocchi dal nome al piano.
  static const String primoAvvio = '/primo-avvio';

  /// La fascia cardio: sceglierla, vederla funzionare, le zone.
  static const String fascia = '/fascia';

  /// Una seduta del piano, per intero. Argomento: la [PlannedSession].
  static const String seduta = '/seduta';

  /// Quale voce usa il coach, e quanto deve dire.
  static const String voce = '/voce';

  /// Il potenziamento: la seduta di oggi, o quella scelta. Argomento
  /// facoltativo: la [SedutaForza].
  static const String forza = '/forza';

  /// Tutti gli esercizi di forza, per famiglia.
  static const String forzaLibreria = '/forza/esercizi';

  /// La seduta guidata. Argomento: la [SedutaForza].
  static const String forzaGuidata = '/forza/guidata';

  /// Il testo per discutere la settimana con un'AI.
  static const String coach = '/coach';

  /// Incollare la settimana proposta dall'AI.
  static const String coachImport = '/coach/incolla';

  /// Generatore delle rotte con gestione degli argomenti.
  static Route<dynamic> onGenerateRoute(RouteSettings routeSettings) {
    switch (routeSettings.name) {
      case splash:
        return MaterialPageRoute<void>(
          builder: (_) => const SplashScreen(),
          settings: routeSettings,
        );

      // Il vecchio benvenuto e' diventato l'ultima vignetta della guida: la
      // rotta resta, per chi la chiama ancora, e porta alla guida.
      case welcome:
      case primoAvvio:
        return MaterialPageRoute<void>(
          builder: (_) => PrimoAvvioScreen(
            fromSettings: routeSettings.arguments == true,
          ),
          settings: routeSettings,
        );

      case guide:
        return MaterialPageRoute<void>(
          builder: (_) => GuideScreen(
            fromSettings: routeSettings.arguments == true,
          ),
          settings: routeSettings,
        );

      // La Home e' la scheda Oggi dentro le schede: si arriva sempre alle
      // schede, e l'argomento (un numero) dice quale aprire.
      case home:
        final Object? scheda = routeSettings.arguments;
        return MaterialPageRoute<void>(
          builder: (_) => MainShell(initialTab: scheda is int ? scheda : 0),
          settings: routeSettings,
        );

      case forza:
        final Object? sf = routeSettings.arguments;
        return MaterialPageRoute<void>(
          builder: (_) => ForzaScreen(seduta: sf is SedutaForza ? sf : null),
          settings: routeSettings,
        );

      case forzaLibreria:
        return MaterialPageRoute<void>(
          builder: (_) => const ForzaLibreriaScreen(),
          settings: routeSettings,
        );

      case forzaGuidata:
        final Object? sg = routeSettings.arguments;
        return MaterialPageRoute<bool>(
          builder: (_) => sg is SedutaForza
              ? ForzaGuidataScreen(seduta: sg)
              : const ForzaScreen(),
          settings: routeSettings,
        );

      case run:
        final Object? args = routeSettings.arguments;
        return MaterialPageRoute<void>(
          builder: (_) => RunScreen(workout: args is Workout ? args : null),
          settings: routeSettings,
        );

      case workoutLibrary:
        return MaterialPageRoute<void>(
          builder: (_) => const WorkoutLibraryScreen(),
          settings: routeSettings,
        );

      case workoutBuilder:
        final Object? args = routeSettings.arguments;
        return MaterialPageRoute<void>(
          builder: (_) =>
              WorkoutBuilderScreen(existing: args is Workout ? args : null),
          settings: routeSettings,
        );

      case history:
        return MaterialPageRoute<void>(
          builder: (_) => const ActivityHistoryScreen(),
          settings: routeSettings,
        );

      case manualRun:
        return MaterialPageRoute<void>(
          builder: (_) => const ManualRunScreen(),
          settings: routeSettings,
        );

      case activityDetail:
        final Object? args = routeSettings.arguments;
        return MaterialPageRoute<void>(
          builder: (_) =>
              ActivityDetailScreen(activityId: args is String ? args : ''),
          settings: routeSettings,
        );

      case shoes:
        return MaterialPageRoute<void>(
          builder: (_) => const ShoesScreen(),
          settings: routeSettings,
        );

      case stats:
        return MaterialPageRoute<void>(
          builder: (_) => const StatsScreen(),
          settings: routeSettings,
        );

      case records:
        return MaterialPageRoute<void>(
          builder: (_) => const RecordsScreen(),
          settings: routeSettings,
        );

      case checkIn:
        return MaterialPageRoute<void>(
          builder: (_) => const CheckInScreen(),
          settings: routeSettings,
        );

      case battery:
        return MaterialPageRoute<void>(
          builder: (_) => const BatteryScreen(),
          settings: routeSettings,
        );

      case voce:
        return MaterialPageRoute<void>(
          builder: (_) => const VoiceScreen(),
          settings: routeSettings,
        );

      case backup:
        return MaterialPageRoute<void>(
          builder: (_) => const BackupScreen(),
          settings: routeSettings,
        );

      case importa:
        return MaterialPageRoute<void>(
          builder: (_) => const ImportScreen(),
          settings: routeSettings,
        );

      case fascia:
        return MaterialPageRoute<void>(
          builder: (_) => const HeartStrapScreen(),
          settings: routeSettings,
        );

      case seduta:
        final Object? scelta = routeSettings.arguments;
        if (scelta is! PlannedSession) {
          return MaterialPageRoute<void>(
            builder: (_) => const MainShell(),
            settings: routeSettings,
          );
        }
        return MaterialPageRoute<void>(
          builder: (_) => SessionScreen(session: scelta),
          settings: routeSettings,
        );

      case settings:
        return MaterialPageRoute<void>(
          builder: (_) => const SettingsScreen(),
          settings: routeSettings,
        );

      case fitness:
        return MaterialPageRoute<void>(
          builder: (_) => const FitnessScreen(),
          settings: routeSettings,
        );

      case plan:
        return MaterialPageRoute<void>(
          builder: (_) => const PlanScreen(),
          settings: routeSettings,
        );

      // Argomento facoltativo: l'obiettivo gia' scelto (dal "Passi al
      // mantenimento?" a fine piano).
      case planSetup:
        final Object? obiettivo = routeSettings.arguments;
        return MaterialPageRoute<void>(
          builder: (_) => PlanSetupScreen(
            goal: obiettivo is RaceGoal ? obiettivo : null,
          ),
          settings: routeSettings,
        );

      case weekEdit:
        final Object? args = routeSettings.arguments;
        return MaterialPageRoute<void>(
          builder: (_) => WeekEditScreen(weekNumber: args is int ? args : 1),
          settings: routeSettings,
        );

      case share:
        final Object? args = routeSettings.arguments;
        return MaterialPageRoute<void>(
          builder: (_) => ShareScreen(activityId: args is String ? args : ''),
          settings: routeSettings,
        );

      case unlock:
        return MaterialPageRoute<void>(
          builder: (_) => const UnlockScreen(),
          settings: routeSettings,
        );

      case coach:
        return MaterialPageRoute<void>(
          builder: (_) => const CoachScreen(),
          settings: routeSettings,
        );

      case coachImport:
        return MaterialPageRoute<void>(
          builder: (_) => const CoachImportScreen(),
          settings: routeSettings,
        );

      case profile:
        return MaterialPageRoute<void>(
          builder: (_) => const ProfileScreen(),
          settings: routeSettings,
        );

      default:
        return MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Pagina non trovata')),
            body: Center(
              child: Text('Rotta sconosciuta: ${routeSettings.name}'),
            ),
          ),
          settings: routeSettings,
        );
    }
  }
}
