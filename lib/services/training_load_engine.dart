import 'dart:math' as math;

import '../models/estimate.dart';
import '../models/running_activity.dart';
import 'heart_model.dart';
import 'heart_rate.dart';
import 'pace_zone_engine.dart';
import 'route_windows.dart';
import '../utils/giorni.dart';
import '../l10n/lingua.dart';

/// Il carico di una seduta, e quanto ne resta nelle gambe.
///
/// PERCHE' NON I CHILOMETRI
/// ------------------------
/// Dieci chilometri lenti e dieci chilometri di ripetute sono la stessa riga
/// sul diario e due cose diverse nelle gambe. Contare i chilometri fa sembrare
/// uguale una settimana da 60 km tutti lenti e una da 60 km con due sedute
/// dure dentro: la prima si regge per mesi, la seconda ti rompe.
///
/// Il carico si misura in **sforzo**: ogni minuto pesa per l'intensita' a cui
/// e' stato corso.
///
/// COME SI CONTA
/// -------------
/// Per ogni finestra del tracciato si calcola quanto si stava andando forte
/// rispetto al proprio passo di soglia:
///
///     intensita' = passo di soglia / passo tenuto
///
/// A ritmo soglia vale 1. Piu' veloce, sopra 1. Piu' lento, sotto.
///
/// Poi il tempo di quella finestra viene pesato per **il quadrato**
/// dell'intensita'. Il quadrato non e' un'invenzione: e' il modo in cui il
/// costo di una corsa cresce davvero rispetto alla velocita', ed e' la stessa
/// forma usata dal TSS di Coggan, il metodo piu' collaudato per misurare il
/// carico senza cardiofrequenzimetro.
///
/// L'unita' e' tarata cosi': **100 punti = un'ora esatta a ritmo soglia**.
/// Un'ora di lento ne fa circa 70, un 5x1000 dentro un'ora ne fa circa 130.
///
/// CON LA FASCIA CARDIO
/// --------------------
/// Il passo da solo non sa del caldo, del vento e delle salite: un lento a
/// 5:30 in agosto costa piu' dello stesso lento a novembre, e il passo li
/// conta uguali. Il battito invece lo sa.
///
/// Quando la corsa ha il battito, per ogni finestra si calcola anche
///
///     intensita' cardiaca = battito / soglia cardiaca
///
/// (che vale 1 a soglia, come quella del passo) e si tiene **la piu' alta
/// delle due**. Perche' la piu' alta e non solo il battito: nelle ripetute
/// brevi il cuore arriva in ritardo, e un 400 corso forte finirebbe prima che
/// il battito lo racconti. Il passo vede le ripetute, il battito vede il
/// caldo e le salite: insieme non perdono niente.
///
/// La scala resta la stessa (100 = un'ora a soglia), quindi le corse senza
/// fascia e quelle con la fascia si sommano nello stesso carico.
///
/// QUELLO CHE QUESTO NUMERO NON SA
/// -------------------------------
/// Quanto hai dormito, come stavano le gambe. Per quello serve la fatica
/// percepita, che l'app chiede a fine corsa e che entra nella prontezza (vedi
/// ReadinessEngine) invece che nel carico.
class TrainingLoadEngine {
  const TrainingLoadEngine();

  /// Durata delle finestre di analisi, in secondi.
  ///
  /// Le stesse del SessionClassifier: venti secondi smorzano il rumore del
  /// GPS e restano abbastanza corti da vedere una ripetuta.
  static const int windowSeconds = 20;

  /// Tetto all'intensita' di una singola finestra.
  ///
  /// Nessuno tiene il doppio del passo di soglia per venti secondi: sopra
  /// questo valore e' quasi sempre il GPS che ha saltato. Senza il tetto, un
  /// salto di posizione trasformerebbe un lento in una seduta durissima -
  /// il quadrato amplifica proprio gli errori grandi.
  static const double maxIntensity = 1.35;

  /// Sotto questa intensita' il tempo non conta come allenamento: si sta
  /// camminando, o il tracciato ha perso il segnale.
  static const double minIntensity = 0.45;

  /// Tetto all'intensita' cardiaca: nessuno sta molto sopra la sua soglia
  /// per piu' di qualche minuto, e un battito di 1,2 volte la soglia e' gia'
  /// il massimo.
  static const double maxHeartIntensity = 1.2;

