import 'dart:math' as math;

import '../models/training_plan.dart';
import '../models/weekly_availability.dart';
import '../models/workout.dart';
import '../models/workout_step.dart';
import '../utils/formatters.dart';
import 'fitness_service.dart';
import '../utils/giorni.dart';
import '../l10n/lingua.dart';

/// Il calendario di una settimana: dove va il lungo, dove va la qualita'.
class WeekSchedule {
  const WeekSchedule({
    required this.runDays,
    required this.longDay,
    required this.qualityDays,
  });

  /// Giorni in cui si corre. 1 = lunedi'.
  final List<int> runDays;

  /// Giorno del lungo.
  final int longDay;

  /// Giorni di qualita', in ordine.
  final List<int> qualityDays;

  /// I giorni che restano: corse lente.
  List<int> get easyDays => runDays
      .where((int d) => d != longDay && !qualityDays.contains(d))
      .toList();

  bool get isEmpty => runDays.isEmpty;
}

/// Generatore di piani di allenamento.
///
/// DA DOVE VENGONO LE REGOLE
/// -------------------------
/// Non sono invenzioni. Il piano applica quattro principi che in letteratura
/// sono fuori discussione:
///
/// 1. **Distribuzione polarizzata.** Circa l'80% del tempo va corso piano e
///    il 20% forte, con poco in mezzo (Seiler). Il "medio tutti i giorni" e'
///    l'errore piu' comune fra chi corre da solo: stanca come il forte senza
///    darne i benefici.
/// 2. **Passi ricavati dalla forma attuale.** Ogni seduta ha un passo
///    obiettivo derivato dal VDOT (Daniels), non una percentuale a caso.
/// 3. **Progressione con scarichi.** Il volume cresce di poco per volta e
///    ogni quarta settimana scende: l'adattamento avviene nel recupero, non
///    nel carico.
/// 4. **Periodizzazione.** Prima si costruisce il motore (lento e volume),
///    poi si aggiunge la soglia, poi il passo della gara scelta, e alla fine
///    si scarica per arrivare freschi.
///
/// Le singole sedute (ripetute da 1000, frazioni di soglia da 1600, richiami
/// brevi in scarico) sono quelle classiche dei manuali, con il numero di
/// ripetizioni che cresce settimana per settimana.
///
/// QUELLO CHE QUESTO PIANO NON PUO' SAPERE
/// ---------------------------------------
/// Se hai dormito male, se il ginocchio tira, se al lavoro e' una settimana
/// pesante. Un piano scritto un mese prima e' un'ipotesi: va corretto in
/// corsa. Quella parte arrivera' con il check-in giornaliero.
class PlanService {
  const PlanService({this.fitness = const FitnessService()});

  final FitnessService fitness;

  /// Giorni preferiti per la qualita' a parita' di tempo disponibile.
  ///
  /// Martedi' e giovedi' non hanno niente di fisiologico: sono la tradizione,
  /// e la tradizione vale come spareggio quando due giorni offrono lo stesso
  /// tempo. Il criterio vero e' quanto tempo c'e'.
  static const List<int> qualityDayPreference = <int>[2, 4];

  /// Decide il calendario della settimana a partire dal tempo disponibile.
  ///
  /// LE REGOLE, IN ORDINE DI IMPORTANZA
  /// ----------------------------------
  /// 1. Si corre solo nei giorni dichiarati.
  /// 2. Il lungo va dove c'e' piu' tempo. E' l'unica seduta che non si puo'
  ///    comprimere: un lungo da 18 km non entra in un'ora, e farlo a pezzi
  ///    non e' la stessa cosa.
  /// 3. La qualita' non va mai il giorno prima del lungo. Il lungo e' la
  ///    seduta piu' importante della settimana: arrivarci con le gambe piene
  ///    la rovina.
  /// 4. Due sedute di qualita' non vanno mai attaccate. L'adattamento avviene
  ///    nel recupero: due giorni forti di fila sono un giorno forte e un
  ///    giorno sprecato.
  /// 5. Fra i giorni che restano, la qualita' va dove c'e' piu' tempo: e' la
  ///    seduta che ne chiede di piu' fra riscaldamento, lavoro e defaticamento.
  ///
  /// La settimana e' circolare: la domenica e il lunedi' sono attaccati, e il
  /// conto lo tiene presente - altrimenti un lungo il lunedi' si porterebbe
  /// dietro una qualita' la domenica sera.
  ///
  /// Se le regole non permettono di piazzare tutte le sedute di qualita'
  /// richieste, se ne piazzano meno. Non si rompe una regola per far quadrare
  /// un numero.
  WeekSchedule scheduleFor(
    WeeklyAvailability availability, {
    required int qualityWanted,
  }) {
    final List<int> runDays = availability.runDays;
    if (runDays.isEmpty) {
      return const WeekSchedule(
        runDays: <int>[],
        longDay: 7,
        qualityDays: <int>[],
      );
    }

    final int longDay = availability.longestDay ?? runDays.last;
    final int dayBeforeLong = longDay == 1 ? 7 : longDay - 1;
    final int dayAfterLong = longDay == 7 ? 1 : longDay + 1;

    final List<int> candidates = runDays
        .where((int d) => d != longDay && d != dayBeforeLong)
        .toList()
      ..sort((int a, int b) {
        final int byTime =
            availability.minutesOn(b).compareTo(availability.minutesOn(a));
        if (byTime != 0) return byTime;
        final int pa = _classicRank(a);
        final int pb = _classicRank(b);
        if (pa != pb) return pa.compareTo(pb);
        return a.compareTo(b);
      });

    final List<int> picked = <int>[];
    // Due passate. La prima evita anche il giorno DOPO il lungo; se non
    // bastano i giorni, la seconda lo concede - correre forte il giorno dopo
    // un lungo e' meno grave che arrivare al lungo stanchi.
    for (int pass = 0; pass < 2 && picked.length < qualityWanted; pass++) {
      for (final int day in candidates) {
        if (picked.length >= qualityWanted) break;
        if (picked.contains(day)) continue;
        if (pass == 0 && day == dayAfterLong) continue;
        if (picked.any((int q) => _adjacent(q, day))) continue;
        picked.add(day);
      }
    }
    picked.sort();

    // Con tre sedute la scelta golosa (prima il giorno con piu' tempo) puo'
    // chiudersi la strada da sola: prende il martedi' e il giovedi' e non
    // lascia posto alla terza, quando lunedi', mercoledi' e venerdi' ci
    // stavano. Sette giorni sono pochi: si provano tutte le combinazioni.
    // Con una o due sedute non serve, e il calendario resta quello di sempre.
    if (qualityWanted >= 3 && picked.length < qualityWanted) {
      final List<int> migliore = _bestSpread(
        candidates: candidates,
        wanted: qualityWanted,
        dayAfterLong: dayAfterLong,
        minutesOn: availability.minutesOn,
      );
      if (migliore.length > picked.length) {
        return WeekSchedule(
          runDays: runDays,
          longDay: longDay,
          qualityDays: migliore..sort(),
        );
      }
    }

    return WeekSchedule(
      runDays: runDays,
      longDay: longDay,
      qualityDays: picked,
    );
  }

  /// La combinazione di giorni non attaccati fra loro con piu' sedute; a
  /// parita', quella che evita il giorno dopo il lungo, poi quella con piu'
  /// tempo.
  static List<int> _bestSpread({
    required List<int> candidates,
    required int wanted,
    required int dayAfterLong,
    required int Function(int day) minutesOn,
  }) {
    List<int> best = <int>[];
    int bestScore = -1;
    final int n = candidates.length;
    for (int mask = 1; mask < (1 << n); mask++) {
      final List<int> giorni = <int>[
        for (int i = 0; i < n; i++)
          if ((mask & (1 << i)) != 0) candidates[i],
      ];
      if (giorni.length > wanted) continue;
      bool ok = true;
      for (int i = 0; i < giorni.length && ok; i++) {
        for (int j = i + 1; j < giorni.length; j++) {
          if (_adjacent(giorni[i], giorni[j])) {
            ok = false;
            break;
          }
        }
      }
      if (!ok) continue;
      int minuti = 0;
      for (final int d in giorni) {
        minuti += minutesOn(d);
      }
      final int score = giorni.length * 1000000 +
          (giorni.contains(dayAfterLong) ? 0 : 100000) +
          minuti;
      if (score > bestScore) {
        bestScore = score;
        best = giorni;
      }
    }
    return best;
  }

  static int _classicRank(int weekday) {
    final int index = qualityDayPreference.indexOf(weekday);
    return index < 0 ? qualityDayPreference.length : index;
  }

