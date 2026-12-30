import 'weekly_availability.dart';
import 'workout.dart';
import '../utils/id_generator.dart';
import '../utils/giorni.dart';
import '../l10n/lingua.dart';

/// Obiettivo del piano.
/// `maintenance` e' il piano d'estate: si gareggia spesso, si tiene la forma
/// con meno chilometri e la stessa intensita'.
enum RaceGoal { fitness, fiveK, tenK, half, marathon, maintenance }

extension RaceGoalInfo on RaceGoal {
  String get label {
    switch (this) {
      case RaceGoal.fitness:
        return tr('Restare in forma');
      case RaceGoal.fiveK:
        return tr('5 km');
      case RaceGoal.tenK:
        return tr('10 km');
      case RaceGoal.half:
        return tr('Mezza maratona');
      case RaceGoal.marathon:
        return tr('Maratona');
      case RaceGoal.maintenance:
        return tr('Mantenimento');
    }
  }

  /// Distanza dell'obiettivo. `null` quando non c'e' una gara.
  double? get meters {
    switch (this) {
      case RaceGoal.fitness:
        return null;
      case RaceGoal.fiveK:
        return 5000;
      case RaceGoal.tenK:
        return 10000;
      case RaceGoal.half:
        return 21097.5;
      case RaceGoal.marathon:
        return 42195;
      case RaceGoal.maintenance:
        return null;
    }
  }

  /// Durata consigliata del piano, in settimane.
  int get defaultWeeks {
    switch (this) {
      // Senza gara il piano non deve finire fra due mesi: la forma si
      // costruisce a cicli di quattro settimane, e sei cicli sono il minimo
      // per vedere qualcosa. Sei mesi e' una proposta, si allunga fino a un
      // anno.
      case RaceGoal.fitness:
        return 26;
      case RaceGoal.fiveK:
        return 8;
      case RaceGoal.tenK:
        return 10;
      case RaceGoal.half:
        return 14;
      case RaceGoal.marathon:
        return 18;
      // Il mantenimento copre l'estate delle gare: due mesi.
      case RaceGoal.maintenance:
        return 8;
    }
  }

  /// Sotto questo numero di settimane il piano non ha senso: non c'e' tempo
  /// per costruire niente.
  int get minWeeks => this == RaceGoal.marathon ? 12 : 4;

  /// Senza gara non c'e' una data che chiuda il piano: si arriva a un anno.
  /// Con una gara si arriva a 35 settimane: una preparazione da dicembre a
  /// giugno ci sta tutta, con una base lunga.
  int get maxWeeks {
    if (this == RaceGoal.fitness) return 52;
    // Oltre tre mesi a carico ridotto la forma comincia a calare anche
    // tenendo l'intensita': il mantenimento non e' per sempre.
    if (this == RaceGoal.maintenance) return 12;
    return 35;
  }

  /// Lunghezza massima del lungo, in metri. Oltre, si accumula fatica senza
  /// aggiungere adattamento.
  double get longRunCapMeters {
    switch (this) {
      // Il lungo di chi non ha una gara non serve a reggere una distanza:
      // serve a costruire. Sedici chilometri sono gia' un lungo vero, e oltre
      // si accumula fatica che poi va pagata sulle altre sedute.
      case RaceGoal.fitness:
        return 16000;
      case RaceGoal.fiveK:
        return 16000;
      case RaceGoal.tenK:
        return 18000;
      case RaceGoal.half:
        return 26000;
      case RaceGoal.marathon:
        return 32000;
      case RaceGoal.maintenance:
        return 14000;
    }
  }

  /// Tetto ragionevole al volume settimanale, in chilometri.
  double get weeklyCapKm {
    switch (this) {
      // Senza gara il piano puo' durare mesi e il volume cresce ciclo dopo
      // ciclo: il tetto non puo' essere piu' basso di quello che tanta gente
      // gia' fa. A fermare prima ci pensa il tempo dichiarato.
      case RaceGoal.fitness:
        return 90;
      case RaceGoal.fiveK:
        return 65;
      case RaceGoal.tenK:
        return 75;
      case RaceGoal.half:
        return 90;
      case RaceGoal.marathon:
        return 110;
      case RaceGoal.maintenance:
        return 70;
    }
  }

  String get storageKey => name;

