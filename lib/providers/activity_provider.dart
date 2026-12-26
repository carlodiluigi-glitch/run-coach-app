import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/athlete_profile.dart';
import '../models/daily_checkin.dart';
import '../models/run_snapshot.dart';
import '../models/lap.dart';
import '../models/running_activity.dart';
import '../services/pace_zone_engine.dart';
import '../services/warmup_check.dart';
import '../services/confronto_sedute.dart';
import '../services/readiness_engine.dart';
import '../services/recupero_cuore.dart';
import '../services/heart_model.dart';
import '../services/heart_rate.dart';
import '../services/session_classifier.dart';
import '../services/training_load_engine.dart';
import '../services/records_service.dart';
import '../services/run_index_engine.dart';
import '../services/stats_service.dart';
import '../services/storage_service.dart';
import '../utils/giorni.dart';
import 'shoe_provider.dart';

/// Storico delle attivita' salvate.
/// Il motore adattivo vive qui perche' qui ci sono gia' lo storico, le zone e
/// la cache: aggiungere un provider solo per il carico vorrebbe dire ricalcolare
/// le stesse cose in due posti e tenerle allineate a mano.
class ActivityProvider extends ChangeNotifier {
  ActivityProvider({
    required StorageService storage,
    required ShoeProvider shoeProvider,
  })  : _storage = storage,
        _shoes = shoeProvider;

  final StorageService _storage;
  final ShoeProvider _shoes;
  final StatsService _stats = const StatsService();
  final RecordsService _recordsService = const RecordsService();

  /// I record si calcolano scorrendo tutti i tracciati: e' un lavoro lineare
  /// ma inutile da rifare a ogni ridisegno, quindi il risultato viene tenuto
  /// da parte e buttato via solo quando lo storico cambia.
  PersonalRecords? _recordsCache;

  // Il motore di forma gira su tutto lo storico: si calcola una volta e si
  // tiene finche' non cambia niente, come per i record.
  static const RunIndexEngine _runIndexEngine = RunIndexEngine();
  static const PaceZoneEngine _paceZoneEngine = PaceZoneEngine();
  RunIndexResult? _runIndexCache;
  TrainingZones? _zonesCache;

  // Il cuore dell'atleta. Due versioni perche' una serve all'indice di forma
  // (basta il massimo) e l'altra ha bisogno delle zone di passo, che a loro
  // volta vengono dall'indice: senza dividerle sarebbe un cerchio.
  HeartModel? _heartBasicCache;
  bool _heartBasicReady = false;
  HeartModel? _heartModelCache;
  bool _heartModelReady = false;
  AthleteProfile _athleteProfile = const AthleteProfile();

  static const TrainingLoadEngine _loadEngine = TrainingLoadEngine();
  static const ReadinessEngine _readinessEngine = ReadinessEngine();
  static const SessionClassifier _classifier = SessionClassifier();
  TrainingLoadState? _loadCache;

  /// La serie del carico, con i giorni per cui e' stata calcolata: senza
  /// quelli, una chiamata con un periodo diverso riceverebbe la serie vecchia.
  List<TrainingLoadPoint>? _loadSeriesCache;
  int _loadSeriesDays = -1;
  Readiness? _readinessCache;

  List<DailyCheckIn> _checkIns = <DailyCheckIn>[];

  List<RunningActivity> _activities = <RunningActivity>[];
  bool _loaded = false;
  String? _errorMessage;

  List<RunningActivity> get activities =>
      List<RunningActivity>.unmodifiable(_activities);
  bool get isLoaded => _loaded;
  bool get isEmpty => _activities.isEmpty;
  String? get errorMessage => _errorMessage;

  RunningActivity? get lastActivity =>
      _activities.isEmpty ? null : _activities.first;

  /// Una corsa interrotta trovata su disco all'avvio, in attesa di risposta.
  ///
  /// Non viene salvata da sola: l'atleta deve poterla guardare e decidere.
  /// Salvare a sua insaputa una corsa che magari era un avvio per sbaglio
  /// significherebbe sporcargli l'archivio, e l'archivio e' la base di ogni
  /// stima che l'app fa.
  RunSnapshot? _pendingRecovery;