  /// Due giorni attaccati, tenendo conto che la settimana gira.
  static bool _adjacent(int a, int b) {
    if (a == b) return true;
    final int diff = (a - b).abs();
    return diff == 1 || diff == 6;
  }

  /// Genera il piano. `null` se la forma non e' stimabile.
  TrainingPlan? generate(PlanConfig config) {
    final TrainingPaces? paces = fitness.pacesFor(config.vdot);
    if (paces == null) return null;

    final int weeks =
        config.weeks.clamp(config.goal.minWeeks, config.goal.maxWeeks);

    final List<PlanPhase> phases =
        phasesFor(weeks, config.goal, startPhase: config.startPhase);
    final List<double> volumes = volumesFor(
      weeks: weeks,
      phases: phases,
      startWeeklyKm: config.startWeeklyKm,
      goal: config.goal,
    );

    final List<PlanWeek> built = <PlanWeek>[];
    // Quante settimane di lavoro vero (Sviluppo e Specifico) ci sono gia'
    // state: serve alla scala delle ripetute del metodo norvegese.
    int settimaneDiLavoro = 0;
    for (int i = 0; i < weeks; i++) {
      built.add(_buildWeek(
        index: i,
        phase: phases[i],
        targetKm: volumes[i],
        config: config,
        paces: paces,
        isDownWeek: isDownWeek(i, phases[i]),
        settimaneDiLavoro: settimaneDiLavoro,
      ));
      if (phases[i] == PlanPhase.build || phases[i] == PlanPhase.peak) {
        settimaneDiLavoro++;
      }
    }

    return _applyRaces(
      TrainingPlan(config: config, weeks: built),
      paces,
    );
  }

  // ------------------------------------------------------------------ fasi
  /// Divisione del piano in fasi.
  List<PlanPhase> phasesFor(
    int weeks,
    RaceGoal goal, {
    PlanPhase startPhase = PlanPhase.base,
  }) {
    if (weeks <= 0) return <PlanPhase>[];

    // SENZA GARA NON CI SONO FASI.
    //
    // Una fase e' un modo di distribuire il lavoro verso una data. Senza
    // quella data, "Costruzione" e "Sviluppo" sono due etichette: quello che
    // conta davvero e' la rotazione dei lavori e lo scarico ogni quarta
    // settimana, e quelli ci sono comunque.
    //
    // Quindi tutte le settimane sono uguali, ed e' onesto dirlo invece di
    // fingere una periodizzazione che non porta da nessuna parte.
    //
    // Lo stesso per il mantenimento: due mesi di gare, nessuna data unica
    // verso cui costruire. Lo scarico prima di ogni gara lo mettono le gare.
    if (goal == RaceGoal.fitness || goal == RaceGoal.maintenance) {
      return List<PlanPhase>.filled(weeks, PlanPhase.build);
    }

    // Partire dallo Specifico: si e' gia' in forma e manca poco. Tutto sul
    // passo di gara, con lo scarico finale.
    if (startPhase == PlanPhase.peak) {
      final int taperOnly = (weeks * 0.12).round().clamp(1, 3);
      return List<PlanPhase>.generate(
        weeks,
        (int i) => i < weeks - taperOnly ? PlanPhase.peak : PlanPhase.taper,
      );
    }

    int taper = (weeks * 0.10).round().clamp(1, 3);
    int peak = (weeks * 0.18).round().clamp(1, 4);
    int remaining = weeks - taper - peak;

    // Piani molto corti: si tiene una settimana per fase e il resto va in
    // sviluppo, che e' la fase che rende piu' in poco tempo.
    if (remaining < 2) {
      taper = 1;
      peak = 1;
      remaining = weeks - 2;
      if (remaining < 2) {
        return List<PlanPhase>.generate(
          weeks,
          (int i) => i == weeks - 1 ? PlanPhase.taper : PlanPhase.build,
        );
      }
    }

    // Le settimane di Costruzione saltate non si perdono: vanno a Sviluppo,
    // cioe' a lavoro vero. Saltare la base non accorcia il piano, lo riempie
    // meglio.
    int base;
    int build;
    if (startPhase == PlanPhase.build) {
      base = 0;
      build = remaining;
    } else {
      base = math.max(1, (remaining * 0.55).round());
      build = remaining - base;
      if (build < 1) {
        build = 1;
        base = remaining - 1;
      }
    }

    final List<PlanPhase> out = <PlanPhase>[];
    for (int i = 0; i < base; i++) {
      out.add(PlanPhase.base);
    }
    for (int i = 0; i < build; i++) {
      out.add(PlanPhase.build);
    }
    for (int i = 0; i < peak; i++) {
      out.add(PlanPhase.peak);
    }
    for (int i = 0; i < taper; i++) {
      out.add(PlanPhase.taper);
    }
    return out;
  }

  /// Ogni quarta settimana e' di scarico, ma non durante lo scarico finale.
  bool isDownWeek(int index, PlanPhase phase) {
    if (phase == PlanPhase.taper || phase == PlanPhase.recovery) return false;
    return (index + 1) % 4 == 0;
  }

  // --------------------------------------------------------------- volumi
  /// Chilometri previsti settimana per settimana.
  List<double> volumesFor({
    required int weeks,
    required List<PlanPhase> phases,
    required double startWeeklyKm,
    required RaceGoal goal,
  }) {
    final double start = startWeeklyKm <= 0 ? 15.0 : startWeeklyKm;

    // Il picco non supera mai il 55% in piu' del punto di partenza, ne' il
    // tetto della distanza obiettivo. Chi parte da 20 km non finisce a 80:
    // e' la strada piu' breve per farsi male.
    double peakKm = math.min(start * 1.55, goal.weeklyCapKm);
    if (peakKm < start) peakKm = start;

    // SENZA GARA: PROGRESSIONE A CICLI, NON A FINE PIANO.
    //
    // Un piano con una data sale in linea retta fino alla gara. Un piano che
    // dura mesi non ha una retta da percorrere: ha cicli. Tre settimane di
    // carico allo stesso volume, una di scarico, e il ciclo dopo riparte
    // sopra il precedente.
    //
    // Il passo e' del 5% a ciclo, non a settimana: sono circa tre chilometri
    // ogni quattro settimane per chi ne fa sessanta. Sembra poco ed e'
    // esattamente il punto - il volume che cresce in fretta e' quello che
    // porta agli infortuni, e qui non c'e' nessuna data che costringa a fare
    // in fretta.
    // MANTENIMENTO: VOLUME PIATTO.
    //
    // La forma si tiene fino a quindici settimane anche tagliando il volume
    // di un terzo o di due terzi, purche' l'intensita' resti (Spiering 2021).
    // Quindi niente progressione: lo stesso volume tutte le settimane, con
    // la quarta un po' piu' leggera, e la seduta di qualita' che non manca
    // mai. Il volume di partenza lo sceglie l'atleta.
    if (goal == RaceGoal.maintenance) {
      return <double>[
        for (int i = 0; i < weeks; i++)
          double.parse(
            (isDownWeek(i, phases[i]) ? start * 0.8 : start)
                .toStringAsFixed(1),
          ),
      ];
    }

    if (goal == RaceGoal.fitness) {
      const double perCycle = 1.05;
      final List<double> continuo = <double>[];
      for (int i = 0; i < weeks; i++) {
        final int cycle = i ~/ 4;
        double value = start * math.pow(perCycle, cycle).toDouble();
        if (value > peakKm) value = peakKm;
        if (isDownWeek(i, phases[i])) value *= 0.75;
        continuo.add(double.parse(value.toStringAsFixed(1)));
      }
      return continuo;
    }

    // Il picco si raggiunge alla fine dell'ultima settimana prima dello
    // scarico finale.
    int lastLoadIndex = weeks - 1;
    for (int i = weeks - 1; i >= 0; i--) {
      if (phases[i] != PlanPhase.taper) {
        lastLoadIndex = i;
        break;
      }
    }

    final List<double> taperFactors = _taperFactors(
      phases.where((PlanPhase p) => p == PlanPhase.taper).length,
    );
    int taperSeen = 0;

    final List<double> out = <double>[];
    for (int i = 0; i < weeks; i++) {
      double value;
      if (phases[i] == PlanPhase.taper) {
        final double factor = taperSeen < taperFactors.length
            ? taperFactors[taperSeen]
            : taperFactors.last;
        taperSeen++;
        value = peakKm * factor;
      } else {
        final double progress =
            lastLoadIndex <= 0 ? 1.0 : i / lastLoadIndex.toDouble();
        value = start + (peakKm - start) * progress.clamp(0.0, 1.0);
        if (isDownWeek(i, phases[i])) {
          value *= 0.75;
        }
      }
      if (value < start * 0.45) value = start * 0.45;
      out.add(double.parse(value.toStringAsFixed(1)));
    }
    return out;
  }

