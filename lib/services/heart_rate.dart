import 'dart:math' as math;

import '../models/athlete_profile.dart';
import '../models/health_data.dart';
import '../l10n/lingua.dart';

/// Il battito: leggere la fascia, le zone, i conti a fine corsa.
///
/// Tutto qui dentro e' puro - niente Bluetooth, niente schermate - perche' e'
/// la parte che puo' sbagliare in silenzio: un byte letto male e il battito
/// diventa 300, una media fatta male e la corsa sembra una gara. Cosi' si
/// prova con i test, senza una fascia addosso.

/// Una misura della fascia.
class HeartRateReading {
  const HeartRateReading({
    required this.bpm,
    this.contact,
    this.rrMillis = const <int>[],
  });

  final int bpm;

  /// `false` se la fascia dice di non sentire la pelle (elettrodi asciutti,
  /// fascia scivolata). `null` se la fascia non lo sa dire.
  final bool? contact;

  /// Gli intervalli fra un battito e l'altro, in millisecondi, se la fascia
  /// li manda. Servono al controllo nel riscaldamento (variabilita').
  final List<int> rrMillis;
}

/// Legge la "misura del battito" standard del Bluetooth (0x2A37).
///
/// COM'E' FATTA
/// ------------
/// Il primo byte sono le opzioni:
///   - bit 0: il battito sta su due byte invece che su uno;
///   - bit 1-2: contatto con la pelle (bit 2 = la fascia lo sa dire, bit 1 =
///     c'e' contatto);
///   - bit 3: c'e' l'energia spesa (due byte da saltare);
///   - bit 4: seguono gli intervalli RR, due byte l'uno, in 1/1024 di secondo.
///
/// `null` se i byte non tornano o il battito e' impossibile: meglio un buco
/// che un 0 o un 255 disegnati come se fossero veri.
HeartRateReading? parseHeartRateMeasurement(List<int> data) {
  if (data.length < 2) return null;
  final int opzioni = data[0] & 0xFF;
  final bool dueByte = (opzioni & 0x01) != 0;
  final bool contattoNoto = (opzioni & 0x04) != 0;
  final bool contatto = (opzioni & 0x02) != 0;
  final bool energia = (opzioni & 0x08) != 0;
  final bool rr = (opzioni & 0x10) != 0;

  int i = 1;
  int bpm;
  if (dueByte) {
    if (data.length < 3) return null;
    bpm = (data[1] & 0xFF) | ((data[2] & 0xFF) << 8);
    i = 3;
  } else {
    bpm = data[1] & 0xFF;
    i = 2;
  }
  if (bpm < HeartRateRules.minBpm || bpm > HeartRateRules.maxBpm) return null;

  if (energia) i += 2;
  final List<int> intervalli = <int>[];
  if (rr) {
    while (i + 1 < data.length) {
      final int grezzo = (data[i] & 0xFF) | ((data[i + 1] & 0xFF) << 8);
      intervalli.add((grezzo * 1000 / 1024).round());
      i += 2;
    }
  }
  return HeartRateReading(
    bpm: bpm,
    contact: contattoNoto ? contatto : null,
    rrMillis: intervalli,
  );
}

/// I limiti oltre i quali un numero non e' un battito.
class HeartRateRules {
  const HeartRateRules._();

  /// Sotto: fascia appena indossata o staccata. Un atleta a riposo sta
  /// sopra i 30 anche da sdraiato.
  static const int minBpm = 30;

  /// Sopra: disturbo elettrico (una maglia sintetica che sfrega). Nessuno
  /// corre a 240.
  static const int maxBpm = 240;

  /// Ogni quanti secondi si annota il battito durante la corsa. Due secondi,
  /// come i punti del percorso: abbastanza fitto per una ripetuta da 200,
  /// abbastanza rado da non gonfiare il file.
  static const int sampleEverySeconds = 2;

  /// Oltre questa eta' una misura non e' piu' "adesso".
  static const Duration staleAfter = Duration(seconds: 5);
}

// ===================================================================== zone