  static RaceGoal fromStorage(String? value) {
    for (final RaceGoal g in RaceGoal.values) {
      if (g.name == value) return g;
    }
    return RaceGoal.fitness;
  }
}

/// Fase del piano.
/// Il metodo di allenamento: COME si distribuisce il lavoro forte.
///
/// PERCHE' SI SCEGLIE
/// ------------------
/// Le fasi, i volumi, il lungo, lo scarico, le gare, la pausa e la forza sono
/// gli stessi per tutti: quello che cambia fra le scuole e' solo che cosa si
/// fa nei giorni di qualita', e quante volte.
///
/// - [classic]: a fasi, alla Daniels. Fartlek e allunghi in Costruzione,
///   soglia e ripetute in Sviluppo, passo gara nello Specifico.
/// - [norwegian]: il "norvegese per amatori" (Norwegian singles): due o tre
///   sedute a settimana appena SOTTO la soglia, niente ripetute da VO2max,
///   tutto il resto facile. Tanto lavoro, mai a tutta.
/// - [polarized]: 80/20 (Seiler): circa l'80% molto facile e il resto
///   davvero forte, sopra la soglia. Niente vie di mezzo.
enum PlanMethod { classic, norwegian, polarized }

extension PlanMethodInfo on PlanMethod {
  String get label {
    switch (this) {
      case PlanMethod.classic:
        return tr('Classico');
      case PlanMethod.norwegian:
        return tr('Norvegese');
      case PlanMethod.polarized:
        return '80/20';
    }
  }

  /// Una riga, per la scelta.
  String get hint {
    switch (this) {
      case PlanMethod.classic:
        return tr('A fasi: fartlek, soglia, ripetute, passo gara');
      case PlanMethod.norwegian:
        return tr('2-3 sedute appena sotto la soglia, il resto facile');
      case PlanMethod.polarized:
        return tr('Quasi tutto piano, poco ma davvero forte');
    }
  }

  /// La spiegazione lunga, sotto la scelta.
  String get description {
    switch (this) {
      case PlanMethod.classic:
        return tr('Il metodo a fasi, il più usato: prima si costruisce la base con fartlek e '
                   'allunghi, poi arrivano soglia e ripetute, alla fine il passo gara. Va '
                   'bene per tutti.');
      case PlanMethod.norwegian:
        return tr('Ispirato al metodo norvegese, nella versione per chi si allena una volta '
                   'al giorno: due o tre sedute a settimana appena più piano della soglia, '
                   'con recuperi brevi, e tutto il resto facile. Niente ripetute a tutta. Si '
                   'fatica meno per seduta, quindi se ne fanno di più.');
      case PlanMethod.polarized:
        return tr("L'80% del tempo molto piano, il 20% davvero forte: ripetute da 4 e da 8 "
                   'minuti sopra la soglia. Niente vie di mezzo: i lenti devono essere lenti '
                   'sul serio, altrimenti il metodo non funziona.');
    }
  }

  String get storageKey {
    switch (this) {
      case PlanMethod.classic:
        return 'classic';
      case PlanMethod.norwegian:
        return 'norwegian';
      case PlanMethod.polarized:
        return 'polarized';
    }
  }

  /// Sconosciuto o assente: Classico, che e' il metodo dei piani creati
  /// prima di questa scelta.
  static PlanMethod fromStorage(String? key) {
    for (final PlanMethod m in PlanMethod.values) {
      if (m.storageKey == key) return m;
    }
    return PlanMethod.classic;
  }
}

enum PlanPhase { base, build, peak, taper, recovery }

extension PlanPhaseInfo on PlanPhase {
  String get label {
    switch (this) {
      case PlanPhase.base:
        return tr('Costruzione');
      case PlanPhase.build:
        return tr('Sviluppo');
      case PlanPhase.peak:
        return tr('Specifico');
      case PlanPhase.taper:
        return tr('Scarico');
      case PlanPhase.recovery:
        return tr('Recupero');
    }
  }

  /// L'etichetta da mostrare in un piano con quell'obiettivo: nel
  /// mantenimento le settimane di lavoro si chiamano per quello che sono.
  String labelFor(RaceGoal goal) {
    if (goal == RaceGoal.maintenance && this == PlanPhase.build) {
      return tr('Mantenimento');
    }
    return label;
  }

