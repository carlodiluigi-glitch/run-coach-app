import 'dart:math' as math;

import '../models/lap.dart';
import '../models/running_activity.dart';
import 'elevation_service.dart';
import 'recupero_cuore.dart';
import 'route_windows.dart';
import 'session_classifier.dart';
import '../l10n/lingua.dart';

/// Il confronto con le sedute uguali: "4 × 2000 m" con le altre 4 × 2000 m
/// (o 3 × 2000 m), il lento di 8 km con gli altri lenti di quella lunghezza.
///
/// PERCHE'
/// -------
/// Una seduta da sola dice poco: 4:30 al chilometro sulle ripetute e' tanto o
/// poco? Lo dice solo il confronto con le volte prima. E' anche la domanda
/// che Carlo si faceva: "c'e' un risultato su quella distanza, su quella
/// ripetuta?".
///
/// IL PERCORSO CONTA: IL "PASSO IN PIANO"
/// --------------------------------------
/// Lo stesso lento sul lungomare piatto e su un giro di sali-scendi non si
/// confronta col passo: in salita si va piu' piano per la stessa fatica. Per
/// questo ogni seduta ha anche un passo in piano ([PassoInPiano]): il passo
/// che avresti tenuto su strada piatta con la stessa fatica, stimato dalle
/// salite e dalle discese del tracciato. Il confronto si fa su quello quando
/// c'e' (fuori, con la quota), sul passo vero quando manca (tapis roulant,
/// corse vecchie senza quota).
///
/// TUTTO IN UNA SCHEDA
/// -------------------
/// Richiesta di Carlo: niente finestre in piu'. Il confronto sta in una
/// scheda del dettaglio della corsa: una frase che dice com'e' andata
/// rispetto al solito, e le ultime sedute uguali in colonna.
enum FamigliaSeduta { ripetute, lento }

class SedutaConfrontabile {
  const SedutaConfrontabile({
    required this.id,
    required this.data,
    required this.famiglia,
    required this.chiave,
    required this.etichetta,
    required this.metri,
    this.ripetute,
    this.passo,
    this.passoInPiano,
    this.battito,
    this.recuperoCuore,
    this.dislivello,
  });

  final String id;
  final DateTime data;
  final FamigliaSeduta famiglia;

  /// Cosa la rende "uguale" alle altre: "ripetute:d2000", "ripetute:t240",
  /// "lento".
  final String chiave;

  /// "4 × 2000 m", "Lento di 8,2 km".
  final String etichetta;

  /// Per le ripetute la lunghezza di una ripetuta; per il lento la distanza
  /// di tutta la corsa.
  final double metri;

  /// Quante ripetute (solo per le ripetute).
  final int? ripetute;

  /// Il passo vero, in secondi al km: delle sole ripetute, o di tutto il
  /// lento.
  final double? passo;

  /// Lo stesso passo riportato in piano. `null` senza quota.
  final double? passoInPiano;

  /// Il battito: a fine ripetuta per le ripetute, medio per il lento.
  final double? battito;

  /// Di quanto scendeva il cuore dopo le ripetute (HRR60), in media.
  final double? recuperoCuore;

  /// Metri di salita della corsa intera. `null` senza quota.
  final double? dislivello;

  /// Il passo su cui si confronta: in piano se si sa, altrimenti quello vero.
  double? get passoPerConfronto => passoInPiano ?? passo;
}

class ConfrontoSedute {
  const ConfrontoSedute({
    required this.oggi,
    required this.precedenti,
    required this.verdetto,
  });

  final SedutaConfrontabile oggi;

  /// Le sedute uguali di prima, dalla piu' recente. Al massimo
  /// [ConfrontoService.massimoPrecedenti].
  final List<SedutaConfrontabile> precedenti;

  /// La frase su com'e' andata rispetto al solito. `null` con una sola
  /// seduta di prima: un "solito" fatto di una volta e' un caso.
  final String? verdetto;
}

class ConfrontoService {
  const ConfrontoService._();

  static const int massimoPrecedenti = 5;

  /// Un lento e' "uguale" se la distanza e' entro il 20%.
  static const double tolleranzaLento = 0.20;

  /// Secondi al km sotto i quali la differenza e' rumore (GPS, vento).
  static const double sogliaPasso = 5;

  /// Battiti sotto i quali la differenza e' rumore.
  static const double sogliaBattito = 2;

