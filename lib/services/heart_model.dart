import 'dart:math' as math;

import '../models/athlete_profile.dart';
import '../models/health_data.dart';
import '../models/running_activity.dart';
import 'heart_rate.dart';
import 'pace_zone_engine.dart';
import 'route_windows.dart';

/// Il cuore di questo atleta: il suo massimo, la sua soglia, e quanto batte
/// di solito a una certa velocita'.
///
/// E' quello che serve ai motori per usare il battito: il carico (quanto e'
/// costata una corsa), la prontezza (se oggi il cuore lavora piu' del
/// solito), l'indice di forma (se un tratto veloce era uno sforzo vero) e la
/// classificazione delle sedute.
///
/// DA DOVE VENGONO I NUMERI
/// ------------------------
///  - **Il massimo**: quello scritto dall'atleta, se l'ha scritto. Se no
///    quello stimato dall'eta', alzato se nelle corse si e' visto di piu'
///    (un massimo stimato basso spingerebbe tutte le zone in alto). Mai
///    abbassato dalle corse: chi corre solo piano non arriva mai al suo
///    massimo, e un massimo "visto" basso direbbe che ogni lento e' uno
///    sforzo.
///  - **La soglia cardiaca**: il battito che si tiene a ritmo soglia. Si
///    impara dalle corse - dalla retta battito/velocita' delle ultime otto
///    settimane, letta alla velocita' di soglia - appena ce n'e' abbastanza
///    per non indovinare. Prima si stima all'88% del massimo, che e' il
///    valore medio nei corridori allenati.
///  - **La retta battito/velocita'**: entro le velocita' che si corrono, il
///    battito sale in modo quasi dritto con la velocita'. E' quello che fa
///    dire "a 5:30 al chilometro di solito sono a 145".
class HeartModel {
  const HeartModel({
    required this.max,
    this.resting,
    this.maxMeasured = false,
    this.learnedThreshold,
    this.slope,
    this.intercept,
    this.fitSeconds = 0,
    this.minSpeed,
    this.maxSpeed,
  });

  /// Il massimo usato per le zone.
  final int max;
  final int? resting;

  /// `true` se il massimo l'ha scritto l'atleta.
  final bool maxMeasured;

  /// La soglia imparata dalle corse, se ce n'erano abbastanza.
  final int? learnedThreshold;

  /// La retta battito = intercetta + pendenza x velocita' (m/s).
  final double? slope;
  final double? intercept;

  /// Quanti secondi di corsa regolare ci sono dietro la retta.
  final int fitSeconds;

  /// Le velocita' fra cui la retta e' stata misurata.
  final double? minSpeed;
  final double? maxSpeed;

  // ------------------------------------------------------------ costanti
  /// La soglia stimata, in frazione del massimo, finche' non si impara.
  static const double estimatedThresholdFraction = 0.88;

  /// Quanto indietro si guarda per imparare.
  static const int learnDays = 56;

  /// I primi minuti di ogni corsa non dicono niente: il battito sta ancora
  /// salendo, e a parita' di passo e' piu' basso di come sara' dopo.
  static const int warmupSeconds = 300;

  /// Quanta corsa regolare serve per fidarsi della retta: mezz'ora.
  static const int minFitSeconds = 1800;

  HeartZones get zones => HeartZones(max: max, resting: resting);

  /// La soglia cardiaca: imparata, o stimata.
  int get threshold =>
      learnedThreshold ?? (max * estimatedThresholdFraction).round();

  bool get thresholdLearned => learnedThreshold != null;

  bool get hasFit => slope != null && intercept != null;

  /// Il battito che di solito si ha a [speedMps]. `null` fuori dalle
  /// velocita' misurate (piu' di mezzo metro al secondo oltre): li' la retta
  /// sarebbe un'invenzione.
  double? expectedAt(double speedMps) {
    final double? a = intercept;
    final double? b = slope;
    final double? lo = minSpeed;
    final double? hi = maxSpeed;
    if (a == null || b == null || lo == null || hi == null) return null;
    if (speedMps < lo - 0.3 || speedMps > hi + 0.5) return null;
    return a + b * speedMps;
  }