/// Le cinque zone del battito.
///
/// COME SI CALCOLANO
/// -----------------
/// Con la frequenza a riposo nota si usa la riserva cardiaca (Karvonen): le
/// zone stanno fra il riposo e il massimo, non fra zero e il massimo. E'
/// piu' giusto per chi ha un riposo basso, cioe' per chi corre da anni. Senza
/// il riposo si usano le percentuali del massimo, che e' il metodo di quasi
/// tutti gli orologi.
///
/// I confini sono quelli usati da Garmin e Polar (50-60-70-80-90%): sono le
/// zone che chi corre conosce gia', e chi confronta il suo orologio con
/// Falcata deve trovare gli stessi numeri.
class HeartZones {
  const HeartZones({required this.max, this.resting});

  final int max;
  final int? resting;

  /// Le frazioni d'inizio delle zone 1-5.
  static const List<double> starts = <double>[0.50, 0.60, 0.70, 0.80, 0.90];

  /// Le zone di un atleta: dal massimo che ha scritto o, se non l'ha
  /// scritto, stimato dall'eta'. `null` senza ne' l'uno ne' l'altra: senza un
  /// massimo le zone sarebbero inventate.
  static HeartZones? forProfile(AthleteProfile profile) {
    final int? max = profile.estimatedMaxHeartRate?.value;
    if (max == null || max < 120 || max > 230) return null;
    return HeartZones(max: max, resting: profile.restingHeartRate);
  }

  /// `true` se il massimo l'ha scritto l'atleta (o l'ha misurato).
  static bool measuredMax(AthleteProfile profile) {
    final int? m = profile.maxHeartRate;
    return m != null && m > 120;
  }

  /// Una funzione e non una costante: i nomi seguono la lingua dell'app.
  static List<String> get names => <String>[
    tr('Recupero'),
    tr('Facile'),
    tr('Medio'),
    tr('Soglia'),
    tr('Massimo'),
  ];

  bool get usesReserve {
    final int? r = resting;
    return r != null && r >= 30 && r < max - 40;
  }

  /// Il battito a cui comincia la zona [zone] (1-5).
  int startOf(int zone) {
    final double f = starts[(zone - 1).clamp(0, 4)];
    if (usesReserve) {
      final int r = resting!;
      return (r + (max - r) * f).round();
    }
    return (max * f).round();
  }

  /// In che zona sta [bpm]: da 1 a 5, 0 sotto la zona 1.
  int zoneOf(int bpm) {
    for (int z = 5; z >= 1; z--) {
      if (bpm >= startOf(z)) return z;
    }
    return 0;
  }

  static String nameOf(int zone) =>
      zone >= 1 && zone <= 5 ? names[zone - 1] : tr('Sotto le zone');

  /// "da 142 a 157": i confini della zona, per la tabella.
  String rangeOf(int zone) {
    final int da = startOf(zone);
    if (zone >= 5) return tr('da {da} in su', <String, Object?>{'da': da});
    return tr('da {da} a {startOf}', <String, Object?>{'da': da, 'startOf': startOf(zone + 1) - 1});
  }
}

// =================================================================== conti

/// I conti sul battito di una corsa.
class HeartRateStats {
  const HeartRateStats._();

  /// La media dei campioni fra [fromSeconds] e [toSeconds] (compresi), o di
  /// tutti. `null` se non ce n'e' nessuno.
  ///
  /// I campioni sono a intervallo regolare, quindi la media semplice e' gia'
  /// la media nel tempo; se un pezzo manca (fascia staccata) non pesa,
  /// invece di contare come zero.
  static int? average(
    List<HeartRateSample> samples, {
    int? fromSeconds,
    int? toSeconds,
  }) {
    int somma = 0;
    int quanti = 0;
    for (final HeartRateSample s in samples) {
      if (fromSeconds != null && s.elapsedSeconds < fromSeconds) continue;
      if (toSeconds != null && s.elapsedSeconds > toSeconds) continue;
      if (s.bpm < HeartRateRules.minBpm || s.bpm > HeartRateRules.maxBpm) {
        continue;
      }
      somma += s.bpm;
      quanti++;
    }
    if (quanti == 0) return null;
    return (somma / quanti).round();
  }

