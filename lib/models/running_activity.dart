import 'effort.dart';
import 'health_data.dart';
import 'lap.dart';
import '../utils/formatters.dart';
import '../utils/id_generator.dart';
import '../l10n/lingua.dart';

/// Tipo di attivita' registrata.
///
/// [treadmill] e' l'unico che non nasce dal GPS: lo scrive l'atleta a mano,
/// leggendo durata e distanza dal display del nastro. Vedi [ActivityTypeLabel]
/// per cosa questo comporta, che non e' poco.
enum ActivityType { free, workout, treadmill }

/// Cosa era davvero questa uscita, secondo chi l'ha corsa.
///
/// PERCHE' SERVE DICHIARARLO
/// -------------------------
/// Il motore di forma pesa una prestazione in base a quanto e' affidabile, e
/// un tratto veloce dentro una corsa qualsiasi vale 0,45: giusto, perche' non
/// si sa se l'atleta stava spingendo o se era una discesa.
///
/// Il problema e' che senza questo campo una gara CORSA CON L'APP valeva 0,45
/// mentre la stessa gara DIGITATA A MANO nel profilo valeva 1,00. Cioe' il
/// dato misurato dal GPS contava meno di quello battuto sulla tastiera, che
/// e' esattamente al contrario di come dovrebbe essere.
enum EffortKind { race, timeTrial }

extension EffortKindInfo on EffortKind {
  String get label => this == EffortKind.race ? tr('Gara') : tr('Test');

  String get description => this == EffortKind.race
      ? tr('Una gara vera: vale il massimo per la stima della forma.')
      : tr('Una prova tirata a fondo da solo: vale quasi quanto una gara.');

  String get storageKey => name;

  static EffortKind? fromStorage(String? value) {
    for (final EffortKind k in EffortKind.values) {
      if (k.name == value) return k;
    }
    return null;
  }
}

extension ActivityTypeLabel on ActivityType {
  String get label {
    switch (this) {
      case ActivityType.free:
        return tr('Corsa libera');
      case ActivityType.workout:
        return tr('Allenamento');
      case ActivityType.treadmill:
        return tr('Tapis roulant');
    }
  }

  /// `true` se i numeri di questa attivita' li ha scritti l'atleta, non misurati
  /// l'applicazione.
  ///
  /// COSA CAMBIA, E PERCHE' NON E' UN DETTAGLIO
  /// ------------------------------------------
  /// Su un tapis roulant la distanza la dichiara il nastro. E i nastri sbagliano
  /// di routine del cinque o dieci per cento, senza che ci sia modo di
  /// accorgersene da qui: non c'e' un satellite, un sensore o un confronto che
  /// possa smentirli. In piu' a pendenza zero manca la resistenza dell'aria,
  /// e la regola classica e' che l'uno per cento di pendenza equivale alla
  /// strada piana - cioe' lo stesso passo, sul nastro, costa meno.
  ///
  /// Da qui la riga che questa applicazione traccia:
  ///
  ///   I CHILOMETRI CONTANO. Volume settimanale, carico, storico, scarpe
  ///   consumate, corsa piu' lunga: un'ora di corsa e' un'ora di corsa, le
  ///   gambe non sanno che il pavimento scorreva. Senza questi chilometri il
  ///   piano non saprebbe piu' quanto corri davvero.
  ///
  ///   LA VELOCITA' NO. Indice di forma, passi di allenamento, record sulle
  ///   distanze: tutto quello che dice "vai a questo ritmo" resta fuori.
  ///   Costruire i passi di allenamento su un numero che non si puo'
  ///   verificare vorrebbe dire mandarti a correre a un ritmo deciso dalla
  ///   taratura di un nastro.
  ///
  /// Non e' prudenza esagerata: e' la stessa regola per cui un tratto GPS vale
  /// 0,45 e una gara 1,00. Qui il dato non e' debole, e' invece non
  /// verificabile, che e' un'altra cosa ancora.
  bool get isManual => this == ActivityType.treadmill;

