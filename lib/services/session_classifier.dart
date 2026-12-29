import '../models/health_data.dart';
import '../models/running_activity.dart';
import 'heart_model.dart';
import 'heart_rate.dart';
import 'pace_zone_engine.dart';
import 'route_windows.dart';
import '../l10n/lingua.dart';

/// Quanto e' stata dura una seduta, guardando cosa e' stato corso davvero.
enum SessionIntensity { recovery, easy, steady, moderate, hard }

extension SessionIntensityInfo on SessionIntensity {
  String get label {
    switch (this) {
      case SessionIntensity.recovery:
        return tr('Rigenerante');
      case SessionIntensity.easy:
        return tr('Facile');
      case SessionIntensity.steady:
        return tr('Scorrevole');
      case SessionIntensity.moderate:
        return tr('Impegnativa');
      case SessionIntensity.hard:
        return tr('Dura');
    }
  }

  /// `true` se la seduta va contata come qualita' nel calcolo del carico e
  /// nella decisione del giorno dopo.
  bool get countsAsQuality =>
      this == SessionIntensity.moderate || this == SessionIntensity.hard;

  /// Ordine crescente di durezza, per confrontare previsto ed effettivo.
  int get rank => SessionIntensity.values.indexOf(this);
}

/// Il risultato dell'analisi.
class SessionAnalysis {
  const SessionAnalysis({
    required this.intensity,
    required this.qualityMinutes,
    required this.hardMinutes,
    required this.timeInZone,
    required this.totalMinutes,
    required this.averagePaceSecPerKm,
    required this.explanation,
  });

  final SessionIntensity intensity;

  /// Minuti corsi a passo di soglia o piu' veloce, in tratti continui.
  final double qualityMinutes;

  /// Minuti corsi a passo di maratona o piu' veloce, in tratti continui.
  final double hardMinutes;

  /// Minuti passati in ciascuna zona.
  final Map<TrainingZone, double> timeInZone;

  final double totalMinutes;
  final double? averagePaceSecPerKm;

  /// Perche' e' stata classificata cosi'.
  final String explanation;

  double fractionIn(TrainingZone zone) {
    if (totalMinutes <= 0) return 0;
    return (timeInZone[zone] ?? 0) / totalMinutes;
  }

  /// Quota di tempo passata a passo di medio o piu' veloce.
  double get hardFraction {
    if (totalMinutes <= 0) return 0;
    return hardMinutes / totalMinutes;
  }
}

/// Riconosce cosa e' stata **davvero** una seduta.
///
/// PERCHE' NON BASTA IL NOME
/// -------------------------
/// Il programma dice "8 km facili". L'atleta li corre venticinque secondi al
/// chilometro piu' veloce del dovuto perche' si sentiva bene, o perche' aveva
/// fretta. Sulla carta e' stata una corsa facile; nelle gambe e' stata una
/// seduta scorrevole, e programmare ripetute il giorno dopo significa
/// programmarle su un corpo che non ha recuperato.
///
/// Questo modulo guarda i passi realmente corsi e riclassifica la seduta.
///
/// COME MISURA
/// -----------
/// Il tracciato viene diviso in finestre di venti secondi e per ognuna si
/// calcola il passo. Venti secondi sono abbastanza da smorzare il rumore del
/// GPS e abbastanza pochi da non spalmare una ripetuta dentro il recupero.
/// Ogni finestra viene assegnata a una zona, e alla fine si guarda quanto
/// tempo e' stato passato dove.
///
/// Senza tracciato si ripiega sul passo medio: meno preciso, ma meglio di
/// niente e dichiarato come tale nella spiegazione.
///
/// PERCHE' LE FINESTRE NON BASTANO DA SOLE
/// ---------------------------------------
/// Una finestra di venti secondi copre circa cento metri. Fra il passo del
/// lento (5:00 al km) e il passo di soglia (4:34) ci sono sei metri di
/// differenza su una finestra: meno dell'errore del GPS. Quindi su una corsa
/// tranquilla e regolare qualche finestra cade per caso nella zona della
/// soglia, e sommandole veniva fuori "7 minuti a soglia o piu' veloce:
/// seduta impegnativa" per un lento fatto a 5:20.
///
/// La correzione: il tempo di qualita' si conta solo a **blocchi continui di
/// almeno un minuto**. Il rumore del GPS e' sparso - una finestra qui, una
/// la', mai tre di fila - mentre il lavoro vero e' continuo: un mille a 4:18
/// sono tredici finestre attaccate. Le finestre restano di venti secondi,
/// perche' servono per vedere le ripetute; cambia solo come si sommano.
class SessionClassifier {
  const SessionClassifier();

