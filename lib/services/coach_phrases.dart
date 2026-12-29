import 'dart:math';

import '../models/user_settings.dart';
import '../utils/speech_formatters.dart';
import '../l10n/lingua.dart';

/// Tutte le frasi del coach vocale, centralizzate in un unico posto.
///
/// Per aggiungere o modificare le frasi basta intervenire qui: la logica di
/// riproduzione (`AudioCoachService`) e quella dell'allenamento
/// (`WorkoutEngine`) non vanno toccate.
///
/// Le personalita' disponibili sono definite in [CoachPersonality]. Nessuna
/// frase fa riferimento a film, personaggi o marchi protetti, e nessuna
/// contiene insulti o contenuti discriminatori: il "Sergente" e' duro e
/// ironico, mai offensivo.
class CoachPhrases {
  CoachPhrases(this.personality, {Random? random, this.athleteName = ''})
      : _random = random ?? Random();

  final CoachPersonality personality;

  /// Il nome dell'atleta, se l'ha dato. Vuoto se ha preferito non dirlo.
  ///
  /// Viene usato **solo alla partenza**. Un coach che ti chiama per nome a
  /// ogni chilometro diventa insopportabile dopo dieci minuti: il nome serve
  /// a far capire che sta parlando a te, e per quello basta una volta.
  final String athleteName;

  final Random _random;

  /// ", Carlo" - oppure niente, se il nome non c'e'. Si incolla dentro la
  /// frase, non dopo: "Partenza, Carlo." suona come una persona, "Partenza.
  /// Carlo." suona come un elenco.
  String get _vocativo => athleteName.trim().isEmpty ? '' : ', ${athleteName.trim()}';

  String _pick(List<String> options) {
    if (options.isEmpty) return '';
    if (options.length == 1) return options.first;
    return options[_random.nextInt(options.length)];
  }

  List<String> _byPersonality({
    required List<String> normal,
    required List<String> motivational,
    required List<String> sergeant,
  }) {
    switch (personality) {
      case CoachPersonality.normal:
        return normal;
      case CoachPersonality.motivational:
        return motivational;
      case CoachPersonality.sergeant:
        return sergeant;
    }
  }

  // ------------------------------------------------------------------ avvio
  String start() => _pick(_byPersonality(
        normal: <String>[
          tr('Partenza{vocativo}.', <String, Object?>{'vocativo': _vocativo}),
          tr('Si comincia{vocativo}.', <String, Object?>{'vocativo': _vocativo}),
          tr('Via{vocativo}. Buon allenamento.', <String, Object?>{'vocativo': _vocativo}),
        ],
        motivational: <String>[
          tr('Partenza{vocativo}! Buon allenamento.', <String, Object?>{'vocativo': _vocativo}),
          tr('Si parte{vocativo}. Goditela.', <String, Object?>{'vocativo': _vocativo}),
          tr('Eccoci{vocativo}. Questa è la parte facile: sei già uscito.', <String, Object?>{'vocativo': _vocativo}),
          tr('Via{vocativo}! Un passo alla volta.', <String, Object?>{'vocativo': _vocativo}),
        ],
        sergeant: <String>[
          tr('Si parte{vocativo}. Niente scuse.', <String, Object?>{'vocativo': _vocativo}),
          tr('Partenza{vocativo}. Voglio vedere impegno.', <String, Object?>{'vocativo': _vocativo}),
          tr('In piedi e via{vocativo}. Il piano non si corre da solo.', <String, Object?>{'vocativo': _vocativo}),
          tr('Si comincia{vocativo}. Vediamo se oggi fai sul serio.', <String, Object?>{'vocativo': _vocativo}),
        ],
      ));

