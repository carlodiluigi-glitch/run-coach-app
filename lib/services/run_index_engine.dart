import 'dart:math' as math;

import '../models/athlete_profile.dart';
import '../models/effort.dart';
import '../models/estimate.dart';
import '../models/lap.dart';
import '../models/running_activity.dart';
import '../models/workout_step.dart';
import 'fitness_service.dart';
import 'heart_model.dart';
import 'heart_rate.dart';
import 'records_service.dart';
import '../l10n/lingua.dart';

/// Una prestazione utilizzabile per stimare la forma.
class PerformanceSample {
  const PerformanceSample({
    required this.meters,
    required this.seconds,
    required this.date,
    required this.source,
    this.rpe,
    this.activityId,
    this.label,
    this.heartFraction,
  });

  final double meters;
  final int seconds;
  final DateTime date;
  final EstimateSource source;

  /// Fatica percepita dichiarata, se c'e'.
  final int? rpe;

  /// Il battito medio del tratto in frazione del massimo, se c'era la
  /// fascia. Dice se in quel tratto si stava spingendo davvero.
  final double? heartFraction;

  final String? activityId;

  /// Descrizione breve per la spiegazione ("5 km del 12 settembre").
  final String? label;

  double get paceSecPerKm => seconds / (meters / 1000.0);
}

/// Una prestazione con il peso che il motore le ha dato.
class WeightedSample {
  const WeightedSample({
    required this.sample,
    required this.rawIndex,
    required this.weight,
    required this.ageDays,
  });

  final PerformanceSample sample;

  /// Indice che quella singola prestazione, da sola, suggerirebbe.
  final double rawIndex;

  /// Quanto pesa, da 0 a 1.
  final double weight;

  final int ageDays;
}

/// Il risultato del motore.
class RunIndexResult {
  const RunIndexResult({
    required this.index,
    required this.samples,
    required this.speedIndex,
    required this.enduranceIndex,
    required this.profileBias,
    required this.lastEvidence,
    required this.decayPoints,
    required this.explanation,
  });

  /// L'indice di forma, con la sua confidenza.
  final Estimate<double>? index;

  /// Le prestazioni considerate, dalla piu' pesante alla piu' leggera.
  final List<WeightedSample> samples;

  /// Indice suggerito dalle prove brevi (sotto i 5 km).
  final double? speedIndex;

  /// Indice suggerito dalle prove lunghe (dai 10 km in su).
  final double? enduranceIndex;

  /// Differenza fra i due: positiva = tipo resistente, negativa = tipo veloce.
  ///
  /// E' la versione onesta dello "spettro velocista-fondista": un numero con
  /// la sua confidenza, che resta `null` finche' non ci sono prove su
  /// entrambi i lati.
  final Estimate<double>? profileBias;

  /// Data dell'ultima prestazione considerata.
  final DateTime? lastEvidence;

  /// Punti tolti per inattivita'.
  final double decayPoints;

  /// Perche' l'indice vale quello che vale.
  final String explanation;

  bool get isEmpty => index == null;
}

/// Stima della forma attuale a partire dalle prestazioni.
///
/// COME FUNZIONA, E PERCHE' COSI'
/// ------------------------------
/// Ogni prestazione viene convertita nell'indice che, da sola, suggerirebbe
/// (la matematica e' quella di [FitnessService]). Poi le prestazioni vengono
/// pesate e fuse in un unico numero.
///
/// Il peso di una prestazione dipende da quattro cose:
///
///  1. **da dove viene** - una gara vale piu' di un tratto veloce dentro una
///     corsa normale;
///  2. **quanto ti e' costata** - se l'hai dichiarata facile, non dice niente
///     su quanto vai forte: stavi passeggiando;
///  3. **quanto e' vecchia** - il peso si dimezza ogni sei settimane;
///  4. **quanto e' lunga** - sotto i 1500 metri il modello non regge, e uno
///     sprint in discesa gonfierebbe tutti i ritmi di allenamento.
///
/// La fusione e' un filtro sequenziale, non una media: si parte dalla
/// prestazione piu' vecchia e ogni successiva sposta l'indice di un passo
/// proporzionale al suo peso. Con due limiti che contano:
///
///  - **si sale piu' facilmente di quanto si scenda.** Una prestazione
///    eccellente e' una prova di cosa sai fare; una prestazione scarsa puo'
///    essere caldo, stanchezza, una brutta giornata. La prima e' un'evidenza
///    forte, la seconda debole;
///  - **nessuna singola prestazione puo' spostare l'indice di piu' di 1,5
///    punti.** Una domenica eccezionale non deve cambiare tutti i ritmi di
///    allenamento del mese: serve conferma.
///
/// L'indice **non scende mai** perche' hai corso piano. Scende solo per il
/// passare del tempo senza prove: e' il decadimento dell'allenamento, che e'
/// una cosa reale, mentre "oggi ero lento quindi sono peggiorato" non lo e'.
class RunIndexEngine {
  const RunIndexEngine({this.fitness = const FitnessService()});

  final FitnessService fitness;

  // ---------------------------------------------------------------- costanti
  // VALORI EMPIRICI, TARABILI. Ognuno ha il suo perche' scritto accanto.

  /// Dopo quanti giorni il peso di una prestazione si dimezza.
  /// Sei settimane: e' l'ordine di grandezza in cui la forma cambia davvero.
  static const double halfLifeDays = 42;

  /// Oltre questa eta' una prestazione viene ignorata del tutto.
  static const int maxAgeDays = 240;

