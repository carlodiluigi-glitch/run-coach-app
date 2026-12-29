import 'dart:convert';
import 'dart:math' as math;

import 'storage_service.dart';
import '../l10n/lingua.dart';

/// IL CONTROLLO NEL RISCALDAMENTO
/// ==============================
///
/// Il cuore dice se oggi e' giornata, e lo dice mentre ti scaldi: senza misure
/// la mattina, senza stare fermi, senza ricordarsi niente.
///
/// COSA SI MISURA
/// --------------
/// Due cose, sempre confrontate con TE STESSO alla stessa andatura:
///
/// 1. **La variabilita' del battito (DFA alfa1).** La variabilita' "classica"
///    del mattino (RMSSD) correndo crolla quasi a zero e non dice piu' niente.
///    Per lo sforzo leggero si usa un altro indice, ricavato dagli stessi
///    intervalli fra un battito e l'altro: alfa1 dell'analisi delle
///    fluttuazioni detrendizzate. Misura quanto il battito e' "ordinato":
///    a riposo e a passo facile sta intorno a 1, sale lo sforzo e scende,
///    e con la fatica scende anche a parita' di passo. E' stato studiato
///    proprio cosi': dieci minuti facili come riscaldamento, prima e dopo
///    allenamenti leggeri e pesanti (Schaffarczyk, Rogers, Reer, Gronwald,
///    2022), e con una ripetibilita' da un giorno all'altro sufficiente per
///    dire "oggi e' diverso" se la differenza supera circa 0,06-0,07
///    (Van Hooren e altri, 2023).
///
/// 2. **Il battito a parita' di passo.** Se a quel passo di solito stai a
///    135 e oggi a 143, qualcosa non va: stanchezza, poco sonno, caldo, un
///    malanno in arrivo.
///
/// PERCHE' SERVONO TUTTI E DUE
/// ---------------------------
/// Il riscaldamento non e' un laboratorio: un po' di vento, una partenza
/// troppo svelta, una salita, e uno dei due numeri si sposta per conto suo.
/// Uno solo fuori posto e' un "occhio"; tutti e due insieme sono un segnale.
/// Solo allora si sconsiglia la qualita'. E l'ultima parola resta all'atleta.
///
/// QUANDO NON SI DICE NIENTE
/// -------------------------
/// - Le prime corse: si impara il tuo normale ([WarmupRules.minComparable]).
/// - Il segnale della fascia e' sporco (troppi battiti scartati).
/// - Il passo non e' costante, o non e' quello dei tuoi soliti riscaldamenti.
/// Una misura sbagliata detta con sicurezza fa piu' danni di nessuna misura.

// ======================================================================
// regole
// ======================================================================

class WarmupRules {
  const WarmupRules._();

  /// I primi minuti non contano: il battito sta ancora salendo.
  static const int skipSeconds = 180;

  /// Il minimo di riscaldamento misurato perche' il numero valga qualcosa.
  static const int minWindowSeconds = 240;

  /// Oltre questo la misura si chiude comunque.
  static const int maxEndSecond = 660;

  /// Nelle corse senza qualita' la misura si fa a questo secondo. Dalla
  /// 2.22.2 la voce dice com'e' andata anche nel lento: sapere come stai
  /// serve anche quando oggi non c'e' niente da decidere.
  static const int quietCheckSecond = 600;

  /// Battiti minimi nella finestra.
  static const int minBeats = 300;

  /// Oltre questa quota di battiti scartati il segnale e' sporco.
  static const double maxArtifacts = 0.05;

  /// Un battito che differisce dal precedente buono di piu' del 20% e'
  /// quasi sempre un errore della fascia (un battito perso o doppio).
  static const double maxJump = 0.20;

  /// Sotto questa velocita' si sta camminando (circa 10:25 al km).
  static const double minSpeed = 1.6;

  /// Oltre questa variazione del passo fra un mezzo minuto e l'altro la
  /// corsa non e' "costante".
  static const double maxSpeedVariation = 0.12;