  String freeRunStart() => _pick(_byPersonality(
        normal: <String>[
          tr('Corsa libera avviata{vocativo}.', <String, Object?>{'vocativo': _vocativo}),
          tr('Corsa libera{vocativo}. Registro tutto.', <String, Object?>{'vocativo': _vocativo}),
          tr('Si parte{vocativo}. Nessun programma, solo chilometri.', <String, Object?>{'vocativo': _vocativo}),
        ],
        motivational: <String>[
          tr('Corsa libera{vocativo}. Divertiti e resta sciolto.', <String, Object?>{'vocativo': _vocativo}),
          tr('Corsa libera{vocativo}. Oggi decidi tu.', <String, Object?>{'vocativo': _vocativo}),
          tr('Via{vocativo}. Ascolta le gambe e lascia andare la testa.', <String, Object?>{'vocativo': _vocativo}),
        ],
        sergeant: <String>[
          tr('Corsa libera{vocativo}. Vediamo cosa sai fare.', <String, Object?>{'vocativo': _vocativo}),
          tr('Nessun programma{vocativo}. Non è una scusa per passeggiare.', <String, Object?>{'vocativo': _vocativo}),
          tr('Corsa libera{vocativo}. Decidi tu, ma decidi qualcosa.', <String, Object?>{'vocativo': _vocativo}),
        ],
      ));

  // ------------------------------------------------ i primi metri
  /// Il richiamo a non partire forte, qualche centinaio di metri dopo il via.
  ///
  /// PERCHE' ESISTE
  /// --------------
  /// Perche' e' l'errore piu' comune di chi corre da solo, ed e' anche quello
  /// che nessuno gli fa notare. In gruppo qualcuno te lo dice; da soli i primi
  /// cinquecento metri si corrono sempre troppo forte, perche' le gambe sono
  /// fresche e il fiato non si e' ancora fatto sentire. Il conto arriva al
  /// settimo chilometro, quando sembra una giornata storta e invece era solo
  /// una partenza sbagliata.
  ///
  /// Arriva una volta sola, e presto: dopo e' tardi, il danno e' fatto.
  String doNotStartTooFast() => _pick(_byPersonality(
        normal: <String>[
          tr('Primi metri. Non partire forte: il tempo si guadagna alla fine.'),
          tr('Tieni il freno adesso. Le gambe fresche ingannano.'),
          tr("Parti piano. Oggi i conti si fanno all'ultimo chilometro."),
        ],
        motivational: <String>[
          tr("Piano all'inizio: così alla fine ne hai ancora."),
          tr('Non farti ingannare dalle gambe fresche. Il bello viene dopo.'),
          tr('Tranquillo nei primi metri. Chi parte piano arriva forte.'),
        ],
        sergeant: <String>[
          tr('Rallenta. Partire forte non è coraggio, è inesperienza.'),
          tr('Freno. Tutti partono forte, quasi nessuno finisce bene.'),
          tr('Piano adesso. Il conto lo paghi dopo, e lo paghi caro.'),
        ],
      ));

  String paused() => tr('Allenamento in pausa.');

  String resumed() => _pick(_byPersonality(
        normal: <String>[tr('Riprendiamo.')],
        motivational: <String>[tr('Si riparte, forza!')],
        sergeant: <String>[tr('Pausa finita. Si riparte.')],
      ));

  String stopped() => tr('Registrazione terminata.');

  // ------------------------------------------------------------------- step
  /// Annuncio di inizio fase, es. "Riscaldamento, quindici minuti."
  String stepStart({
    required String typeLabel,
    required String goalLabel,
    int? repetitionIndex,
    int? repetitionTotal,
  }) {
    final StringBuffer buffer = StringBuffer();
    buffer.write(typeLabel);
    if (repetitionIndex != null &&
        repetitionTotal != null &&
        repetitionTotal > 1) {
      buffer.write(tr(', ripetizione {repetitionIndex} di {repetitionTotal}', <String, Object?>{'repetitionIndex': repetitionIndex, 'repetitionTotal': repetitionTotal}));
    }
    buffer.write(', $goalLabel.');
    return buffer.toString();
  }

  String go() => _pick(_byPersonality(
        normal: <String>[tr('Vai.')],
        motivational: <String>[tr('Vai! Dai il meglio.'), tr('Vai, ci sei!')],
        sergeant: <String>[tr('Vai! Muoviti!'), tr('Vai. Adesso si fa sul serio.')],
      ));

  /// Countdown: 10, 5, 3, 2, 1 secondi.
  String countdown(int seconds) {
    switch (seconds) {
      case 10:
        return tr('Tra dieci secondi si cambia.');
      case 5:
        return tr('Cinque.');
      case 3:
        return tr('Tre.');
      case 2:
        return tr('Due.');
      case 1:
        return tr('Uno.');
      default:
        return tr('Tra {seconds} secondi.', <String, Object?>{'seconds': seconds});
    }
  }

