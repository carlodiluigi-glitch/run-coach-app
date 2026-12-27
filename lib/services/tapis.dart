import '../l10n/lingua.dart';
import '../models/lap.dart';
import '../models/running_activity.dart';
import '../models/user_settings.dart';
import '../utils/units.dart';

/// LA CORSA SUL TAPIS ROULANT
/// ==========================
///
/// Al chiuso il GPS non c'e', quindi la distanza non si puo' misurare: la
/// si calcola. E il numero piu' affidabile che c'e' e' la velocita' del
/// nastro, quella che chi corre ha impostato e legge sul display. Velocita'
/// per tempo fa la distanza, secondo per secondo: se a meta' corsa la
/// velocita' cambia (e lo si dice all'app con + e -), da li' in poi si conta
/// con quella nuova.
///
/// PERCHE' NON DAI PASSI
/// ---------------------
/// Perche' la lunghezza del passo cambia con la velocita', con la stanchezza
/// e con la pendenza: una stima dai passi sbaglia del cinque-dieci per cento
/// senza che lo si possa vedere. La velocita' del nastro invece e' scritta
/// davanti agli occhi.
///
/// LA CORREZIONE A FINE CORSA
/// --------------------------
/// Se ci si dimentica di dire all'app che si e' cambiata la velocita', il
/// conto sbaglia. Per questo a fine corsa si chiede la distanza che segna il
/// nastro (facoltativa): se c'e', vince lei, e i parziali si riproporzionano
/// di conseguenza. I tempi restano quelli misurati: il cronometro non sbaglia.
///
/// E COSA CONTA, DI QUESTA CORSA
/// -----------------------------
/// Come per la corsa sul tapis scritta a mano: i chilometri contano (volume,
/// carico, scarpe), la velocita' no (indice di forma, record), perche' la
/// dichiara il nastro e un nastro tarato male da qui non si smaschera. Vedi
/// [ActivityTypeLabel.isManual].
class Tapis {
  Tapis._();

  /// La velocita' piu' bassa che si puo' impostare: 3 km/h, una camminata.
  static const double minimaMps = 3 / 3.6;

  /// La piu' alta: 25 km/h, oltre i nastri da palestra non vanno.
  static const double massimaMps = 25 / 3.6;

  /// Da dove si parte se non si e' mai scelta una velocita': 10 km/h.
  static const double partenzaMps = 10 / 3.6;

  /// Di quanto cambia la velocita' a ogni tocco: 0,1 nell'unita' scelta,
  /// come i tasti del nastro.
  static double passoMps(UnitSystem unita) =>
      unita.isImperial ? 0.1 * metersPerMile / 3600.0 : 0.1 / 3.6;

  /// La velocita' arrotondata al decimo nell'unita' scelta, cosi' sullo
  /// schermo si legge lo stesso numero che si legge sul nastro.
  static double arrotonda(double mps, UnitSystem unita) {
    final double v = unita.speedFrom(mps);
    final double decimi = (v * 10).roundToDouble() / 10;
    final double indietro =
        unita.isImperial ? decimi * metersPerMile / 3600.0 : decimi / 3.6;
    return indietro.clamp(minimaMps, massimaMps).toDouble();
  }

  /// Cambia la velocita' di [tocchi] decimi (negativo per scendere).
  static double cambia(double mps, int tocchi, UnitSystem unita) =>
      arrotonda(mps + tocchi * passoMps(unita), unita);

  /// "12.5", con la virgola in italiano.
  static String numero(double mps, UnitSystem unita) => unita
      .speedFrom(mps)
      .toStringAsFixed(1)
      .replaceAll('.', Lingua.virgola);

  /// "12,5 km/h".
  static String etichetta(double mps, UnitSystem unita) =>
      '${numero(mps, unita)} ${unita.speedUnit}';

  /// La velocita' del nastro che corrisponde a un passo, in metri al
  /// secondo. `null` se il passo non ha senso.
  static double? daPasso(double? secondiAlKm) {
    if (secondiAlKm == null || secondiAlKm <= 0) return null;
    return 1000.0 / secondiAlKm;
  }

  /// Quello che dice la voce all'inizio di una fase con un passo: a che
  /// velocita' mettere il nastro.
  static String? fraseVelocita(double? secondiAlKm, UnitSystem unita) {
    final double? mps = daPasso(secondiAlKm);
    if (mps == null) return null;
    final double v = arrotonda(mps, unita);
    return tr('Tapis a {velocita} {unita}.', <String, Object?>{
      'velocita': numero(v, unita),
      'unita': unita.spokenSpeed,
    });
  }

  /// Fra quali limiti si accetta la distanza del nastro, rispetto a quella
  /// calcolata. Oltre, e' quasi certamente un numero scritto male (un
  /// 6,4 diventato 64): meglio tenere il conto dell'app che rovinare la
  /// corsa.
  static const double correzioneMinima = 0.5;
  static const double correzioneMassima = 2.0;

  /// La corsa con la distanza letta sul nastro al posto di quella calcolata.
  ///
  /// Ritorna `null` se la distanza non e' credibile (vedi i limiti sopra) o
  /// se non c'e' niente da correggere.
  static RunningActivity? correggi(
    RunningActivity corsa,
    double metriNastro,
  ) {
    if (metriNastro <= 0 || corsa.distanceMeters <= 0) return null;
    final double fattore = metriNastro / corsa.distanceMeters;
    if (fattore < correzioneMinima || fattore > correzioneMassima) return null;
    if ((fattore - 1).abs() < 0.001) return null;
    return corsa.copyWith(
      distanceMeters: metriNastro,
      laps: corsa.laps.map((Lap g) => g.scalata(fattore)).toList(),
    );
  }
}
