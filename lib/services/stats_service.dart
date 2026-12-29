import '../models/running_activity.dart';
import '../utils/formatters.dart';
import '../utils/giorni.dart';
import '../l10n/lingua.dart';

/// Riepilogo statistico calcolato dallo storico attivita'.
class RunningStats {
  const RunningStats({
    required this.weekKm,
    required this.weekActivities,
    required this.lastFourWeeksKm,
    required this.lastFourWeeksActivities,
    required this.totalKm,
    required this.totalActivities,
    required this.averagePaceSecPerKm,
    required this.longestRunMeters,
    required this.weeklyKm,
    this.lastActivity,
  });

  /// Chilometri della settimana corrente (da lunedi').
  final double weekKm;
  final int weekActivities;

  /// Chilometri delle ultime 4 settimane (settimana corrente inclusa).
  final double lastFourWeeksKm;
  final int lastFourWeeksActivities;

  final double totalKm;
  final int totalActivities;

  /// Passo medio recente (ultime 4 settimane) in secondi per km.
  final double? averagePaceSecPerKm;

  final double longestRunMeters;

  /// Chilometri per settimana, dalla piu' vecchia alla piu' recente
  /// (ultime 8 settimane). Utile per il grafico a barre.
  final List<double> weeklyKm;

  final RunningActivity? lastActivity;

  bool get isEmpty => totalActivities == 0;

  /// Da quanti chilometri a settimana ha senso proporre di partire.
  ///
  /// PERCHE' NON LA MEDIA DELLE ULTIME QUATTRO SETTIMANE
  /// ---------------------------------------------------
  /// Perche' divide per quattro anche quando l'app e' installata da tre
  /// giorni. A un atleta che corre 60 km a settimana proponeva 9 - e da li'
  /// sbagliava tutto in cascata: il volume del piano, la fase di partenza
  /// (con 9 km propone Costruzione invece di Sviluppo) e il numero di
  /// ripetizioni, che dipende dal volume.
  ///
  /// Un archivio corto non e' un archivio che dice numeri bassi: e' un
  /// archivio che non dice niente. Allora restituisce `null`, e chi chiama
  /// deve chiederlo all'atleta invece di indovinare al ribasso.
  ///
  /// Quando le settimane ci sono si usa la MEDIANA, non la media: una
  /// settimana saltata per l'influenza o per un turno pesante non deve
  /// abbassare il punto di partenza di tutto il piano.
  double? get suggestedWeeklyKm {
    if (weeklyKm.length < 2) return null;

    // L'ultima e' la settimana in corso: incompleta per definizione.
    final List<double> intere = weeklyKm
        .sublist(0, weeklyKm.length - 1)
        .where((double km) => km > 3)
        .toList()
      ..sort();

    if (intere.length < 3) return null;

    final int meta = intere.length ~/ 2;
    final double mediana = intere.length.isOdd
        ? intere[meta]
        : (intere[meta - 1] + intere[meta]) / 2;
    return mediana < 5 ? null : mediana;
  }
}

/// Esito dell'analisi di miglioramento.
class ImprovementResult {
  const ImprovementResult({
    required this.hasEnoughData,
    required this.message,
    this.percentChange,
  });

  final bool hasEnoughData;
  final String message;

  /// Variazione percentuale del passo medio (negativa = piu' veloce).
  final double? percentChange;
}

/// Calcolo di statistiche e trend a partire dallo storico attivita'.
///
/// Tutti i metodi sono puri: ricevono la lista di attivita' e restituiscono i
/// risultati, senza dipendenze da Flutter o dai plugin.
class StatsService {
  const StatsService();

  /// Lunedi' della settimana della data indicata, a mezzanotte.
  static DateTime startOfWeek(DateTime date) {
    return piuGiorni(date, -(date.weekday - 1));
  }