  /// Riscaldamenti confrontabili: passo entro il 10% di oggi.
  static const double comparableSpeed = 0.10;

  /// Quanti riscaldamenti confrontabili servono prima di giudicare.
  static const int minComparable = 6;

  /// Quanto indietro si guarda.
  static const int historyDays = 60;

  /// Calo minimo di alfa1 che conta (poco sopra la variazione normale fra
  /// un giorno e l'altro).
  static const double alphaDropMin = 0.08;

  /// Aumento minimo del battito che conta.
  static const double hrRiseMin = 5;

  /// Quanti battiti in piu' per ogni metro al secondo in piu', se la fascia
  /// non ha ancora insegnato il tuo.
  static const double defaultHrPerMps = 25;
}

// ======================================================================
// pulizia dei battiti
// ======================================================================

class CleanRr {
  const CleanRr({required this.beats, required this.total});

  /// Gli intervalli buoni, in millisecondi.
  final List<double> beats;

  /// Quanti ne erano arrivati.
  final int total;

  int get rejected => total - beats.length;

  double get artifactFraction => total == 0 ? 1 : rejected / total;
}

/// Toglie i battiti impossibili e quelli saltati o doppi.
///
/// Un intervallo fuori da 273-2000 ms (220-30 battiti) non e' un battito.
/// Uno che si stacca di piu' del 20% dall'ultimo buono e' un battito perso
/// o contato due volte: si butta, e il confronto continua col buono di
/// prima, cosi' un errore non si trascina dietro quello dopo.
CleanRr cleanRr(List<int> rr) {
  final List<double> buoni = <double>[];
  double? ultimo;
  for (final int v in rr) {
    if (v < 273 || v > 2000) continue;
    final double x = v.toDouble();
    final double? u = ultimo;
    if (u != null && (x - u).abs() / u > WarmupRules.maxJump) continue;
    buoni.add(x);
    ultimo = x;
  }
  return CleanRr(beats: buoni, total: rr.length);
}

// ======================================================================
// DFA alfa1
// ======================================================================

/// L'esponente di scala a breve termine (alfa1) dell'analisi delle
/// fluttuazioni detrendizzate, su finestre da 4 a 16 battiti.
///
/// COME SI CALCOLA
/// ---------------
/// 1. Si toglie la media agli intervalli e li si somma uno dopo l'altro
///    (il "profilo").
/// 2. Per ogni ampiezza n da 4 a 16 si taglia il profilo in pezzi da n, in
///    ogni pezzo si toglie la retta che lo approssima meglio, e si misura
///    quanto resta (la fluttuazione F(n)).
/// 3. alfa1 e' la pendenza di log F(n) contro log n.
///
/// Un rumore del tutto casuale da' circa 0,5; un battito molto "ordinato"
/// e correlato si avvicina a 1,5. `null` con meno di 64 battiti.
double? dfaAlpha1(List<double> rr, {int minBox = 4, int maxBox = 16}) {
  final int n = rr.length;
  if (n < 64) return null;
  double media = 0;
  for (final double v in rr) {
    media += v;
  }
  media /= n;

  final List<double> profilo = List<double>.filled(n, 0);
  double somma = 0;
  for (int i = 0; i < n; i++) {
    somma += rr[i] - media;
    profilo[i] = somma;
  }

  final List<double> xs = <double>[];
  final List<double> ys = <double>[];
  for (int s = minBox; s <= maxBox; s++) {
    final int pezzi = n ~/ s;
    if (pezzi < 4) continue;
    // La retta su x = 0..s-1: le somme di x e x^2 sono sempre le stesse.
    final double sx = s * (s - 1) / 2;
    final double sxx = (s - 1) * s * (2 * s - 1) / 6;
    final double den = s * sxx - sx * sx;
    double residui = 0;
    for (int k = 0; k < pezzi; k++) {
      final int inizio = k * s;
      double sy = 0;
      double sxy = 0;
      for (int j = 0; j < s; j++) {
        final double y = profilo[inizio + j];
        sy += y;
        sxy += j * y;
      }
      final double b = (s * sxy - sx * sy) / den;
      final double a = (sy - b * sx) / s;
      for (int j = 0; j < s; j++) {
        final double e = profilo[inizio + j] - (a + b * j);
        residui += e * e;
      }
    }
    final double f = math.sqrt(residui / (pezzi * s));
    if (f <= 0) continue;
    xs.add(math.log(s.toDouble()));
    ys.add(math.log(f));
  }
  if (xs.length < 3) return null;

  final int m = xs.length;
  double mx = 0;
  double my = 0;
  for (int i = 0; i < m; i++) {
    mx += xs[i];
    my += ys[i];
  }
  mx /= m;
  my /= m;
  double num = 0;
  double d = 0;
  for (int i = 0; i < m; i++) {
    num += (xs[i] - mx) * (ys[i] - my);
    d += (xs[i] - mx) * (xs[i] - mx);
  }
  if (d == 0) return null;
  return num / d;
}