  /// Sotto questa distanza il modello di equivalenza non e' affidabile.
  static const double minUsableMeters = 1500;

  /// Da questa distanza in su la prestazione conta pieno.
  static const double fullWeightMeters = 3000;

  /// Quanto in fretta l'indice segue una prestazione migliore del previsto.
  ///
  /// NON E' UN NUMERO SOLO, E IL MOTIVO CONTA
  /// ----------------------------------------
  /// La prima versione usava 0,55 per tutto, con un tetto di 1,5 punti per
  /// prestazione. Quei valori erano tarati su un tratto veloce dentro una
  /// corsa normale, dove la prudenza e' d'obbligo: non si sa se l'atleta
  /// stava spingendo o se era una discesa.
  ///
  /// Applicarli anche a una gara dichiarata e' stato un errore grosso. Un
  /// atleta ha inserito il suo 10 km in 44:00 - indice 46,5 - e il motore si
  /// e' mosso da 36,2 a 37,7: un punto e mezzo, il massimo consentito. Gli
  /// avrebbe fatto fare il lento quasi un minuto al chilometro piu' piano
  /// del dovuto.
  ///
  /// Una gara non e' un indizio da confermare: e' la misura. Un allenatore
  /// che ti vede correre 44:00 non risponde "vediamo, aspettiamo conferme",
  /// risponde "allora i tuoi ritmi sono questi". Il freno serve contro il
  /// rumore, e una gara non e' rumore.
  static double upGainFor(EstimateSource source) {
    switch (source) {
      case EstimateSource.race:
        return 0.90;
      case EstimateSource.timeTrial:
        return 0.80;
      case EstimateSource.userEntered:
        return 0.75;
      case EstimateSource.workout:
        return 0.62;
      case EstimateSource.runSegment:
        return 0.55; // il valore di partenza, gia' validato sugli scenari
      case EstimateSource.derived:
        return 0.55;
      case EstimateSource.defaultValue:
        return 0.30;
    }
  }

  /// Quanto in fretta segue una prestazione peggiore.
  ///
  /// Sempre meno di quanto salga: una giornata storta puo' essere caldo,
  /// stanchezza, una notte insonne, mentre una prestazione eccellente non si
  /// improvvisa. Ma una gara andata male resta una gara, e va ascoltata piu'
  /// di un tratto lento dentro un'uscita.
  static double downGainFor(EstimateSource source) {
    switch (source) {
      case EstimateSource.race:
        return 0.35;
      case EstimateSource.timeTrial:
        return 0.28;
      case EstimateSource.userEntered:
        return 0.25;
      default:
        return 0.20;
    }
  }

  /// Massimo spostamento in punti che una singola prestazione puo' produrre.
  ///
  /// Per un tratto dentro una corsa resta stretto: e' li' che serve. Per una
  /// gara e' largo abbastanza da non legare le mani al dato migliore che
  /// l'app possiede.
  static double maxUpStepFor(EstimateSource source) {
    switch (source) {
      case EstimateSource.race:
        return 10.0;
      case EstimateSource.timeTrial:
        return 6.0;
      case EstimateSource.userEntered:
        return 6.0;
      case EstimateSource.workout:
        return 2.0;
      default:
        return 1.2;
    }
  }

  static double maxDownStepFor(EstimateSource source) {
    switch (source) {
      case EstimateSource.race:
        return 2.5;
      case EstimateSource.timeTrial:
        return 1.8;
      default:
        return 1.0;
    }
  }

  /// Quanto la fatica dichiarata dice sull'affidabilita' della prestazione.
  ///
  /// Per un tratto dentro una corsa normale e' il segnale piu' importante:
  /// senza sapere se stavi spingendo, quel tempo non dice niente.
  ///
  /// Per una gara e' una domanda senza senso, e trattare "non dichiarata"
  /// come "forse non spingeva" era un bug vero: una gara entrava nel motore
  /// al 60% del suo peso perche' nessuno le aveva chiesto quanto era costata.
  /// In gara si spinge per definizione.
  ///
  /// CON IL BATTITO
  /// --------------
  /// La fatica dichiarata e' per tutta la corsa; il battito e' del tratto.
  /// Un 3 km veloce dentro un'uscita a battito di soglia era uno sforzo vero;
  /// lo stesso 3 km a battito da lento era una discesa, il vento alle spalle
  /// o il GPS: non dice niente su quanto vai forte, e pesa quasi zero. Se c'e'
  /// anche la fatica dichiarata, contano tutte e due a meta'.
  static double effortWeightFor(
    EstimateSource source,
    int? rpe, {
    double? heartFraction,
  }) {
    switch (source) {
      case EstimateSource.race:
      case EstimateSource.timeTrial:
      case EstimateSource.userEntered:
        return 1.0;
      default:
        final double dalBattito = heartFraction == null
            ? -1
            : heartEffortWeight(heartFraction);
        if (dalBattito < 0) return PerceivedEffort.reliabilityWeight(rpe);
        if (rpe == null) return dalBattito;
        return (PerceivedEffort.reliabilityWeight(rpe) + dalBattito) / 2;
    }
  }

  /// Quanto il battito di un tratto dice che si stava spingendo.
  ///
  /// Sulla stessa scala della fatica dichiarata: da 90% del massimo in su e'
  /// uno sforzo pieno (come una fatica 9), sotto il 75% e' un lento (come una
  /// fatica 4). Sono le frazioni medie di un tratto da 1,5 a 10 km corso a
  /// fondo: il battito arriva in ritardo, quindi la media del tratto sta
  /// qualche punto sotto il battito di fine tratto. VALORI EMPIRICI, TARABILI.
  static double heartEffortWeight(double fraction) {
    if (fraction >= 0.90) return 1.0;
    if (fraction >= 0.87) return 0.85;
    if (fraction >= 0.84) return 0.7;
    if (fraction >= 0.80) return 0.5;
    if (fraction >= 0.75) return 0.3;
    return 0.1;
  }