  /// Il passo dei primi 300 metri di una ripetuta lunga.
  ///
  /// E' il numero da prendere come riferimento per il resto della ripetuta:
  /// detto una volta, presto, quando c'e' ancora tutta la ripetuta per
  /// tenerlo. Se c'e' un obiettivo e ci si e' lontani, si dice anche quello;
  /// se ci si e' dentro, basta dire di tenerlo.
  String openingPace({
    required int meters,
    required String paceLabel,
    String? targetLabel,
  }) {
    final String base = tr('Primi {meters} metri a {paceLabel}.', <String, Object?>{'meters': meters, 'paceLabel': paceLabel});
    if (targetLabel != null) return tr('{base} Obiettivo {targetLabel}.', <String, Object?>{'base': base, 'targetLabel': targetLabel});
    return tr('{base} Tieni questo passo.', <String, Object?>{'base': base});
  }

  String lastMeters(int meters) => _pick(_byPersonality(
        normal: <String>[tr('Ultimi {meters} metri.', <String, Object?>{'meters': meters})],
        motivational: <String>[
          tr('Ultimi {meters} metri, tieni duro!', <String, Object?>{'meters': meters}),
          tr('Solo {meters} metri, resisti!', <String, Object?>{'meters': meters}),
        ],
        sergeant: <String>[
          tr('Ultimi {meters} metri. Non mollare adesso.', <String, Object?>{'meters': meters}),
          tr('{meters} metri. Stringi i denti.', <String, Object?>{'meters': meters}),
        ],
      ));

  /// La frase di fine allenamento: un complimento e una coda che cambia.
  ///
  /// PERCHE' DUE PEZZI INVECE DI UNO
  /// -------------------------------
  /// Perche' il complimento e' questione di carattere - il sergente non dice
  /// "bravo" come il motivatore - mentre la coda e' questione di fatti, e i
  /// fatti sono gli stessi per tutti e tre. Tenendoli separati si ottengono
  /// decine di frasi diverse da due elenchi corti, invece di dover scrivere
  /// tre volte le stesse cose.
  ///
  /// E' il momento in cui l'atleta ascolta davvero: ha finito, e' contento, e
  /// sta ancora camminando. Sprecarlo con "allenamento completato" e basta
  /// era un peccato.
  String workoutCompleted() {
    final String complimento = _pick(_byPersonality(
      normal: <String>[
        tr('Allenamento completato.'),
        tr('Seduta finita.'),
        tr('Fatto.'),
      ],
      motivational: <String>[
        tr('Allenamento completato. Ottimo lavoro!'),
        tr('Fatto! Grande allenamento.'),
        tr('Finito, e bene. Bravo.'),
        tr('Chiuso. Questa te la sei guadagnata.'),
      ],
      sergeant: <String>[
        tr('Allenamento completato. Per oggi può bastare.'),
        tr('Finito. Non era male.'),
        tr('Fatto. Domani se ne riparla.'),
        tr('Chiuso. Hai fatto il tuo.'),
      ],
    ));
    return '$complimento ${_pick(_codeDiChiusura)}';
  }

  /// Le code della frase finale: meta' promemoria pratici, meta' mestiere.
  ///
  /// Niente qui dentro e' inventato per fare scena: il lento piano, il
  /// recupero che vale quanto il carico, la distribuzione ottanta-venti e la
  /// cadenza che cede prima del passo sono le stesse quattro cose su cui e'
  /// costruito il motore di allenamento di questa applicazione. Il coach dice
  /// a voce quello che il piano fa in silenzio.
  /// Una funzione e non una costante: le frasi seguono la lingua dell'app.
  static List<String> get _codeDiChiusura => <String>[
    // -- promemoria pratici
    tr('Ricorda di bere: la sete arriva dopo, la disidratazione prima.'),
    tr('Due minuti di allungamento adesso valgono più di dieci domani.'),
    tr('Segna come è andata: la fatica di oggi spiega la corsa di giovedì.'),
    tr('Controlla i chilometri delle scarpe, ogni tanto.'),
    tr("Mangia qualcosa nella prossima mezz'ora, se puoi."),
    // -- il mestiere
    tr('Il lento serve a costruire il motore, non a stancarti: quando è lento, '
        'corrilo piano davvero.'),
    tr("Il recupero non è tempo perso: l'adattamento avviene adesso, non durante."),
    tr('Quello che conta non è la singola seduta, è la somma di tre settimane.'),
    tr("Piano quasi sempre e forte ogni tanto: il medio tutti i giorni è l'errore "
        'più comune.'),
    tr('Quando sei stanco la cadenza cede prima del passo: è il segnale più '
        'onesto che hai.'),
    tr('Un giorno storto non cancella un mese buono.'),
    tr("Dormire è la parte dell'allenamento che nessuno si ricorda di fare."),
  ];