  /// Durata delle finestre di analisi, in secondi.
  static const int windowSeconds = 20;

  /// Quanto deve durare un tratto continuo perche' conti come qualita'.
  ///
  /// Un minuto e' il compromesso: sotto c'e' solo rumore, e non esiste
  /// ripetuta utile piu' corta di un minuto (400 metri a ritmo 1500 sono
  /// circa settanta secondi).
  static const int minQualityBlockSeconds = 60;

  /// Minuti di soglia o piu' veloce oltre i quali la seduta e' dura.
  /// VALORI EMPIRICI, TARABILI.
  static const double hardQualityMinutes = 8;
  static const double moderateQualityMinutes = 3;

  /// Quota di tempo a ritmo medio o piu' veloce che rende impegnativa una
  /// seduta anche senza tratti di soglia.
  static const double moderateHardFraction = 0.40;
  static const double steadyFraction = 0.25;

  /// Con [heart] e una corsa col battito, la seduta e' la piu' dura fra
  /// quella letta dal passo e quella letta dal battito (vedi
  /// [_classifyByHeart]).
  SessionAnalysis analyse(
    RunningActivity activity,
    TrainingZones zones, {
    HeartModel? heart,
  }) {
    final double totalMinutes = activity.durationSeconds / 60.0;
    final double? averagePace = activity.averagePaceSecondsPerKm;

    final Map<TrainingZone, double> timeInZone = <TrainingZone, double>{};
    List<_Window> windows = const <_Window>[];
    bool fromRoute = false;

    if (activity.route.length >= 3) {
      final List<_Window> measured = _windowsFromRoute(activity, zones);
      final Map<TrainingZone, double> perZone = _timeInZone(measured);
      if (perZone.isNotEmpty) {
        windows = measured;
        timeInZone.addAll(perZone);
        fromRoute = true;
      }
    }

    if (!fromRoute) {
      // Ripiego: tutta la seduta nella zona del passo medio.
      if (averagePace == null || totalMinutes <= 0) {
        return SessionAnalysis(
          intensity: SessionIntensity.easy,
          qualityMinutes: 0,
          hardMinutes: 0,
          timeInZone: const <TrainingZone, double>{},
          totalMinutes: totalMinutes,
          averagePaceSecPerKm: averagePace,
          explanation: tr("Dati insufficienti per capire l'intensità: la seduta viene contata come "
                           'facile.'),
        );
      }
      timeInZone[zones.zoneFor(averagePace)] = totalMinutes;
    }

    // Minuti di lavoro, contati a blocchi continui.
    //
    // Senza tracciato non ci sono blocchi da guardare: c'e' un solo passo,
    // quello medio, e se e' passo di soglia allora l'intera seduta e' un
    // blocco continuo.
    final double qualityMinutes = fromRoute
        ? _minutiInBlocchi(windows, _isThresholdOrFaster)
        : _minutiPerZona(timeInZone, _isThresholdOrFaster);
    final double hardMinutes = fromRoute
        ? _minutiInBlocchi(windows, (TrainingZone z) => z.isQuality)
        : _minutiPerZona(timeInZone, (TrainingZone z) => z.isQuality);

    double measuredTotal = 0;
    for (final double minutes in timeInZone.values) {
      measuredTotal += minutes;
    }

    final SessionAnalysis draft = SessionAnalysis(
      intensity: SessionIntensity.easy,
      qualityMinutes: qualityMinutes,
      hardMinutes: hardMinutes,
      timeInZone: timeInZone,
      totalMinutes: measuredTotal > 0 ? measuredTotal : totalMinutes,
      averagePaceSecPerKm: averagePace,
      explanation: '',
    );

    final SessionIntensity dalPasso = _classify(draft);
    SessionIntensity intensity = dalPasso;
    String? notaBattito;

    // QUANDO IL BATTITO PUO' CAMBIARE IL GIUDIZIO
    //
    // Il battito vede quello che il passo non vede (caldo, salite,
    // stanchezza), ma si legge contro una soglia cardiaca che e' una stima.
    // Un lento a 5:44 con 128 battiti, fatica percepita 3, "parlo e canto",
    // era finito "impegnativo" perche' la soglia imparata era troppo bassa.
    // Da allora il battito alza il giudizio solo se:
    //  - la soglia e' affidabile (massimo scritto da te, o almeno un'ora di
    //    corsa regolare a ritmi diversi con la fascia);
    //  - chi ha corso non ha detto "facile": con la fatica percepita fino a
    //    4 e il passo da lento, conta quello che hai sentito tu;
    //  - e di un livello solo: un lento non diventa "duro" per il cuore,
    //    a meno che la fatica segnata (7 o piu') lo confermi.
    // Negli altri casi resta una nota, che fa vedere il dato senza
    // cambiare il conto della settimana.
    if (heart != null && activity.heartRateSamples.isNotEmpty) {
      final _DalBattito? b =
          _classifyByHeart(activity.heartRateSamples, heart.threshold);
      if (b != null && b.intensity.rank > dalPasso.rank) {
        final int? rpe = activity.rpe;
        final bool sentitaFacile = rpe != null &&
            rpe <= 4 &&
            dalPasso.rank <= SessionIntensity.easy.rank;
        if (heart.thresholdReliable && !sentitaFacile) {
          // Di un livello solo, a meno che la fatica segnata (7 o piu')
          // confermi che e' stata davvero dura: il lento al caldo esiste.
          final bool confermata = rpe != null && rpe >= 7;
          final SessionIntensity unoSopra =
              SessionIntensity.values[dalPasso.rank + 1];
          intensity = confermata || b.intensity.rank <= unoSopra.rank
              ? b.intensity
              : unoSopra;
          notaBattito = b.minutiSoglia >= 1
              ? tr(' Col battito: {b} minuti alla soglia cardiaca o sopra, più di quanto dica '
                    'il passo (caldo, salite o stanchezza).', <String, Object?>{'b': b.minutiSoglia.toStringAsFixed(0)})
              : tr(' Col battito è stata più dura di quanto dica il passo (caldo, salite o '
                    'stanchezza).');
        } else {
          notaBattito = sentitaFacile
              ? tr(" Il battito era un po' più alto di quanto dicano il passo e la fatica che "
                    'hai segnato: conta quello che hai sentito. Se succede spesso, scrivi il '
                    'tuo massimo in Impostazioni > Fascia cardio.')
              : tr(" Il battito era un po' più alto di quanto dica il passo, ma la tua soglia "
                    'cardiaca è ancora incerta: servono altre corse con la fascia prima di '
                    'tenerne conto.');
        }
      }
    }

    return SessionAnalysis(
      intensity: intensity,
      qualityMinutes: qualityMinutes,
      hardMinutes: hardMinutes,
      timeInZone: timeInZone,
      totalMinutes: draft.totalMinutes,
      averagePaceSecPerKm: averagePace,
      explanation: _explain(
            intensity: intensity,
            qualityMinutes: qualityMinutes,
            analysis: draft,
            fromRoute: fromRoute,
          ) +
          (notaBattito ?? ''),
    );
  }