  /// Chiave stabile per il salvataggio: le etichette sono traducibili, le
  /// chiavi no.
  String get storageKey {
    switch (this) {
      case PlanPhase.base:
        return 'base';
      case PlanPhase.build:
        return 'build';
      case PlanPhase.peak:
        return 'peak';
      case PlanPhase.taper:
        return 'taper';
      case PlanPhase.recovery:
        return 'recovery';
    }
  }

  /// Le tre fasi da cui ha senso far partire un piano.
  ///
  /// Scarico e recupero non sono punti di partenza: sono conseguenze.
  static const List<PlanPhase> startable = <PlanPhase>[
    PlanPhase.base,
    PlanPhase.build,
    PlanPhase.peak,
  ];

  /// A chi serve partire da qui.
  String get startHint {
    switch (this) {
      case PlanPhase.base:
        return tr('Se torni a correre, se vieni da uno stop, o se vuoi rifare le fondamenta '
                   'con calma.');
      case PlanPhase.build:
        return tr("Se corri già con continuità: la base ce l'hai, si entra subito nel lavoro "
                   'che sposta i tempi.');
      case PlanPhase.peak:
        return tr('Se sei già in forma e manca poco alla gara: tutto sul passo di gara.');

      // Scarico e recupero non sono punti di partenza (vedi [startable]), ma
      // vanno scritti lo stesso: da Dart 3 uno switch su un enum deve coprire
      // tutti i casi, e un "return" dopo lo switch non conta come uscita.
      case PlanPhase.taper:
      case PlanPhase.recovery:
        return '';
    }
  }

  String get description {
    switch (this) {
      case PlanPhase.base:
        return tr('Si costruisce il motore: molto lento, poca qualità.');
      case PlanPhase.build:
        return tr('Entra il lavoro sulla soglia e sulle ripetute.');
      case PlanPhase.peak:
        return tr('Si lavora al passo della gara che hai scelto.');
      case PlanPhase.taper:
        return tr("Si riduce il volume e si tiene l'intensità: arrivi fresco.");
      case PlanPhase.recovery:
        return tr('Dopo una gara il corpo ripara: solo corsa lenta.');
    }
  }
}

/// Tipo di seduta.
enum SessionKind {
  easy,
  long,
  threshold,
  intervals,
  repetitions,
  racePace,
  fartlek,
  race,
}

extension SessionKindInfo on SessionKind {
  String get label {
    switch (this) {
      case SessionKind.easy:
        return tr('Lento');
      case SessionKind.long:
        return tr('Lungo');
      case SessionKind.threshold:
        return tr('Soglia');
      case SessionKind.intervals:
        return tr('Ripetute');
      case SessionKind.repetitions:
        return tr('Veloci');
      case SessionKind.racePace:
        return tr('Passo gara');
      case SessionKind.fartlek:
        return tr('Fartlek');
      case SessionKind.race:
        return tr('Gara');
    }
  }

  /// Le sedute di qualita' sono quelle che costano: dopo una di queste il
  /// giorno dopo si corre piano.
  bool get isQuality {
    switch (this) {
      case SessionKind.threshold:
      case SessionKind.intervals:
      case SessionKind.repetitions:
      case SessionKind.racePace:
      case SessionKind.fartlek:
      case SessionKind.race:
        return true;
      case SessionKind.easy:
      case SessionKind.long:
        return false;
    }
  }
}

/// Una gara messa in calendario.
///
/// Serve sia per la gara obiettivo del piano, sia per una gara che capita nel
/// mezzo: in entrambi i casi il piano alleggerisce prima e recupera dopo.
class RaceEvent {
  RaceEvent({
    String? id,
    required this.name,
    required this.date,
    required this.meters,
    this.isGoal = false,
  }) : id = id ?? IdGenerator.newId('race');

  final String id;
  final String name;

  /// Giorno della gara (l'ora non conta).
  final DateTime date;

  final double meters;

  /// `true` se e' la gara per cui il piano e' stato costruito.
  final bool isGoal;

  /// Quanti giorni prima si smette con la qualita'.
  ///
  /// Una 10 km si corre bene con tre giorni tranquilli alle spalle; una
  /// maratona no, ma una maratona non e' una gara "improvvisata".
  int get taperDays {
    if (meters <= 10500) return 3;
    if (meters <= 22000) return 5;
    return 10;
  }