  /// Quanto si scende nelle settimane di scarico finale.
  List<double> _taperFactors(int count) {
    switch (count) {
      case 0:
        return <double>[1.0];
      case 1:
        return <double>[0.55];
      case 2:
        return <double>[0.70, 0.50];
      default:
        return <double>[0.75, 0.60, 0.45];
    }
  }

  // ------------------------------------------------------------ settimana
  /// Quante sedute di qualita' vuole una settimana.
  ///
  /// PERCHE' E' UN METODO E NON QUATTRO RIGHE DENTRO AL GENERATORE
  /// ------------------------------------------------------------
  /// Perche' lo chiede anche la schermata che cambia i giorni di una settimana
  /// sola: mentre l'atleta tocca il piu' e il meno deve vedere dove cadranno
  /// le sedute, e deve vedere la verita'. Se il conto fosse scritto due volte,
  /// l'anteprima prima o poi direbbe due qualita' e il piano ne metterebbe
  /// una.
  ///
  /// Due condizioni abbassano sempre a una: tre giorni di corsa (con tre
  /// giorni, due qualita' significa correre solo forte) e la settimana di
  /// scarico (scaricare mantenendo due qualita' non e' scaricare).
  ///
  /// IL NORVEGESE NE VUOLE DI PIU'
  /// -----------------------------
  /// Le sedute sotto soglia costano poco: e' il punto del metodo. Quindi due
  /// anche in Costruzione e nelle settimane di scarico (il volume scende da
  /// solo, e le ripetizioni con lui), tre in Sviluppo e nello Specifico se i
  /// giorni bastano. Con quattro giorni al massimo due, con tre una sola: la
  /// regola dei tre giorni vale per tutti i metodi.
  int qualityWantedFor({
    required PlanPhase phase,
    required int dayCount,
    required bool isDownWeek,
    RaceGoal? goal,
    PlanMethod method = PlanMethod.classic,
  }) {
    if (method == PlanMethod.norwegian) {
      int n;
      switch (phase) {
        case PlanPhase.base:
          n = 2;
          break;
        case PlanPhase.build:
        case PlanPhase.peak:
          n = 3;
          break;
        case PlanPhase.taper:
          n = 1;
          break;
        case PlanPhase.recovery:
          n = 0;
          break;
      }
      if (dayCount <= 3) n = math.min(n, 1);
      if (dayCount == 4) n = math.min(n, 2);
      if (isDownWeek) n = math.min(n, 2);
      if (goal == RaceGoal.maintenance) n = math.min(n, 2);
      return n;
    }
    int wanted;
    switch (phase) {
      case PlanPhase.base:
        wanted = 1;
        break;
      case PlanPhase.build:
      case PlanPhase.peak:
        wanted = 2;
        break;
      case PlanPhase.taper:
        wanted = 1;
        break;
      case PlanPhase.recovery:
        wanted = 0;
        break;
    }
    if (dayCount <= 3) wanted = math.min(wanted, 1);
    if (isDownWeek) wanted = math.min(wanted, 1);
    // Nel mantenimento la qualita' e' una sola: le gare sono l'altra.
    if (goal == RaceGoal.maintenance) wanted = math.min(wanted, 1);
    return wanted;
  }

  PlanWeek _buildWeek({
    required int index,
    required PlanPhase phase,
    required double targetKm,
    required PlanConfig config,
    required TrainingPaces paces,
    required bool isDownWeek,
    int settimaneDiLavoro = 0,
  }) {
    final DateTime weekStart = piuGiorni(config.startDate, index * 7);
    // I giorni di QUESTA settimana: di norma quelli dichiarati una volta per
    // tutte, ma una singola settimana puo' averne di suoi (turni cambiati).
    // Il resto del calcolo non sa la differenza - ed e' il punto: una sola
    // strada che genera le settimane, con un ingresso diverso.
    final WeeklyAvailability availability =
        config.availabilityForWeek(index + 1);
    final bool daysChangedByHand = config.isWeekChanged(index + 1);

    final int qualityWanted = qualityWantedFor(
      phase: phase,
      dayCount: availability.dayCount,
      isDownWeek: isDownWeek,
      goal: config.goal,
      method: config.method,
    );

    final WeekSchedule schedule =
        scheduleFor(availability, qualityWanted: qualityWanted);
    final List<int> qualityDays = schedule.qualityDays;
    final int longDay = schedule.longDay;

    // ------------------------------------------------- quanto ci sta davvero
    //
    // Il tempo dichiarato e' un tetto, non un suggerimento. Un piano che
    // chiede 18 km il giorno in cui hai un'ora e mezza a passo lento chiede
    // una cosa che non ci sta, e un piano che chiede l'impossibile viene
    // abbandonato entro la seconda settimana.
    final double easyPaceSec = paces.easy.slowestSecPerKm;
    double kmIn(int minutes) => minutes * 60.0 / easyPaceSec;

    double capacityKm = 0;
    for (final int day in schedule.runDays) {
      capacityKm += kmIn(availability.minutesOn(day));
    }

    // Il volume della settimana non puo' superare il tempo che c'e'. Si tiene
    // un margine del 5%: il tempo dichiarato e' il massimo, non la norma.
    final double usableKm = capacityKm * 0.95;
    final bool volumeLimitedByTime = targetKm > usableKm && usableKm > 0;
    final double weekKm = volumeLimitedByTime ? usableKm : targetKm;

    // ------------------------------------------------------------- lungo
    final double longFraction = _longFraction(phase);
    double longKm = weekKm * longFraction;
    final double capKm = config.goal.longRunCapMeters / 1000.0;
    if (longKm > capKm) longKm = capKm;
    final double longTimeCapKm = kmIn(availability.minutesOn(longDay));
    if (longKm > longTimeCapKm) longKm = longTimeCapKm;
    if (longKm < 5) longKm = math.min(5.0, weekKm * 0.5);

    // ---------------------------------------------------------- qualita'
    final List<PlannedSession> sessions = <PlannedSession>[];
    double qualityKm = 0;

    for (int slot = 0; slot < qualityDays.length; slot++) {
      final _QualitySession built = _qualitySession(
        phase: phase,
        goal: config.goal,
        method: config.method,
        weekIndex: index,
        slot: slot,
        paces: paces,
        vdot: config.vdot,
        weekNumber: index + 1,
        weekKm: weekKm,
        budgetSeconds: availability.minutesOn(qualityDays[slot]) * 60,
        settimaneDiLavoro: settimaneDiLavoro,
        settimanaDiScarico: isDownWeek,
      );
      final double km = (built.workout.estimatedMeters) / 1000.0;
      qualityKm += km;
      sessions.add(PlannedSession(
        date: _dateOf(weekStart, qualityDays[slot]),
        kind: built.kind,
        title: built.title,
        detail: built.detail,
        distanceMeters: built.workout.estimatedMeters,
        durationSeconds: built.workout.estimatedSeconds,
        workout: built.workout,
      ));
    }

    // -------------------------------------------------------------- lenti
    //
    // I chilometri che restano si dividono in proporzione al tempo: chi ha
    // un'ora corre di piu' di chi ha mezz'ora, invece di dare a tutti la
    // stessa cifra e sforare dove il tempo non c'e'.
    final List<int> easyDays = schedule.easyDays;
    final double remainingKm =
        math.max(0.0, weekKm - longKm - qualityKm);

    int easyMinutes = 0;
    for (final int day in easyDays) {
      easyMinutes += availability.minutesOn(day);
    }

    for (final int day in easyDays) {
      final int minutes = availability.minutesOn(day);
      double km = easyMinutes <= 0
          ? 0
          : remainingKm * (minutes / easyMinutes);
      final double dayCapKm = kmIn(minutes);
      if (km > dayCapKm) km = dayCapKm;
      if (km > 18) km = 18;
      if (km < 3) km = math.min(3.0, dayCapKm);

      sessions.add(PlannedSession(
        date: _dateOf(weekStart, day),
        kind: SessionKind.easy,
        title: tr('Lento {km} km', <String, Object?>{'km': km.toStringAsFixed(0)}),
        detail: tr('Passo {formatPaceWithUnit} - {formatPaceWithUnit2}. {easyAdvice}', <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(paces.easy.slowestSecPerKm), 'formatPaceWithUnit2': formatPaceWithUnit(paces.easy.fastestSecPerKm), 'easyAdvice': _easyAdvice(config.method)}),
        distanceMeters: km * 1000,
      ));
    }