  /// Il massimo vero della corsa.
  ///
  /// PERCHE' NON IL NUMERO PIU' ALTO
  /// -------------------------------
  /// Perche' una fascia che sfrega sulla maglia sintetica manda ogni tanto un
  /// picco da 220 per un secondo. Preso cosi' com'e', quel picco diventerebbe
  /// "il tuo massimo" e sposterebbe tutte le zone. Si prende invece il piu'
  /// alto fra i valori tenuti per almeno tre campioni di fila (la mediana di
  /// tre): un picco isolato sparisce, uno sforzo vero resta.
  static int? maximum(List<HeartRateSample> samples) {
    final List<int> v = <int>[
      for (final HeartRateSample s in samples)
        if (s.bpm >= HeartRateRules.minBpm && s.bpm <= HeartRateRules.maxBpm)
          s.bpm,
    ];
    if (v.isEmpty) return null;
    if (v.length < 3) return v.reduce(math.max);
    int massimo = 0;
    for (int i = 1; i < v.length - 1; i++) {
      final List<int> tre = <int>[v[i - 1], v[i], v[i + 1]]..sort();
      massimo = math.max(massimo, tre[1]);
    }
    return massimo;
  }

  /// I secondi passati in ogni zona: indice 0 = sotto la zona 1, 1-5 = zone.
  ///
  /// Ogni campione vale il tempo fino al successivo, ma mai piu' di
  /// [maxGapSeconds]: oltre, la fascia era staccata e quel tempo non si sa.
  static List<int> secondsInZones(
    List<HeartRateSample> samples,
    HeartZones zones, {
    int maxGapSeconds = 10,
  }) {
    final List<int> out = List<int>.filled(6, 0);
    for (int i = 0; i < samples.length; i++) {
      final HeartRateSample s = samples[i];
      if (s.bpm < HeartRateRules.minBpm || s.bpm > HeartRateRules.maxBpm) {
        continue;
      }
      final int durata = i + 1 < samples.length
          ? (samples[i + 1].elapsedSeconds - s.elapsedSeconds)
          : HeartRateRules.sampleEverySeconds;
      if (durata <= 0) continue;
      out[zones.zoneOf(s.bpm)] += math.min(durata, maxGapSeconds);
    }
    return out;
  }

  /// Il battito al secondo [second] della corsa: il campione piu' vicino, se
  /// sta entro [tolerance] secondi. Serve a mettere il battito sui punti del
  /// percorso (l'esportazione GPX) e sul grafico.
  static int? at(
    List<HeartRateSample> samples,
    int second, {
    int tolerance = 5,
  }) {
    if (samples.isEmpty) return null;
    int lo = 0;
    int hi = samples.length - 1;
    while (lo < hi) {
      final int mid = (lo + hi) >> 1;
      if (samples[mid].elapsedSeconds < second) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    HeartRateSample migliore = samples[lo];
    if (lo > 0 &&
        (second - samples[lo - 1].elapsedSeconds).abs() <
            (migliore.elapsedSeconds - second).abs()) {
      migliore = samples[lo - 1];
    }
    if ((migliore.elapsedSeconds - second).abs() > tolerance) return null;
    return migliore.bpm;
  }
}

/// Annota il battito durante la corsa.
///
/// Sta qui e non nel provider della corsa perche' e' la parte da provare: un
/// campione ogni due secondi, niente se la fascia tace, la media di un giro.
class HeartRateRecorder {
  final List<HeartRateSample> _samples = <HeartRateSample>[];
  int _lastSecond = -999;

  List<HeartRateSample> get samples =>
      List<HeartRateSample>.unmodifiable(_samples);

  bool get hasData => _samples.isNotEmpty;

  void reset() {
    _samples.clear();
    _lastSecond = -999;
  }

  /// Ricomincia da campioni gia' annotati (una corsa ripresa dopo un
  /// riavvio dell'app).
  void restore(List<HeartRateSample> previous) {
    reset();
    _samples.addAll(previous);
    if (previous.isNotEmpty) _lastSecond = previous.last.elapsedSeconds;
  }

  /// Annota [bpm] al secondo [second] se e' passato abbastanza dall'ultimo.
  /// `null` (fascia muta o staccata) non annota niente: il buco resta buco.
  void offer({required int second, required int? bpm}) {
    if (bpm == null) return;
    if (bpm < HeartRateRules.minBpm || bpm > HeartRateRules.maxBpm) return;
    if (second - _lastSecond < HeartRateRules.sampleEverySeconds) return;
    _lastSecond = second;
    _samples.add(HeartRateSample(elapsedSeconds: second, bpm: bpm));
  }

  /// La media fra due istanti della corsa (un giro, una ripetuta).
  int? averageBetween(int fromSeconds, int toSeconds) =>
      HeartRateStats.average(
        _samples,
        fromSeconds: fromSeconds,
        toSeconds: toSeconds,
      );
}
