import 'package:flutter/foundation.dart';

import '../l10n/lingua.dart';
import '../models/user_settings.dart';
import '../models/weekly_availability.dart';
import '../services/audio_coach_service.dart';
import '../services/storage_service.dart';
import '../utils/units.dart';

/// Stato delle impostazioni utente, persistite su file.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider({
    required StorageService storage,
    required AudioCoachService coach,
  })  : _storage = storage,
        _coach = coach;

  final StorageService _storage;
  final AudioCoachService _coach;

  UserSettings _settings = const UserSettings();
  bool _loaded = false;
  String? _errorMessage;

  UserSettings get settings => _settings;
  bool get isLoaded => _loaded;
  String? get errorMessage => _errorMessage;

  Future<void> load() async {
    _settings = await _storage.loadSettings();
    activeUnits = _settings.units;
    // Anche la lingua prima di tutto: la voce si sceglie nella lingua giusta.
    Lingua.applica(_settings.lingua);
    _loaded = true;
    _errorMessage = _storage.lastError;
    await _coach.applySettings(_settings);
    notifyListeners();
  }

  Future<void> update(UserSettings next) async {
    _settings = next;
    // Chi formatta i numeri legge da qui: va aggiornata prima di ridisegnare,
    // altrimenti lo schermo si ricostruisce con l'unita' vecchia.
    activeUnits = next.units;
    Lingua.applica(next.lingua);
    notifyListeners();
    final bool ok = await _storage.saveSettings(next);
    _errorMessage = ok ? null : _storage.lastError;
    await _coach.applySettings(next);
    if (!ok) notifyListeners();
  }

  Future<void> setUserName(String name) =>
      update(_settings.copyWith(userName: name));

  /// Chiude la schermata di benvenuto, salvando il nome inserito.
  ///
  /// Nome e "benvenuto fatto" vengono scritti insieme: due salvataggi di fila
  /// potrebbero lasciare il file a meta' se l'app viene chiusa nel mezzo.
  Future<void> completeWelcome({
    String name = '',
    UnitSystem units = UnitSystem.metric,
  }) =>
      update(_settings.copyWith(
        userName: name.trim(),
        units: units,
        welcomeDone: true,
      ));

  /// Chiude la guida a vignette: salva nome e unita' (come il vecchio
  /// benvenuto) e segna la guida come vista.
  Future<void> completeGuide({
    String name = '',
    UnitSystem units = UnitSystem.metric,
  }) =>
      update(_settings.copyWith(
        userName: name.trim(),
        units: units,
        welcomeDone: true,
        guideDone: true,
      ));

  /// Segna un fumetto come letto: non ricompare piu'.
  Future<void> markTipSeen(String key) {
    if (_settings.tipSeen(key)) return Future<void>.value();
    return update(_settings.copyWith(
      tipsSeen: <String>[..._settings.tipsSeen, key],
    ));
  }

  /// "Rivedi la guida": i fumetti tornano a comparire, una volta ciascuno.
  ///
  /// La guida invece resta segnata come vista: se la si chiude a meta' col
  /// tasto indietro non deve ripartire al prossimo avvio.
  Future<void> resetTips() =>
      update(_settings.copyWith(tipsSeen: const <String>[]));

  Future<void> setAudioCoachEnabled(bool enabled) =>
      update(_settings.copyWith(audioCoachEnabled: enabled));

  Future<void> setCoachVolume(double volume) =>
      update(_settings.copyWith(coachVolume: volume));

  Future<void> setSpeechRate(double rate) =>
      update(_settings.copyWith(speechRate: rate));

  Future<void> setCoachPersonality(CoachPersonality personality) =>
      update(_settings.copyWith(coachPersonality: personality));

  Future<void> setAutoLapEnabled(bool enabled) =>
      update(_settings.copyWith(autoLapEnabled: enabled));

  Future<void> setAutoLapDistance(double meters) =>
      update(_settings.copyWith(autoLapDistanceMeters: meters));

  Future<void> setPaceAlertsEnabled(bool enabled) =>
      update(_settings.copyWith(paceAlertsEnabled: enabled));

  Future<void> setPaceAlertCooldown(int seconds) =>
      update(_settings.copyWith(paceAlertCooldownSeconds: seconds));

  Future<void> setKeepScreenOn(bool enabled) =>
      update(_settings.copyWith(keepScreenOn: enabled));

  Future<void> setBackgroundTracking(bool enabled) =>
      update(_settings.copyWith(backgroundTrackingEnabled: enabled));

  Future<void> setUnits(UnitSystem units) =>
      update(_settings.copyWith(units: units));

  /// Accende o spegne la mappa vera sotto al percorso.
  ///
  /// E' l'unico interruttore che decide se l'app parla con internet: spenta,
  /// Falcata non manda una richiesta a nessuno.
  Future<void> setMapEnabled(bool enabled) =>
      update(_settings.copyWith(mapEnabled: enabled));

  /// Ricorda i giorni e i minuti in cui puo' correre.
  ///
  /// Si salva alla creazione di un piano, ma vive qui e non nel piano: la
  /// settimana e' una proprieta' dell'atleta, non dell'allenamento. Cosi'
  /// resta anche dopo aver cancellato un piano.
  Future<void> setWeeklyAvailability(WeeklyAvailability availability) =>
      update(_settings.copyWith(weeklyAvailability: availability));

  /// Chiaro, scuro, o come il telefono.
  Future<void> setTheme(ThemeChoice choice) =>
      update(_settings.copyWith(theme: choice));

  /// La lingua dell'app. L'app si ridisegna da capo nella nuova lingua.
  Future<void> setLingua(LinguaScelta scelta) =>
      update(_settings.copyWith(lingua: scelta));

  /// Quanto deve dire la voce a ogni chilometro.
  Future<void> setSpokenDetail(SpokenDetail detail) =>
      update(_settings.copyWith(spokenDetail: detail));

  /// Sceglie una delle voci installate sul telefono. Stringa vuota = la
  /// sceglie l'app.
  Future<void> setVoice(String name) =>
      update(_settings.copyWith(ttsVoice: name));

  /// Le voci italiane installate sul telefono.
  Future<List<CoachVoice>> availableVoices() => _coach.availableVoices();

  /// Fa sentire una voce **senza sceglierla**.
  ///
  /// Dopo la prova si riapplicano le impostazioni, cosi' la voce in uso torna
  /// quella vera: provarne una non deve cambiarla di nascosto.
  Future<void> previewVoice(CoachVoice voce) async {
    await _coach.previewVoice(
      voce,
      tr('Giro tre. Un chilometro in cinque e dieci. Due secondi più veloce. '
          'Cadenza centosessantotto.'),
    );
    await _coach.applySettings(_settings);
  }

  /// Prova la voce del coach con la personalita' attualmente selezionata.
  Future<void> testVoice() async {
    await _coach.applySettings(_settings);
    await _coach.speak(_coach.phrases.start());
  }

  /// Dice una frase subito, davanti alle altre: per la seduta di forza
  /// guidata, dove il conto delle ripetizioni non puo' arrivare in ritardo.
  Future<void> say(String text) =>
      _coach.speak(text, priority: SpeechPriority.high);

  /// Zittisce la voce e svuota la coda.
  Future<void> stopVoice() => _coach.stop();
}