  /// La seduta letta dal battito.
  ///
  /// Le stesse regole del passo, con la soglia cardiaca al posto del passo di
  /// soglia:
  ///  - qualita' = tratti continui di almeno un minuto a 97% della soglia
  ///    cardiaca o sopra (tre battiti di margine: la soglia e' una stima);
  ///  - "ritmo medio" = 90% della soglia o sopra;
  ///  - "sopra il lento" = 85% della soglia o sopra;
  ///  - rigenerante = piu' di meta' del tempo sotto il 75%.
  ///
  /// Serve a vedere quello che il passo non vede: un lento corso al caldo o
  /// in salita che nel cuore e' stato un medio. Non serve per le ripetute
  /// brevi - li' il battito arriva in ritardo - ed e' per questo che si tiene
  /// la piu' dura delle due letture e non questa al posto dell'altra.
  _DalBattito? _classifyByHeart(List<HeartRateSample> fc, int soglia) {
    if (fc.length < 30 || soglia <= 0) return null;
    double totale = 0;
    double sopraSoglia = 0;
    double blocco = 0;
    double medio = 0;
    double scorrevole = 0;
    double piano = 0;

    void chiudi() {
      if (blocco >= minQualityBlockSeconds) sopraSoglia += blocco;
      blocco = 0;
    }

    for (int i = 0; i < fc.length; i++) {
      final HeartRateSample s = fc[i];
      if (s.bpm < HeartRateRules.minBpm || s.bpm > HeartRateRules.maxBpm) {
        chiudi();
        continue;
      }
      final int passo = i + 1 < fc.length
          ? fc[i + 1].elapsedSeconds - s.elapsedSeconds
          : HeartRateRules.sampleEverySeconds;
      if (passo <= 0) continue;
      if (passo > 10) {
        // La fascia ha taciuto: quel tempo non si sa, e spezza il blocco.
        chiudi();
        continue;
      }
      final double f = s.bpm / soglia;
      totale += passo;
      if (f >= 0.97) {
        blocco += passo;
      } else {
        chiudi();
      }
      if (f >= 0.90) medio += passo;
      if (f >= 0.85) scorrevole += passo;
      if (f < 0.75) piano += passo;
    }
    chiudi();
    if (totale < 600) return null;

    final double minuti = sopraSoglia / 60.0;
    SessionIntensity i;
    if (minuti >= hardQualityMinutes) {
      i = SessionIntensity.hard;
    } else if (minuti >= moderateQualityMinutes ||
        medio / totale >= moderateHardFraction) {
      i = SessionIntensity.moderate;
    } else if (scorrevole / totale >= steadyFraction) {
      i = SessionIntensity.steady;
    } else if (piano / totale > 0.6) {
      i = SessionIntensity.recovery;
    } else {
      i = SessionIntensity.easy;
    }
    return _DalBattito(i, minuti);
  }