  RunningStats compute(List<RunningActivity> activities, {DateTime? now}) {
    final DateTime reference = now ?? DateTime.now();
    final DateTime weekStart = startOfWeek(reference);
    final DateTime fourWeeksStart = piuGiorni(weekStart, -21);

    double weekMeters = 0;
    int weekCount = 0;
    double fourWeeksMeters = 0;
    int fourWeeksCount = 0;
    int fourWeeksSeconds = 0;
    double totalMeters = 0;
    double longest = 0;

    final List<double> weekly = List<double>.filled(8, 0.0);
    final DateTime eightWeeksStart = piuGiorni(weekStart, -49);

    for (final RunningActivity activity in activities) {
      totalMeters += activity.distanceMeters;
      if (activity.distanceMeters > longest) {
        longest = activity.distanceMeters;
      }

      if (!activity.startTime.isBefore(weekStart)) {
        weekMeters += activity.distanceMeters;
        weekCount++;
      }
      if (!activity.startTime.isBefore(fourWeeksStart)) {
        fourWeeksMeters += activity.distanceMeters;
        fourWeeksCount++;
        fourWeeksSeconds += activity.durationSeconds;
      }
      if (!activity.startTime.isBefore(eightWeeksStart)) {
        // In giorni di calendario: con le ore, le settimane prima del cambio
        // dell'ora finivano tutte nella casella accanto (vedi utils/giorni).
        final int weeksAgo =
            giorniFra(eightWeeksStart, startOfWeek(activity.startTime)) ~/ 7;
        if (weeksAgo >= 0 && weeksAgo < weekly.length) {
          weekly[weeksAgo] += activity.distanceMeters / 1000.0;
        }
      }
    }

    final List<RunningActivity> sorted = List<RunningActivity>.from(activities)
      ..sort((RunningActivity a, RunningActivity b) =>
          b.startTime.compareTo(a.startTime));

    return RunningStats(
      weekKm: weekMeters / 1000.0,
      weekActivities: weekCount,
      lastFourWeeksKm: fourWeeksMeters / 1000.0,
      lastFourWeeksActivities: fourWeeksCount,
      totalKm: totalMeters / 1000.0,
      totalActivities: activities.length,
      averagePaceSecPerKm:
          paceFromDistanceAndTime(fourWeeksMeters, fourWeeksSeconds),
      longestRunMeters: longest,
      weeklyKm: weekly,
      lastActivity: sorted.isEmpty ? null : sorted.first,
    );
  }

  /// Come e' cambiata la FORMA nelle ultime quattro settimane: l'indice di
  /// oggi contro quello che l'app avrebbe calcolato quattro settimane fa.
  ///
  /// PERCHE' NON IL PASSO MEDIO
  /// --------------------------
  /// La schermata diceva "il tuo ritmo medio sui 5-10 km e' peggiorato del
  /// 7%" due giorni dopo che l'indice era salito e i ritmi del piano si erano
  /// alzati. Avevano ragione tutti e due, e il primo non serviva a niente: il
  /// passo medio di tutte le corse, lenti compresi, dice quanti lenti hai
  /// fatto, non quanto vai forte. Chi segue il piano - molto piano e poco
  /// forte - lo vede "peggiorare" proprio mentre migliora.
  ///
  /// L'indice invece e' costruito per questo: gare, test, ripetute e tratti
  /// tirati, pesati per quanto dicono.
  static ImprovementResult indexTrend({
    required double? prima,
    required double? adesso,
  }) {
    if (prima == null || adesso == null || prima <= 0) {
      return ImprovementResult(
        hasEnoughData: false,
        message: tr("L'andamento della forma compare quando ci sono prove di almeno quattro "
                     'settimane fa.'),
      );
    }
    final double punti = adesso - prima;
    final String da = prima.toStringAsFixed(1);
    final String a = adesso.toStringAsFixed(1);
    if (punti.abs() < 0.3) {
      return ImprovementResult(
        hasEnoughData: true,
        percentChange: 0,
        message: tr('La tua forma è stabile: indice {a}, come quattro settimane fa.', <String, Object?>{'a': a}),
      );
    }
    return ImprovementResult(
      hasEnoughData: true,
      percentChange: punti / prima * 100.0,
      message: punti > 0
          ? tr('La tua forma è salita: indice da {da} a {a} nelle ultime quattro '
                'settimane.', <String, Object?>{'da': da, 'a': a})
          : tr('La tua forma è scesa: indice da {da} a {a} nelle ultime quattro '
                'settimane. Succede dopo un periodo con poche prove tirate.', <String, Object?>{'da': da, 'a': a}),
    );
  }