  static ActivityType fromStorage(String? value) {
    switch (value) {
      case 'workout':
        return ActivityType.workout;
      case 'treadmill':
        return ActivityType.treadmill;
      default:
        return ActivityType.free;
    }
  }
}

/// Punto del tracciato GPS accettato dal filtro.
class RoutePoint {
  const RoutePoint({
    required this.latitude,
    required this.longitude,
    required this.elapsedSeconds,
    this.altitude,
    this.speed,
    this.steps,
    this.resumed = false,
  });

  final double latitude;
  final double longitude;

  /// Secondi di tempo attivo dall'inizio dell'attivita'.
  final int elapsedSeconds;

  final double? altitude;

  /// Velocita' in metri al secondo misurata dal chip GPS, se l'ha riportata.
  ///
  /// PERCHE' VIENE SALVATA
  /// ---------------------
  /// Perche' e' il dato buono. Il chip la ricava dallo spostamento di frequenza
  /// del segnale dei satelliti - l'effetto Doppler - e non dalle posizioni:
  /// resta precisa a qualche decimo di metro al secondo anche quando la
  /// posizione balla di dieci metri.
  ///
  /// La distanza della corsa gia' la usa. Ma anche DOPO, a corsa finita,
  /// l'app rilegge il tracciato per capire che seduta e' stata e quanto e'
  /// costata - e per farlo misurava il passo dalle posizioni, cioe' con lo
  /// stesso difetto, un passo piu' in la': qualche secondo al chilometro, ma
  /// sempre nella stessa direzione. Salvandola qui, quei conti leggono la
  /// misura buona invece di rifare l'errore.
  ///
  /// `null` sui tracciati registrati prima, e sui telefoni che non la
  /// riportano: in quel caso si torna alle posizioni.
  final double? speed;

  /// Passi contati dall'inizio della corsa fino a questo punto.
  ///
  /// PERCHE' CUMULATIVI E NON "I PASSI DI QUESTO TRATTO"
  /// ---------------------------------------------------
  /// Perche' un totale che cresce non si puo' sbagliare a rileggere: la cadenza
  /// fra due punti qualsiasi e' la differenza divisa per il tempo, e funziona
  /// anche raggruppando dieci punti in uno - che e' esattamente quello che fa
  /// il grafico per starci nello schermo. Se qui ci fosse "i passi di questo
  /// tratto", unire dei tratti vorrebbe dire sommarli, e un punto perso li
  /// perderebbe per sempre.
  ///
  /// Un totale, invece, si ricuce da solo: se manca un punto in mezzo, la
  /// differenza fra quello prima e quello dopo e' ancora giusta.
  ///
  /// `null` sulle corse registrate prima della cadenza, sui telefoni senza
  /// sensore di passo, e quando il permesso e' stato negato.
  final int? steps;

  /// Il primo punto dopo una pausa.
  ///
  /// Durante la pausa il cronometro e' fermo ma le gambe no: si puo'
  /// continuare a camminare, o a correre chiacchierando. Fra l'ultimo punto
  /// prima della pausa e questo ci sono quindi dei metri fatti "a tempo zero",
  /// e chi rilegge il tracciato non deve contarli. E' successo davvero: un
  /// riscaldamento corso parlando con un amico, il cronometro in pausa, e i
  /// record sono diventati 1 km in 2:27 e 5 km in 21:32.
  ///
  /// Vedi [RouteGaps], dove tutti i conti sulle posizioni lo rispettano.
  final bool resumed;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'lat': latitude,
        'lon': longitude,
        't': elapsedSeconds,
        'alt': altitude,
        if (speed != null) 'v': speed,
        if (steps != null) 'p': steps,
        if (resumed) 'r': true,
      };

  factory RoutePoint.fromJson(Map<String, dynamic> json) => RoutePoint(
        latitude: (json['lat'] as num?)?.toDouble() ?? 0.0,
        longitude: (json['lon'] as num?)?.toDouble() ?? 0.0,
        elapsedSeconds: (json['t'] as num?)?.toInt() ?? 0,
        altitude: (json['alt'] as num?)?.toDouble(),
        speed: (json['v'] as num?)?.toDouble(),
        steps: (json['p'] as num?)?.toInt(),
        resumed: json['r'] == true,
      );
}