  /// Confronta quello che era previsto con quello che e' successo.
  ///
  /// Restituisce `null` se combaciano. Altrimenti la spiegazione dello
  /// scarto, che e' quello che serve al motore per decidere il giorno dopo.
  String? reclassificationNote({
    required SessionIntensity planned,
    required SessionAnalysis actual,
  }) {
    final int gap = actual.intensity.rank - planned.rank;
    if (gap >= 2) {
      return tr('Era previsto {toLowerCase}, è stata {toLowerCase2}. La conto come seduta '
                 'di qualità: domani serve recupero vero.', <String, Object?>{'toLowerCase': planned.label.toLowerCase(), 'toLowerCase2': actual.intensity.label.toLowerCase()});
    }
    if (gap == 1) {
      return tr("Un po' più tirata del previsto ({toLowerCase} -> {toLowerCase2}).", <String, Object?>{'toLowerCase': planned.label.toLowerCase(), 'toLowerCase2': actual.intensity.label.toLowerCase()});
    }
    if (gap <= -2) {
      return tr('Più tranquilla del previsto: la seduta di qualità non è stata fatta '
                 'davvero.');
    }
    return null;
  }

  // ------------------------------------------------------------- interne
  bool _isThresholdOrFaster(TrainingZone zone) {
    switch (zone) {
      case TrainingZone.threshold:
      case TrainingZone.tenK:
      case TrainingZone.fiveK:
      case TrainingZone.interval:
      case TrainingZone.repetition:
        return true;
      case TrainingZone.recovery:
      case TrainingZone.easy:
      case TrainingZone.steady:
      case TrainingZone.marathon:
        return false;
    }
  }

  /// Divide il tracciato in finestre, **in ordine di tempo**.
  ///
  /// L'ordine e' la parte importante: e' quello che permette di distinguere un
  /// minuto di lavoro continuo da tre finestre veloci sparse in mezz'ora.
  List<_Window> _windowsFromRoute(
    RunningActivity activity,
    TrainingZones zones,
  ) {
    // Le finestre le costruisce RouteWindows, che e' lo stesso codice usato
    // dal motore del carico: due copie dello stesso conto, prima o poi,
    // divergono. Ed e' li' che i metri vengono dalla velocita' del chip invece
    // che dalle posizioni, quando il tracciato ce l'ha.
    final List<_Window> out = <_Window>[];
    for (final RouteWindow finestra in RouteWindows.of(
      activity.route,
      windowSeconds: windowSeconds,
    )) {
      final double? pace = finestra.paceSecondsPerKm;
      // pace == null: finestra buttata. Resta nella lista come buco, cosi'
      // una pausa interrompe il blocco invece di saldare insieme due tratti
      // veloci lontani fra loro.
      out.add(_Window(
        pace == null ? null : zones.zoneFor(pace),
        finestra.seconds,
      ));
    }
    return out;
  }