// ======================================================================
// la misura
// ======================================================================

enum WarmupVerdictKind {
  /// Si sta ancora imparando il tuo normale.
  learning,

  /// Tutto come al solito.
  ok,

  /// Un segnale solo: si avvisa, la seduta resta.
  attention,

  /// Tutti e due: per la qualita' non e' giornata.
  tired,
}

extension WarmupVerdictKindKey on WarmupVerdictKind {
  String get key {
    switch (this) {
      case WarmupVerdictKind.learning:
        return 'learning';
      case WarmupVerdictKind.ok:
        return 'ok';
      case WarmupVerdictKind.attention:
        return 'attention';
      case WarmupVerdictKind.tired:
        return 'tired';
    }
  }

  static WarmupVerdictKind? parse(String? s) {
    for (final WarmupVerdictKind k in WarmupVerdictKind.values) {
      if (k.key == s) return k;
    }
    return null;
  }
}

/// Un riscaldamento misurato.
class WarmupReading {
  const WarmupReading({
    required this.runStart,
    required this.alpha1,
    required this.heartRate,
    required this.speed,
    required this.artifacts,
    required this.seconds,
    this.verdict,
    this.alphaDrop,
    this.hrRise,
  });

  /// La partenza della corsa: lega la misura all'attivita' salvata.
  final DateTime runStart;
  final double alpha1;

  /// Battito medio della finestra.
  final double heartRate;

  /// Velocita' media della finestra, in metri al secondo.
  final double speed;

  /// Quota di battiti scartati.
  final double artifacts;

  /// Durata della finestra misurata.
  final int seconds;

  final WarmupVerdictKind? verdict;
  final double? alphaDrop;
  final double? hrRise;

  WarmupReading withVerdict(WarmupVerdict v) => WarmupReading(
        runStart: runStart,
        alpha1: alpha1,
        heartRate: heartRate,
        speed: speed,
        artifacts: artifacts,
        seconds: seconds,
        verdict: v.kind,
        alphaDrop: v.alphaDrop,
        hrRise: v.hrRise,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'start': runStart.toUtc().toIso8601String(),
        'a1': double.parse(alpha1.toStringAsFixed(3)),
        'fc': double.parse(heartRate.toStringAsFixed(1)),
        'v': double.parse(speed.toStringAsFixed(3)),
        'art': double.parse(artifacts.toStringAsFixed(3)),
        's': seconds,
        if (verdict != null) 'esito': verdict!.key,
        if (alphaDrop != null)
          'calo': double.parse(alphaDrop!.toStringAsFixed(3)),
        if (hrRise != null) 'su': double.parse(hrRise!.toStringAsFixed(1)),
      };