  RunSnapshot? get pendingRecovery => _pendingRecovery;

  /// Salva in archivio la corsa recuperata.
  Future<bool> keepRecovered() async {
    final RunSnapshot? snapshot = _pendingRecovery;
    if (snapshot == null) return false;
    _pendingRecovery = null;
    final bool ok = await add(snapshot.toActivity());
    await _storage.clearRunSnapshot();
    return ok;
  }

  /// Butta via la corsa recuperata.
  Future<void> discardRecovered() async {
    _pendingRecovery = null;
    await _storage.clearRunSnapshot();
    notifyListeners();
  }

  Future<void> load() async {
    _activities = await _storage.loadActivities();

    // Se l'app e' stata uccisa mentre si correva, qui c'e' la corsa.
    final RunSnapshot? interrotta = await _storage.loadRunSnapshot();
    if (interrotta != null && interrotta.isWorthRecovering) {
      _pendingRecovery = interrotta;
    } else if (interrotta != null) {
      // Troppo corta per essere una corsa: si butta senza disturbare.
      await _storage.clearRunSnapshot();
    }
    _athleteProfile = await _storage.loadAthleteProfile();
    _checkIns = await _storage.loadCheckIns();
    _warmups = await WarmupStore(_storage).load();
    _recordsCache = null;
    _runIndexCache = null;
    _loadCache = null;
    _loadSeriesCache = null;
    _readinessCache = null;
    _zonesCache = null;
    _analysisCache.clear();
    _recuperoCache.clear();
    _sedutaCache.clear();
    _heartBasicCache = null;
    _heartBasicReady = false;
    _heartModelCache = null;
    _heartModelReady = false;
    _loaded = true;
    _errorMessage = _storage.lastError;
    notifyListeners();
  }

  RunningActivity? byId(String id) {
    for (final RunningActivity a in _activities) {
      if (a.id == id) return a;
    }
    return null;
  }

  // --------------------------------------------- che seduta e' stata
  final Map<String, SessionAnalysis?> _analysisCache =
      <String, SessionAnalysis?>{};

  /// Che seduta e' stata davvero (facile, scorrevole, dura...), con la
  /// fascia se c'era. Si ricorda: rileggere il percorso costa, e lo storico
  /// lo chiede per ogni riga.
  SessionAnalysis? analysisOf(RunningActivity a) {
    if (_analysisCache.containsKey(a.id)) return _analysisCache[a.id];
    final TrainingZones? zones = trainingZones;
    final SessionAnalysis? r = zones == null
        ? null
        : _classifier.analyse(a, zones, heart: heartModel);
    _analysisCache[a.id] = r;
    return r;
  }

  // ------------------------------------ il confronto con le sedute uguali
  final Map<String, SedutaConfrontabile?> _sedutaCache =
      <String, SedutaConfrontabile?>{};

  SedutaConfrontabile? _sedutaDi(RunningActivity a) {
    if (_sedutaCache.containsKey(a.id)) return _sedutaCache[a.id];
    final SedutaConfrontabile? s = ConfrontoService.descrivi(
      a,
      analisi: analysisOf(a),
      recupero: a.heartRateSamples.isEmpty ? null : recuperoDi(a),
    );
    _sedutaCache[a.id] = s;
    return s;
  }