  /// Quanti giorni dopo si resta sulla corsa lenta.
  ///
  /// La regola classica e' un giorno di recupero per ogni miglio di gara.
  /// Qui e' addolcita e limitata, perche' applicata alla lettera bloccherebbe
  /// tre settimane dopo una maratona.
  int get recoveryDays {
    final int fromDistance = (meters / 1600.0).round();
    if (fromDistance < 2) return 2;
    if (fromDistance > 12) return 12;
    return fromDistance;
  }

  RaceEvent copyWith({
    String? name,
    DateTime? date,
    double? meters,
    bool? isGoal,
  }) =>
      RaceEvent(
        id: id,
        name: name ?? this.name,
        date: date ?? this.date,
        meters: meters ?? this.meters,
        isGoal: isGoal ?? this.isGoal,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'date': date.toIso8601String(),
        'meters': meters,
        'isGoal': isGoal,
      };

  factory RaceEvent.fromJson(Map<String, dynamic> json) => RaceEvent(
        id: json['id'] as String?,
        name: json['name'] as String? ?? tr('Gara'),
        date: DateTime.tryParse(json['date'] as String? ?? '') ??
            DateTime.now(),
        meters: (json['meters'] as num?)?.toDouble() ?? 10000.0,
        isGoal: json['isGoal'] as bool? ?? false,
      );
}

/// Una seduta del piano.
class PlannedSession {
  const PlannedSession({
    required this.date,
    required this.kind,
    required this.title,
    required this.detail,
    this.distanceMeters,
    this.durationSeconds,
    this.workout,
  });

  final DateTime date;
  final SessionKind kind;

  /// Titolo breve, es. "5 x 1000 in ripetute".
  final String title;

  /// Una riga di spiegazione: cosa e perche'.
  final String detail;

  /// Distanza indicativa della seduta.
  final double? distanceMeters;

  final int? durationSeconds;

  /// Allenamento pronto da eseguire. Presente solo sulle sedute strutturate:
  /// un lento non ha bisogno di un motore che conti le fasi.
  final Workout? workout;

  bool get isQuality => kind.isQuality;
  bool get hasWorkout => workout != null;

  PlannedSession copyWith({
    DateTime? date,
    SessionKind? kind,
    String? title,
    String? detail,
    double? distanceMeters,
    int? durationSeconds,
    Workout? workout,
    bool clearWorkout = false,
  }) =>
      PlannedSession(
        date: date ?? this.date,
        kind: kind ?? this.kind,
        title: title ?? this.title,
        detail: detail ?? this.detail,
        distanceMeters: distanceMeters ?? this.distanceMeters,
        durationSeconds: durationSeconds ?? this.durationSeconds,
        workout: clearWorkout ? null : (workout ?? this.workout),
      );
}

/// Una settimana del piano.
class PlanWeek {
  const PlanWeek({
    required this.number,
    required this.phase,
    required this.startDate,
    required this.targetKm,
    required this.sessions,
    this.note,
  });

  /// Numero progressivo, da 1.
  final int number;

  final PlanPhase phase;

  /// Lunedi' della settimana.
  final DateTime startDate;

  /// Volume previsto, in chilometri.
  final double targetKm;

  final List<PlannedSession> sessions;

  /// Nota della settimana ("scarico", "gara sabato").
  final String? note;

  DateTime get endDate => piuGiorni(startDate, 6);

  /// Somma effettiva delle distanze delle sedute.
  double get plannedKm {
    double total = 0;
    for (final PlannedSession s in sessions) {
      total += (s.distanceMeters ?? 0) / 1000.0;
    }
    return total;
  }

  int get qualityCount =>
      sessions.where((PlannedSession s) => s.isQuality).length;

  PlanWeek copyWith({
    PlanPhase? phase,
    double? targetKm,
    List<PlannedSession>? sessions,
    String? note,
  }) =>
      PlanWeek(
        number: number,
        phase: phase ?? this.phase,
        startDate: startDate,
        targetKm: targetKm ?? this.targetKm,
        sessions: sessions ?? this.sessions,
        note: note ?? this.note,
      );
}