/// Una attivita' di corsa salvata nello storico.
class RunningActivity {
  RunningActivity({
    String? id,
    required this.startTime,
    required this.name,
    required this.type,
    required this.durationSeconds,
    required this.distanceMeters,
    List<Lap>? laps,
    List<RoutePoint>? route,
    this.shoeId,
    this.workoutId,
    this.note,
    this.temperature,
    this.satisfaction,
    this.skippedWorkoutName,
    this.coachSummary,
    this.feedback,
    this.plannedSessionKey,
    this.declared,
    this.tapis = false,
    // --- Campi predisposti per il futuro (mai inventati) ---
    this.dynamics,
    this.heartRateAverage,
    this.heartRateMax,
    List<HeartRateSample>? heartRateSamples,
    this.hrv,
    this.sleep,
  })  : id = id ?? IdGenerator.newId('act'),
        laps = laps ?? <Lap>[],
        route = route ?? <RoutePoint>[],
        heartRateSamples = heartRateSamples ?? <HeartRateSample>[];

  final String id;
  final DateTime startTime;
  final String name;

  /// Il nome da mostrare, nella lingua di adesso (vedi [Lingua.nomeSalvato]).
  String get nomeMostrato => Lingua.nomeSalvato(name);
  final ActivityType type;

  /// Tempo attivo in secondi (le pause NON sono conteggiate).
  final int durationSeconds;

  final double distanceMeters;
  final List<Lap> laps;
  final List<RoutePoint> route;

  /// Id della scarpa usata (vedi `RunningShoe`).
  final String? shoeId;

  /// Id dell'allenamento programmato eseguito, se presente.
  final String? workoutId;

  /// Le note libere di chi ha corso: cosa e' andato, cosa no, perche'.
  /// Arrivano intere nel testo per il coach.
  final String? note;

  /// Il tempo che faceva, come l'ha sentito chi correva. `null` = non detto.
  final FeltTemperature? temperature;

  /// Com'e' andata, a sensazione (le faccine). `null` = non detto.
  final RunSatisfaction? satisfaction;

  /// Il nome dell'allenamento a fasi che era stato avviato ma NON fatto.
  ///
  /// IL CASO VERO
  /// ------------
  /// Avvii il 4 x 1000 del piano, a meta' ti accorgi che non e' giornata e
  /// finisci correndo tranquillo. L'app registrava "4 x 1000" e trattava i
  /// tratti di lavoro come ripetute vere: un mille corso piano letto come una
  /// ripetuta, cioe' un indice di forma che scende per una seduta mai fatta.
  ///
  /// Con questo campo la corsa diventa una corsa libera a tutti gli effetti
  /// (nome, indice di forma, testo per il coach), ma il nome dell'allenamento
  /// resta qui: si sa cosa era previsto, e si puo' tornare indietro.
  /// `null` = il lavoro e' stato fatto, o non c'era.
  final String? skippedWorkoutName;

  /// `true` se l'allenamento a fasi avviato non e' stato fatto.
  bool get workoutSkipped => skippedWorkoutName != null;

  /// `true` se e' una seduta a fasi fatta davvero: e' questo, e non [type],
  /// che va guardato per decidere se i parziali sono ripetute.
  bool get isStructuredWorkout =>
      type == ActivityType.workout && !workoutSkipped;

  /// Il riassunto scritto dal coach (un'AI) dopo averne parlato. E' una sua
  /// interpretazione, non parole dell'atleta: per questo sta separato dalle
  /// note, e il testo per il coach lo marca come tale.
  final String? coachSummary;

  /// Come e' andata secondo chi l'ha corsa: fatica percepita, gambe, dolori.
  ///
  /// E' l'unico dato che il telefono non puo' misurare da solo, ed e' anche
  /// il piu' informativo: dice quanto e' costata la seduta, non solo cosa e'
  /// stato fatto.
  final SessionFeedback? feedback;