  /// Questa corsa rispetto alle sedute uguali dell'ultimo anno (vedi
  /// confronto_sedute.dart). `null` se non e' una seduta confrontabile o se
  /// non ce n'e' nessuna uguale prima.
  ConfrontoSedute? confrontoDi(RunningActivity a) {
    final SedutaConfrontabile? oggi = _sedutaDi(a);
    if (oggi == null) return null;
    final DateTime limite = a.startTime.subtract(const Duration(days: 365));
    final List<SedutaConfrontabile> candidate = <SedutaConfrontabile>[];
    for (final RunningActivity b in _activities) {
      if (b.id == a.id) continue;
      if (!b.startTime.isBefore(a.startTime)) continue;
      if (b.startTime.isBefore(limite)) continue;
      // Un primo filtro che non costa niente, prima dei conti sul tracciato.
      final int rip = b.laps.where((Lap l) => l.stepKind == 'interval').length;
      if (oggi.famiglia == FamigliaSeduta.ripetute) {
        if (rip < 2) continue;
      } else {
        if (rip >= 2) continue;
        if ((b.distanceMeters - oggi.metri).abs() >
            oggi.metri * ConfrontoService.tolleranzaLento) {
          continue;
        }
      }
      final SedutaConfrontabile? s = _sedutaDi(b);
      if (s != null) candidate.add(s);
    }
    return ConfrontoService.confronta(oggi, candidate);
  }

  // ------------------------------------- il recupero del cuore (HRR60)
  final Map<String, RecuperoSeduta?> _recuperoCache =
      <String, RecuperoSeduta?>{};

  /// Di quanto scendeva il cuore dopo ogni ripetuta di questa corsa, e il
  /// giudizio della seduta. `null` senza fascia o senza ripetute.
  RecuperoSeduta? recuperoDi(RunningActivity a) {
    if (_recuperoCache.containsKey(a.id)) return _recuperoCache[a.id];
    final RecuperoSeduta? r = RecuperoCuore.analizza(a);
    _recuperoCache[a.id] = r;
    return r;
  }

  /// Quanto il recupero di questa corsa si scosta dal solito (le sedute
  /// simili dei 120 giorni PRIMA di questa), in battiti. `null` se non c'e'
  /// abbastanza storia.
  double? recuperoDalSolito(RunningActivity a) {
    final RecuperoSeduta? oggi = recuperoDi(a);
    if (oggi == null) return null;
    final DateTime limite = a.startTime.subtract(const Duration(days: 120));
    final List<RecuperoSeduta> prima = <RecuperoSeduta>[];
    for (final RunningActivity b in _activities) {
      if (!b.startTime.isBefore(a.startTime)) continue;
      if (b.startTime.isBefore(limite)) continue;
      if (b.heartRateSamples.isEmpty) continue;
      final RecuperoSeduta? r = recuperoDi(b);
      if (r != null) prima.add(r);
    }
    return RecuperoCuore.differenzaDalSolito(oggi, prima);
  }

  /// Il recupero dell'ultima seduta con ripetute misurate degli ultimi
  /// quattro giorni (prima di [prima]), rispetto al solito.
  double? _recuperoUltimaSeduta({DateTime? prima}) {
    final DateTime limite = DateTime.now().subtract(const Duration(days: 4));
    RunningActivity? ultima;
    for (final RunningActivity a in _activities) {
      if (a.heartRateSamples.isEmpty) continue;
      if (a.startTime.isBefore(limite)) continue;
      if (prima != null && !a.startTime.toLocal().isBefore(prima)) continue;
      if (recuperoDi(a) == null) continue;
      if (ultima == null || a.startTime.isAfter(ultima.startTime)) ultima = a;
    }
    if (ultima == null) return null;
    return recuperoDalSolito(ultima);
  }

  // ------------------------------------------- il controllo nel riscaldamento
  List<WarmupReading> _warmups = <WarmupReading>[];

  /// Il controllo nel riscaldamento di questa corsa, se c'e'.
  WarmupReading? warmupFor(RunningActivity a) {
    for (final WarmupReading r in _warmups) {
      if ((r.runStart.difference(a.startTime)).inSeconds.abs() <= 90) return r;
    }
    return null;
  }

  /// Rilegge i riscaldamenti (la corsa li scrive mentre si corre).
  Future<void> reloadWarmups() async {
    _warmups = await WarmupStore(_storage).load();
    _readinessCache = null;
    notifyListeners();
  }