  /// Costanti di tempo, in giorni.
  ///
  /// SETTE E VENTOTTO, E PERCHE'
  /// ---------------------------
  /// La fatica se ne va in giorni, la condizione si costruisce in settimane.
  /// Sette giorni e' l'orizzonte entro cui una seduta dura si fa ancora
  /// sentire; ventotto e' il tempo in cui il corpo cambia davvero.
  ///
  /// Sono i valori classici del modello di Banister (che usa 7 e 42): qui il
  /// lungo e' accorciato a 28 perche' un'app usata da chi corre da poco deve
  /// rispondere in un mese, non in sei settimane, altrimenti per tutto il
  /// primo periodo racconta solo che sei fermo.
  static const double fatigueDays = 7;
  static const double fitnessDays = 28;

  // ------------------------------------------------------ carico di una seduta
  /// Il carico di una singola attivita'. `null` se non c'e' abbastanza per
  /// dirlo.
  ///
  /// Con [heart] e una corsa che ha il battito, ogni finestra vale la piu'
  /// alta fra l'intensita' del passo e quella del battito.
  double? loadOf(
    RunningActivity activity,
    TrainingZones zones, {
    HeartModel? heart,
  }) {
    final double thresholdPace = zones[TrainingZone.threshold].centre;
    if (thresholdPace <= 0) return null;

    final List<_Slice> slices = _slices(activity, thresholdPace, heart);
    if (slices.isEmpty) return null;

    double punti = 0;
    for (final _Slice s in slices) {
      punti += s.seconds / 3600.0 * s.intensity * s.intensity * 100.0;
    }
    return punti;
  }

  /// Divide l'attivita' in pezzi con la loro intensita'.
  ///
  /// Con il tracciato si usano le finestre; senza, si ripiega sul passo
  /// medio - meno preciso, ma un'attivita' inserita a mano non puo' valere
  /// zero solo perche' non ha il GPS.
  List<_Slice> _slices(
    RunningActivity activity,
    double thresholdPace,
    HeartModel? heart,
  ) {
    final List<_Slice> out = <_Slice>[];
    final bool colBattito =
        heart != null && activity.heartRateSamples.isNotEmpty;
    final double sogliaCardiaca =
        colBattito ? heart!.threshold.toDouble() : 0;

    // Le finestre le costruisce RouteWindows, che e' lo stesso codice usato dal
    // classificatore. Una copia sola, e i metri vengono dalla velocita' del
    // chip quando il tracciato ce l'ha: qui conta il doppio, perche'
    // l'intensita' viene elevata al quadrato e un errore sul passo si
    // amplifica.
    for (final RouteWindow finestra in RouteWindows.of(
      activity.route,
      windowSeconds: windowSeconds,
    )) {
      final double? pace = finestra.paceSecondsPerKm;
      if (pace == null) continue;
      double intensita = (thresholdPace / pace).clamp(0.0, maxIntensity);
      if (colBattito &&
          sogliaCardiaca > 0 &&
          finestra.endIndex < activity.route.length) {
        final int fine = activity.route[finestra.endIndex].elapsedSeconds;
        final int? battito = HeartRateStats.average(
          activity.heartRateSamples,
          fromSeconds: fine - finestra.seconds.round(),
          toSeconds: fine,
        );
        if (battito != null) {
          final double cardiaca =
              (battito / sogliaCardiaca).clamp(0.0, maxHeartIntensity);
          if (cardiaca > intensita) intensita = cardiaca;
        }
      }
      if (intensita >= minIntensity) {
        out.add(_Slice(finestra.seconds, intensita));
      }
    }
    if (out.isNotEmpty) return out;

    final double? media = activity.averagePaceSecondsPerKm;
    if (media == null || media <= 0 || activity.durationSeconds <= 0) {
      return const <_Slice>[];
    }
    final double intensita = (thresholdPace / media).clamp(0.0, maxIntensity);
    if (intensita < minIntensity) return const <_Slice>[];
    return <_Slice>[
      _Slice(activity.durationSeconds.toDouble(), intensita),
    ];
  }