  static WarmupReading? fromJson(Object? j) {
    if (j is! Map) return null;
    final DateTime? start = DateTime.tryParse('${j['start']}');
    final num? a1 = j['a1'] as num?;
    final num? fc = j['fc'] as num?;
    final num? v = j['v'] as num?;
    if (start == null || a1 == null || fc == null || v == null) return null;
    return WarmupReading(
      runStart: start.toLocal(),
      alpha1: a1.toDouble(),
      heartRate: fc.toDouble(),
      speed: v.toDouble(),
      artifacts: (j['art'] as num?)?.toDouble() ?? 0,
      seconds: (j['s'] as num?)?.toInt() ?? 0,
      verdict: WarmupVerdictKindKey.parse(j['esito'] as String?),
      alphaDrop: (j['calo'] as num?)?.toDouble(),
      hrRise: (j['su'] as num?)?.toDouble(),
    );
  }
}

/// Perche' una misura non si e' potuta fare.
enum WarmupProblem { tooShort, noisy, unsteady, walking, noRr }

/// Raccoglie battiti e metri durante i primi minuti della corsa.
///
/// Il tempo e' quello attivo della corsa (pause escluse), lo stesso del
/// percorso e del battito.
class WarmupRecorder {
  final List<_Rr> _rr = <_Rr>[];
  final List<_Metri> _metri = <_Metri>[];

  /// Fino a quando registrare: dopo, i dati non servono piu'.
  static const int keepUntilSecond = 900;

  void addRr(int second, List<int> rrMillis) {
    if (second > keepUntilSecond || rrMillis.isEmpty) return;
    for (final int v in rrMillis) {
      _rr.add(_Rr(second, v));
    }
  }

  void addDistance(int second, double meters) {
    if (second > keepUntilSecond) return;
    if (_metri.isNotEmpty && _metri.last.second == second) return;
    _metri.add(_Metri(second, meters));
  }

  bool get hasRr => _rr.isNotEmpty;

  void reset() {
    _rr.clear();
    _metri.clear();
  }

  /// Ultimo problema trovato da [evaluate], se ha restituito `null`.
  WarmupProblem? lastProblem;

  /// La misura della finestra [from]-[to], o `null` se non e' buona.
  WarmupReading? evaluate({
    required DateTime runStart,
    int from = WarmupRules.skipSeconds,
    required int to,
  }) {
    lastProblem = null;
    if (to - from < WarmupRules.minWindowSeconds) {
      lastProblem = WarmupProblem.tooShort;
      return null;
    }
    final List<int> grezzi = <int>[
      for (final _Rr r in _rr)
        if (r.second >= from && r.second <= to) r.millis,
    ];
    if (grezzi.isEmpty) {
      lastProblem = WarmupProblem.noRr;
      return null;
    }
    final CleanRr puliti = cleanRr(grezzi);
    if (puliti.artifactFraction > WarmupRules.maxArtifacts) {
      lastProblem = WarmupProblem.noisy;
      return null;
    }
    if (puliti.beats.length < WarmupRules.minBeats) {
      lastProblem = WarmupProblem.tooShort;
      return null;
    }

    final double? v = _speed(from, to);
    if (v == null) {
      lastProblem = WarmupProblem.tooShort;
      return null;
    }
    if (v < WarmupRules.minSpeed) {
      lastProblem = WarmupProblem.walking;
      return null;
    }
    if (!_steady(from, to)) {
      lastProblem = WarmupProblem.unsteady;
      return null;
    }

    final double? a1 = dfaAlpha1(puliti.beats);
    if (a1 == null) {
      lastProblem = WarmupProblem.tooShort;
      return null;
    }
    double somma = 0;
    for (final double b in puliti.beats) {
      somma += b;
    }
    final double fc = 60000 / (somma / puliti.beats.length);

    return WarmupReading(
      runStart: runStart,
      alpha1: a1,
      heartRate: fc,
      speed: v,
      artifacts: puliti.artifactFraction,
      seconds: to - from,
    );
  }