  /// Descrive una corsa per il confronto. `null` se non e' ne' una seduta di
  /// ripetute ne' un lento (un medio, un fartlek libero, una gara: troppo
  /// diversi fra loro per confrontarli cosi').
  static SedutaConfrontabile? descrivi(
    RunningActivity a, {
    SessionAnalysis? analisi,
    RecuperoSeduta? recupero,
  }) {
    final List<Lap> rip =
        a.laps.where((Lap l) => l.stepKind == 'interval').toList();
    final ElevationSummary quota = const ElevationService().of(a.route);
    final double? dislivello = quota.isKnown ? quota.gainMeters : null;

    if (rip.length >= 2) {
      return _ripetute(a, rip, recupero, dislivello);
    }

    // Il lento: senza ripetute, e classificato facile o di recupero.
    final SessionIntensity? intensita = analisi?.intensity;
    if (intensita != SessionIntensity.easy &&
        intensita != SessionIntensity.recovery) {
      return null;
    }
    if (a.distanceMeters < 2000 || a.durationSeconds <= 0) return null;
    final double km = a.distanceMeters / 1000;
    return SedutaConfrontabile(
      id: a.id,
      data: a.startTime,
      famiglia: FamigliaSeduta.lento,
      chiave: 'lento',
      etichetta: tr('Lento di {km} km', <String, Object?>{
        'km': km.toStringAsFixed(1).replaceAll('.', Lingua.virgola),
      }),
      metri: a.distanceMeters,
      passo: a.durationSeconds / km,
      passoInPiano: PassoInPiano.di(a.route),
      battito: a.heartRateAverage?.toDouble(),
      dislivello: dislivello,
    );
  }

  static SedutaConfrontabile? _ripetute(
    RunningActivity a,
    List<Lap> rip,
    RecuperoSeduta? recupero,
    double? dislivello,
  ) {
    final List<double> metri = rip.map((Lap l) => l.distanceMeters).toList()
      ..sort();
    final List<int> secondi = rip.map((Lap l) => l.durationSeconds).toList()
      ..sort();
    final double metriMed = metri[metri.length ~/ 2];
    final int secondiMed = secondi[secondi.length ~/ 2];
    if (metriMed <= 0 || secondiMed <= 0) return null;

    // A tempo o a distanza? Se le durate sono tutte uguali e le distanze no,
    // erano ripetute a tempo ("4 x 4 minuti").
    final double spreadMetri = (metri.last - metri.first) / metriMed;
    final double spreadSecondi =
        (secondi.last - secondi.first) / secondiMed.toDouble();
    final bool aTempo = spreadSecondi <= 0.05 && spreadMetri > 0.06;

    final String chiave;
    final String etichetta;
    final double lunghezza;
    if (aTempo) {
      final int s = (secondiMed / 15).round() * 15;
      chiave = 'ripetute:t$s';
      etichetta = '${rip.length} × ${_durata(s)}';
      lunghezza = s.toDouble();
    } else {
      final int m = (metriMed / 100).round() * 100;
      chiave = 'ripetute:d$m';
      etichetta = '${rip.length} × $m m';
      lunghezza = m.toDouble();
    }

    double totS = 0;
    double totM = 0;
    final List<List<int>> tratti = <List<int>>[];
    for (final Lap l in rip) {
      totS += l.durationSeconds;
      totM += l.distanceMeters;
      tratti.add(<int>[l.totalTimeSeconds - l.durationSeconds, l.totalTimeSeconds]);
    }

    double? battito = recupero?.piccoMedio;
    if (battito == null) {
      final List<int> hr = <int>[
        for (final Lap l in rip)
          if (l.heartRateAverage != null) l.heartRateAverage!,
      ];
      if (hr.isNotEmpty) battito = hr.reduce((int x, int y) => x + y) / hr.length;
    }

    return SedutaConfrontabile(
      id: a.id,
      data: a.startTime,
      famiglia: FamigliaSeduta.ripetute,
      chiave: chiave,
      etichetta: etichetta,
      metri: lunghezza,
      ripetute: rip.length,
      passo: totM > 0 ? totS / (totM / 1000) : null,
      passoInPiano: PassoInPiano.di(a.route, tratti: tratti),
      battito: battito,
      recuperoCuore: recupero?.caloMedio,
      dislivello: dislivello,
    );
  }