  /// A quale seduta del piano corrisponde questa attivita'.
  ///
  /// E' la data della seduta in formato `aaaa-mm-gg`, non un identificatore:
  /// il piano viene ricalcolato a ogni avvio, quindi gli id interni cambiano
  /// mentre la data no. Serve a confrontare previsto ed effettivo.
  final String? plannedSessionKey;

  /// `true` se e' una corsa registrata dal vivo sul tapis roulant (dalla
  /// 2.27): tempo, battito e passi misurati, la distanza calcolata dalla
  /// velocita' del nastro. Vedi `services/tapis.dart`.
  ///
  /// Non e' un tipo a parte perche' una seduta del piano corsa sul tapis
  /// resta una seduta a fasi, con le sue ripetute e il suo "fatto / non
  /// fatto": cambia solo da dove viene la distanza.
  final bool tapis;

  /// `true` se la distanza l'ha data il nastro e non il GPS: sia la corsa sul
  /// tapis scritta a mano sia quella registrata dal vivo. Vale la regola di
  /// [ActivityTypeLabel.isManual]: i chilometri contano, la velocita' no.
  bool get distanzaDalNastro => type.isManual || tapis;

  /// Gara o test, se l'atleta l'ha dichiarato. `null` = uscita normale.
  ///
  /// Non si deduce da solo e non si indovina: lo dice l'atleta dal dettaglio
  /// dell'attivita'. Vedi [EffortKind].
  final EffortKind? declared;

  // ---- Predisposizione funzioni future -------------------------------------
  /// Cadenza, lunghezza passo, oscillazione verticale. `null` se non misurate.
  final RunningDynamics? dynamics;

  final int? heartRateAverage;
  final int? heartRateMax;
  final List<HeartRateSample> heartRateSamples;
  final HrvData? hrv;
  final SleepData? sleep;

  /// Passo medio in secondi per chilometro (`null` se non calcolabile).
  double? get averagePaceSecondsPerKm =>
      paceFromDistanceAndTime(distanceMeters, durationSeconds);

  double get distanceKm => distanceMeters / 1000.0;

  Duration get duration => Duration(seconds: durationSeconds);

  /// `true` se l'atleta ha dichiarato dolore su questa seduta.
  bool get reportedPain => feedback?.hasPain ?? false;

  /// Fatica percepita, se dichiarata.
  int? get rpe => feedback?.rpe;

  /// `true` se l'atleta ha dichiarato che era una gara o un test.
  bool get isDeclaredEffort => declared != null;

