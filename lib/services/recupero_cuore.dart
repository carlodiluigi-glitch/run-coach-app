import 'dart:math' as math;

import '../models/health_data.dart';
import '../models/lap.dart';
import '../models/running_activity.dart';
import '../utils/formatters.dart';
import '../l10n/lingua.dart';

/// Il recupero del cuore nelle ripetute (HRR60): di quanti battiti scende il
/// cuore nei 60 secondi dopo la fine di ogni ripetuta.
///
/// PERCHE'
/// -------
/// Il passo dice quanto sei andato forte; il recupero dice quanto ti e'
/// costato. Dentro una seduta, se nelle ultime ripetute il cuore scende molto
/// meno che nelle prime, le stavi tirando al limite anche se il passo teneva.
///
/// SI DICE A FINE SEDUTA, NON DURANTE
/// ----------------------------------
/// Scelta di Carlo: durante le ripetute un numero in piu' distrae e mette
/// ansia. Il calcolo si fa sulla corsa salvata e si legge nel dettaglio.
///
/// COSA NON E'
/// -----------
/// - Non e' il valore "da tabella": quei numeri si misurano da fermi, qui il
///   recupero e' di corsa piano e il cuore scende meno. Il confronto giusto e'
///   con se stessi: con le prime ripetute della stessa seduta, e con le
///   proprie sedute simili.
/// - Non e' la prontezza da solo. Gli studi (Aubry, Buchheit e colleghi,
///   2015) hanno visto che chi e' un po' sovraccarico puo' recuperare PIU' in
///   fretta, non meno. Quindi un recupero piu' lento del solito pesa come
///   segnale di fatica; uno piu' veloce non regala punti.
///
/// COME SI MISURA
/// --------------
/// La fascia salva un battito ogni due secondi, sullo stesso orologio dei
/// giri. Per ogni giro "ripetuta" seguito da un giro "recupero":
/// - il battito alla fine e' il piu' alto fra 5 secondi prima e 5 dopo la
///   fine (il cuore sale ancora un attimo dopo che si rallenta);
/// - il battito dopo e' la media fra 57 e 63 secondi dopo la fine.
/// Se i recuperi della seduta sono piu' corti di un minuto (i 30/30) si usa
/// la finestra di 30 secondi, e si dice. Sotto i 30 secondi non si misura.
class RecuperoRipetuta {
  const RecuperoRipetuta({
    required this.numero,
    required this.bpmFine,
    required this.bpmDopo,
    this.passoSecKm,
    this.passoRecuperoSecKm,
  });

  /// La ripetuta, da 1.
  final int numero;

  /// Il battito alla fine della ripetuta.
  final int bpmFine;

  /// Il battito dopo la finestra (60 o 30 secondi).
  final int bpmDopo;

  /// Il passo della ripetuta, se si sa.
  final double? passoSecKm;

  /// Il passo del recupero che la segue, se si sa (non per il
  /// defaticamento: e' un'altra cosa). Serve a capire se il cuore scendeva
  /// uguale perche' si recuperava uguale, o perche' si andava sempre piu'
  /// piano.
  final double? passoRecuperoSecKm;

  /// Di quanti battiti e' sceso.
  int get calo => bpmFine - bpmDopo;
}

enum GiudizioSeduta { bene, alLimite, troppoDura }

extension GiudizioSedutaInfo on GiudizioSeduta {
  String get label {
    switch (this) {
      case GiudizioSeduta.bene:
        return tr('Fatta bene');
      case GiudizioSeduta.alLimite:
        return tr('Al limite');
      case GiudizioSeduta.troppoDura:
        return tr('Troppo dura');
    }
  }

  String get spiegazione {
    switch (this) {
      case GiudizioSeduta.bene:
        return tr("Il cuore ha recuperato allo stesso modo fino all'ultima: l'intensità era "
                   'sostenibile.');
      case GiudizioSeduta.alLimite:
        return tr("L'hai portata a casa, ma nelle ultime il corpo faticava a tenere: la "
                   'prossima volta un filo più piano, o un recupero più lungo.');
      case GiudizioSeduta.troppoDura:
        return tr('Nelle ultime ripetute il cuore non recuperava più: era sopra quello che '
                   'potevi tenere oggi. La prossima volta più piano, o una ripetuta in meno.');
    }
  }
}

class RecuperoSeduta {
  const RecuperoSeduta({
    required this.ripetute,
    required this.finestraSecondi,
    required this.giudizio,
    required this.motivi,
  });

  final List<RecuperoRipetuta> ripetute;