  Map<TrainingZone, double> _timeInZone(List<_Window> windows) {
    final Map<TrainingZone, double> out = <TrainingZone, double>{};
    for (final _Window w in windows) {
      final TrainingZone? zone = w.zone;
      if (zone == null) continue;
      out[zone] = (out[zone] ?? 0) + w.seconds / 60.0;
    }
    return out;
  }

  /// Somma solo i tratti **continui** lunghi almeno un minuto in cui la zona
  /// soddisfa [vale].
  ///
  /// I blocchi piu' corti non vengono accorciati: vengono buttati. Un tratto
  /// veloce di quaranta secondi dentro un lento non e' mezzo allenamento, e'
  /// un cavalcavia o un incrocio.
  double _minutiInBlocchi(
    List<_Window> windows,
    bool Function(TrainingZone) vale,
  ) {
    double totale = 0;
    double blocco = 0;

    void chiudi() {
      if (blocco >= minQualityBlockSeconds) totale += blocco;
      blocco = 0;
    }

    for (final _Window w in windows) {
      final TrainingZone? zone = w.zone;
      if (zone != null && vale(zone)) {
        blocco += w.seconds;
      } else {
        chiudi();
      }
    }
    chiudi();

    return totale / 60.0;
  }

  /// Versione senza tracciato: non ci sono blocchi, solo zone.
  double _minutiPerZona(
    Map<TrainingZone, double> timeInZone,
    bool Function(TrainingZone) vale,
  ) {
    double totale = 0;
    for (final MapEntry<TrainingZone, double> e in timeInZone.entries) {
      if (vale(e.key)) totale += e.value;
    }
    return totale;
  }

  SessionIntensity _classify(SessionAnalysis a) {
    if (a.qualityMinutes >= hardQualityMinutes) return SessionIntensity.hard;
    if (a.qualityMinutes >= moderateQualityMinutes ||
        a.hardFraction >= moderateHardFraction) {
      return SessionIntensity.moderate;
    }

    final double steady = a.fractionIn(TrainingZone.steady) +
        a.fractionIn(TrainingZone.marathon);
    if (steady >= steadyFraction) return SessionIntensity.steady;

    if (a.fractionIn(TrainingZone.recovery) > 0.6) {
      return SessionIntensity.recovery;
    }
    return SessionIntensity.easy;
  }

  String _explain({
    required SessionIntensity intensity,
    required double qualityMinutes,
    required SessionAnalysis analysis,
    required bool fromRoute,
  }) {
    final StringBuffer buffer = StringBuffer();

    if (qualityMinutes >= 1) {
      buffer.write(tr('{qualityMinutes} minuti a soglia o più veloce', <String, Object?>{'qualityMinutes': qualityMinutes.toStringAsFixed(0)}));
    } else {
      final double steady = analysis.fractionIn(TrainingZone.steady) +
          analysis.fractionIn(TrainingZone.marathon);
      if (steady >= 0.15) {
        buffer.write(tr('{steady}% del tempo sopra il lento', <String, Object?>{'steady': (steady * 100).round()}));
      } else {
        buffer.write(tr('Quasi tutto a passo facile'));
      }
    }

    buffer.write(tr(': seduta {toLowerCase}.', <String, Object?>{'toLowerCase': intensity.label.toLowerCase()}));

    if (!fromRoute) {
      buffer.write(tr(' Stimata dal passo medio, senza tracciato dettagliato.'));
    }

    return buffer.toString();
  }
}

/// Una finestra di analisi: la zona in cui e' caduta e quanto e' durata.
///
/// [zone] a `null` vuol dire finestra scartata (passo impossibile, pausa,
/// GPS perso). Resta nella lista perche' serve come interruzione: due tratti
/// veloci separati da una pausa non sono un unico blocco.
class _Window {
  const _Window(this.zone, this.seconds);

  final TrainingZone? zone;
  final double seconds;
}

class _DalBattito {
  const _DalBattito(this.intensity, this.minutiSoglia);
  final SessionIntensity intensity;
  final double minutiSoglia;
}