  // ----------------------------------------------------------- costruzione

  /// Il massimo da usare, senza bisogno delle zone di passo.
  ///
  /// `null` se l'atleta non ha scritto ne' il massimo ne' l'anno di nascita:
  /// in quel caso il battito si registra e si mostra, ma i motori non lo
  /// usano, perche' senza un massimo ogni conto sarebbe indovinato.
  static HeartModel? basic(
    List<RunningActivity> activities,
    AthleteProfile profile, {
    DateTime? now,
  }) {
    final int? scritto = profile.maxHeartRate;
    if (scritto != null && scritto > 120) {
      return HeartModel(
        max: scritto,
        resting: profile.restingHeartRate,
        maxMeasured: true,
      );
    }
    final int? stimato = profile.estimatedMaxHeartRate?.value;
    if (stimato == null) return null;

    final DateTime reference = now ?? DateTime.now();
    int visto = 0;
    for (final RunningActivity a in activities) {
      if (a.heartRateSamples.isEmpty) continue;
      if (reference.difference(a.startTime).inDays > 365) continue;
      final int? m = HeartRateStats.maximum(a.heartRateSamples);
      if (m != null && m > visto) visto = m;
    }
    return HeartModel(
      max: math.max(stimato, math.min(visto, 225)),
      resting: profile.restingHeartRate,
    );
  }

  /// Il modello completo: massimo, retta e soglia imparata.
  ///
  /// [zones] servono per sapere qual e' la velocita' di soglia. Le corse dopo
  /// [before] (escluso) non si guardano: serve alla prontezza, che confronta
  /// l'ultima corsa con il solito di PRIMA.
  static HeartModel? build(
    List<RunningActivity> activities,
    AthleteProfile profile,
    TrainingZones? zones, {
    DateTime? now,
    DateTime? before,
  }) {
    final HeartModel? base = basic(activities, profile, now: now);
    if (base == null) return null;

    final DateTime reference = now ?? DateTime.now();
    final List<_Punto> punti = <_Punto>[];
    for (final RunningActivity a in activities) {
      if (a.heartRateSamples.isEmpty || a.route.length < 3) continue;
      if (reference.difference(a.startTime).inDays > learnDays) continue;
      if (before != null && !a.startTime.isBefore(before)) continue;
      punti.addAll(_puntiRegolari(a));
    }

    final _Retta? retta = _Retta.fit(punti);
    if (retta == null) return base;

    int? soglia;
    final double? passoSoglia =
        zones?[TrainingZone.threshold].centre;
    if (retta.solid && passoSoglia != null && passoSoglia > 0) {
      final double vSoglia = 1000.0 / passoSoglia;
      // Leggere la retta troppo oltre le velocita' corse sarebbe inventare.
      if (vSoglia <= retta.maxSpeed + 0.6) {
        final double stima = retta.a + retta.b * vSoglia;
        soglia = stima
            .clamp(base.max * 0.80, base.max * 0.95)
            .round();
      }
    }

    return HeartModel(
      max: base.max,
      resting: base.resting,
      maxMeasured: base.maxMeasured,
      learnedThreshold: soglia,
      slope: retta.b,
      intercept: retta.a,
      fitSeconds: retta.seconds,
      minSpeed: retta.minSpeed,
      maxSpeed: retta.maxSpeed,
    );
  }