  /// 60 di solito; 30 se i recuperi erano piu' corti di un minuto.
  final int finestraSecondi;

  /// `null` con meno di tre ripetute misurate: troppo poco per giudicare.
  final GiudizioSeduta? giudizio;

  /// Perche' il giudizio e' quello.
  final List<String> motivi;

  /// Il calo medio, in battiti.
  double get caloMedio =>
      ripetute.map((RecuperoRipetuta r) => r.calo).reduce((int a, int b) => a + b) /
      ripetute.length;

  /// Il battito medio a fine ripetuta: dice quanto era intensa la seduta,
  /// serve per trovare le sedute "simili".
  double get piccoMedio =>
      ripetute
          .map((RecuperoRipetuta r) => r.bpmFine)
          .reduce((int a, int b) => a + b) /
      ripetute.length;

  /// "HRR60", o "HRR30" per i recuperi brevi.
  String get sigla => 'HRR$finestraSecondi';
}

class RecuperoCuore {
  const RecuperoCuore._();

  /// Battiti plausibili: fuori e' la fascia che sbaglia.
  static const int minBpm = 40;
  static const int maxBpm = 220;

  // SOGLIE DEL GIUDIZIO - VALORI EMPIRICI, TARABILI.
  //
  // Si confronta il primo terzo delle ripetute con l'ultimo terzo.
  /// Calo del recupero oltre il quale la seduta e' "al limite" (15%) e
  /// "troppo dura" (30%).
  static const double caloRecuperoLimite = 0.15;
  static const double caloRecuperoTroppo = 0.30;

  /// Battiti in piu' a fine ripetuta, dall'inizio alla fine, oltre i quali
  /// il cuore stava "salendo" (deriva).
  static const double derivaPiccoLimite = 8;

  /// Rallentamento del passo (3%, 4%) dall'inizio alla fine.
  static const double calaPassoLimite = 0.03;
  static const double calaPassoTroppo = 0.04;

  /// Ripetute piu' veloci alla fine di almeno il 2%: seduta "in crescendo".
  /// Allora il battito a fine ripetuta sale per forza, e la deriva si
  /// giudica con 4 battiti di margine in piu'.
  static const double crescendo = 0.02;
  static const double margineDerivaCrescendo = 4;

  /// Recuperi piu' lenti alla fine di almeno l'8%: si dice, perche' spiega
  /// un recupero del cuore che resta uguale.
  static const double recuperoPiuLento = 0.08;

  /// Differenza dal solito, in battiti, che e' un segnale e non rumore.
  static const double differenzaSegnale = 6;

  /// Le sedute "simili": battito medio a fine ripetuta entro questi battiti.
  static const double piccoSimile = 6;

  /// Analizza una corsa. `null` se non c'e' niente da misurare: niente
  /// fascia, niente ripetute con recupero, o dati troppo bucati.
  static RecuperoSeduta? analizza(RunningActivity a) {
    if (a.heartRateSamples.isEmpty) return null;
    return analizzaDati(a.laps, a.heartRateSamples);
  }

  static RecuperoSeduta? analizzaDati(
    List<Lap> giri,
    List<HeartRateSample> campioni,
  ) {
    if (campioni.isEmpty) return null;

    // Le coppie ripetuta -> recupero.
    final List<Lap> fini = <Lap>[];
    final List<int> recuperi = <int>[];
    final List<int> fineRecupero = <int>[];
    final List<double?> passiRecupero = <double?>[];
    for (int i = 0; i + 1 < giri.length; i++) {
      if (giri[i].stepKind != 'interval') continue;
      // Dopo l'ultima ripetuta spesso non c'e' un recupero ma il
      // defaticamento: e' corsa piano anche quello, e vale.
      final String? dopo = giri[i + 1].stepKind;
      if (dopo != 'recovery' && dopo != 'cooldown') continue;
      fini.add(giri[i]);
      recuperi.add(giri[i + 1].durationSeconds);
      fineRecupero.add(giri[i + 1].totalTimeSeconds);
      passiRecupero.add(
        dopo == 'recovery' ? giri[i + 1].paceSecondsPerKm : null,
      );
    }
    if (fini.length < 2) return null;

    // Una finestra sola per tutta la seduta, cosi' le ripetute si
    // confrontano fra loro: 60 se tutti i recuperi arrivano al minuto.
    final int piuCorto = recuperi.reduce(math.min);
    final int finestra;
    if (piuCorto >= 60) {
      finestra = 60;
    } else if (piuCorto >= 30) {
      finestra = 30;
    } else {
      return null;
    }

    final List<RecuperoRipetuta> misure = <RecuperoRipetuta>[];
    for (int i = 0; i < fini.length; i++) {
      final int fine = fini[i].totalTimeSeconds;
      final int? picco = _massimo(campioni, fine - 5, fine + 5);
      // La finestra non esce dal recupero: con i recuperi di 60 secondi
      // esatti (il Norvegese) i 3 secondi dopo sono gia' la ripetuta
      // successiva, col cuore che risale.
      final int? dopo = _media(
        campioni,
        fine + finestra - 3,
        math.min(fine + finestra + 3, fineRecupero[i]),
      );
      if (picco == null || dopo == null) continue;
      // Un "recupero" in cui il cuore sale e' la fascia che ha perso il
      // contatto, non fisiologia.
      if (dopo >= picco) continue;
      misure.add(RecuperoRipetuta(
        numero: i + 1,
        bpmFine: picco,
        bpmDopo: dopo,
        passoSecKm: fini[i].paceSecondsPerKm,
        passoRecuperoSecKm: passiRecupero[i],
      ));
    }
    if (misure.length < 2) return null;

    final List<String> motivi = <String>[];
    GiudizioSeduta? giudizio;
    if (misure.length >= 3) {
      giudizio = _giudica(misure, motivi);
    }
    return RecuperoSeduta(
      ripetute: misure,
      finestraSecondi: finestra,
      giudizio: giudizio,
      motivi: motivi,
    );
  }