  /// L'ultimo riscaldamento "stanco" delle ultime 36 ore, prima di [prima].
  bool _warmupTired({DateTime? prima}) {
    final DateTime limite =
        DateTime.now().subtract(const Duration(hours: 36));
    WarmupReading? ultima;
    for (final WarmupReading r in _warmups) {
      if (r.runStart.isBefore(limite)) continue;
      if (prima != null && !r.runStart.isBefore(prima)) continue;
      if (ultima == null || r.runStart.isAfter(ultima.runStart)) ultima = r;
    }
    return ultima?.verdict == WarmupVerdictKind.tired;
  }

  /// Salva una nuova attivita' e aggiorna i km della scarpa selezionata.
  Future<bool> add(RunningActivity activity) async {
    unawaited(reloadWarmups());
    _activities = <RunningActivity>[activity, ..._activities];
    _recordsCache = null;
    _runIndexCache = null;
    _loadCache = null;
    _loadSeriesCache = null;
    _readinessCache = null;
    _zonesCache = null;
    _analysisCache.clear();
    _recuperoCache.clear();
    _sedutaCache.clear();
    _heartBasicCache = null;
    _heartBasicReady = false;
    _heartModelCache = null;
    _heartModelReady = false;
    _sort();
    notifyListeners();

    final String? shoeId = activity.shoeId;
    if (shoeId != null) {
      await _shoes.addActivityDistance(
        shoeId: shoeId,
        meters: activity.distanceMeters,
        when: activity.startTime,
      );
    }

    return _persist();
  }

  /// Aggiunge molte attivita' insieme e salva una volta sola.
  ///
  /// E' l'importazione: cinquecento corse aggiunte con [add] riscriverebbero
  /// l'archivio intero cinquecento volte. Restituisce quante ne ha aggiunte
  /// (zero se il salvataggio non e' riuscito).
  Future<int> addMany(List<RunningActivity> nuove) async {
    if (nuove.isEmpty) return 0;
    _activities = <RunningActivity>[...nuove, ..._activities];
    _recordsCache = null;
    _runIndexCache = null;
    _loadCache = null;
    _loadSeriesCache = null;
    _readinessCache = null;
    _zonesCache = null;
    _analysisCache.clear();
    _recuperoCache.clear();
    _sedutaCache.clear();
    _heartBasicCache = null;
    _heartBasicReady = false;
    _heartModelCache = null;
    _heartModelReady = false;
    _sort();
    notifyListeners();

    for (final RunningActivity a in nuove) {
      final String? shoeId = a.shoeId;
      if (shoeId == null) continue;
      await _shoes.addActivityDistance(
        shoeId: shoeId,
        meters: a.distanceMeters,
        when: a.startTime,
      );
    }

    return await _persist() ? nuove.length : 0;
  }

  /// Aggiorna una attivita' esistente, correggendo i km delle scarpe.
  Future<bool> update(RunningActivity activity) async {
    final RunningActivity? previous = byId(activity.id);
    final List<RunningActivity> next = _activities
        .map((RunningActivity a) => a.id == activity.id ? activity : a)
        .toList();
    _activities = next;
    _recordsCache = null;
    _runIndexCache = null;
    _loadCache = null;
    _loadSeriesCache = null;
    _readinessCache = null;
    _zonesCache = null;
    _analysisCache.clear();
    _recuperoCache.clear();
    _sedutaCache.clear();
    _heartBasicCache = null;
    _heartBasicReady = false;
    _heartModelCache = null;
    _heartModelReady = false;
    _sort();
    notifyListeners();

    final String? oldShoe = previous?.shoeId;
    final String? newShoe = activity.shoeId;
    if (oldShoe != newShoe) {
      if (oldShoe != null) {
        await _shoes.removeActivityDistance(
          shoeId: oldShoe,
          meters: previous?.distanceMeters ?? 0,
        );
      }
      if (newShoe != null) {
        await _shoes.addActivityDistance(
          shoeId: newShoe,
          meters: activity.distanceMeters,
          when: activity.startTime,
        );
      }
    }

    return _persist();
  }