  static String _durata(int s) {
    if (s < 120) return '$s s';
    if (s % 60 == 0) return '${s ~/ 60} min';
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')} min';
  }

  /// Due sedute sono "uguali"?
  static bool simili(SedutaConfrontabile a, SedutaConfrontabile b) {
    if (a.famiglia != b.famiglia) return false;
    if (a.famiglia == FamigliaSeduta.ripetute) return a.chiave == b.chiave;
    return (a.metri - b.metri).abs() <= a.metri * tolleranzaLento;
  }

  /// Il confronto di [oggi] con le sedute [tutte] (anche dopo di lei, anche
  /// lei stessa: si filtra qui).
  static ConfrontoSedute? confronta(
    SedutaConfrontabile oggi,
    Iterable<SedutaConfrontabile> tutte,
  ) {
    final List<SedutaConfrontabile> prima = <SedutaConfrontabile>[
      for (final SedutaConfrontabile s in tutte)
        if (s.id != oggi.id && s.data.isBefore(oggi.data) && simili(oggi, s))
          s,
    ]..sort((SedutaConfrontabile x, SedutaConfrontabile y) =>
        y.data.compareTo(x.data));
    if (prima.isEmpty) return null;
    final List<SedutaConfrontabile> ultime =
        prima.take(massimoPrecedenti).toList();
    return ConfrontoSedute(
      oggi: oggi,
      precedenti: ultime,
      verdetto: verdetto(oggi, ultime),
    );
  }

  /// La frase: piu' veloce o piu' lento del solito, e a che prezzo di cuore.
  static String? verdetto(
    SedutaConfrontabile oggi,
    List<SedutaConfrontabile> prima,
  ) {
    if (prima.length < 2) return null;
    final double? passoOggi = oggi.passoPerConfronto;
    if (passoOggi == null) return null;
    final double? passoSolito = _mediana(<double>[
      for (final SedutaConfrontabile x in prima)
        if (x.passoPerConfronto != null) x.passoPerConfronto!,
    ]);
    if (passoSolito == null) return null;
    final double? battitoSolito = _mediana(<double>[
      for (final SedutaConfrontabile x in prima)
        if (x.battito != null) x.battito!,
    ]);

    final double dp = passoOggi - passoSolito; // negativo = piu' veloce
    final double? db = (oggi.battito != null && battitoSolito != null)
        ? oggi.battito! - battitoSolito
        : null;
    final int s = dp.abs().round();
    final String inPiano =
        oggi.passoInPiano != null ? tr(' (in piano)') : '';
    final bool rip = oggi.famiglia == FamigliaSeduta.ripetute;
    final String cosa = rip
        ? tr('tue ripetute da {distanza}', <String, Object?>{
            'distanza': oggi.etichetta.split(' × ').last,
          })
        : tr('tuoi lenti simili');
    final Map<String, Object?> c = <String, Object?>{'cosa': cosa};
    final String rispetto =
        rip ? tr('rispetto alle {cosa}', c) : tr('rispetto ai {cosa}', c);
    final String con = rip ? tr('con le {cosa}', c) : tr('con i {cosa}', c);
    final String delle = rip ? tr('delle {cosa}', c) : tr('dei {cosa}', c);

    final int b = (db ?? 0).abs().round();
    final Map<String, Object?> v = <String, Object?>{
      's': s,
      'inPiano': inPiano,
      'rispetto': rispetto,
      'con': con,
      'delle': delle,
      'b': b,
    };
    if (db == null) {
      if (dp <= -sogliaPasso) {
        return tr('Più veloce di {s} s/km{inPiano} {rispetto}.', v);
      }
      if (dp >= sogliaPasso) {
        return tr('Più lento di {s} s/km{inPiano} {rispetto}.', v);
      }
      return tr('In linea {con}.', v);
    }
    if (dp <= -sogliaPasso && db <= sogliaBattito) {
      return tr('Più veloce di {s} s/km{inPiano} {rispetto}, senza il cuore più '
          'alto: stai migliorando.', v);
    }
    if (dp <= -sogliaPasso) {
      return tr('Più veloce di {s} s/km{inPiano} {rispetto}, ma col cuore più alto '
          'di {b}: hai spinto di più, non è detto che tu sia più in forma.', v);
    }
    if (dp >= sogliaPasso && db >= -sogliaBattito) {
      return tr('Più lento di {s} s/km{inPiano} {rispetto}, senza il cuore più '
          'basso: può essere stanchezza, o solo una giornata storta.', v);
    }
    if (dp >= sogliaPasso) {
      return tr('Più piano di {s} s/km{inPiano} {rispetto}, ma col cuore più basso '
          'di {b}: una seduta più tranquilla del solito.', v);
    }
    if (db <= -3) {
      return tr('Stesso passo{inPiano} {delle}, col cuore più basso di {b}: la '
          'stessa fatica ti costa meno.', v);
    }
    if (db >= 3) {
      return tr('Stesso passo{inPiano} {delle}, ma col cuore più alto di {b}: oggi '
          'ti è costato di più.', v);
    }
    return tr('In linea {con}.', v);
  }