  static GiudizioSeduta _giudica(
    List<RecuperoRipetuta> m,
    List<String> motivi,
  ) {
    final int terzo = (m.length / 3).ceil();
    final List<RecuperoRipetuta> prime = m.sublist(0, terzo);
    final List<RecuperoRipetuta> ultime = m.sublist(m.length - terzo);

    double media(List<RecuperoRipetuta> l, num Function(RecuperoRipetuta) f) =>
        l.map(f).reduce((num a, num b) => a + b) / l.length;

    final double recPrime = media(prime, (RecuperoRipetuta r) => r.calo);
    final double recUltime = media(ultime, (RecuperoRipetuta r) => r.calo);
    final double caloRec =
        recPrime <= 0 ? 0 : (recPrime - recUltime) / recPrime;

    final double deriva = media(ultime, (RecuperoRipetuta r) => r.bpmFine) -
        media(prime, (RecuperoRipetuta r) => r.bpmFine);

    double? calaPasso;
    final List<RecuperoRipetuta> pPrime =
        prime.where((RecuperoRipetuta r) => r.passoSecKm != null).toList();
    final List<RecuperoRipetuta> pUltime =
        ultime.where((RecuperoRipetuta r) => r.passoSecKm != null).toList();
    if (pPrime.isNotEmpty && pUltime.isNotEmpty) {
      final double a = media(pPrime, (RecuperoRipetuta r) => r.passoSecKm!);
      final double b = media(pUltime, (RecuperoRipetuta r) => r.passoSecKm!);
      if (a > 0) calaPasso = (b - a) / a;
    }

    // Il passo dei recuperi, primo terzo contro ultimo terzo.
    double? passoRecA;
    double? passoRecB;
    final List<RecuperoRipetuta> rPrime = prime
        .where((RecuperoRipetuta r) => r.passoRecuperoSecKm != null)
        .toList();
    final List<RecuperoRipetuta> rUltime = ultime
        .where((RecuperoRipetuta r) => r.passoRecuperoSecKm != null)
        .toList();
    if (rPrime.isNotEmpty && rUltime.isNotEmpty) {
      passoRecA = media(rPrime, (RecuperoRipetuta r) => r.passoRecuperoSecKm!);
      passoRecB =
          media(rUltime, (RecuperoRipetuta r) => r.passoRecuperoSecKm!);
    }

    final double? cp = calaPasso;
    final bool inCrescendo = cp != null && cp <= -crescendo;
    final double limiteDeriva = inCrescendo
        ? derivaPiccoLimite + margineDerivaCrescendo
        : derivaPiccoLimite;

    if (cp != null && cp <= -crescendo) {
      motivi.add(tr('Le ultime ripetute erano più veloci delle prime del {cp}%: una seduta in '
                     'crescendo', <String, Object?>{'cp': (-cp * 100).round()}));
    }

    if (caloRec >= caloRecuperoLimite) {
      motivi.add(tr('Nelle ultime ripetute il cuore è sceso di {recUltime} battiti, nelle '
                     'prime di {recPrime}', <String, Object?>{'recUltime': recUltime.round(), 'recPrime': recPrime.round()}));
    }
    if (deriva >= limiteDeriva) {
      motivi.add(tr('A fine ripetuta il battito è salito di {deriva} dalle prime alle ultime', <String, Object?>{'deriva': deriva.round()}));
    }
    if (cp != null && cp >= calaPassoLimite) {
      motivi.add(tr('Il passo è calato del {cp}% dalle prime alle ultime', <String, Object?>{'cp': (cp * 100).round()}));
    }

    if (caloRec >= caloRecuperoTroppo ||
        (cp != null && cp >= calaPassoTroppo && caloRec >= caloRecuperoLimite)) {
      return GiudizioSeduta.troppoDura;
    }
    // I recuperi rallentati non cambiano il giudizio: rallentare nel
    // recupero e' quello che si deve fare. Ma va detto, perche' spiega un
    // cuore che scende "uguale" mentre le ripetute si fanno piu' dure.
    final double? ra = passoRecA;
    final double? rb = passoRecB;
    final bool recuperiPiuLenti =
        ra != null && rb != null && ra > 0 && (rb - ra) / ra >= recuperoPiuLento;
    void diciRecuperi() {
      if (!recuperiPiuLenti) return;
      motivi.add(tr('Nei recuperi sei andato sempre più piano (da {formatPaceWithUnit} a '
                     '{formatPaceWithUnit2}): è anche per questo che il cuore scendeva come '
                     "all'inizio", <String, Object?>{'formatPaceWithUnit': formatPaceWithUnit(ra), 'formatPaceWithUnit2': formatPaceWithUnit(rb)}));
    }

    if (caloRec >= caloRecuperoLimite ||
        deriva >= limiteDeriva ||
        (cp != null && cp >= calaPassoLimite)) {
      diciRecuperi();
      return GiudizioSeduta.alLimite;
    }
    motivi.add(tr("Il cuore è sceso più o meno degli stessi battiti dalla prima all'ultima"));
    diciRecuperi();
    return GiudizioSeduta.bene;
  }