  Future<bool> remove(String id) async {
    final RunningActivity? activity = byId(id);
    _activities = _activities.where((RunningActivity a) => a.id != id).toList();
    _recordsCache = null;
    _runIndexCache = null;
    _loadCache = null;
    _loadSeriesCache = null;
    _readinessCache = null;
    _zonesCache = null;
    _analysisCache.clear();
    _recuperoCache.clear();
    _sedutaCache.clear();
    _heartBasicCache = null;
    _heartBasicReady = false;
    _heartModelCache = null;
    _heartModelReady = false;
    notifyListeners();

    final String? shoeId = activity?.shoeId;
    if (shoeId != null) {
      await _shoes.removeActivityDistance(
        shoeId: shoeId,
        meters: activity?.distanceMeters ?? 0,
      );
    }

    return _persist();
  }

  /// Statistiche calcolate sullo storico corrente.
  RunningStats get stats => _stats.compute(_activities);

  /// Record personali (miglior tempo su ogni distanza classica, corsa piu'
  /// lunga, settimana migliore).
  PersonalRecords get records =>
      _recordsCache ??= _recordsService.compute(_activities);

  /// Distanze per cui una determinata attivita' detiene il record attuale.
  ///
  /// Si appoggia ai record gia' calcolati, quindi e' immediato: non rilegge i
  /// tracciati.
  /// Profilo dell'atleta, usato dal motore di forma per i personali
  /// dichiarati a mano.
  AthleteProfile get athleteProfile => _athleteProfile;

  /// Sostituisce il profilo e lo salva su disco.
  ///
  /// L'indice di forma viene buttato via: un personale dichiarato cambia la
  /// stima subito, senza aspettare la prossima corsa. E' il motivo per cui
  /// questa schermata esiste.
  Future<bool> updateAthleteProfile(AthleteProfile profile) async {
    _athleteProfile = profile;
    _runIndexCache = null;
    _loadCache = null;
    _loadSeriesCache = null;
    _readinessCache = null;
    _zonesCache = null;
    _analysisCache.clear();
    _recuperoCache.clear();
    _sedutaCache.clear();
    _heartBasicCache = null;
    _heartBasicReady = false;
    _heartModelCache = null;
    _heartModelReady = false;
    notifyListeners();

    final bool ok = await _storage.saveAthleteProfile(profile);
    if (!ok) {
      _errorMessage = _storage.lastError;
      notifyListeners();
    }
    return ok;
  }

  /// Indice di forma calcolato sullo storico piu' i personali dichiarati.
  RunIndexResult get runIndex {
    final RunIndexResult? cached = _runIndexCache;
    if (cached != null) return cached;

    final List<PerformanceSample> samples = <PerformanceSample>[
      ..._runIndexEngine.samplesFromActivities(
        _activities,
        heart: heartBasics,
      ),
      ..._runIndexEngine.samplesFromProfile(_athleteProfile),
    ];
    return _runIndexCache = _runIndexEngine.estimate(samples);
  }

  /// Il massimo del cuore (scritto, stimato o visto nelle corse). Basta per
  /// le zone e per l'indice di forma. `null` senza eta' e senza massimo.
  HeartModel? get heartBasics {
    if (_heartBasicReady) return _heartBasicCache;
    _heartBasicReady = true;
    return _heartBasicCache = HeartModel.basic(_activities, _athleteProfile);
  }

  /// Il modello completo: massimo, soglia cardiaca, battito tipico per
  /// velocita'. Lo usano carico, prontezza e classificazione delle sedute.
  HeartModel? get heartModel {
    if (_heartModelReady) return _heartModelCache;
    _heartModelReady = true;
    return _heartModelCache =
        HeartModel.build(_activities, _athleteProfile, trainingZones);
  }

  /// Le zone del battito da mostrare. `null` se non si possono calcolare.
  HeartZones? get heartZones => heartBasics?.zones;

  /// Zone di allenamento ricavate dall'indice. `null` se non stimabile.
  TrainingZones? get trainingZones =>
      _zonesCache ??= _paceZoneEngine.zonesFor(runIndex.index);