  RunningActivity copyWith({
    String? name,
    String? shoeId,
    bool clearShoe = false,
    String? note,
    bool clearNote = false,
    FeltTemperature? temperature,
    bool clearTemperature = false,
    RunSatisfaction? satisfaction,
    bool clearSatisfaction = false,
    String? skippedWorkoutName,
    bool clearSkippedWorkout = false,
    String? coachSummary,
    SessionFeedback? feedback,
    String? plannedSessionKey,
    EffortKind? declared,
    bool clearDeclared = false,
    double? distanceMeters,
    List<Lap>? laps,
  }) =>
      RunningActivity(
        id: id,
        startTime: startTime,
        name: name ?? this.name,
        type: type,
        durationSeconds: durationSeconds,
        distanceMeters: distanceMeters ?? this.distanceMeters,
        laps: laps ?? this.laps,
        route: route,
        shoeId: clearShoe ? null : (shoeId ?? this.shoeId),
        workoutId: workoutId,
        note: clearNote ? null : (note ?? this.note),
        temperature:
            clearTemperature ? null : (temperature ?? this.temperature),
        satisfaction:
            clearSatisfaction ? null : (satisfaction ?? this.satisfaction),
        skippedWorkoutName: clearSkippedWorkout
            ? null
            : (skippedWorkoutName ?? this.skippedWorkoutName),
        coachSummary: coachSummary ?? this.coachSummary,
        feedback: feedback ?? this.feedback,
        plannedSessionKey: plannedSessionKey ?? this.plannedSessionKey,
        declared: clearDeclared ? null : (declared ?? this.declared),
        tapis: tapis,
        dynamics: dynamics,
        heartRateAverage: heartRateAverage,
        heartRateMax: heartRateMax,
        heartRateSamples: heartRateSamples,
        hrv: hrv,
        sleep: sleep,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'startTime': startTime.toIso8601String(),
        'name': name,
        'type': type.name,
        'durationSeconds': durationSeconds,
        'distanceMeters': distanceMeters,
        'laps': laps.map((Lap l) => l.toJson()).toList(),
        'route': route.map((RoutePoint p) => p.toJson()).toList(),
        'shoeId': shoeId,
        'workoutId': workoutId,
        'note': note,
        if (temperature != null) 'temp': temperature!.storageKey,
        if (satisfaction != null) 'umore': satisfaction!.storageKey,
        if (skippedWorkoutName != null) 'lavoroNonFatto': skippedWorkoutName,
        if (coachSummary != null) 'coach': coachSummary,
        'feedback': feedback?.toJson(),
        'plannedSessionKey': plannedSessionKey,
        'declared': declared?.storageKey,
        if (tapis) 'tapis': true,
        'dynamics': dynamics?.toJson(),
        'heartRateAverage': heartRateAverage,
        'heartRateMax': heartRateMax,
        'heartRateSamples':
            heartRateSamples.map((HeartRateSample s) => s.toJson()).toList(),
        'hrv': hrv?.toJson(),
        'sleep': sleep?.toJson(),
      };

  factory RunningActivity.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawLaps = (json['laps'] as List<dynamic>?) ?? <dynamic>[];
    final List<dynamic> rawRoute =
        (json['route'] as List<dynamic>?) ?? <dynamic>[];
    final List<dynamic> rawHr =
        (json['heartRateSamples'] as List<dynamic>?) ?? <dynamic>[];
    final Map<String, dynamic>? rawFeedback =
        (json['feedback'] as Map?)?.cast<String, dynamic>();
    final Map<String, dynamic>? rawDynamics =
        (json['dynamics'] as Map?)?.cast<String, dynamic>();
    final Map<String, dynamic>? rawHrv =
        (json['hrv'] as Map?)?.cast<String, dynamic>();
    final Map<String, dynamic>? rawSleep =
        (json['sleep'] as Map?)?.cast<String, dynamic>();

    return RunningActivity(
      id: json['id'] as String?,
      startTime: DateTime.tryParse(json['startTime'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      name: json['name'] as String? ?? 'Corsa',
      type: ActivityTypeLabel.fromStorage(json['type'] as String?),
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0.0,
      laps: rawLaps
          .map((dynamic e) => Lap.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      route: rawRoute
          .map((dynamic e) =>
              RoutePoint.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      shoeId: json['shoeId'] as String?,
      workoutId: json['workoutId'] as String?,
      note: json['note'] as String?,
      temperature: FeltTemperatureInfo.fromStorage(json['temp'] as String?),
      satisfaction:
          RunSatisfactionInfo.fromStorage(json['umore'] as String?),
      skippedWorkoutName: json['lavoroNonFatto'] as String?,
      coachSummary: json['coach'] as String?,
      feedback:
          rawFeedback == null ? null : SessionFeedback.fromJson(rawFeedback),
      plannedSessionKey: json['plannedSessionKey'] as String?,
      declared: EffortKindInfo.fromStorage(json['declared'] as String?),
      tapis: json['tapis'] as bool? ?? false,
      dynamics:
          rawDynamics == null ? null : RunningDynamics.fromJson(rawDynamics),
      heartRateAverage: (json['heartRateAverage'] as num?)?.toInt(),
      heartRateMax: (json['heartRateMax'] as num?)?.toInt(),
      heartRateSamples: rawHr
          .map((dynamic e) =>
              HeartRateSample.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      hrv: rawHrv == null ? null : HrvData.fromJson(rawHrv),
      sleep: rawSleep == null ? null : SleepData.fromJson(rawSleep),
    );
  }
}