  /// Quanto il recupero di [oggi] si scosta dal solito, in battiti: la
  /// mediana delle sedute [prima] con la stessa finestra e un'intensita'
  /// simile (battito a fine ripetuta entro [piccoSimile]). `null` con meno di
  /// tre sedute simili: un "solito" fatto di una o due sedute e' un caso.
  static double? differenzaDalSolito(
    RecuperoSeduta oggi,
    Iterable<RecuperoSeduta> prima,
  ) {
    final List<double> simili = <double>[
      for (final RecuperoSeduta s in prima)
        if (s.finestraSecondi == oggi.finestraSecondi &&
            (s.piccoMedio - oggi.piccoMedio).abs() <= piccoSimile)
          s.caloMedio,
    ]..sort();
    if (simili.length < 3) return null;
    final int n = simili.length;
    final double mediana = n.isOdd
        ? simili[n ~/ 2]
        : (simili[n ~/ 2 - 1] + simili[n ~/ 2]) / 2;
    return oggi.caloMedio - mediana;
  }

  /// La frase sul confronto col solito, per il dettaglio della corsa.
  static String? raccontaDifferenza(double? d) {
    if (d == null) return null;
    final int b = d.abs().round();
    if (d <= -differenzaSegnale) {
      return tr('Rispetto alle tue sedute simili il cuore è sceso {b} battiti in meno: è '
                 'un segno di fatica. Se si ripete, dai più recupero.', <String, Object?>{'b': b});
    }
    if (d >= differenzaSegnale) {
      return tr('Rispetto alle tue sedute simili il cuore è sceso {b} battiti in più. Di '
                 'solito è un buon segno; se però ti senti stanco da giorni, può voler dire '
                 'anche carico accumulato.', <String, Object?>{'b': b});
    }
    return tr('Il recupero è come nelle tue sedute simili.');
  }

  static int? _massimo(List<HeartRateSample> c, int da, int a) {
    int? m;
    for (final HeartRateSample s in c) {
      if (s.elapsedSeconds < da || s.elapsedSeconds > a) continue;
      if (s.bpm < minBpm || s.bpm > maxBpm) continue;
      if (m == null || s.bpm > m) m = s.bpm;
    }
    return m;
  }

  static int? _media(List<HeartRateSample> c, int da, int a) {
    int somma = 0;
    int n = 0;
    for (final HeartRateSample s in c) {
      if (s.elapsedSeconds < da || s.elapsedSeconds > a) continue;
      if (s.bpm < minBpm || s.bpm > maxBpm) continue;
      somma += s.bpm;
      n++;
    }
    if (n == 0) return null;
    return (somma / n).round();
  }
}