  /// Il peso dello sforzo di una prestazione, con tutto quello che si sa.
  static double effortOf(PerformanceSample s) =>
      effortWeightFor(s.source, s.rpe, heartFraction: s.heartFraction);

  /// Sotto questa fatica una prestazione non e' una misura della forma.
  ///
  /// Sopra c'e' una gara (1,0), un tratto a fatica 7 o piu' (0,7 e oltre) e
  /// una corsa senza fatica dichiarata (0,6: ne' premio ne' castigo). Sotto
  /// c'e' il lento e lo scarico, che di quanto vai forte non dicono niente -
  /// per costruzione, perche' chi li corre non sta provando a andare forte.
  ///
  /// Serve per decidere da dove parte il filtro, in [estimate].
  static const double measurementEffort = 0.6;

  /// Sopra questa fatica, una prestazione LENTA vuol dire qualcosa.
  ///
  /// E' una soglia piu' alta di [measurementEffort], e la differenza e' il
  /// punto: le due rispondono a due domande diverse.
  ///
  ///   "Questa prestazione misura la forma?"  -> measurementEffort (0,6)
  ///   "Se e' lenta, e' un brutto segno?"     -> maximalEffort (0,7)
  ///
  /// Una corsa senza fatica dichiarata (0,6) e' una misura - il tempo che
  /// segna l'ha fatto davvero - ma non e' un tentativo massimale: se esce
  /// lenta non si puo' concludere niente, perche' non si sa se ci stava
  /// provando. Una gara, un test o una corsa a fatica 7 o piu' si': li' uno
  /// ci stava provando, e un tempo scarso e' un dato scarso.
  ///
  /// Mettere una soglia sola per tutte e due le domande e' costato un test:
  /// con 0,6 anche per la seconda, un tratto tranquillo da 5 km in 28:00
  /// contraddiceva una 10 km in 45:00, e dichiarare la gara faceva SCENDERE
  /// la fiducia. Vedi [_confidence].
  static const double maximalEffort = 0.7;

  /// Quanto aumenta il passo quando piu' prestazioni di fila confermano il
  /// miglioramento. Una domenica buona puo' essere fortuna; quattro di fila
  /// no, e a quel punto tenere l'indice basso vuol dire far allenare l'atleta
  /// troppo piano.
  static const double corroborationBonus = 0.25;
  static const int corroborationMaxSteps = 3;

  /// Dopo quanti giorni senza prove inizia il decadimento.
  static const int decayStartsAfterDays = 28;

  /// Punti persi ogni due settimane di inattivita' oltre la soglia.
  static const double decayPointsPerFortnight = 0.35;

  /// Massimo decadimento applicabile: oltre, la stima va rifatta da capo con
  /// una prova nuova, non estrapolata all'infinito.
  static const double maxDecayPoints = 6.0;

  // ------------------------------------------------------------- ripetute
  /// Lavoro minimo perche' una serie di ripetute dica qualcosa.
  static const double minRepWorkMeters = 1800;

  /// Sotto questa distanza, e sotto questa durata, una singola ripetuta non
  /// entra nel conto.
  ///
  /// Non e' pignoleria: le ripetute brevi si corrono a un ritmo piu' veloce
  /// di quello da 3000 (sono lavoro di velocita', non di potenza aerobica).
  /// Riportare un 10x400 al passo dei 3000 gonfierebbe l'indice di sei punti.
  /// Due minuti e' il limite sotto cui Daniels stesso non parla piu' di
  /// ripetute aerobiche.
  static const double minRepMeters = 600;
  static const int minRepSeconds = 120;

  /// Oltre questa durata una ripetuta non e' piu' lavoro "da 3000".
  ///
  /// Daniels e' esplicito: le ripetute aerobiche non passano i cinque
  /// minuti, perche' oltre non si tiene il ritmo di gara sui 3000. Un
  /// 2x15 minuti non e' una seduta di ripetute, e' una seduta di soglia - e
  /// va convertita in modo completamente diverso, vedi [_sampleFromReps].
  ///
  /// Senza questo limite il motore leggeva un 2x15 a ritmo soglia come se
  /// fosse ritmo 3000 e ne ricavava indice 41 invece di 45: cioe' una seduta
  /// fatta bene ABBASSAVA la stima.
  static const int maxIntervalSeconds = 360;

  /// Lavoro minimo perche' una seduta di soglia dica qualcosa.
  static const int minThresholdSeconds = 1200;

  /// Quanto possono essere diverse fra loro, in passo. Oltre questo scarto
  /// non e' una serie tenuta a un ritmo solo, e' un progressivo o una serie
  /// finita male: la media non significherebbe niente.
  static const double maxRepSpread = 0.12;

  /// La distanza a cui si riporta la serie. Vedi [_sampleFromReps].
  static const double repEquivalentMeters = 3000;

  /// Distanze su cui si cerca il tratto migliore dentro ogni corsa.
  static const List<double> segmentDistances = <double>[
    1500,
    3000,
    5000,
    10000,
    21097.5,
  ];

  // ------------------------------------------------------------------ pesi
  /// Peso legato all'eta' della prestazione.
  double ageWeight(int days) {
    if (days < 0) return 1.0;
    if (days > maxAgeDays) return 0.0;
    return math.pow(0.5, days / halfLifeDays).toDouble();
  }