  // -------------------------------------------------------- carico nel tempo
  /// Fatica, condizione e forma a una certa data.
  TrainingLoadState stateFor(
    List<RunningActivity> activities,
    TrainingZones? zones, {
    DateTime? now,
    HeartModel? heart,
  }) {
    final List<TrainingLoadPoint> serie = seriesFor(
      activities,
      zones,
      now: now,
      days: 0, // tutta la storia: qui serve solo l'ultimo giorno
      heart: heart,
    );
    final DateTime reference = _dayOnly(now ?? DateTime.now());
    if (serie.isEmpty) return TrainingLoadState.empty(reference);

    final TrainingLoadPoint ultimo = serie.last;

    // Carico delle ultime sette giornate, in punti: serve per dire "questa
    // settimana" in una frase, che e' piu' leggibile della media al giorno.
    double settimana = 0;
    for (int i = serie.length - 1; i >= 0 && i > serie.length - 8; i--) {
      settimana += serie[i].load;
    }

    DateTime? ultimoCarico;
    for (final TrainingLoadPoint p in serie) {
      if (p.load > 0) ultimoCarico = p.date;
    }

    return TrainingLoadState(
      date: reference,
      fatigue: _arrotonda(ultimo.fatigue),
      fitness: _arrotonda(ultimo.fitness),
      weekLoad: settimana,
      historyDays: serie.length,
      lastLoadDay: ultimoCarico,
    );
  }

  /// Fatica e condizione giorno per giorno.
  ///
  /// PERCHE' SERVE LA SERIE E NON SOLO IL NUMERO DI OGGI
  /// --------------------------------------------------
  /// "Condizione 48, fatica 52" non dice niente da solo. Quello che conta e'
  /// la direzione: 48 dopo essere stato a 30 e' una storia, 48 dopo essere
  /// stato a 65 e' la storia opposta, e il numero di oggi e' identico nelle
  /// due. Il grafico e' l'unico modo di far vedere la differenza.
  ///
  /// [days] = 0 restituisce tutta la storia; un numero restituisce solo gli
  /// ultimi giorni, ma il calcolo parte sempre dal primo allenamento: le medie
  /// esponenziali hanno memoria, e partire tre mesi fa da zero direbbe che a
  /// gennaio eri fermo anche se correvi da due anni.
  List<TrainingLoadPoint> seriesFor(
    List<RunningActivity> activities,
    TrainingZones? zones, {
    DateTime? now,
    int days = 90,
    HeartModel? heart,
  }) {
    final DateTime reference = _dayOnly(now ?? DateTime.now());
    if (zones == null) return const <TrainingLoadPoint>[];

    // Carico per giorno.
    final Map<DateTime, double> perDay = <DateTime, double>{};
    DateTime? primo;
    for (final RunningActivity a in activities) {
      final double? carico = loadOf(a, zones, heart: heart);
      if (carico == null || carico <= 0) continue;
      final DateTime giorno = _dayOnly(a.startTime);
      if (giorno.isAfter(reference)) continue;
      perDay[giorno] = (perDay[giorno] ?? 0) + carico;
      if (primo == null || giorno.isBefore(primo)) primo = giorno;
    }

    if (perDay.isEmpty || primo == null) return const <TrainingLoadPoint>[];

    // Medie esponenziali, un giorno alla volta dal primo allenamento a oggi.
    //
    // Si cammina giorno per giorno invece di sommare e dividere perche' i
    // giorni di riposo contano: e' li' che la fatica scende. Una media fatta
    // solo sui giorni in cui hai corso direbbe che sei sempre stanco uguale.
    final double kFatica = 1 - math.exp(-1 / fatigueDays);
    final double kCondizione = 1 - math.exp(-1 / fitnessDays);

    final DateTime? daMostrare = days <= 0
        ? null
        : piuGiorni(reference, -(days - 1));

    double fatica = 0;
    double condizione = 0;
    final List<TrainingLoadPoint> out = <TrainingLoadPoint>[];
    DateTime giorno = primo;
    while (!giorno.isAfter(reference)) {
      final double carico = perDay[giorno] ?? 0;
      fatica += (carico - fatica) * kFatica;
      condizione += (carico - condizione) * kCondizione;

      if (daMostrare == null || !giorno.isBefore(daMostrare)) {
        out.add(TrainingLoadPoint(
          date: giorno,
          load: carico,
          fatigue: fatica,
          fitness: condizione,
        ));
      }
      // Il giorno dopo si chiede al calendario, non si somma in ore: il 25
      // ottobre dura 25 ore, e "mezzanotte + 24 ore" da li' in poi cadeva
      // alle 23 del giorno prima - dove il carico non c'era mai. Vedi
      // utils/giorni.dart.
      giorno = piuGiorni(giorno, 1);
    }
    return out;
  }

