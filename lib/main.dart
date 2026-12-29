import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app/app.dart';
import 'l10n/lingua.dart';
import 'providers/activity_provider.dart';
import 'providers/daily_steps_provider.dart';
import 'providers/forza_provider.dart';
import 'providers/heart_strap_provider.dart';
import 'providers/plan_provider.dart';
import 'providers/running_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/shoe_provider.dart';
import 'providers/workout_provider.dart';
import 'services/audio_coach_service.dart';
import 'services/gps_service.dart';
import 'services/permission_service.dart';
import 'services/native_bridge.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Preferenza portrait: durante la corsa l'orientamento fisso evita
  // rotazioni accidentali.
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // --- Servizi (istanza unica per tutta l'app) ---
  final StorageService storage = StorageService();
  final AudioCoachService coach = AudioCoachService();
  final GpsService gps = GpsService();
  final PermissionService permissions = PermissionService();
  final NativeBridge nativeBridge = NativeBridge();

  // --- Provider ---
  final SettingsProvider settingsProvider =
      SettingsProvider(storage: storage, coach: coach);
  final ShoeProvider shoeProvider = ShoeProvider(storage: storage);
  final WorkoutProvider workoutProvider = WorkoutProvider(storage: storage);
  final ActivityProvider activityProvider =
      ActivityProvider(storage: storage, shoeProvider: shoeProvider);
  final PlanProvider planProvider = PlanProvider(storage: storage);
  final ForzaProvider forzaProvider = ForzaProvider(storage: storage);
  final DailyStepsProvider dailyStepsProvider =
      DailyStepsProvider(storage: storage, nativeBridge: nativeBridge);
  final HeartStrapProvider heartStrapProvider =
      HeartStrapProvider(storage: storage);
  final RunningProvider runningProvider = RunningProvider(
    gpsService: gps,
    permissionService: permissions,
    coach: coach,
    nativeBridge: nativeBridge,
    storage: storage,
    heartStrap: heartStrapProvider,
  );

  // Caricamento dei dati locali prima di mostrare la Home.
  await settingsProvider.load();
  await shoeProvider.load();
  await workoutProvider.load();
  await activityProvider.load();
  await planProvider.load();
  await forzaProvider.load();
  // Solo quale fascia e' stata scelta: collegarsi si fa aprendo la corsa.
  await heartStrapProvider.load();
  // Senza await: la prima lettura del contapassi puo' tardare qualche
  // secondo, e la Home non deve aspettarla.
  unawaited(dailyStepsProvider.load());
  runningProvider.applySettings(settingsProvider.settings);

  // Le impostazioni cambiate a runtime vengono propagate alla corsa.
  // Quando cambia la lingua il piano si riscrive: titoli e spiegazioni delle
  // sedute nascono nella lingua in cui si calcola il piano.
  String linguaDelPiano = Lingua.codice;
  settingsProvider.addListener(() {
    runningProvider.applySettings(settingsProvider.settings);
    if (Lingua.codice != linguaDelPiano) {
      linguaDelPiano = Lingua.codice;
      planProvider.ricalcola();
    }
  });

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
        ChangeNotifierProvider<ShoeProvider>.value(value: shoeProvider),
        ChangeNotifierProvider<WorkoutProvider>.value(value: workoutProvider),
        ChangeNotifierProvider<ActivityProvider>.value(value: activityProvider),
        ChangeNotifierProvider<PlanProvider>.value(value: planProvider),
        ChangeNotifierProvider<ForzaProvider>.value(value: forzaProvider),
        ChangeNotifierProvider<DailyStepsProvider>.value(
            value: dailyStepsProvider),
        ChangeNotifierProvider<RunningProvider>.value(value: runningProvider),
        ChangeNotifierProvider<HeartStrapProvider>.value(
            value: heartStrapProvider),
      ],
      child: const RunCoachApp(),
    ),
  );
}