  /// Peso legato alla distanza.
  double distanceWeight(double meters) {
    if (meters < minUsableMeters) return 0.0;
    if (meters >= fullWeightMeters) return 1.0;
    // Fra 1500 e 3000 si sale in modo lineare: la fiducia cresce con la
    // distanza invece di scattare da zero a uno.
    return 0.4 +
        0.6 * ((meters - minUsableMeters) / (fullWeightMeters - minUsableMeters));
  }

  /// Peso complessivo di una prestazione, da 0 a 1.
  double weightOf(PerformanceSample sample, {DateTime? now}) {
    final DateTime reference = now ?? DateTime.now();
    final int days = reference.difference(sample.date).inDays;
    final double w = sample.source.reliability *
        effortOf(sample) *
        ageWeight(days) *
        distanceWeight(sample.meters);
    return w.clamp(0.0, 1.0);
  }

  // -------------------------------------------------------------- estrazione
  /// Ricava le prestazioni utilizzabili dallo storico delle attivita'.
  ///
  /// Per ogni corsa si cerca il tratto piu' veloce su ciascuna distanza
  /// standard che la corsa contiene. Non sono gare, ma sono la migliore
  /// evidenza disponibile a chi non ne fa.
  ///
  /// Con [heart] (basta il massimo) ogni tratto si porta dietro il suo
  /// battito medio, e il peso dice se era uno sforzo vero.
  List<PerformanceSample> samplesFromActivities(
    List<RunningActivity> activities, {
    DateTime? now,
    RecordsService records = const RecordsService(),
    HeartModel? heart,
  }) {
    final DateTime reference = now ?? DateTime.now();
    final List<PerformanceSample> out = <PerformanceSample>[];

    for (final RunningActivity activity in activities) {
      if (reference.difference(activity.startTime).inDays > maxAgeDays) {
        continue;
      }

      // IL TAPIS ROULANT NON ENTRA QUI DENTRO, E NON PER CASO.
      //
      // Senza tracciato verrebbe gia' scartato dalla riga sotto, ma lasciarlo
      // all'effetto collaterale sarebbe fragile: basterebbe che un domani una
      // corsa a mano portasse con se' due punti qualsiasi - un'importazione,
      // una prova - e la distanza dichiarata dal nastro finirebbe a decidere i
      // passi di allenamento.
      //
      // La ragione per cui resta fuori e' scritta per esteso in
      // [ActivityTypeLabel.isManual]: in breve, i nastri sbagliano del cinque
      // o dieci per cento e da qui non c'e' modo di accorgersene. I chilometri
      // contano lo stesso - volume, carico, scarpe - ma la velocita' no.
      if (activity.distanzaDalNastro) continue;

      if (activity.route.length < 2) continue;

      // Se l'atleta ha dichiarato che era una gara o un test, quella parola
      // vale piu' di qualunque euristica: la stessa prestazione passa da 0,45
      // a 1,00. Prima non c'era modo di dirlo, e una gara corsa con l'app
      // contava meno della stessa gara digitata a mano nel profilo.
      final EffortKind? declared = activity.declared;
      EstimateSource source;
      if (declared == EffortKind.race) {
        source = EstimateSource.race;
      } else if (declared == EffortKind.timeTrial) {
        source = EstimateSource.timeTrial;
      } else if (activity.isStructuredWorkout) {
        // Un allenamento avviato ma non fatto ("il lavoro non l'ho fatto")
        // qui non entra: e' una corsa libera, e conta come tale.
        source = EstimateSource.workout;
      } else {
        source = EstimateSource.runSegment;
      }

      // NIENTE TRATTI MIGLIORI DENTRO UN ALLENAMENTO STRUTTURATO.
      //
      // Il tratto piu' veloce su una distanza ha senso in una corsa continua:
      // li' tre chilometri di fila sono tre chilometri corsi davvero. In una
      // seduta a fasi no. Il caso vero: una soglia 2 x 2 km, e l'app ne ha
      // ricavato "3 km in 14:05" - una ripetuta da due chilometri piu' un
      // chilometro di recupero, letti come se fossero stati corsi tutti a
      // tutta. Indice 39,8 contro un 46,5 vero, con peso 45%.
      //
      // Le fasi di lavoro di una seduta hanno gia' la loro strada, che sa
      // cosa sono: [_sampleFromReps] le converte per quello che erano
      // (ripetute -> ritmo 3000, frazioni lunghe -> soglia). Il tratto
      // migliore resta solo se l'atleta ha dichiarato gara o test: allora
      // si stava spremendo, e un test dei 3000 costruito come seduta
      // (riscaldamento, 3 km, defaticamento) deve contare.
      final bool sedutaAFasi =
          activity.isStructuredWorkout && declared == null;

      final bool colBattito =
          heart != null && activity.heartRateSamples.isNotEmpty;

      for (final double meters in segmentDistances) {
        if (sedutaAFasi) break;
        if (activity.distanceMeters < meters) continue;
        final FastestSegment? tratto =
            records.fastestSegment(activity.route, meters);
        final int? seconds = tratto?.seconds;
        if (tratto == null || seconds == null || seconds <= 0) continue;

        double? frazione;
        if (colBattito) {
          final int? medio = HeartRateStats.average(
            activity.heartRateSamples,
            fromSeconds: tratto.startSeconds,
            toSeconds: tratto.endSeconds,
          );
          if (medio != null) frazione = medio / heart!.max;
        }

        out.add(PerformanceSample(
          meters: meters,
          seconds: seconds,
          date: activity.startTime,
          source: source,
          rpe: activity.rpe,
          activityId: activity.id,
          label: _distanceLabel(meters),
          heartFraction: frazione,
        ));
      }

      final PerformanceSample? reps =
          _sampleFromReps(activity, heartMax: heart?.max);
      if (reps != null) out.add(reps);

      // In una gara conta la gara intera, non il tratto migliore: se la
      // distanza non e' una di quelle standard (una 12 km, una 15 km) senza
      // questo pezzo andrebbe persa.
      if (declared != null &&
          activity.distanceMeters >= minUsableMeters &&
          activity.durationSeconds > 0) {
        out.add(PerformanceSample(
          meters: activity.distanceMeters,
          seconds: activity.durationSeconds,
          date: activity.startTime,
          source: source,
          rpe: activity.rpe,
          activityId: activity.id,
          label: '${_distanceLabel(activity.distanceMeters)} '
              '(${declared.label.toLowerCase()})',
        ));
      }
    }

    return out;
  }