/// I parametri del piano: e' questo che viene salvato su disco.
///
/// Il piano vero e proprio non viene salvato ma ricalcolato ogni volta dai
/// parametri. Cosi' il file resta minuscolo e non ci sono due versioni della
/// verita' da tenere in sincronia.
class PlanConfig {
  PlanConfig({
    String? id,
    required this.goal,
    required this.startDate,
    required this.weeks,
    required this.daysPerWeek,
    required this.startWeeklyKm,
    required this.vdot,
    this.availability,
    this.startPhase = PlanPhase.base,
    this.method = PlanMethod.classic,
    Map<int, WeeklyAvailability>? weekOverrides,
    List<RaceEvent>? races,
    DateTime? createdAt,
  })  : id = id ?? IdGenerator.newId('plan'),
        weekOverrides =
            weekOverrides ?? const <int, WeeklyAvailability>{},
        races = races ?? <RaceEvent>[],
        createdAt = createdAt ?? DateTime.now();

  final String id;
  final RaceGoal goal;

  /// Lunedi' della prima settimana.
  final DateTime startDate;

  final int weeks;

  /// Quanti giorni a settimana. Resta per i piani vecchi e come riassunto:
  /// la verita' su QUALI giorni e con quanto tempo sta in [availability].
  final int daysPerWeek;

  /// Da quale fase parte il piano.
  ///
  /// PERCHE' SI SCEGLIE INVECE DI CALCOLARLA
  /// ---------------------------------------
  /// La Costruzione serve a costruire il motore aerobico e la tolleranza al
  /// volume. Chi corre gia' 60 km a settimana quella base ce l'ha: fargliela
  /// rifare per un mese e' tempo tolto al lavoro che sposta i tempi. Ma
  /// nemmeno i chilometri bastano a deciderlo da soli - chi rientra da uno
  /// stop ne faceva altrettanti prima, e non e' allenato adesso.
  ///
  /// Quindi l'app propone, l'atleta decide.
  ///
  /// Ignorato quando l'obiettivo e' [RaceGoal.fitness]: senza una data a cui
  /// arrivare in forma, le fasi non esistono.
  final PlanPhase startPhase;

  /// Il metodo di allenamento (dalla 2.24). I piani di prima sono Classici.
  final PlanMethod method;

  /// I giorni disponibili e il tempo che c'e' su ognuno.
  ///
  /// `null` nei piani creati prima di questa impostazione: in quel caso il
  /// generatore ricade sullo schema fisso di prima, cosi' un piano vecchio
  /// riaperto oggi resta identico a com'era.
  final WeeklyAvailability? availability;

  /// I giorni e i tempi da usare per generare: sempre qualcosa di valido.
  WeeklyAvailability get effectiveAvailability {
    final WeeklyAvailability? declared = availability;
    if (declared != null && !declared.isEmpty) return declared;
    return WeeklyAvailability.fromDaysPerWeek(daysPerWeek);
  }

  /// Settimane con i giorni cambiati a mano, per numero di settimana (da 1).
  ///
  /// PERCHE' UNA SETTIMANA PUO' FARE ECCEZIONE
  /// -----------------------------------------
  /// La settimana dichiarata una volta sola e' una finzione comoda: va bene
  /// per generare un piano, non per viverlo. Chi fa i turni sa il mercoledi'
  /// com'e' fatta la settimana dopo, non prima. E un piano che il lunedi'
  /// chiede il lungo nel giorno in cui si lavora dodici ore non e' un piano
  /// difficile, e' un piano che quella settimana viene saltato.
  ///
  /// Quindi la settimana normale resta il riferimento, e una singola settimana
  /// puo' sovrascriverla. Solo quella: le altre non si muovono, la fase non
  /// cambia, il volume previsto resta quello della progressione. Cambia dove
  /// cadono le sedute - e, se il tempo e' meno, quanto ci sta.
  ///
  /// Non e' una seconda strada che calcola le stesse cose: il generatore e'
  /// identico, legge solo una settimana diversa in ingresso.
  final Map<int, WeeklyAvailability> weekOverrides;

  /// I giorni da usare per UNA settimana: la sua eccezione, se c'e', altrimenti
  /// la settimana normale.
  WeeklyAvailability availabilityForWeek(int weekNumber) {
    final WeeklyAvailability? only = weekOverrides[weekNumber];
    if (only != null && !only.isEmpty) return only;
    return effectiveAvailability;
  }