  // ------------------------------------------------------------------- lap
  /// Annuncio di fine giro.
  ///
  /// Le etichette arrivano gia' in forma pronunciabile da
  /// `utils/speech_formatters.dart` (es. "cinque e ventitre al chilometro"):
  /// qui si compone solo la frase.
  ///
  /// [paceLabel] puo' essere `null` quando il passo non e' attendibile: in quel
  /// caso non viene annunciato nessun numero, invece di inventarlo.
  String lapCompleted({
    required int lapNumber,
    required String distanceLabel,
    required String timeLabel,
    String? paceLabel,
  }) {
    final StringBuffer buffer = StringBuffer();
    buffer.write(tr('Giro {lapNumber}. {distanceLabel} in {timeLabel}.', <String, Object?>{'lapNumber': lapNumber, 'distanceLabel': distanceLabel, 'timeLabel': timeLabel}));
    if (paceLabel != null) {
      buffer.write(tr(' Passo {paceLabel}.', <String, Object?>{'paceLabel': paceLabel}));
    }
    return buffer.toString();
  }

  /// L'annuncio completo di fine giro.
  ///
  /// PERCHE' NON DICE PIU' "PASSO CINQUE E DIECI" DOPO "UN CHILOMETRO IN
  /// CINQUE E DIECI"
  /// -------------------------------------------------------------------
  /// Perche' su un giro da un chilometro quelle due frasi sono lo stesso
  /// numero detto due volte. Il passo si annuncia solo quando il giro **non**
  /// e' della lunghezza standard - un parziale chiuso a mano, una ripetuta da
  /// 400 metri - cioe' quando il tempo da solo non basta a capire l'andatura.
  ///
  /// PERCHE' IL CONFRONTO COL GIRO PRIMA VIENE SUBITO DOPO
  /// -----------------------------------------------------
  /// Perche' e' l'unica informazione su cui si puo' ancora agire. Il tempo del
  /// chilometro appena fatto e' storia; "quattro secondi piu' lento" dice cosa
  /// fare nel chilometro che comincia adesso, mentre si e' ancora in tempo.
  ///
  /// [deltaSeconds] e' positivo se questo giro e' stato **piu' lento**.
  /// La prima lettera maiuscola.
  ///
  /// Le etichette arrivano in minuscolo perche' nascono in mezzo a una frase
  /// ("in un chilometro"), ma qui a volte una frase ci comincia. Non cambia
  /// come suona - cambia che la frase e' scritta giusta, e un giorno queste
  /// stringhe finiranno anche sullo schermo.
  static String _maiuscola(String testo) {
    if (testo.isEmpty) return testo;
    return testo[0].toUpperCase() + testo.substring(1);
  }