  // ------------------------------------------------------ motore adattivo
  /// Carico, fatica e condizione di oggi.
  TrainingLoadState get trainingLoad =>
      _loadCache ??= _loadEngine.stateFor(
        _activities,
        trainingZones,
        heart: heartModel,
      );

  /// Il carico di una singola seduta, per mostrarlo nel dettaglio attivita'.
  double? loadOf(RunningActivity activity) {
    final TrainingZones? zones = trainingZones;
    if (zones == null) return null;
    return _loadEngine.loadOf(activity, zones, heart: heartModel);
  }

  /// Condizione e fatica giorno per giorno, per il grafico.
  ///
  /// Il conto e' lo stesso che produce il numero di oggi: [trainingLoad] non e'
  /// altro che l'ultimo punto di questa serie. Un grafico che non finisse
  /// esattamente sul numero scritto sopra sarebbe la cosa peggiore - due
  /// verita' diverse sulla stessa schermata.
  List<TrainingLoadPoint> loadSeries({int days = 90}) {
    final List<TrainingLoadPoint>? cache = _loadSeriesCache;
    if (cache != null && _loadSeriesDays == days) return cache;
    _loadSeriesDays = days;
    return _loadSeriesCache =
        _loadEngine.seriesFor(
          _activities,
          trainingZones,
          days: days,
          heart: heartModel,
        );
  }

  /// I check-in del mattino, dal piu' recente.
  List<DailyCheckIn> get checkIns => List<DailyCheckIn>.unmodifiable(_checkIns);

  /// Il check-in di oggi, se e' stato fatto.
  DailyCheckIn? get todayCheckIn {
    final DateTime oggi = DateTime.now();
    for (final DailyCheckIn c in _checkIns) {
      if (c.date.year == oggi.year &&
          c.date.month == oggi.month &&
          c.date.day == oggi.day) {
        return c;
      }
    }
    return null;
  }

  /// Salva (o sostituisce) il check-in di un giorno.
  Future<bool> saveCheckIn(DailyCheckIn checkIn) async {
    final DateTime giorno = DateTime(
      checkIn.date.year,
      checkIn.date.month,
      checkIn.date.day,
    );
    _checkIns = <DailyCheckIn>[
      checkIn,
      ..._checkIns.where((DailyCheckIn c) =>
          !(c.date.year == giorno.year &&
              c.date.month == giorno.month &&
              c.date.day == giorno.day)),
    ]..sort((DailyCheckIn a, DailyCheckIn b) => b.date.compareTo(a.date));

    _readinessCache = null;
    notifyListeners();

    final bool ok = await _storage.saveCheckIns(_checkIns);
    if (!ok) {
      _errorMessage = _storage.lastError;
      notifyListeners();
    }
    return ok;
  }

  /// Quanto deve durare una corsa per dire "oggi ho gia' corso": due passi
  /// per scaldarsi o un GPS acceso per sbaglio non contano.
  static const int minSecondsForTodayRun = 10 * 60;

  /// La prima corsa di oggi, se c'e' gia' stata.
  RunningActivity? get todayRun {
    final DateTime adesso = DateTime.now();
    RunningActivity? prima;
    for (final RunningActivity a in _activities) {
      final DateTime t = a.startTime.toLocal();
      if (t.year != adesso.year ||
          t.month != adesso.month ||
          t.day != adesso.day) {
        continue;
      }
      if (a.durationSeconds < minSecondsForTodayRun) continue;
      if (prima == null || a.startTime.isBefore(prima.startTime)) prima = a;
    }
    return prima;
  }