  /// `true` se quella settimana e' stata cambiata a mano.
  bool isWeekChanged(int weekNumber) {
    final WeeklyAvailability? only = weekOverrides[weekNumber];
    return only != null && !only.isEmpty && only != effectiveAvailability;
  }

  /// Quante settimane sono state cambiate a mano.
  int get changedWeekCount {
    int count = 0;
    for (final int week in weekOverrides.keys) {
      if (isWeekChanged(week)) count++;
    }
    return count;
  }

  /// Rimette (o toglie) l'eccezione di una settimana.
  ///
  /// Un'eccezione identica alla settimana normale non viene tenuta: sarebbe
  /// una modifica che non modifica niente, e comparirebbe come tale.
  PlanConfig withWeekAvailability(
    int weekNumber,
    WeeklyAvailability? only,
  ) {
    final Map<int, WeeklyAvailability> next =
        Map<int, WeeklyAvailability>.from(weekOverrides);
    if (only == null || only.isEmpty || only == effectiveAvailability) {
      next.remove(weekNumber);
    } else {
      next[weekNumber] = only;
    }
    return copyWith(weekOverrides: next);
  }

  /// Chilometri settimanali di partenza: da qui il piano cresce.
  final double startWeeklyKm;

  /// Indice di forma al momento della creazione.
  ///
  /// Viene congelato di proposito: se cambiasse a ogni corsa, i passi delle
  /// sedute ballerebbero da un giorno all'altro e non si capirebbe piu' se
  /// stai migliorando o se e' cambiato il metro.
  final double vdot;

  final List<RaceEvent> races;
  final DateTime createdAt;

  DateTime get endDate => piuGiorni(startDate, weeks * 7 - 1);

  /// La gara obiettivo, se e' stata messa in calendario.
  RaceEvent? get goalRace {
    for (final RaceEvent r in races) {
      if (r.isGoal) return r;
    }
    return null;
  }

  PlanConfig copyWith({
    RaceGoal? goal,
    DateTime? startDate,
    int? weeks,
    int? daysPerWeek,
    double? startWeeklyKm,
    double? vdot,
    WeeklyAvailability? availability,
    PlanPhase? startPhase,
    PlanMethod? method,
    Map<int, WeeklyAvailability>? weekOverrides,
    List<RaceEvent>? races,
  }) =>
      PlanConfig(
        id: id,
        goal: goal ?? this.goal,
        startDate: startDate ?? this.startDate,
        weeks: weeks ?? this.weeks,
        daysPerWeek: daysPerWeek ?? this.daysPerWeek,
        startWeeklyKm: startWeeklyKm ?? this.startWeeklyKm,
        vdot: vdot ?? this.vdot,
        availability: availability ?? this.availability,
        startPhase: startPhase ?? this.startPhase,
        method: method ?? this.method,
        // Una mappa vuota passata di proposito svuota le eccezioni: serve per
        // rimettere tutto il piano sulla settimana normale.
        weekOverrides: weekOverrides ??
            Map<int, WeeklyAvailability>.from(this.weekOverrides),
        races: races ?? List<RaceEvent>.from(this.races),
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'goal': goal.storageKey,
        'startDate': startDate.toIso8601String(),
        'weeks': weeks,
        'daysPerWeek': daysPerWeek,
        if (availability != null) 'availability': availability!.toJson(),
        if (weekOverrides.isNotEmpty)
          'weekOverrides': <String, dynamic>{
            for (final MapEntry<int, WeeklyAvailability> e
                in weekOverrides.entries)
              e.key.toString(): e.value.toJson(),
          },
        'startPhase': startPhase.storageKey,
        'method': method.storageKey,
        'startWeeklyKm': startWeeklyKm,
        'vdot': vdot,
        'createdAt': createdAt.toIso8601String(),
        'races': races.map((RaceEvent r) => r.toJson()).toList(),
      };

  factory PlanConfig.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawRaces =
        (json['races'] as List<dynamic>?) ?? <dynamic>[];
    final Map<dynamic, dynamic>? rawAvailability =
        json['availability'] as Map<dynamic, dynamic>?;