    // -------------------------------------------------------------- lungo
    sessions.add(PlannedSession(
      date: _dateOf(weekStart, longDay),
      kind: SessionKind.long,
      title: tr('Lungo {longKm} km', <String, Object?>{'longKm': longKm.toStringAsFixed(0)}),
      detail: _longDetail(phase, config.goal, paces),
      distanceMeters: longKm * 1000,
    ));

    sessions.sort((PlannedSession a, PlannedSession b) =>
        a.date.compareTo(b.date));

    final List<String> note = <String>[];
    if (daysChangedByHand) {
      note.add(tr('Giorni cambiati solo per questa settimana'));
    }
    if (isDownWeek) {
      note.add(tr('Settimana di scarico: il volume scende del 25%'));
    }
    if (volumeLimitedByTime) {
      note.add(tr('Volume tenuto a {weekKm} km: è quanto ci sta nel tempo che hai dichiarato', <String, Object?>{'weekKm': weekKm.toStringAsFixed(0)}));
    }

    return PlanWeek(
      number: index + 1,
      phase: phase,
      startDate: weekStart,
      targetKm: weekKm,
      sessions: sessions,
      note: note.isEmpty ? null : note.join('. '),
    );
  }

  /// Il consiglio dei lenti: in tutti i metodi devono essere lenti, ma nel
  /// norvegese e nell'80/20 e' meta' del metodo, e va detto.
  static String _easyAdvice(PlanMethod method) {
    switch (method) {
      case PlanMethod.classic:
        return tr('Se fai fatica a parlare, stai andando troppo forte.');
      case PlanMethod.norwegian:
        return tr('Piano davvero: i lenti servono ad arrivare freschi alla prossima seduta '
                   'sotto soglia. Se fai fatica a parlare, rallenta.');
      case PlanMethod.polarized:
        return tr("Piano davvero: è l'80% del metodo. Se fai fatica a parlare, rallenta, "
                   'anche se ti sembra troppo piano.');
    }
  }

  double _longFraction(PlanPhase phase) {
    switch (phase) {
      case PlanPhase.base:
        return 0.25;
      case PlanPhase.build:
        return 0.28;
      case PlanPhase.peak:
        return 0.30;
      case PlanPhase.taper:
        return 0.22;
      case PlanPhase.recovery:
        return 0.22;
    }
  }

  String _longDetail(PlanPhase phase, RaceGoal goal, TrainingPaces paces) {
    if (phase == PlanPhase.peak &&
        (goal == RaceGoal.half || goal == RaceGoal.marathon)) {
      return tr('Ultimo terzo al passo medio ({formatPaceWithUnit}). Serve a imparare a '
                 'spingere da stanco.', <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(paces.marathon.secondsPerKm)});
    }
    return tr('Tutto lento, {formatPaceWithUnit} o più. Il lungo costruisce la '
               'resistenza col tempo sui piedi, non col ritmo.', <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(paces.easy.slowestSecPerKm)});
  }

  // ------------------------------------------------------ sedute qualita'
  _QualitySession _qualitySession({
    required PlanPhase phase,
    required RaceGoal goal,
    PlanMethod method = PlanMethod.classic,
    required int weekIndex,
    required int slot,
    required TrainingPaces paces,
    required double vdot,
    required int weekNumber,
    required double weekKm,
    int? budgetSeconds,
    int settimaneDiLavoro = 0,
    bool settimanaDiScarico = false,
  }) {
    final String idBase = 'plan-w$weekNumber-q$slot';
    final double easySec = paces.easy.slowestSecPerKm;

    // GLI ALTRI METODI
    //
    // Nello Specifico la prima seduta resta al passo gara per tutti: e' quella
    // che rende il piano "specifico", qualunque sia la scuola. Il resto cambia.
    final bool passoGara = phase == PlanPhase.peak && slot == 0;
    if (method == PlanMethod.norwegian &&
        phase != PlanPhase.recovery &&
        !passoGara) {
      return _subThresholdSession(
        idBase: idBase,
        phase: phase,
        slot: slot,
        weekIndex: weekIndex,
        paces: paces,
        weekKm: weekKm,
        budgetSeconds: budgetSeconds,
        settimaneDiLavoro: settimaneDiLavoro,
        settimanaDiScarico: settimanaDiScarico,
      );
    }
    // L'80/20 cambia solo il lavoro vero: in Costruzione fartlek e allunghi
    // sono gia' polarizzati (brevi e veloci), nello scarico finale i richiami
    // pure.
    if (method == PlanMethod.polarized &&
        (phase == PlanPhase.build || (phase == PlanPhase.peak && !passoGara))) {
      return _polarizedSession(
        idBase: idBase,
        slot: phase == PlanPhase.peak ? 1 : slot,
        weekIndex: weekIndex,
        paces: paces,
        weekKm: weekKm,
        budgetSeconds: budgetSeconds,
      );
    }

    switch (phase) {
      case PlanPhase.base:
        {
        // In costruzione si tocca il veloce senza farne una seduta dura: il
        // corpo impara a muoversi in fretta mentre il motore cresce piano.
        if (weekIndex.isEven) {
          final _Fitted fit = _fit(
            wantedReps: 8,
            minReps: 4,
            repSeconds: 120,
            warmupSeconds: 720,
            cooldownSeconds: 480,
            budgetSeconds: budgetSeconds,
          );
          final int reps = fit.reps;
          return _QualitySession(
            kind: SessionKind.fartlek,
            title: tr('Fartlek {reps} x 1 minuto', <String, Object?>{'reps': reps}),
            detail: tr('Un minuto veloce, uno lento, {reps} volte. Senza guardare il passo: a '
                        'sensazione, forte ma controllato.', <String, Object?>{'reps': reps}),
            workout: _buildWorkout(
              id: idBase,
              name: tr("Fartlek {reps} x 1'", <String, Object?>{'reps': reps}),
              paces: paces,
              warmupSeconds: fit.warmupSeconds,
              repeat: reps,
              work: _timeStep(StepType.interval, 60, paces.interval),
              recovery: _timeStep(StepType.recovery, 60, paces.easy),
              cooldownSeconds: fit.cooldownSeconds,
            ),
          );
        }
        final _Fitted fit = _fit(
          wantedReps: 8,
          minReps: 4,
          repSeconds: 0.2 * paces.repetition.secondsPerKm + 90,
          warmupSeconds: 1200,
          cooldownSeconds: 600,
          budgetSeconds: budgetSeconds,
        );
        final int reps = fit.reps;
        return _QualitySession(
          kind: SessionKind.repetitions,
          title: tr('Allunghi {reps} x 200 m', <String, Object?>{'reps': reps}),
          detail: tr('Allunghi brevi e sciolti a {formatPaceWithUnit}, con recupero camminato. '
                      'Non deve stancare.', <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(paces.repetition.secondsPerKm)}),
          workout: _buildWorkout(
            id: idBase,
            name: tr('Allunghi {reps} x 200 m', <String, Object?>{'reps': reps}),
            paces: paces,
            warmupSeconds: fit.warmupSeconds,
            repeat: reps,
            work: _distanceStep(StepType.interval, 200, paces.repetition),
            recovery: _timeStep(StepType.recovery, 90, paces.easy),
            cooldownSeconds: fit.cooldownSeconds,
          ),
        );
        }

      case PlanPhase.build:
        {
        // LA ROTAZIONE
        //
        // Ogni terza settimana i lavori cambiano forma, non intensita':
        // frazioni di soglia piu' lunghe allo stesso passo, e richiami brevi
        // al posto dei mille. Serve soprattutto ai piani senza gara, dove le
        // settimane sono tutte uguali e ripetere le stesse due sedute per
        // mesi smette di allenare molto prima che smetta di stancare.
        final bool variante = weekIndex % 3 == 2;

        if (slot == 0) {
          // La soglia e' il lavoro che sposta di piu' il risultato su
          // qualunque distanza dai 5 km in su: c'e' sempre, cambia solo la
          // lunghezza delle frazioni.
          final double frazione = variante ? 2000 : 1600;
          final int recupero = variante ? 120 : 90;
          final _Fitted fit = _fit(
            wantedReps: repsForShare(
              weekKm: weekKm,
              share: thresholdShareOfWeek,
              fractionMeters: frazione,
              minReps: 2,
              maxReps: 6,
            ),
            minReps: 2,
            repSeconds:
                frazione / 1000.0 * paces.threshold.secondsPerKm + recupero,
            warmupSeconds: 900,
            cooldownSeconds: 600,
            budgetSeconds: budgetSeconds,
          );
          final int reps = fit.reps;
          final String nome =
              tr('Soglia {reps} x {formatDistanceAuto}', <String, Object?>{'reps': reps, 'formatDistanceAuto': formatDistanceAuto(frazione)});
          return _QualitySession(
            kind: SessionKind.threshold,
            title: nome,
            detail: tr('A {formatPaceWithUnit}, recupero {recupero} secondi. Deve essere "duro ma '
                        'sostenibile": se negli ultimi non tieni il passo, hai iniziato troppo '
                        'forte.', <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(paces.threshold.secondsPerKm), 'recupero': recupero}),
            workout: _buildWorkout(
              id: idBase,
              name: nome,
              paces: paces,
              warmupSeconds: fit.warmupSeconds,
              repeat: reps,
              work: _distanceStep(
                  StepType.interval, frazione, paces.threshold),
              recovery: _timeStep(StepType.recovery, recupero, paces.easy),
              cooldownSeconds: fit.cooldownSeconds,
            ),
          );
        }

        if (variante) {
          // Richiami brevi: non allenano il motore, allenano il gesto. Poco
          // volume, recupero pieno, e il giorno dopo le gambe sono fresche.
          final _Fitted fit = _fit(
            wantedReps: repsForShare(
              weekKm: weekKm,
              share: repetitionShareOfWeek,
              fractionMeters: 400,
              minReps: 5,
              maxReps: 10,
            ),
            minReps: 5,
            repSeconds: 0.4 * paces.repetition.secondsPerKm + 0.4 * easySec,
            warmupSeconds: 900,
            cooldownSeconds: 600,
            budgetSeconds: budgetSeconds,
          );
          final int reps = fit.reps;
          return _QualitySession(
            kind: SessionKind.repetitions,
            title: tr('Veloci {reps} x 400 m', <String, Object?>{'reps': reps}),
            detail: tr('A {formatPaceWithUnit}, recupero 400 m lenti. Non deve stancare: se '
                        "l'ultimo è più lento del primo, eri troppo veloce.", <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(paces.repetition.secondsPerKm)}),
            workout: _buildWorkout(
              id: idBase,
              name: tr('Veloci {reps} x 400 m', <String, Object?>{'reps': reps}),
              paces: paces,
              warmupSeconds: fit.warmupSeconds,
              repeat: reps,
              work: _distanceStep(StepType.interval, 400, paces.repetition),
              recovery: _distanceStep(StepType.recovery, 400, paces.easy),
              cooldownSeconds: fit.cooldownSeconds,
            ),
          );
        }

        final _Fitted fit = _fit(
          wantedReps: repsForShare(
            weekKm: weekKm,
            share: intervalShareOfWeek,
            fractionMeters: 1000,
            minReps: 3,
            maxReps: 7,
          ),
          minReps: 3,
          repSeconds: paces.interval.secondsPerKm + 0.4 * easySec,
          warmupSeconds: 900,
          cooldownSeconds: 600,
          budgetSeconds: budgetSeconds,
        );
        final int reps = fit.reps;
        return _QualitySession(
          kind: SessionKind.intervals,
          title: tr('Ripetute {reps} x 1000 m', <String, Object?>{'reps': reps}),
          detail: tr('A {formatPaceWithUnit}, recupero 400 m lenti. È la seduta che alza il '
                      'tetto: gli ultimi due devono costare.', <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(paces.interval.secondsPerKm)}),
          workout: _buildWorkout(
            id: idBase,
            name: tr('Ripetute {reps} x 1000 m', <String, Object?>{'reps': reps}),
            paces: paces,
            warmupSeconds: fit.warmupSeconds,
            repeat: reps,
            work: _distanceStep(StepType.interval, 1000, paces.interval),
            recovery: _distanceStep(StepType.recovery, 400, paces.easy),
            cooldownSeconds: fit.cooldownSeconds,
          ),
        );
        }

      case PlanPhase.peak:
        {
        if (slot == 0) {
          return _racePaceSession(
            idBase: idBase,
            goal: goal,
            paces: paces,
            vdot: vdot,
            budgetSeconds: budgetSeconds,
          );
        }
        final _Fitted fit = _fit(
          wantedReps: repsForShare(
            weekKm: weekKm,
            share: thresholdShareOfWeek,
            fractionMeters: 2000,
            minReps: 2,
            maxReps: 5,
          ),
          minReps: 2,
          repSeconds: 2 * paces.threshold.secondsPerKm + 120,
          warmupSeconds: 900,
          cooldownSeconds: 600,
          budgetSeconds: budgetSeconds,
        );
        final int reps = fit.reps;
        return _QualitySession(
          kind: SessionKind.threshold,
          title: tr('Soglia {reps} x 2000 m', <String, Object?>{'reps': reps}),
          detail: tr('A {formatPaceWithUnit}, recupero 2 minuti. Frazioni più lunghe, stesso '
                      'passo.', <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(paces.threshold.secondsPerKm)}),
          workout: _buildWorkout(
            id: idBase,
            name: tr('Soglia {reps} x 2000 m', <String, Object?>{'reps': reps}),
            paces: paces,
            warmupSeconds: fit.warmupSeconds,
            repeat: reps,
            work: _distanceStep(StepType.interval, 2000, paces.threshold),
            recovery: _timeStep(StepType.recovery, 120, paces.easy),
            cooldownSeconds: fit.cooldownSeconds,
          ),
        );
        }

      case PlanPhase.taper:
        {
        final _Fitted fit = _fit(
          wantedReps: 6,
          minReps: 4,
          repSeconds: 0.4 * paces.repetition.secondsPerKm + 0.4 * easySec,
          warmupSeconds: 900,
          cooldownSeconds: 600,
          budgetSeconds: budgetSeconds,
        );
        final int reps = fit.reps;
        return _QualitySession(
          kind: SessionKind.repetitions,
          title: tr('Richiamo {reps} x 400 m', <String, Object?>{'reps': reps}),
          detail: tr('A {formatPaceWithUnit}, recupero 400 m. Poco volume: serve a tenere la '
                      'gamba viva, non ad allenare.', <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(paces.repetition.secondsPerKm)}),
          workout: _buildWorkout(
            id: idBase,
            name: tr('Richiamo {reps} x 400 m', <String, Object?>{'reps': reps}),
            paces: paces,
            warmupSeconds: fit.warmupSeconds,
            repeat: reps,
            work: _distanceStep(StepType.interval, 400, paces.repetition),
            recovery: _distanceStep(StepType.recovery, 400, paces.easy),
            cooldownSeconds: fit.cooldownSeconds,
          ),
        );
        }

      case PlanPhase.recovery:
        {
        // Non dovrebbe arrivarci: in recupero non si programma qualita'.
        final int totale = budgetSeconds == null
            ? 2700
            : budgetSeconds.clamp(900, 2700);
        return _QualitySession(
          kind: SessionKind.easy,
          title: tr('Lento'),
          detail: tr('Solo corsa lenta.'),
          workout: _buildWorkout(
            id: idBase,
            name: tr('Lento'),
            paces: paces,
            warmupSeconds: totale - 900,
            repeat: 1,
            work: _timeStep(StepType.run, 600, paces.easy),
            recovery: null,
            cooldownSeconds: 300,
          ),
        );
        }
    }
  }

  // ------------------------------------------------ norvegese (sotto soglia)
  //
  // QUANTO SOTTO LA SOGLIA
  //
  // Il metodo vuole stare appena sotto la soglia del lattato, non sopra:
  // "un ritmo che in gara terresti per 45-60 minuti", ma ancora un po' piu'
  // piano per le frazioni lunghe. Il passo di soglia di Daniels e' gia'
  // quello da un'ora, quindi si parte da li' e si rallenta: del 2% sui mille,
  // del 4% sui duemila, del 6% sui tremila. Recuperi brevi, un minuto:
  // l'effetto viene dal tanto tempo passato in quella zona, non dal picco.
  //
  // Le tre forme ruotano nella settimana (corte, lunghe, medie), cosi' anche
  // con tre sedute non sono mai la stessa. La quantita' di lavoro e' circa il
  // 7,5% del volume per seduta: con tre sedute, poco piu' di un quinto della
  // settimana, che e' quanto indicano le guide del metodo.
  static const double subThresholdShareOfSession = 0.075;

  /// Quante ripetute nel metodo norvegese, per le frazioni corte (1000) e
  /// medie (2000). `null` per le lunghe (3000), che seguono i km.
  ///
  /// Si parte da 4 x 1000 e 3 x 2000 (in Costruzione si resta li', si impara
  /// il ritmo); poi ogni due settimane di lavoro si aggiunge un 1000, fino a
  /// 10, e ogni quattro un 2000, fino a 6. Nelle settimane di scarico due
  /// 1000 e un 2000 in meno, senza scendere sotto la partenza.
  static int? scalaNorvegese({
    required int forma,
    required int settimaneDiLavoro,
    required bool scarico,
  }) {
    final int w = math.max(0, settimaneDiLavoro);
    switch (forma) {
      case 0:
        final int n = math.min(10, 4 + w ~/ 2);
        return scarico ? math.max(4, n - 2) : n;
      case 2:
        final int n = math.min(6, 3 + w ~/ 4);
        return scarico ? math.max(3, n - 1) : n;
      default:
        return null;
    }
  }

  _QualitySession _subThresholdSession({
    required String idBase,
    required PlanPhase phase,
    required int slot,
    required int weekIndex,
    required TrainingPaces paces,
    required double weekKm,
    int? budgetSeconds,
    int settimaneDiLavoro = 0,
    bool settimanaDiScarico = false,
  }) {
    // 0 = corte, 1 = lunghe, 2 = medie
    int forma;
    double share = subThresholdShareOfSession;
    int? fisse;
    switch (phase) {
      case PlanPhase.base:
        // In Costruzione si impara il ritmo: frazioni corte e medie, meno
        // lavoro.
        forma = slot == 0 ? 0 : 2;
        share = 0.05;
        break;
      case PlanPhase.taper:
        // Nello scarico una sola seduta, corta: tiene il ritmo senza stancare.
        forma = 0;
        fisse = 4;
        break;
      case PlanPhase.peak:
        // La prima e' il passo gara: qui arrivano la seconda e la terza.
        // La seconda sono i 1000, che qui arrivano in cima alla scala (fino
        // al 10 x 1000); la terza i 3000.
        forma = slot == 1 ? 0 : 1;
        break;
      case PlanPhase.build:
      case PlanPhase.recovery:
        forma = const <int>[0, 1, 2][slot % 3];
        // Ogni terza settimana le prime due si scambiano: tre mesi delle
        // stesse due sedute il martedi' e il giovedi' smettono di allenare.
        if (weekIndex % 3 == 2 && forma < 2) forma = 1 - forma;
        break;
    }

    final double metri = const <double>[1000, 3000, 2000][forma];
    final double rallenta = const <double>[1.02, 1.06, 1.04][forma];
    final int recupero = const <int>[60, 90, 60][forma];
    final int minimo = const <int>[4, 2, 3][forma];
    final int massimo = const <int>[10, 4, 6][forma];

    final double passo = paces.threshold.secondsPerKm * rallenta;
    final TrainingPace pace = TrainingPace(
      key: 'S',
      label: tr('Sotto soglia'),
      description: tr('Appena più piano della soglia: impegnativo ma controllato.'),
      secondsPerKm: passo,
      fastestSecPerKm: passo - 4,
      slowestSecPerKm: passo + 5,
    );

    // LA SCALA DELLE RIPETUTE CORTE E MEDIE
    //
    // I 1000 e i 2000 non seguono i km della settimana: salgono con le
    // settimane di lavoro, come si fa davvero col metodo. Con 60 km a
    // settimana la quota sui km si fermava a 4-5 x 1000, e per un 10 km il
    // traguardo e' il 10 x 1000 sotto soglia. I 3000 restano come prima:
    // due o tre bastano, la seduta e' lunga di suo.
    final int? scala = fisse == null
        ? scalaNorvegese(
            forma: forma,
            settimaneDiLavoro: phase == PlanPhase.base ? 0 : settimaneDiLavoro,
            scarico: settimanaDiScarico,
          )
        : null;

    final _Fitted fit = _fit(
      wantedReps: fisse ??
          scala ??
          repsForShare(
            weekKm: weekKm,
            share: share,
            fractionMeters: metri,
            minReps: minimo,
            maxReps: massimo,
          ),
      minReps: fisse == null ? minimo : 3,
      repSeconds: metri / 1000.0 * passo + recupero,
      warmupSeconds: 900,
      cooldownSeconds: 600,
      budgetSeconds: budgetSeconds,
    );
    final int reps = fit.reps;
    final String nome = tr('Sotto soglia {reps} x {metri} m', <String, Object?>{'reps': reps, 'metri': metri.toStringAsFixed(0)});
    return _QualitySession(
      kind: SessionKind.threshold,
      title: nome,
      detail: tr('A {formatPaceWithUnit}, recupero {recupero} secondi di corsa piano. Più '
                  'piano della soglia di proposito: alla fine devi sentire di poterne fare '
                  "ancora una o due. Se l'ultima è più lenta della prima, eri troppo veloce.", <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(passo), 'recupero': recupero}),
      workout: _buildWorkout(
        id: idBase,
        name: nome,
        paces: paces,
        warmupSeconds: fit.warmupSeconds,
        repeat: reps,
        work: _distanceStep(StepType.interval, metri, pace),
        recovery: _timeStep(StepType.recovery, recupero, paces.easy),
        cooldownSeconds: fit.cooldownSeconds,
      ),
    );
  }

  // ------------------------------------------------------- 80/20 (Seiler)
  //
  // Le due sedute classiche del modello polarizzato: ripetute da 4 minuti al
  // passo da VO2max, e ripetute da 8 minuti un po' meno veloci (a meta' fra
  // soglia e VO2max), entrambe sopra la soglia. Ogni terza settimana la
  // seconda diventa 30 secondi veloci e 30 piano: stesso stimolo, gamba
  // diversa. Niente soglia "di mezzo": e' la zona che il metodo evita.
  _QualitySession _polarizedSession({
    required String idBase,
    required int slot,
    required int weekIndex,
    required TrainingPaces paces,
    required double weekKm,
    int? budgetSeconds,
  }) {
    if (slot == 0) {
      final double ip = paces.interval.secondsPerKm;
      final _Fitted fit = _fit(
        wantedReps: repsForShare(
          weekKm: weekKm,
          share: intervalShareOfWeek,
          fractionMeters: 240 / ip * 1000,
          minReps: 4,
          maxReps: 6,
        ),
        minReps: 3,
        repSeconds: 240 + 180,
        warmupSeconds: 900,
        cooldownSeconds: 600,
        budgetSeconds: budgetSeconds,
      );
      final int reps = fit.reps;
      final String nome = tr('Ripetute {reps} x 4 minuti', <String, Object?>{'reps': reps});
      return _QualitySession(
        kind: SessionKind.intervals,
        title: nome,
        detail: tr('A {formatPaceWithUnit}, recupero 3 minuti di corsa piano. Forte davvero: '
                    'è il 20% del metodo, e deve costare. Le ultime due sono quelle che '
                    'allenano.', <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(ip)}),
        workout: _buildWorkout(
          id: idBase,
          name: nome,
          paces: paces,
          warmupSeconds: fit.warmupSeconds,
          repeat: reps,
          work: _timeStep(StepType.interval, 240, paces.interval),
          recovery: _timeStep(StepType.recovery, 180, paces.easy),
          cooldownSeconds: fit.cooldownSeconds,
        ),
      );
    }

    if (weekIndex % 3 == 2) {
      final double rp = paces.repetition.secondsPerKm;
      final _Fitted fit = _fit(
        wantedReps: repsForShare(
          weekKm: weekKm,
          share: repetitionShareOfWeek,
          fractionMeters: 30 / rp * 1000,
          minReps: 10,
          maxReps: 20,
        ),
        minReps: 8,
        repSeconds: 60,
        warmupSeconds: 900,
        cooldownSeconds: 600,
        budgetSeconds: budgetSeconds,
      );
      final int reps = fit.reps;
      final String nome = tr('Veloci {reps} x 30 secondi', <String, Object?>{'reps': reps});
      return _QualitySession(
        kind: SessionKind.repetitions,
        title: nome,
        detail: tr('30 secondi a {formatPaceWithUnit}, 30 secondi piano, {reps} volte. Veloce '
                    'ma sciolto: se perdi la forma della corsa, fermati.', <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(rp), 'reps': reps}),
        workout: _buildWorkout(
          id: idBase,
          name: nome,
          paces: paces,
          warmupSeconds: fit.warmupSeconds,
          repeat: reps,
          work: _timeStep(StepType.interval, 30, paces.repetition),
          recovery: _timeStep(StepType.recovery, 30, paces.easy),
          cooldownSeconds: fit.cooldownSeconds,
        ),
      );
    }

    final double passo =
        (paces.threshold.secondsPerKm + paces.interval.secondsPerKm) / 2;
    final TrainingPace pace = TrainingPace(
      key: 'X',
      label: tr('Sopra soglia'),
      description: tr('Fra la soglia e il VO2max: forte, per otto minuti.'),
      secondsPerKm: passo,
      fastestSecPerKm: passo - 4,
      slowestSecPerKm: passo + 5,
    );
    final _Fitted fit = _fit(
      wantedReps: repsForShare(
        weekKm: weekKm,
        share: thresholdShareOfWeek,
        fractionMeters: 480 / passo * 1000,
        minReps: 3,
        maxReps: 5,
      ),
      minReps: 2,
      repSeconds: 480 + 120,
      warmupSeconds: 900,
      cooldownSeconds: 600,
      budgetSeconds: budgetSeconds,
    );
    final int reps = fit.reps;
    final String nome = tr('Ripetute {reps} x 8 minuti', <String, Object?>{'reps': reps});
    return _QualitySession(
      kind: SessionKind.intervals,
      title: nome,
      detail: tr("A {formatPaceWithUnit}, recupero 2 minuti di corsa piano. Un po' meno "
                  'veloce delle ripetute da 4 minuti, ma più lunghe: forte e regolare dalla '
                  "prima all'ultima.", <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(passo)}),
      workout: _buildWorkout(
        id: idBase,
        name: nome,
        paces: paces,
        warmupSeconds: fit.warmupSeconds,
        repeat: reps,
        work: _timeStep(StepType.interval, 480, pace),
        recovery: _timeStep(StepType.recovery, 120, paces.easy),
        cooldownSeconds: fit.cooldownSeconds,
      ),
    );
  }

  /// Seduta al passo della gara scelta: e' quello che rende "specifica" la
  /// fase finale.
  _QualitySession _racePaceSession({
    required String idBase,
    required RaceGoal goal,
    required TrainingPaces paces,
    required double vdot,
    int? budgetSeconds,
  }) {
    final double? meters = goal.meters;
    if (meters == null) {
      final _Fitted fit = _fit(
        wantedReps: 5,
        minReps: 3,
        repSeconds: paces.interval.secondsPerKm +
            0.4 * paces.easy.slowestSecPerKm,
        warmupSeconds: 900,
        cooldownSeconds: 600,
        budgetSeconds: budgetSeconds,
      );
      final int reps = fit.reps;
      return _QualitySession(
        kind: SessionKind.intervals,
        title: tr('Ripetute {reps} x 1000 m', <String, Object?>{'reps': reps}),
        detail: tr('A {formatPaceWithUnit}, recupero 400 m lenti.', <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(paces.interval.secondsPerKm)}),
        workout: _buildWorkout(
          id: idBase,
          name: tr('Ripetute {reps} x 1000 m', <String, Object?>{'reps': reps}),
          paces: paces,
          warmupSeconds: fit.warmupSeconds,
          repeat: reps,
          work: _distanceStep(StepType.interval, 1000, paces.interval),
          recovery: _distanceStep(StepType.recovery, 400, paces.easy),
          cooldownSeconds: fit.cooldownSeconds,
        ),
      );
    }

    final int? raceSeconds = fitness.predictSeconds(vdot, meters);
    final double racePace = raceSeconds == null
        ? paces.threshold.secondsPerKm
        : raceSeconds / (meters / 1000.0);
    final TrainingPace pace = TrainingPace(
      key: 'G',
      label: tr('Passo gara'),
      description: tr('Il passo previsto per la tua {label}.', <String, Object?>{'label': goal.label}),
      secondsPerKm: racePace,
      fastestSecPerKm: racePace - 4,
      slowestSecPerKm: racePace + 6,
    );

    // Frazioni lunghe per le gare lunghe, piu' corte e veloci per le brevi.
    late int reps;
    late double fraction;
    late int recoverySeconds;
    switch (goal) {
      case RaceGoal.fiveK:
        reps = 5;
        fraction = 1000;
        recoverySeconds = 120;
        break;
      case RaceGoal.tenK:
        reps = 4;
        fraction = 2000;
        recoverySeconds = 150;
        break;
      case RaceGoal.half:
        reps = 3;
        fraction = 4000;
        recoverySeconds = 180;
        break;
      case RaceGoal.marathon:
        reps = 2;
        fraction = 6000;
        recoverySeconds = 180;
        break;
      case RaceGoal.fitness:
        reps = 4;
        fraction = 1500;
        recoverySeconds = 120;
        break;
      case RaceGoal.maintenance:
        reps = 5;
        fraction = 1000;
        recoverySeconds = 120;
        break;
    }

    final _Fitted fit = _fit(
      wantedReps: reps,
      minReps: 2,
      repSeconds: fraction / 1000.0 * racePace + recoverySeconds,
      warmupSeconds: 900,
      cooldownSeconds: 600,
      budgetSeconds: budgetSeconds,
    );
    reps = fit.reps;

    return _QualitySession(
      kind: SessionKind.racePace,
      title: tr('Passo gara {reps} x {formatDistanceAuto}', <String, Object?>{'reps': reps, 'formatDistanceAuto': formatDistanceAuto(fraction)}),
      detail: tr('A {formatPaceWithUnit}, il passo previsto per la tua {label}. Serve a '
                  'farlo diventare naturale prima del giorno della gara.', <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(racePace), 'label': goal.label}),
      workout: _buildWorkout(
        id: idBase,
        name: tr('Passo gara {reps} x {formatDistanceAuto}', <String, Object?>{'reps': reps, 'formatDistanceAuto': formatDistanceAuto(fraction)}),
        paces: paces,
        warmupSeconds: fit.warmupSeconds,
        repeat: reps,
        work: _distanceStep(StepType.interval, fraction, pace),
        recovery: _timeStep(StepType.recovery, recoverySeconds, paces.easy),
        cooldownSeconds: fit.cooldownSeconds,
      ),
    );
  }

  // ------------------------------------------------------------- mattoni
  WorkoutStep _distanceStep(
    StepType type,
    double meters,
    TrainingPace pace,
  ) =>
      WorkoutStep(
        type: type,
        goalType: StepGoalType.distance,
        goalDistanceMeters: meters,
        paceTarget: pace.target,
      );

  WorkoutStep _timeStep(StepType type, int seconds, TrainingPace pace) =>
      WorkoutStep(
        type: type,
        goalType: StepGoalType.time,
        goalSeconds: seconds,
        paceTarget: pace.target,
      );

  /// Struttura standard: riscaldamento, blocco ripetuto, defaticamento.
  // ------------------------------------------------- quanto lavoro forte
  //
  // QUANTA QUALITA' CI STA IN UNA SETTIMANA
  //
  // La prima versione faceva crescere le ripetizioni con il numero della
  // settimana, fermandosi a un numero scelto da me (cinque frazioni di
  // soglia, sei ripetute). Arbitrario in tutti e due i sensi: troppo per chi
  // fa trenta chilometri, troppo poco per chi ne fa ottanta, e comunque fermo
  // dopo due mesi.
  //
  // Daniels lega il lavoro forte al volume settimanale, ed e' l'unico
  // criterio che scala da solo: la soglia non supera il 10% dei chilometri
  // della settimana, le ripetute l'8%, le veloci il 5%. Cosi' l'intensita'
  // cresce quando cresce il volume e si ferma dove si deve fermare - dove lo
  // dice la fisiologia, non dove l'avevo messa io.
  //
  // I limiti valgono sui metri di LAVORO, recuperi esclusi.
  static const double thresholdShareOfWeek = 0.10;
  static const double intervalShareOfWeek = 0.08;
  static const double repetitionShareOfWeek = 0.05;

  /// Quante ripetizioni da [fractionMeters] entrano nella quota [share] del
  /// volume settimanale, fra [minReps] e [maxReps].
  int repsForShare({
    required double weekKm,
    required double share,
    required double fractionMeters,
    required int minReps,
    required int maxReps,
  }) {
    if (weekKm <= 0 || fractionMeters <= 0) return minReps;
    final int reps = (weekKm * 1000.0 * share / fractionMeters).floor();
    return reps.clamp(minReps, maxReps);
  }

  /// Riscaldamento minimo. Sotto i dieci minuti il riscaldamento non riscalda:
  /// si arriva alla prima ripetuta freddi, che e' il modo classico di farsi
  /// male al soleo.
  static const int minWarmupSeconds = 600;

  /// Defaticamento minimo: cinque minuti.
  static const int minCooldownSeconds = 300;

  /// Adatta una seduta al tempo che c'e'.
  ///
  /// L'ORDINE DEI TAGLI E' UNA SCELTA
  /// --------------------------------
  /// Prima si accorciano riscaldamento e defaticamento, poi si togliono
  /// ripetizioni. Il motivo: fra "4 x 1000 con dieci minuti di riscaldamento"
  /// e "3 x 1000 con venti" la prima allena di piu'. Il contorno serve, ma il
  /// lavoro e' il lavoro.
  ///
  /// Sotto [minReps] non si scende: una seduta di due ripetute su tre non e'
  /// una seduta ridotta, e' un'altra seduta. Se non ci sta nemmeno cosi', la
  /// seduta resta piu' lunga del tempo dichiarato - meglio dirlo con una
  /// seduta che sfora che fingere un allenamento che non allena.
  _Fitted _fit({
    required int wantedReps,
    required int minReps,
    required double repSeconds,
    required int warmupSeconds,
    required int cooldownSeconds,
    required int? budgetSeconds,
  }) {
    if (budgetSeconds == null || budgetSeconds <= 0 || repSeconds <= 0) {
      return _Fitted(
        reps: wantedReps,
        warmupSeconds: warmupSeconds,
        cooldownSeconds: cooldownSeconds,
      );
    }

    int warmup = warmupSeconds;
    int cooldown = cooldownSeconds;
    int reps = wantedReps;

    double totale() => warmup + cooldown + reps * repSeconds;

    // 1. Il contorno, a scalini di un minuto: prima il defaticamento, che e'
    //    la parte piu' facile da recuperare camminando a casa.
    while (totale() > budgetSeconds &&
        (cooldown > minCooldownSeconds || warmup > minWarmupSeconds)) {
      if (cooldown > minCooldownSeconds) {
        cooldown = math.max(minCooldownSeconds, cooldown - 60);
      } else {
        warmup = math.max(minWarmupSeconds, warmup - 60);
      }
    }

    // 2. Poi le ripetizioni.
    while (totale() > budgetSeconds && reps > minReps) {
      reps--;
    }

    return _Fitted(
      reps: reps,
      warmupSeconds: warmup,
      cooldownSeconds: cooldown,
    );
  }

  Workout _buildWorkout({
    required String id,
    required String name,
    required TrainingPaces paces,
    required int warmupSeconds,
    required int repeat,
    required WorkoutStep work,
    required WorkoutStep? recovery,
    required int cooldownSeconds,
  }) {
    return Workout(
      id: id,
      name: name,
      blocks: <WorkoutBlock>[
        WorkoutBlock(
          id: '$id-warmup',
          steps: <WorkoutStep>[
            _timeStep(StepType.warmup, warmupSeconds, paces.easy),
          ],
        ),
        WorkoutBlock(
          id: '$id-main',
          repeat: repeat,
          steps: <WorkoutStep>[
            work,
            if (recovery != null) recovery,
          ],
        ),
        WorkoutBlock(
          id: '$id-cooldown',
          steps: <WorkoutStep>[
            _timeStep(StepType.cooldown, cooldownSeconds, paces.easy),
          ],
        ),
      ],
    );
  }

  // --------------------------------------------------------------- gare
  /// Inserisce le gare nel piano: alleggerisce prima, recupera dopo.
  ///
  /// E' la parte che serve quando salta fuori una gara non prevista. Il piano
  /// non viene rifatto: vengono solo ammorbidite le sedute intorno alla data.
  TrainingPlan _applyRaces(TrainingPlan plan, TrainingPaces paces) {
    final List<RaceEvent> races = plan.config.races;
    if (races.isEmpty) return plan;

    List<PlanWeek> weeks = plan.weeks;

    for (final RaceEvent race in races) {
      final DateTime raceDay = _dayOnly(race.date);
      final DateTime taperFrom = piuGiorni(raceDay, -race.taperDays);
      final DateTime recoveryTo = piuGiorni(raceDay, race.recoveryDays);

      weeks = weeks.map((PlanWeek week) {
        bool touched = false;
        bool hasRace = false;

        final List<PlannedSession> updated = <PlannedSession>[];
        for (final PlannedSession session in week.sessions) {
          final DateTime day = _dayOnly(session.date);

          // Giorno di gara: la gara sostituisce qualunque seduta.
          if (day == raceDay) {
            hasRace = true;
            touched = true;
            updated.add(PlannedSession(
              date: session.date,
              kind: SessionKind.race,
              title: race.name,
              detail: tr('Gara di {formatDistanceAuto}. Riscaldamento lento, poi dai quello che hai.', <String, Object?>{'formatDistanceAuto': formatDistanceAuto(race.meters)}),
              distanceMeters: race.meters,
            ));
            continue;
          }

          // Nei giorni prima: niente qualita', e il lungo si accorcia.
          if (!day.isBefore(taperFrom) && day.isBefore(raceDay)) {
            touched = true;
            if (session.isQuality) {
              updated.add(PlannedSession(
                date: session.date,
                kind: SessionKind.easy,
                title: tr('Lento corto'),
                detail: tr('Qualità rimandata: hai la gara fra pochi giorni. Arrivarci stanco costa '
                            'più di quanto renda una seduta.'),
                distanceMeters: (session.distanceMeters ?? 8000) * 0.5,
              ));
            } else if (session.kind == SessionKind.long) {
              updated.add(session.copyWith(
                title: tr('Lungo ridotto'),
                detail: tr('Accorciato per la gara in arrivo.'),
                distanceMeters: (session.distanceMeters ?? 12000) * 0.6,
              ));
            } else {
              updated.add(session);
            }
            continue;
          }

          // Nei giorni dopo: solo lento, il corpo sta riparando.
          if (day.isAfter(raceDay) && !day.isAfter(recoveryTo)) {
            touched = true;
            if (session.isQuality) {
              updated.add(PlannedSession(
                date: session.date,
                kind: SessionKind.easy,
                title: tr('Lento di recupero'),
                detail: tr('Dopo una gara il muscolo ripara per giorni. Tornare sulla qualità subito '
                            'è il modo più comune di farsi male.'),
                distanceMeters: (session.distanceMeters ?? 8000) * 0.6,
              ));
            } else if (session.kind == SessionKind.long) {
              updated.add(session.copyWith(
                title: tr('Lungo ridotto'),
                detail: tr('Ancora in recupero dalla gara.'),
                distanceMeters: (session.distanceMeters ?? 12000) * 0.7,
              ));
            } else {
              updated.add(session);
            }
            continue;
          }

          updated.add(session);
        }

        if (!touched) return week;

        // Se nella settimana non c'era nessuna seduta il giorno della gara,
        // la gara va aggiunta.
        if (!hasRace &&
            !raceDay.isBefore(week.startDate) &&
            !raceDay.isAfter(week.endDate)) {
          updated.add(PlannedSession(
            date: raceDay,
            kind: SessionKind.race,
            title: race.name,
            detail: tr('Gara di {formatDistanceAuto}.', <String, Object?>{'formatDistanceAuto': formatDistanceAuto(race.meters)}),
            distanceMeters: race.meters,
          ));
          hasRace = true;
        }

        updated.sort((PlannedSession a, PlannedSession b) =>
            a.date.compareTo(b.date));

        final String note = hasRace
            ? tr('Gara: {name}', <String, Object?>{'name': race.name})
            : (raceDay.isAfter(week.endDate)
                ? tr('Alleggerita per la gara in arrivo')
                : tr('Recupero dopo la gara'));

        return week.copyWith(
          sessions: updated,
          note: note,
          phase: (!hasRace && raceDay.isBefore(week.startDate))
              ? PlanPhase.recovery
              : week.phase,
        );
      }).toList();
    }

    return TrainingPlan(config: plan.config, weeks: weeks);
  }

  // -------------------------------------------------------------- helper
  DateTime _dayOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Data del giorno [weekday] (1 = lunedi') dentro la settimana che inizia a
  /// [weekStart].
  DateTime _dateOf(DateTime weekStart, int weekday) =>
      piuGiorni(weekStart, weekday - 1);
}

/// Risultato interno: una seduta di qualita' pronta.
/// Una seduta adattata al tempo disponibile.
class _Fitted {
  const _Fitted({
    required this.reps,
    required this.warmupSeconds,
    required this.cooldownSeconds,
  });

  final int reps;
  final int warmupSeconds;
  final int cooldownSeconds;
}

class _QualitySession {
  const _QualitySession({
    required this.kind,
    required this.title,
    required this.detail,
    required this.workout,
  });

  final SessionKind kind;
  final String title;
  final String detail;
  final Workout workout;
}