  double? _metersAt(int second) {
    _Metri? prima;
    for (final _Metri m in _metri) {
      if (m.second <= second) prima = m;
      if (m.second >= second) {
        final _Metri? p = prima;
        if (p == null || p.second == m.second) return m.meters;
        final double t = (second - p.second) / (m.second - p.second);
        return p.meters + (m.meters - p.meters) * t;
      }
    }
    return prima?.meters;
  }

  double? _speed(int from, int to) {
    final double? a = _metersAt(from);
    final double? b = _metersAt(to);
    if (a == null || b == null || to <= from) return null;
    return (b - a) / (to - from);
  }

  /// Passo costante: le velocita' di ogni mezzo minuto non si scostano dalla
  /// media piu' di [WarmupRules.maxSpeedVariation].
  bool _steady(int from, int to) {
    final List<double> v = <double>[];
    for (int t = from; t + 30 <= to; t += 30) {
      final double? s = _speed(t, t + 30);
      if (s != null) v.add(s);
    }
    if (v.length < 4) return false;
    final double m = v.reduce((double a, double b) => a + b) / v.length;
    if (m <= 0) return false;
    double q = 0;
    for (final double x in v) {
      q += (x - m) * (x - m);
    }
    final double sd = math.sqrt(q / v.length);
    return sd / m <= WarmupRules.maxSpeedVariation;
  }
}

class _Rr {
  const _Rr(this.second, this.millis);
  final int second;
  final int millis;
}

class _Metri {
  const _Metri(this.second, this.meters);
  final int second;
  final double meters;
}

// ======================================================================
// il giudizio
// ======================================================================

class WarmupVerdict {
  const WarmupVerdict({
    required this.kind,
    required this.message,
    this.alphaDrop,
    this.hrRise,
    this.comparable = 0,
  });

  final WarmupVerdictKind kind;

  /// La frase da dire e da mostrare.
  final String message;

  /// Di quanto alfa1 e' sotto il tuo solito (positivo = piu' basso).
  final double? alphaDrop;

  /// Di quanti battiti il cuore e' sopra il tuo solito.
  final double? hrRise;

  /// Su quanti riscaldamenti confrontabili si basa.
  final int comparable;
}

class WarmupJudge {
  const WarmupJudge._();

  /// Confronta il riscaldamento di oggi con i tuoi soliti alla stessa
  /// andatura.
  ///
  /// [hrPerMps] e' quanti battiti in piu' fai per ogni metro al secondo in
  /// piu': serve a riportare i riscaldamenti di altri giorni, un po' piu'
  /// lenti o un po' piu' veloci, al passo di oggi.
  static WarmupVerdict judge(
    WarmupReading today,
    List<WarmupReading> history, {
    double? hrPerMps,
  }) {
    final double pendenza = hrPerMps ?? WarmupRules.defaultHrPerMps;
    final DateTime limite =
        today.runStart.subtract(const Duration(days: WarmupRules.historyDays));
    final List<WarmupReading> simili = history
        .where((WarmupReading r) =>
            r.runStart.isBefore(today.runStart) &&
            r.runStart.isAfter(limite) &&
            (r.speed - today.speed).abs() / today.speed <=
                WarmupRules.comparableSpeed)
        .toList()
      ..sort((WarmupReading a, WarmupReading b) =>
          b.runStart.compareTo(a.runStart));
    final List<WarmupReading> base = simili.take(20).toList();

    if (base.length < WarmupRules.minComparable) {
      return WarmupVerdict(
        kind: WarmupVerdictKind.learning,
        message: tr('Sto imparando il tuo riscaldamento: {base} di {minComparable} corse con '
                     'la fascia a questo passo.', <String, Object?>{'base': base.length, 'minComparable': WarmupRules.minComparable}),
        comparable: base.length,
      );
    }

    final List<double> alfa = <double>[
      for (final WarmupReading r in base) r.alpha1,
    ];
    final List<double> battito = <double>[
      for (final WarmupReading r in base)
        r.heartRate + pendenza * (today.speed - r.speed),
    ];
    final double mediaA = _media(alfa);
    final double mediaH = _media(battito);
    final double calo = mediaA - today.alpha1;
    final double su = today.heartRate - mediaH;

    final bool alfaBassa =
        calo >= math.max(WarmupRules.alphaDropMin, _dev(alfa, mediaA));
    final bool battitoAlto =
        su >= math.max(WarmupRules.hrRiseMin, 1.5 * _dev(battito, mediaH));
    final int piu = su.round();

    if (alfaBassa && battitoAlto) {
      return WarmupVerdict(
        kind: WarmupVerdictKind.tired,
        message: tr('Oggi il cuore è stanco: battito {piu} più alto del solito a questo passo '
                     'e variabilità più bassa. Per la qualità non è giornata: ti consiglio un '
                     'lento.', <String, Object?>{'piu': piu}),
        alphaDrop: calo,
        hrRise: su,
        comparable: base.length,
      );
    }
    if (battitoAlto) {
      return WarmupVerdict(
        kind: WarmupVerdictKind.attention,
        message: tr("Battito un po' più alto del solito a questo passo, più {piu}. Se le gambe "
                     'rispondono, vai pure.', <String, Object?>{'piu': piu}),
        alphaDrop: calo,
        hrRise: su,
        comparable: base.length,
      );
    }
    if (alfaBassa) {
      return WarmupVerdict(
        kind: WarmupVerdictKind.attention,
        message: tr("Variabilità del battito un po' più bassa del solito. Se le gambe "
                     'rispondono, vai pure.'),
        alphaDrop: calo,
        hrRise: su,
        comparable: base.length,
      );
    }
    return WarmupVerdict(
      kind: WarmupVerdictKind.ok,
      message: tr('Riscaldamento fatto: cuore nella norma.'),
      alphaDrop: calo,
      hrRise: su,
      comparable: base.length,
    );
  }