  static double? _mediana(List<double> v) {
    if (v.isEmpty) return null;
    v.sort();
    final int n = v.length;
    return n.isOdd ? v[n ~/ 2] : (v[n ~/ 2 - 1] + v[n ~/ 2]) / 2;
  }
}

/// Il passo riportato in piano: quello che avresti tenuto su strada piatta,
/// con la stessa fatica.
///
/// COME
/// ----
/// Il tracciato si divide nelle stesse finestre del grafico ([RouteWindows]),
/// e per ognuna si prende la pendenza dalla quota ripulita
/// ([ElevationService.smoothedAltitudes]). I metri di ogni finestra valgono
/// di piu' in salita e di meno in discesa ([fattore]); il passo in piano e'
/// il tempo diviso per questi metri "equivalenti".
///
/// IL FATTORE - VALORI EMPIRICI, TARABILI
/// --------------------------------------
/// In salita: +3,5% di fatica per ogni punto di pendenza (al 5% un km ne
/// vale 1,175). In discesa si guadagna circa la meta' (-1,8% per punto) fino
/// al 9%; oltre si frena, e il guadagno torna a calare. Sono ordini di
/// grandezza da letteratura e dai calcolatori di passo in salita, non una
/// formula esatta: per questo nell'app si chiama "stima".
class PassoInPiano {
  const PassoInPiano._();

  /// Pendenza massima considerata: oltre e' quasi sempre la quota che salta.
  static const double pendenzaMassima = 0.20;

  /// Quante finestre devono avere la quota perche' il conto valga.
  static const double coperturaMinima = 0.7;

  static double fattore(double pendenza) {
    final double g = pendenza.clamp(-pendenzaMassima, pendenzaMassima);
    if (g >= 0) return 1 + 3.5 * g;
    if (g >= -0.09) return 1 + 1.8 * g;
    // Oltre il 9% in discesa si frena: il guadagno torna a scendere.
    return (1 - 1.8 * 0.09) + (-0.09 - g) * 1.5;
  }

  /// Il passo in piano, in secondi al km. Con [tratti] (coppie di secondi
  /// [inizio, fine]) conta solo quei pezzi - le ripetute. `null` senza
  /// abbastanza quota.
  static double? di(List<RoutePoint> route, {List<List<int>>? tratti}) {
    if (route.length < 2) return null;
    final List<RouteWindow> finestre = RouteWindows.of(route);
    if (finestre.isEmpty) return null;
    final List<double?> quote =
        const ElevationService().smoothedAltitudes(route);

    double secondi = 0;
    double metriEquivalenti = 0;
    int contate = 0;
    int conQuota = 0;
    int inizioIndice = 0;
    for (final RouteWindow f in finestre) {
      final int da = inizioIndice;
      inizioIndice = f.endIndex;
      if (f.paceSecondsPerKm == null || f.meters <= 0) continue;
      final int fine = math.min(f.endIndex, route.length - 1);
      final int t = route[fine].elapsedSeconds;
      if (tratti != null &&
          !tratti.any((List<int> r) => t > r[0] && t <= r[1])) {
        continue;
      }
      contate++;
      final double? q1 = quote[math.min(da, route.length - 1)];
      final double? q2 = quote[fine];
      double g = 0;
      if (q1 != null && q2 != null) {
        conQuota++;
        g = (q2 - q1) / f.meters;
      }
      secondi += f.seconds;
      metriEquivalenti += f.meters * fattore(g);
    }
    if (contate == 0 || metriEquivalenti <= 0) return null;
    if (conQuota < contate * coperturaMinima) return null;
    return secondi / (metriEquivalenti / 1000);
  }
}