  /// Una serie di ripetute vale come prestazione sui 3000 metri.
  ///
  /// PERCHE' SERVIVA
  /// ---------------
  /// L'indice cerca tratti CONTINUI da 1500 metri in su. In una seduta di
  /// ripetute ogni tratto abbastanza lungo si porta dentro i recuperi, quindi
  /// il passo esce lento e viene buttato via; e una singola ripetuta da 1000
  /// metri sta sotto il minimo. Risultato: un 6x1000 a 4:18 - che e' una
  /// prova seria - non contava niente. I parziali venivano salvati, mostrati
  /// in tabella, e poi ignorati.
  ///
  /// COME SI CONVERTE, SENZA INVENTARE FISIOLOGIA
  /// -------------------------------------------
  /// Non si puo' prendere una ripetuta da 1000 in 4:18 e trattarla come una
  /// gara sui 1000: con il recupero in mezzo si va piu' forte di quanto si
  /// andrebbe di fila, e l'indice uscirebbe gonfiato.
  ///
  /// Si usa invece una **definizione**, non una costante inventata: il ritmo
  /// ripetute e', per definizione, il ritmo di gara sui 3000 metri. Quindi
  /// una serie tenuta a un ritmo costante, per almeno 1800 metri di lavoro
  /// vero, dice che quel passo e' il passo da 3000 dell'atleta. La serie
  /// viene riportata li': 3000 metri a quel ritmo.
  ///
  /// E' volutamente prudente. Chi corre le ripetute a ritmo 5 km invece che a
  /// ritmo 3 km viene sottostimato un po' - il che e' l'errore giusto da
  /// fare, perche' l'altro manda ad allenarsi troppo forte.
  ///
  /// Pesa come seduta di allenamento (0,65): piu' di un tratto dentro una
  /// corsa normale, meno di una gara. In allenamento quasi nessuno arriva
  /// fino in fondo come in gara.
  PerformanceSample? _sampleFromReps(
    RunningActivity activity, {
    int? heartMax,
  }) {
    // Il lavoro non e' stato fatto: i tratti marcati "ripetuta" sono stati
    // corsi piano, e leggerli come ripetute farebbe scendere l'indice per
    // una seduta che non c'e' stata.
    if (activity.workoutSkipped) return null;
    final String repKind = StepType.interval.storageKey;

    double meters = 0;
    int seconds = 0;
    int count = 0;
    double fastest = double.infinity;
    double slowest = 0;
    int shortest = 1 << 30;
    int longest = 0;
    // Il battito medio delle ripetute, pesato per durata, se i giri ce
    // l'hanno.
    double battitoPesato = 0;
    int secondiBattito = 0;

    for (final Lap lap in activity.laps) {
      if (lap.stepKind != repKind) continue;
      if (lap.distanceMeters < minRepMeters) continue;
      if (lap.durationSeconds < minRepSeconds) continue;
      final double? pace = lap.paceSecondsPerKm;
      if (pace == null || pace <= 0) continue;

      meters += lap.distanceMeters;
      seconds += lap.durationSeconds;
      count += 1;
      if (pace < fastest) fastest = pace;
      if (pace > slowest) slowest = pace;
      if (lap.durationSeconds < shortest) shortest = lap.durationSeconds;
      if (lap.durationSeconds > longest) longest = lap.durationSeconds;
      final int? fc = lap.heartRateAverage;
      if (fc != null) {
        battitoPesato += fc * lap.durationSeconds;
        secondiBattito += lap.durationSeconds;
      }
    }
    final double? frazione =
        (heartMax != null && heartMax > 0 && secondiBattito > 0)
            ? battitoPesato / secondiBattito / heartMax
            : null;

    if (count < 1 || seconds <= 0) return null;
    if (fastest <= 0 || !fastest.isFinite) return null;
    // Ritmi troppo diversi fra loro: e' un progressivo, la media non
    // significa niente.
    if ((slowest - fastest) / fastest > maxRepSpread) return null;

    final double pace = seconds / (meters / 1000.0);

    // ------------------------------------------------ frazioni lunghe: soglia
    // Il ritmo soglia e', per definizione, il ritmo che si terrebbe per un'ora
    // esatta. Quindi da mezz'ora di lavoro a quel ritmo si ricava direttamente
    // la distanza che l'atleta coprirebbe in un'ora: e' la definizione, non
    // una conversione.
    if (shortest >= maxIntervalSeconds) {
      if (seconds < minThresholdSeconds) return null;
      final double hourMeters = 3600.0 / (pace / 1000.0);
      if (hourMeters < minUsableMeters) return null;
      return PerformanceSample(
        meters: hourMeters,
        seconds: 3600,
        date: activity.startTime,
        source: EstimateSource.workout,
        rpe: activity.rpe,
        activityId: activity.id,
        label: tr('{seconds} minuti di soglia', <String, Object?>{'seconds': (seconds / 60).round()}),
        heartFraction: frazione,
      );
    }

    // ------------------------------------------- ripetute vere: ritmo 3000
    // Una ripetuta sola e' un episodio, non una serie.
    if (count < 2 || meters < minRepWorkMeters) return null;
    if (longest > maxIntervalSeconds) return null;
    return PerformanceSample(
      meters: repEquivalentMeters,
      seconds: (repEquivalentMeters / 1000.0 * pace).round(),
      date: activity.startTime,
      source: EstimateSource.workout,
      rpe: activity.rpe,
      activityId: activity.id,
      label: tr('{count} ripetute ({meters} km di lavoro)', <String, Object?>{'count': count, 'meters': (meters / 1000).toStringAsFixed(1)}),
      // Nelle ripetute brevi il battito arriva in ritardo: la media di una
      // ripetuta da 400 corsa a fondo sta qualche punto sotto quella di un
      // tratto continuo. Quattro punti di correzione, per non punire chi le
      // ha fatte bene.
      heartFraction: frazione == null ? null : frazione + 0.04,
    );
  }