  /// Analisi semplice del miglioramento del passo.
  ///
  /// NON PIU' MOSTRATA: vedi [indexTrend]. Resta per i test e per chi volesse
  /// rimetterla, con il suo limite scritto qui.
  ///
  /// METODO (volutamente prudente e non medico)
  /// ------------------------------------------
  /// Si confronta il passo medio delle corse "confrontabili" (distanza fra
  /// [minMeters] e [maxMeters]) delle ultime 4 settimane con quello delle 4
  /// settimane precedenti. Servono almeno [minSamples] corse per periodo:
  /// sotto quella soglia l'app dichiara semplicemente che i dati non bastano,
  /// senza inventare percentuali.
  ImprovementResult computePaceImprovement(
    List<RunningActivity> activities, {
    DateTime? now,
    double minMeters = 4000,
    double maxMeters = 12000,
    int minSamples = 2,
  }) {
    final DateTime reference = now ?? DateTime.now();
    final DateTime recentStart = reference.subtract(const Duration(days: 28));
    final DateTime previousStart = reference.subtract(const Duration(days: 56));

    final List<double> recentPaces = <double>[];
    final List<double> previousPaces = <double>[];

    for (final RunningActivity activity in activities) {
      if (activity.distanceMeters < minMeters ||
          activity.distanceMeters > maxMeters) {
        continue;
      }
      final double? pace = activity.averagePaceSecondsPerKm;
      if (pace == null) continue;

      if (!activity.startTime.isBefore(recentStart)) {
        recentPaces.add(pace);
      } else if (!activity.startTime.isBefore(previousStart)) {
        previousPaces.add(pace);
      }
    }

    if (recentPaces.length < minSamples || previousPaces.length < minSamples) {
      return ImprovementResult(
        hasEnoughData: false,
        message: tr('Servono più allenamenti per calcolare il trend.'),
      );
    }

    final double recentAvg = _average(recentPaces);
    final double previousAvg = _average(previousPaces);
    if (previousAvg <= 0) {
      return ImprovementResult(
        hasEnoughData: false,
        message: tr('Servono più allenamenti per calcolare il trend.'),
      );
    }

    // Passo piu' basso = piu' veloce, quindi una variazione negativa e' un
    // miglioramento.
    final double change = (recentAvg - previousAvg) / previousAvg * 100.0;
    final double absChange = change.abs();

    if (absChange < 1.0) {
      return ImprovementResult(
        hasEnoughData: true,
        percentChange: change,
        message:
            tr('Il tuo ritmo medio sui 5-10 km è stabile rispetto alle 4 settimane '
                'precedenti.'),
      );
    }

    if (change < 0) {
      return ImprovementResult(
        hasEnoughData: true,
        percentChange: change,
        message:
            tr('Il tuo ritmo medio sui 5-10 km è migliorato del {absChange}% rispetto '
                'alle 4 settimane precedenti.', <String, Object?>{'absChange': absChange.toStringAsFixed(1)}),
      );
    }

    return ImprovementResult(
      hasEnoughData: true,
      percentChange: change,
      message:
          tr('Il tuo ritmo medio sui 5-10 km è peggiorato del {absChange}% rispetto '
              'alle 4 settimane precedenti.', <String, Object?>{'absChange': absChange.toStringAsFixed(1)}),
    );
  }

  /// Confronto del volume settimanale: settimana corrente vs media delle
  /// 4 settimane precedenti.
  ImprovementResult computeVolumeTrend(
    List<RunningActivity> activities, {
    DateTime? now,
  }) {
    final DateTime reference = now ?? DateTime.now();
    final DateTime weekStart = startOfWeek(reference);
    final DateTime previousStart = piuGiorni(weekStart, -28);

    double currentKm = 0;
    double previousKm = 0;
    int previousWeeksWithData = 0;
    final Set<int> weeksSeen = <int>{};

    for (final RunningActivity activity in activities) {
      if (!activity.startTime.isBefore(weekStart)) {
        currentKm += activity.distanceMeters / 1000.0;
      } else if (!activity.startTime.isBefore(previousStart)) {
        previousKm += activity.distanceMeters / 1000.0;
        final int weekIndex =
            giorniFra(previousStart, startOfWeek(activity.startTime)) ~/ 7;
        weeksSeen.add(weekIndex);
      }
    }
    previousWeeksWithData = weeksSeen.length;

    if (previousWeeksWithData == 0) {
      return ImprovementResult(
        hasEnoughData: false,
        message: tr('Servono più allenamenti per calcolare il trend.'),
      );
    }

    final double average = previousKm / previousWeeksWithData;
    if (average <= 0) {
      return ImprovementResult(
        hasEnoughData: false,
        message: tr('Servono più allenamenti per calcolare il trend.'),
      );
    }

    final double change = (currentKm - average) / average * 100.0;
    final String direction = change >= 0 ? tr('sopra') : tr('sotto');
    return ImprovementResult(
      hasEnoughData: true,
      percentChange: change,
      message:
          tr('Questa settimana sei {change}% {direction} la tua media delle ultime 4 '
              'settimane ({average} km).', <String, Object?>{'change': change.abs().toStringAsFixed(0), 'direction': direction, 'average': average.toStringAsFixed(1)}),
    );
  }

  static double _average(List<double> values) {
    if (values.isEmpty) return 0;
    double sum = 0;
    for (final double v in values) {
      sum += v;
    }
    return sum / values.length;
  }
}