  String lapFull({
    required int lapNumber,
    required String distanceLabel,
    required String timeLabel,
    required bool standardLength,
    String? paceLabel,
    double? deltaSeconds,
    String? totalDistanceLabel,
    String? totalTimeLabel,
    int? cadence,
    int? heartRate,
    String? remainingLabel,
  }) {
    final StringBuffer b = StringBuffer();
    b.write(tr('Giro {lapNumber}. {maiuscola} in {timeLabel}.', <String, Object?>{'lapNumber': lapNumber, 'maiuscola': _maiuscola(distanceLabel), 'timeLabel': timeLabel}));
    if (!standardLength && paceLabel != null) {
      b.write(tr(' Passo {paceLabel}.', <String, Object?>{'paceLabel': paceLabel}));
    }

    if (deltaSeconds != null) {
      final int scarto = deltaSeconds.round();
      // Sotto i due secondi non e' un cambio di passo, e' rumore: annunciarlo
      // farebbe correggere l'andatura a chi sta gia' andando giusto. Per
      // questo il singolare non serve: il numero piu' piccolo che esce e' due.
      if (scarto.abs() < 2) {
        b.write(tr(' Stesso passo di prima.'));
      } else if (scarto < 0) {
        b.write(tr(' {maiuscola} secondi più veloce.', <String, Object?>{'maiuscola': _maiuscola(spokenNumber(scarto.abs()))}));
      } else {
        b.write(tr(' {maiuscola} secondi più lento.', <String, Object?>{'maiuscola': _maiuscola(spokenNumber(scarto))}));
      }
    }

    if (cadence != null) {
      b.write(tr(' Cadenza {cadence}.', <String, Object?>{'cadence': cadence}));
    }

    if (heartRate != null) {
      b.write(tr(' Battito medio {heartRate}.', <String, Object?>{'heartRate': heartRate}));
    }

    if (totalDistanceLabel != null && totalTimeLabel != null) {
      b.write(tr(' Totale {totalDistanceLabel} in {totalTimeLabel}.', <String, Object?>{'totalDistanceLabel': totalDistanceLabel, 'totalTimeLabel': totalTimeLabel}));
    }

    if (remainingLabel != null) {
      b.write(' $remainingLabel');
    }

    return b.toString();
  }

  /// Annuncio di fine fase in un allenamento programmato.
  ///
  /// Serve a sentire subito il tempo della ripetuta appena chiusa, senza
  /// guardare il telefono. Viene detto prima dell'annuncio della fase nuova.
  String stepCompleted({
    required String stepLabel,
    required String distanceLabel,
    required String timeLabel,
    String? paceLabel,
    int? heartRate,
  }) {
    final StringBuffer buffer = StringBuffer();
    buffer.write(tr('{stepLabel}: {distanceLabel} in {timeLabel}.', <String, Object?>{'stepLabel': stepLabel, 'distanceLabel': distanceLabel, 'timeLabel': timeLabel}));
    if (paceLabel != null) {
      buffer.write(tr(' Passo {paceLabel}.', <String, Object?>{'paceLabel': paceLabel}));
    }
    if (heartRate != null) {
      buffer.write(tr(' Battito medio {heartRate}.', <String, Object?>{'heartRate': heartRate}));
    }
    return buffer.toString();
  }

  // ---------------------------------------------------------- avvisi ritmo
  String tooSlow() => _pick(_byPersonality(
        normal: <String>[tr('Stai rallentando.')],
        motivational: <String>[
          tr('Stai rallentando, riprendi il ritmo!'),
          tr("Un po' più di spinta, puoi farcela."),
        ],
        sergeant: <String>[
          tr('Muoviti, stai perdendo il ritmo.'),
          tr('Questo passo non basta.'),
          tr('Così non ci siamo. Accelera.'),
        ],
      ));

  String tooFast() => _pick(_byPersonality(
        normal: <String>[tr('Stai andando troppo forte.')],
        motivational: <String>[
          tr('Troppo veloce, gestisci le energie.'),
          tr('Rallenta un attimo, ne avrai bisogno dopo.'),
        ],
        sergeant: <String>[
          tr('Troppo forte. Così scoppi prima della fine.'),
          tr('Frena. Non serve bruciarsi adesso.'),
        ],
      ));

  String backOnTarget() => _pick(_byPersonality(
        normal: <String>[tr('Ritmo corretto.')],
        motivational: <String>[tr('Ritmo corretto, così va benissimo!')],
        sergeant: <String>[tr('Ritmo corretto. Adesso tienilo.')],
      ));

  // ------------------------------------------------------ incoraggiamenti
  String encouragementRepetition(int index, int total) {
    final int left = total - index;
    if (left <= 0) return workoutCompleted();
    return _pick(_byPersonality(
      normal: <String>[tr('Ripetizione {index} di {total}.', <String, Object?>{'index': index, 'total': total})],
      motivational: <String>[
        tr('Ripetizione {index} di {total}, stai andando bene!', <String, Object?>{'index': index, 'total': total}),
        tr('Siamo a {index} su {total}, continua così!', <String, Object?>{'index': index, 'total': total}),
      ],
      sergeant: <String>[
        tr('Ripetizione {index} di {total}. Mancano {left} ripetute.', <String, Object?>{'index': index, 'total': total, 'left': left}),
        tr('Forza, mancano solo {left} ripetute.', <String, Object?>{'left': left}),
      ],
    ));
  }
}