  /// Prestazioni ricavate dai personal best dichiarati nel profilo.
  List<PerformanceSample> samplesFromProfile(AthleteProfile profile) {
    final List<PerformanceSample> out = <PerformanceSample>[];
    for (final PersonalBest best in profile.personalBests) {
      if (best.meters < minUsableMeters || best.seconds <= 0) continue;
      out.add(PerformanceSample(
        meters: best.meters,
        seconds: best.seconds,
        // Un personal best senza data viene trattato come vecchio di un anno:
        // cosi' pesa poco invece di fingere di essere di ieri.
        date: best.date ?? DateTime.now().subtract(const Duration(days: 365)),
        source: best.source,
        label: tr('{distanceLabel} (personale)', <String, Object?>{'distanceLabel': _distanceLabel(best.meters)}),
      ));
    }
    return out;
  }

  // ---------------------------------------------------------------- stima
  /// Calcola l'indice di forma.
  RunIndexResult estimate(
    List<PerformanceSample> rawSamples, {
    DateTime? now,
  }) {
    final DateTime reference = now ?? DateTime.now();

    // 1. Converte ogni prestazione nel suo indice e le pesa.
    final List<WeightedSample> weighted = <WeightedSample>[];
    for (final PerformanceSample sample in rawSamples) {
      final double? raw =
          fitness.vdotFromPerformance(sample.meters, sample.seconds);
      if (raw == null) continue;
      final double w = weightOf(sample, now: reference);
      if (w <= 0.01) continue;
      weighted.add(WeightedSample(
        sample: sample,
        rawIndex: raw,
        weight: w,
        ageDays: reference.difference(sample.date).inDays,
      ));
    }

    // Una corsa e' una prova sola, non cinque. Dentro la stessa attivita' i
    // tratti da 1,5 / 3 / 5 / 10 km sono lo stesso sforzo guardato con lenti
    // diverse: tenerli tutti farebbe scattare la conferma ripetuta dentro una
    // singola uscita, che e' esattamente il contrario di quello che la
    // conferma deve significare.
    final List<WeightedSample> collapsed = _onePerActivity(weighted);

    if (weighted.isEmpty) {
      return RunIndexResult(
        index: null,
        samples: const <WeightedSample>[],
        speedIndex: null,
        enduranceIndex: null,
        profileBias: null,
        lastEvidence: null,
        decayPoints: 0,
        explanation: tr('Non ci sono ancora prestazioni utilizzabili. Serve un tratto tirato di '
                         'almeno 1,5 km con il GPS acceso, oppure un personale inserito a mano nel '
                         'profilo.'),
      );
    }

    // 2. Filtro sequenziale, dalla prestazione piu' vecchia alla piu' recente.
    final List<WeightedSample> byDate = List<WeightedSample>.from(collapsed)
      ..sort((WeightedSample a, WeightedSample b) =>
          a.sample.date.compareTo(b.sample.date));

    // DA QUALE PRESTAZIONE PARTE IL FILTRO.
    //
    // Dalla piu' vecchia che sia una MISURA, non dalla piu' vecchia e basta.
    // Il punto di partenza non viene pesato - e' la stima, non una spinta
    // sulla stima - e lasciarlo decidere a una corsa di scarico produceva
    // questo, su numeri veri:
    //
    //   un 10 km in gara in 44:00, cioe' indice 46,5, corso ieri
    //   + un'uscita tranquilla di 5 km in 32:00 due giorni prima
    //   = indice 38,5
    //
    // Il meccanismo: il filtro partiva da quell'uscita (indice 28,5, peso
    // 0,04 su 1, cioe' quasi niente) e da li' il tetto di una gara - dieci
    // punti - non bastava a tornare su. Peggio ancora con una prova vecchia:
    // una lenta di quaranta giorni prima teneva un 5 km tirato di ieri a
    // 29,7 invece di 49,7.
    //
    // Le corse lente restano nel conto e spostano la stima col loro peso,
    // che e' piccolo di proposito. Ma non la DEFINISCONO: non si dimostra di
    // essere lenti correndo piano, ed e' la stessa regola che vale piu'
    // sotto per il disaccordo.
    int seed = 0;
    for (int i = 0; i < byDate.length; i++) {
      final WeightedSample s = byDate[i];
      if (effortOf(s.sample) >= measurementEffort) {
        seed = i;
        break;
      }
    }

    double current = byDate[seed].rawIndex;
    int streak = 0;
    for (int i = 0; i < byDate.length; i++) {
      if (i == seed) continue;
      final WeightedSample s = byDate[i];
      final EstimateSource source = s.sample.source;
      final bool improving = s.rawIndex > current;
      streak = improving ? streak + 1 : 0;

      double gain =
          improving ? upGainFor(source) : downGainFor(source);
      if (improving && streak > 1) {
        gain *= 1 +
            corroborationBonus *
                math.min(streak - 1, corroborationMaxSteps);
      }

      // Quanto puo' spostare, al massimo, questa singola prestazione. Stretto
      // per un tratto dentro una corsa, largo per una gara: vedi maxUpStepFor.
      final double delta = (s.rawIndex - current) * s.weight * gain;
      final double capped = improving
          ? math.min(delta, maxUpStepFor(source))
          : math.max(delta, -maxDownStepFor(source));
      current += capped;
    }

    // 3. Decadimento per inattivita'.
    final DateTime lastEvidence = byDate.last.sample.date;
    final int idleDays = reference.difference(lastEvidence).inDays;
    double decay = 0;
    if (idleDays > decayStartsAfterDays) {
      decay = (idleDays - decayStartsAfterDays) / 14.0 * decayPointsPerFortnight;
      decay = math.min(decay, maxDecayPoints);
      current -= decay;
    }
    if (current < 20) current = 20;

    // 4. Confidenza.
    final double confidence =
        _confidence(byDate, current, idleDays: idleDays);

    // 5. Spettro velocista - fondista.
    final double? speed = _weightedMean(byDate
        .where((WeightedSample s) => s.sample.meters < 5000)
        .toList());
    final double? endurance = _weightedMean(byDate
        .where((WeightedSample s) => s.sample.meters >= 10000)
        .toList());

    Estimate<double>? bias;
    if (speed != null && endurance != null) {
      // La confidenza dello spettro e' sempre piu' bassa di quella
      // dell'indice: serve piu' evidenza per dire "sei un fondista" che per
      // dire "vai a questo ritmo".
      bias = Estimate<double>(
        value: endurance - speed,
        confidence: (confidence * 0.6).clamp(0.05, 0.75),
        source: EstimateSource.derived,
        updatedAt: reference,
        note: _biasNote(endurance - speed),
      );
    }

    final List<WeightedSample> byWeight = List<WeightedSample>.from(collapsed)
      ..sort((WeightedSample a, WeightedSample b) =>
          b.weight.compareTo(a.weight));

    return RunIndexResult(
      index: Estimate<double>(
        value: double.parse(current.toStringAsFixed(2)),
        confidence: confidence,
        source: byWeight.first.sample.source,
        updatedAt: reference,
      ),
      samples: byWeight,
      speedIndex: speed,
      enduranceIndex: endurance,
      profileBias: bias,
      lastEvidence: lastEvidence,
      decayPoints: decay,
      explanation: _explain(
        best: byWeight.first,
        count: collapsed.length,
        confidence: confidence,
        decay: decay,
        idleDays: idleDays,
      ),
    );
  }