  /// Quanto sei pronto oggi, con il perche'.
  ///
  /// LA PRONTEZZA E' QUELLA DI PRIMA DI CORRERE
  /// ------------------------------------------
  /// Serve a decidere la seduta di oggi. Una volta corsa, ricalcolarla con
  /// la seduta dentro era un errore che si vedeva: check-in a 72, "pronto",
  /// 3 x 2000 fatto, e subito dopo 46 con "sposta questa seduta a domani" -
  /// la seduta appena finita. La fatica di oggi conta per domani, e domani
  /// mattina entra nel conto da sola.
  ///
  /// Quindi, se oggi hai gia' corso, il numero resta quello del momento in
  /// cui sei partito: senza le corse di oggi, con l'ora della partenza.
  Readiness get readiness {
    final Readiness? cached = _readinessCache;
    if (cached != null) return cached;

    final RunningActivity? corsaDiOggi = todayRun;
    if (corsaDiOggi == null) {
      return _readinessCache = _readinessEngine.compute(
        load: trainingLoad,
        checkIn: todayCheckIn,
        lastQualityAt: _lastQualityAt(),
        heartDrift: _heartDrift(),
        heartDriftAfterQuality: _lastHeartRunWasQuality(),
        warmupTired: _warmupTired(),
        recuperoCuore: _recuperoUltimaSeduta(),
      );
    }

    final DateTime adesso = DateTime.now();
    final DateTime inizioGiorno =
        DateTime(adesso.year, adesso.month, adesso.day);
    final List<RunningActivity> primaDiOggi = _activities
        .where((RunningActivity a) =>
            a.startTime.toLocal().isBefore(inizioGiorno))
        .toList();
    return _readinessCache = _readinessEngine.compute(
      load: _loadEngine.stateFor(
        primaDiOggi,
        trainingZones,
        now: adesso,
        heart: heartModel,
      ),
      checkIn: todayCheckIn,
      lastQualityAt: _lastQualityAt(prima: inizioGiorno),
      now: corsaDiOggi.startTime.toLocal(),
      heartDrift: _heartDrift(prima: inizioGiorno),
      heartDriftAfterQuality: _lastHeartRunWasQuality(prima: inizioGiorno),
      warmupTired: _warmupTired(prima: inizioGiorno),
      recuperoCuore: _recuperoUltimaSeduta(prima: inizioGiorno),
    );
  }

  /// Quanto il cuore ha lavorato piu' del solito, a parita' di passo,
  /// nell'ultima corsa con la fascia degli ultimi tre giorni.
  ///
  /// "Il solito" e' quello di PRIMA di quella corsa: confrontarla con un
  /// solito che la contiene la confronterebbe un po' con se stessa.
  /// L'ultima corsa con la fascia degli ultimi tre giorni (prima di [prima]).
  RunningActivity? _lastHeartRun({DateTime? prima}) {
    final DateTime limite = DateTime.now().subtract(const Duration(days: 3));
    RunningActivity? ultima;
    for (final RunningActivity a in _activities) {
      if (a.heartRateSamples.isEmpty) continue;
      if (a.startTime.isBefore(limite)) continue;
      if (prima != null && !a.startTime.toLocal().isBefore(prima)) continue;
      if (ultima == null || a.startTime.isAfter(ultima.startTime)) ultima = a;
    }
    return ultima;
  }

  /// L'ultima corsa con la fascia era di qualita' (ripetute, soglia...)?
  bool _lastHeartRunWasQuality({DateTime? prima}) {
    final RunningActivity? ultima = _lastHeartRun(prima: prima);
    if (ultima == null) return false;
    return analysisOf(ultima)?.intensity.countsAsQuality ?? false;
  }

  double? _heartDrift({DateTime? prima}) {
    final RunningActivity? ultima = _lastHeartRun(prima: prima);
    if (ultima == null) return null;
    final HeartModel? solito = HeartModel.build(
      _activities,
      _athleteProfile,
      trainingZones,
      before: ultima.startTime,
    );
    return solito?.driftOf(ultima);
  }

  /// L'ultima seduta riconosciuta come dura dal classificatore.
  ///
  /// Si guardano solo gli ultimi giorni: piu' indietro non serve a niente e
  /// classificare un tracciato costa, perche' va riletto punto per punto.
  /// Con [prima] si ignorano le corse da quel momento in poi.
  DateTime? _lastQualityAt({DateTime? prima}) {
    final TrainingZones? zones = trainingZones;
    if (zones == null) return null;

    final DateTime limite =
        DateTime.now().subtract(const Duration(days: 5));
    DateTime? ultima;
    for (final RunningActivity a in _activities) {
      if (a.startTime.isBefore(limite)) continue;
      if (prima != null && !a.startTime.toLocal().isBefore(prima)) continue;
      final SessionAnalysis analisi =
          _classifier.analyse(a, zones, heart: heartModel);
      if (!analisi.intensity.countsAsQuality) continue;
      if (ultima == null || a.startTime.isAfter(ultima)) ultima = a.startTime;
    }
    return ultima;
  }