    // Le eccezioni di settimana: una chiave non numerica o una settimana vuota
    // si ignora, cosi' un file manomesso o scritto da una versione futura non
    // impedisce di aprire il piano.
    final Map<int, WeeklyAvailability> overrides =
        <int, WeeklyAvailability>{};
    final Map<dynamic, dynamic>? rawOverrides =
        json['weekOverrides'] as Map<dynamic, dynamic>?;
    if (rawOverrides != null) {
      for (final MapEntry<dynamic, dynamic> e in rawOverrides.entries) {
        final int? week = int.tryParse(e.key.toString());
        final Object? value = e.value;
        if (week == null || week < 1 || value is! Map<dynamic, dynamic>) {
          continue;
        }
        final WeeklyAvailability only =
            WeeklyAvailability.fromJson(value.cast<String, dynamic>());
        if (!only.isEmpty) overrides[week] = only;
      }
    }

    return PlanConfig(
      id: json['id'] as String?,
      goal: RaceGoalInfo.fromStorage(json['goal'] as String?),
      startDate:
          DateTime.tryParse(json['startDate'] as String? ?? '') ??
              DateTime.now(),
      weeks: (json['weeks'] as num?)?.toInt() ?? 8,
      daysPerWeek: (json['daysPerWeek'] as num?)?.toInt() ?? 4,
      startPhase: _phaseFromStorage(json['startPhase'] as String?),
      method: PlanMethodInfo.fromStorage(json['method'] as String?),
      availability: rawAvailability == null
          ? null
          : WeeklyAvailability.fromJson(
              rawAvailability.cast<String, dynamic>()),
      weekOverrides: overrides,
      startWeeklyKm: (json['startWeeklyKm'] as num?)?.toDouble() ?? 20.0,
      vdot: (json['vdot'] as num?)?.toDouble() ?? 0.0,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
      races: rawRaces
          .whereType<Map<dynamic, dynamic>>()
          .map((Map<dynamic, dynamic> e) =>
              RaceEvent.fromJson(e.cast<String, dynamic>()))
          .toList(),
    );
  }
}

/// Rilegge la fase di partenza salvata. Sconosciuta o assente: Costruzione,
/// che e' il comportamento dei piani creati prima di questa scelta.
PlanPhase _phaseFromStorage(String? key) {
  for (final PlanPhase phase in PlanPhase.values) {
    if (phase.storageKey == key) return phase;
  }
  return PlanPhase.base;
}

/// Il piano calcolato.
class TrainingPlan {
  const TrainingPlan({required this.config, required this.weeks});

  final PlanConfig config;
  final List<PlanWeek> weeks;

  bool get isEmpty => weeks.isEmpty;

  double get totalKm {
    double total = 0;
    for (final PlanWeek w in weeks) {
      total += w.plannedKm;
    }
    return total;
  }

  /// Settimana che contiene un giorno dato.
  PlanWeek? weekFor(DateTime day) {
    final DateTime d = DateTime(day.year, day.month, day.day);
    for (final PlanWeek w in weeks) {
      if (!d.isBefore(w.startDate) &&
          !d.isAfter(w.endDate.add(const Duration(hours: 23)))) {
        return w;
      }
    }
    return null;
  }

  /// Sedute previste in un giorno dato (di solito zero o una).
  List<PlannedSession> sessionsOn(DateTime day) {
    final DateTime d = DateTime(day.year, day.month, day.day);
    final List<PlannedSession> out = <PlannedSession>[];
    for (final PlanWeek w in weeks) {
      for (final PlannedSession s in w.sessions) {
        if (s.date.year == d.year &&
            s.date.month == d.month &&
            s.date.day == d.day) {
          out.add(s);
        }
      }
    }
    return out;
  }

  /// Prossima seduta da oggi in avanti, compreso oggi.
  PlannedSession? nextSessionFrom(DateTime day) {
    final DateTime d = DateTime(day.year, day.month, day.day);
    PlannedSession? best;
    for (final PlanWeek w in weeks) {
      for (final PlannedSession s in w.sessions) {
        if (s.date.isBefore(d)) continue;
        if (best == null || s.date.isBefore(best.date)) best = s;
      }
    }
    return best;
  }

  /// Numero della settimana in corso, 1-based. `null` se il piano non copre
  /// il giorno richiesto.
  int? currentWeekNumber(DateTime day) => weekFor(day)?.number;
}