  static double _media(List<double> v) =>
      v.reduce((double a, double b) => a + b) / v.length;

  static double _dev(List<double> v, double media) {
    double q = 0;
    for (final double x in v) {
      q += (x - media) * (x - media);
    }
    return math.sqrt(q / v.length);
  }
}

// ======================================================================
// archivio
// ======================================================================

/// I riscaldamenti misurati, in un file a parte.
class WarmupStore {
  const WarmupStore(this._storage);

  final StorageService? _storage;

  static const String fileName = 'riscaldamenti.json';

  /// Quante misure tenere: un anno abbondante di corse.
  static const int keep = 250;

  Future<List<WarmupReading>> load() async {
    final StorageService? s = _storage;
    if (s == null) return <WarmupReading>[];
    try {
      final String? raw = await s.readExtra(fileName);
      if (raw == null || raw.isEmpty) return <WarmupReading>[];
      final Object? j = jsonDecode(raw);
      if (j is! List) return <WarmupReading>[];
      return <WarmupReading>[
        for (final Object? e in j)
          if (WarmupReading.fromJson(e) != null) WarmupReading.fromJson(e)!,
      ];
    } catch (_) {
      // Un file rovinato vuol dire solo "si ricomincia a imparare".
      return <WarmupReading>[];
    }
  }

  Future<void> add(WarmupReading r) async {
    final StorageService? s = _storage;
    if (s == null) return;
    final List<WarmupReading> tutte = await load();
    tutte.removeWhere((WarmupReading x) => x.runStart == r.runStart);
    tutte.add(r);
    tutte.sort(
        (WarmupReading a, WarmupReading b) => a.runStart.compareTo(b.runStart));
    final List<WarmupReading> tenute = tutte.length > keep
        ? tutte.sublist(tutte.length - keep)
        : tutte;
    await s.writeExtra(
      fileName,
      jsonEncode(<Object>[for (final WarmupReading x in tenute) x.toJson()]),
    );
  }
}

/// COSA DICE LA VOCE ALLA FINE DEL RISCALDAMENTO
/// =============================================
///
/// Prima il perche' (il messaggio del giudice), poi la risposta secca: puoi
/// fare la seduta, oppure no e si sceglie sullo schermo. Chi corre non deve
/// interpretare niente: deve sentire "via libera" o "oggi la qualita' no".
class WarmupSpeech {
  const WarmupSpeech._();