  /// Tiene una sola prestazione per attivita'.
  ///
  /// Quale? Fra i tratti abbastanza lunghi da contare pieno (dai 3 km) si
  /// tiene quello che esprime l'indice piu' alto: e' lo sforzo che meglio
  /// rappresenta cosa l'atleta sapeva fare quel giorno. Se la corsa era troppo
  /// corta per avere tratti pieni, si ripiega su quello di peso maggiore.
  ///
  /// Le prestazioni senza attivita' (i personali dichiarati a mano) restano
  /// tutte: sono prove distinte, non lo stesso sforzo.
  List<WeightedSample> _onePerActivity(List<WeightedSample> samples) {
    final Map<String, WeightedSample> best = <String, WeightedSample>{};
    final List<WeightedSample> standalone = <WeightedSample>[];

    for (final WeightedSample s in samples) {
      final String? key = s.sample.activityId;
      if (key == null) {
        standalone.add(s);
        continue;
      }

      final WeightedSample? current = best[key];
      if (current == null) {
        best[key] = s;
        continue;
      }

      final bool sFull = s.sample.meters >= fullWeightMeters;
      final bool currentFull = current.sample.meters >= fullWeightMeters;

      if (sFull && !currentFull) {
        best[key] = s;
      } else if (sFull == currentFull) {
        if (s.rawIndex > current.rawIndex) best[key] = s;
      }
    }

    return <WeightedSample>[...best.values, ...standalone];
  }