  /// Le distanze per cui QUESTA corsa detiene il record.
  ///
  /// PERCHE' NON BASTA GUARDARE LO STORICO REGISTRATO
  /// ------------------------------------------------
  /// Un'uscita da 13,5 km a 5:33 si prendeva il trofeo "record personale 10 km
  /// 54:44" da un atleta che nel profilo ha dichiarato un 10 km in **44:00** -
  /// lo stesso numero su cui il motore di forma costruisce tutto l'indice.
  /// Due parti della stessa app che si contraddicono, e quella che si vede e'
  /// quella sbagliata.
  ///
  /// Un record e' un record se batte il meglio che sai di aver fatto, non il
  /// meglio che l'app ti ha visto fare.
  List<DistanceRecord> recordsHeldBy(String activityId) => records.byDistance
      .where((DistanceRecord r) => r.activityId == activityId)
      .where((DistanceRecord r) => !_beatenByDeclared(r))
      .toList();

  /// `true` se un personale dichiarato a mano e' piu' veloce di questo record.
  bool _beatenByDeclared(DistanceRecord record) {
    final int? dichiarato = declaredBestSeconds(record.distance.meters);
    return dichiarato != null && dichiarato < record.seconds;
  }

  /// Il tempo dichiarato nel profilo per una distanza, se c'e'.
  ///
  /// La tolleranza serve perche' "10 km" dichiarato e la distanza standard
  /// dei record non cadono sullo stesso metro.
  int? declaredBestSeconds(double meters) {
    int? migliore;
    for (final PersonalBest pb in _athleteProfile.personalBests) {
      if ((pb.meters - meters).abs() > meters * 0.02) continue;
      if (migliore == null || pb.seconds < migliore) migliore = pb.seconds;
    }
    return migliore;
  }

  /// La forma di oggi contro quella di quattro settimane fa.
  ///
  /// Quella di allora si ricalcola con le sole prove che c'erano allora:
  /// stesso motore, stesso storico, fermato a quella data.
  ImprovementResult get indexTrend {
    final DateTime adesso = DateTime.now();
    final DateTime allora = piuGiorni(adesso, -28);
    final List<PerformanceSample> vecchie = <PerformanceSample>[
      ..._runIndexEngine.samplesFromActivities(
        _activities
            .where((RunningActivity a) => a.startTime.isBefore(allora))
            .toList(),
        now: allora,
        heart: heartBasics,
      ),
      ..._runIndexEngine
          .samplesFromProfile(_athleteProfile)
          .where((PerformanceSample s) => s.date.isBefore(allora)),
    ];
    final double? prima = vecchie.isEmpty
        ? null
        : _runIndexEngine.estimate(vecchie, now: allora).index?.value;
    return StatsService.indexTrend(
      prima: prima,
      adesso: runIndex.index?.value,
    );
  }

  ImprovementResult get paceImprovement =>
      _stats.computePaceImprovement(_activities);

  ImprovementResult get volumeTrend => _stats.computeVolumeTrend(_activities);

  /// Attivita' registrate con una determinata scarpa.
  List<RunningActivity> byShoe(String shoeId) =>
      _activities.where((RunningActivity a) => a.shoeId == shoeId).toList();

  void _sort() {
    _activities.sort((RunningActivity a, RunningActivity b) =>
        b.startTime.compareTo(a.startTime));
  }

  Future<bool> _persist() async {
    final bool ok = await _storage.saveActivities(_activities);
    if (!ok) {
      _errorMessage = _storage.lastError;
      notifyListeners();
    }
    return ok;
  }
}