  static String get go => tr('Via libera: oggi puoi fare la seduta.');
  static String get careful =>
      tr('Puoi fare la seduta, ma ascolta le gambe: se la prima ripetuta è dura, '
          'rallenta.');
  static String get stop =>
      tr('Oggi la qualità no. Scegli sullo schermo: lento, oppure seduta lo stesso.');
  static String get learning =>
      tr('Misura fatta, sto ancora imparando il tuo normale: vai con la seduta '
          'prevista.');

  /// La frase completa per un giudizio.
  static String forVerdict(WarmupVerdict v) {
    switch (v.kind) {
      case WarmupVerdictKind.ok:
        return tr('Riscaldamento fatto, cuore nella norma. {go}', <String, Object?>{'go': go});
      case WarmupVerdictKind.attention:
        return '${_senzaVaiPure(v.message)} $careful';
      case WarmupVerdictKind.tired:
        return '${v.message} $stop';
      case WarmupVerdictKind.learning:
        return learning;
    }
  }

  /// La frase quando la misura non e' riuscita: si dice, e si va avanti con
  /// la seduta, perche' una misura mancata non e' un segnale di stanchezza.
  static String forProblem(WarmupProblem? problem) {
    final String perche = switch (problem) {
      WarmupProblem.noisy || WarmupProblem.noRr =>
        tr("la fascia ha mandato battiti disturbati: inumidiscila e stringila un po'"),
      WarmupProblem.unsteady => tr('il passo era troppo vario'),
      WarmupProblem.walking => tr('eri troppo piano, quasi al passo'),
      WarmupProblem.tooShort || null => tr('il riscaldamento era troppo corto'),
    };
    return tr('Oggi non riesco a misurare il cuore: {perche}. Vai con la seduta '
               'prevista, ascoltando le gambe.', <String, Object?>{'perche': perche});
  }

  /// La frase per una corsa facile: niente seduta da fare o da saltare,
  /// solo come stai oggi, e cosa vuol dire per il lento.
  static String forVerdictEasy(WarmupVerdict v) {
    switch (v.kind) {
      case WarmupVerdictKind.ok:
        return tr('Controllo della forma: cuore nella norma. Oggi stai bene.');
      case WarmupVerdictKind.attention:
        return tr('Controllo della forma: {senzaVaiPure} Tieni il lento davvero facile.', <String, Object?>{'senzaVaiPure': _senzaVaiPure(v.message)});
      case WarmupVerdictKind.tired:
        // Il consiglio "per la qualita' non e' giornata" qui non serve: e'
        // gia' un lento.
        return tr('Controllo della forma: {senzaVaiPure} Oggi resta tranquillo: se ti senti '
                   'pesante, accorcia.', <String, Object?>{'senzaVaiPure': _senzaVaiPure(v.message.split(tr(' Per la ')).first)});
      case WarmupVerdictKind.learning:
        return tr('Controllo della forma fatto: sto ancora imparando il tuo normale.');
    }
  }

  /// La misura non riuscita, in una corsa facile.
  static String forProblemEasy(WarmupProblem? problem) {
    final String perche = switch (problem) {
      WarmupProblem.noisy || WarmupProblem.noRr =>
        tr('la fascia ha mandato battiti disturbati'),
      WarmupProblem.unsteady => tr('il passo era troppo vario'),
      WarmupProblem.walking => tr('eri troppo piano, quasi al passo'),
      WarmupProblem.tooShort || null => tr('i primi minuti erano troppo corti'),
    };
    return tr('Oggi non riesco a controllare la forma: {perche}.', <String, Object?>{'perche': perche});
  }

  static String _senzaVaiPure(String m) =>
      m.replaceAll(tr(' Se le gambe rispondono, vai pure.'), '').trim();
}