  // ------------------------------------------------------------- confidenza
  /// La confidenza nasce da tre cose: quanta evidenza c'e', quanto e'
  /// recente, e quanto le prestazioni sono d'accordo fra loro.
  double _confidence(
    List<WeightedSample> samples,
    double current, {
    required int idleDays,
  }) {
    double mass = 0;
    for (final WeightedSample s in samples) {
      mass += s.weight;
    }

    // Quanta evidenza: una sola prova pesante arriva a ~0,55, tre a ~0,90.
    // Non arriva mai a 1: non si e' mai certi.
    final double coverage = 1 - math.exp(-mass / 1.2);

    // Quanto e' recente: si dimezza ogni due mesi.
    final double recency = math.pow(0.5, idleDays / 60.0).toDouble();

    // Quanto sono d'accordo fra loro.
    //
    // DUE COSE CHE QUI ERANO SBAGLIATE.
    //
    // 1. CHI ENTRA NEL CONTO. Il criterio era "piu' veloce della stima,
    //    oppure affidabile" - e la seconda meta' era troppo stretta: teneva
    //    dentro solo gare e personali dichiarati, quindi una prova TIRATA
    //    andata male, che e' un disaccordo vero, veniva buttata via.
    //
    //    La prima meta' invece era giusta, ed e' stato un errore toglierla.
    //    Una prestazione dice sempre "almeno tanto vali": piu' veloce della
    //    stima e' informazione in ogni caso, perche' piu' forte di cosi' non
    //    ci si va per sbaglio. Piu' LENTA della stima, invece, dice qualcosa
    //    solo se uno ci stava provando. Un tratto da 5 km in 28:00 dentro
    //    un'uscita tranquilla non contraddice una 10 km in 45:00: non e' che
    //    non poteva andare piu' forte, e' che non ci stava provando.
    //
    //    Sostituendo tutto con "fatica >= 0,6" quel tratto diventava un
    //    disaccordo, e dichiarare una gara ABBASSAVA la fiducia invece di
    //    alzarla. Adesso: piu' veloce della stima, oppure uno sforzo vero -
    //    vedi [maximalEffort].
    //
    // 2. ATTORNO A COSA SI MISURA LO SCARTO. Attorno a `current`, che e' la
    //    stima prudente, cioe' di proposito piu' bassa della prova migliore.
    //    Quella distanza e' la prudenza del motore, non un disaccordo fra
    //    prestazioni, e veniva contata come se lo fosse: una gara di ieri
    //    piu' una corsa qualunque in archivio facevano scendere la fiducia
    //    da 0,57 a 0,14. Lo scarto va misurato attorno al centro delle
    //    prove, che e' l'unico modo di rispondere alla domanda "queste
    //    misure dicono la stessa cosa?".
    final List<WeightedSample> measures = samples
        .where((WeightedSample s) =>
            s.rawIndex > current ||
            effortOf(s.sample) >= maximalEffort)
        .toList();

    double weightSum = 0;
    double centreSum = 0;
    for (final WeightedSample s in measures) {
      centreSum += s.rawIndex * s.weight;
      weightSum += s.weight;
    }

    double stdev = 0;
    if (weightSum > 0) {
      final double centre = centreSum / weightSum;
      double variance = 0;
      for (final WeightedSample s in measures) {
        variance += s.weight * math.pow(s.rawIndex - centre, 2).toDouble();
      }
      stdev = math.sqrt(variance / weightSum);
    }
    final double agreement = 1 / (1 + stdev / 2.5);

    final double value =
        coverage * (0.40 + 0.60 * recency) * agreement;
    return value.clamp(0.05, 0.92);
  }

  double? _weightedMean(List<WeightedSample> samples) {
    if (samples.isEmpty) return null;
    double sum = 0;
    double weights = 0;
    for (final WeightedSample s in samples) {
      sum += s.rawIndex * s.weight;
      weights += s.weight;
    }
    if (weights <= 0) return null;
    return sum / weights;
  }

  String _biasNote(double bias) {
    if (bias > 1.5) {
      return tr('Tieni meglio sulle distanze lunghe che sulle brevi.');
    }
    if (bias < -1.5) {
      return tr('Vai più forte sulle distanze brevi che sulle lunghe.');
    }
    return tr('Sei equilibrato fra brevi e lunghe.');
  }

  String _explain({
    required WeightedSample best,
    required int count,
    required double confidence,
    required double decay,
    required int idleDays,
  }) {
    final StringBuffer buffer = StringBuffer();
    buffer.write(tr('Calcolato su {count} ', <String, Object?>{'count': count}));
    buffer.write(count == 1 ? tr('prestazione') : tr('prestazioni'));
    buffer.write(tr('. La più significativa è '));
    buffer.write(best.sample.label ?? _distanceLabel(best.sample.meters));
    if (best.ageDays <= 1) {
      buffer.write(tr(' di oggi'));
    } else if (best.ageDays < 14) {
      buffer.write(tr(' di {ageDays} giorni fa', <String, Object?>{'ageDays': best.ageDays}));
    } else {
      buffer.write(tr(' di {best} settimane fa', <String, Object?>{'best': (best.ageDays / 7).round()}));
    }
    buffer.write('. ');

    if (decay > 0.05) {
      buffer.write(tr("Tolti {decay} punti perché sono passati {idleDays} giorni dall'ultima "
                       'prova. ', <String, Object?>{'decay': decay.toStringAsFixed(1), 'idleDays': idleDays}));
    }

    if (confidence < Estimate.low) {
      buffer.write(tr('Fiducia bassa: i ritmi sono volutamente larghi finché non ci sono più '
                       'dati.'));
    } else if (confidence < Estimate.good) {
      buffer.write(tr('Fiducia media.'));
    } else {
      buffer.write(tr('Fiducia buona.'));
    }
    return buffer.toString();
  }

  static String _distanceLabel(double meters) {
    if (meters >= 42000) return tr('maratona');
    if (meters >= 21000) return tr('mezza maratona');
    if (meters >= 1000) {
      final double km = meters / 1000.0;
      final String text =
          km == km.roundToDouble() ? km.round().toString() : km.toStringAsFixed(1);
      return '$text km';
    }
    return '${meters.round()} m';
  }
}