  /// Arrotonda a una cifra: la falsa precisione confonde e basta.
  static double _arrotonda(double value) =>
      double.parse(value.toStringAsFixed(1));

  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}

class _Slice {
  const _Slice(this.seconds, this.intensity);
  final double seconds;
  final double intensity;
}

/// Un giorno nella storia del carico.
class TrainingLoadPoint {
  const TrainingLoadPoint({
    required this.date,
    required this.load,
    required this.fatigue,
    required this.fitness,
  });

  final DateTime date;

  /// Punti di carico fatti in questo giorno. Zero nei giorni di riposo, che
  /// sono quelli in cui la fatica scende.
  final double load;

  final double fatigue;
  final double fitness;

  /// Condizione meno fatica: positiva quando si e' riposati.
  double get freshness => fitness - fatigue;
}

/// Dove sei: quanto sei stanco, quanto sei allenato, e la differenza.
class TrainingLoadState {
  const TrainingLoadState({
    required this.date,
    required this.fatigue,
    required this.fitness,
    required this.weekLoad,
    required this.historyDays,
    required this.lastLoadDay,
  });

  factory TrainingLoadState.empty(DateTime date) => TrainingLoadState(
        date: date,
        fatigue: 0,
        fitness: 0,
        weekLoad: 0,
        historyDays: 0,
        lastLoadDay: null,
      );

  final DateTime date;

  /// Carico medio giornaliero degli ultimi ~7 giorni: quanto sei stanco.
  final double fatigue;

  /// Carico medio giornaliero degli ultimi ~28 giorni: quanto sei allenato.
  final double fitness;

  /// Punti di carico accumulati negli ultimi 7 giorni di calendario.
  final double weekLoad;

  /// Da quanti giorni l'archivio ha allenamenti dentro.
  final int historyDays;

  final DateTime? lastLoadDay;

  bool get isEmpty => historyDays <= 0;

  /// Freschezza: condizione meno fatica.
  ///
  /// Positiva = sei riposato rispetto a quanto ti alleni di solito.
  /// Negativa = stai portando piu' carico del tuo normale.
  double get freshness =>
      double.parse((fitness - fatigue).toStringAsFixed(1));

  /// Rapporto fra carico recente e carico abituale.
  ///
  /// Sopra 1,3 il carico sta salendo piu' in fretta di quanto il corpo si
  /// adatti: e' la soglia oltre la quale, nei lavori sugli infortuni negli
  /// sport di squadra, il rischio cresce in modo netto. Sotto 0,8 si sta
  /// scaricando.
  double? get loadRatio {
    if (fitness <= 1) return null;
    return double.parse((fatigue / fitness).toStringAsFixed(2));
  }

  /// Quanto ci si puo' fidare di questi numeri.
  ///
  /// Con pochi giorni di storico la media lunga non ha ancora senso: non e'
  /// che il numero sia sbagliato, e' che non significa niente. Dirlo e' parte
  /// del lavoro.
  double get confidence {
    if (historyDays <= 0) return 0;
    // Serve almeno un mese perche' la media a 28 giorni sia piena.
    final double quota = historyDays / fitnessDaysForConfidence;
    return quota.clamp(0.0, 1.0);
  }

  static const double fitnessDaysForConfidence = 28;

  bool get isReliable => confidence >= 0.6;

  /// Una riga che dice dove sei, senza numeri.
  String get headline {
    if (isEmpty) return tr('Non ci sono ancora allenamenti da cui misurare.');
    if (!isReliable) {
      return tr('Sto ancora imparando il tuo carico abituale: servono circa quattro '
                 'settimane di corse registrate.');
    }
    final double? ratio = loadRatio;
    if (ratio == null) return tr('Carico in costruzione.');
    if (ratio >= 1.35) {
      return tr('Stai caricando molto più del tuo solito: è la fase in cui ci si fa male.');
    }
    if (ratio >= 1.15) return tr('Stai caricando più del solito.');
    if (ratio <= 0.75) return tr('Sei in scarico: il carico è sotto il tuo solito.');
    return tr('Carico in linea con il tuo solito.');
  }

  /// Stima con confidenza, per chi la vuole nel formato del resto dell'app.
  Estimate<double> get freshnessEstimate => Estimate<double>(
        value: freshness,
        confidence: confidence,
        source: EstimateSource.derived,
        updatedAt: date,
      );
}