  /// Le finestre di corsa regolare di un'attivita': velocita' e battito.
  ///
  /// Regolare vuol dire: dopo il riscaldamento, a velocita' di corsa, senza
  /// cambi di ritmo rispetto alla finestra prima (in un cambio di ritmo il
  /// battito arriva in ritardo, e la coppia velocita'/battito sarebbe falsa).
  static List<_Punto> _puntiRegolari(RunningActivity a) {
    final List<_Punto> out = <_Punto>[];
    final List<HeartRateSample> fc = a.heartRateSamples;
    double? velocitaPrima;
    for (final RouteWindow f in RouteWindows.of(a.route)) {
      final double? passo = f.paceSecondsPerKm;
      if (passo == null || f.seconds <= 0 || f.endIndex >= a.route.length) {
        velocitaPrima = null;
        continue;
      }
      final double v = 1000.0 / passo;
      final int fine = a.route[f.endIndex].elapsedSeconds;
      final int inizio = fine - f.seconds.round();
      final bool regolare = velocitaPrima != null &&
          (v - velocitaPrima).abs() / velocitaPrima <= 0.08;
      velocitaPrima = v;
      if (!regolare || inizio < warmupSeconds) continue;
      if (v < 1.9 || v > 6.5) continue;
      final int? battito =
          HeartRateStats.average(fc, fromSeconds: inizio, toSeconds: fine);
      if (battito == null) continue;
      out.add(_Punto(v, battito.toDouble(), f.seconds));
    }
    return out;
  }

  /// Quanto il cuore di [activity] ha lavorato piu' (positivo) o meno
  /// (negativo) del solito a parita' di velocita', in battiti.
  ///
  /// La mediana delle differenze, non la media: un tratto in salita o un
  /// semaforo non devono decidere. `null` se la corsa non ha abbastanza
  /// tratti regolari (dieci minuti) o se il solito non si sa.
  double? driftOf(RunningActivity activity) {
    if (!hasFit) return null;
    final List<_Punto> punti = _puntiRegolari(activity);
    double secondi = 0;
    final List<double> scarti = <double>[];
    for (final _Punto p in punti) {
      final double? atteso = expectedAt(p.v);
      if (atteso == null) continue;
      scarti.add(p.fc - atteso);
      secondi += p.secondi;
    }
    if (secondi < 600 || scarti.isEmpty) return null;
    scarti.sort();
    final int m = scarti.length ~/ 2;
    return scarti.length.isOdd
        ? scarti[m]
        : (scarti[m - 1] + scarti[m]) / 2;
  }
}

class _Punto {
  const _Punto(this.v, this.fc, this.secondi);
  final double v;
  final double fc;
  final double secondi;
}

/// La retta battito/velocita', ai minimi quadrati pesati per durata.
class _Retta {
  const _Retta({
    required this.a,
    required this.b,
    required this.seconds,
    required this.minSpeed,
    required this.maxSpeed,
    required this.solid,
  });

  final double a;
  final double b;
  final int seconds;
  final double minSpeed;
  final double maxSpeed;

  /// `true` se la pendenza e' stata misurata (velocita' abbastanza diverse)
  /// e non presa per buona.
  final bool solid;

  /// La pendenza da usare quando le velocita' corse sono tutte uguali: circa
  /// 25 battiti per ogni metro al secondo in piu' (sei-sette battiti per
  /// chilometro orario), il valore tipico di un corridore.
  static const double defaultSlope = 25.0;

  static _Retta? fit(List<_Punto> punti) {
    double sw = 0, sx = 0, sy = 0;
    double lo = double.infinity, hi = 0;
    for (final _Punto p in punti) {
      sw += p.secondi;
      sx += p.v * p.secondi;
      sy += p.fc * p.secondi;
      lo = math.min(lo, p.v);
      hi = math.max(hi, p.v);
    }
    if (sw < HeartModel.minFitSeconds) return null;
    final double mx = sx / sw;
    final double my = sy / sw;
    double sxx = 0, sxy = 0;
    for (final _Punto p in punti) {
      sxx += p.secondi * (p.v - mx) * (p.v - mx);
      sxy += p.secondi * (p.v - mx) * (p.fc - my);
    }
    final double varianza = sxx / sw;
    double b = defaultSlope;
    bool solida = false;
    // Serve uno scarto di velocita' vero (deviazione di almeno 0,15 m/s,
    // circa mezzo km/h) per misurare la pendenza; e una pendenza credibile.
    if (varianza >= 0.15 * 0.15) {
      final double misurata = sxy / sxx;
      if (misurata >= 8 && misurata <= 60) {
        b = misurata;
        solida = true;
      }
    }
    return _Retta(
      a: my - b * mx,
      b: b,
      seconds: sw.round(),
      minSpeed: lo,
      maxSpeed: hi,
      solid: solida,
    );
  }
}
