import '../models/running_activity.dart';
import '../models/training_plan.dart';
import '../utils/giorni.dart';

/// LA QUALITA' FATTA IL GIORNO PRIMA
/// =================================
///
/// Succede spesso: il piano dice "lento" e si esce a fare le ripetute,
/// perche' oggi c'era tempo, il meteo era buono, le gambe giravano. Il giorno
/// dopo pero' il piano dice ancora "ripetute": rifarle vorrebbe dire due
/// qualita' attaccate, che e' proprio l'errore che il piano evita.
///
/// Quello che fa un allenatore e' semplice: si scambiano i due giorni. La
/// qualita' e' fatta (ieri), e oggi si corre il lento che c'era ieri. Qui si
/// fa lo stesso, ma chiedendo: l'app lo propone, l'atleta dice si' o no.
///
/// COME SI SALVA
/// -------------
/// Come le settimane del coach e la pausa, lo scambio non cambia il piano:
/// gli si appoggia sopra. Il piano si ricalcola sempre dalle sue regole, poi
/// si applicano gli scambi. Un "no, grazie" si salva anche lui, cosi' la
/// proposta non torna a ogni apertura.
class ScambioSedute {
  const ScambioSedute({
    required this.giornoFatto,
    required this.giornoPrevisto,
    this.rifiutato = false,
  });

  /// Il giorno in cui la qualita' e' stata corsa (al posto di un facile o del
  /// riposo).
  final DateTime giornoFatto;

  /// Il giorno in cui la qualita' era in programma.
  final DateTime giornoPrevisto;

  /// `true` se l'atleta ha detto di no: non si scambia niente, ma non si
  /// propone piu'.
  final bool rifiutato;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'fatto': _data(giornoFatto),
        'previsto': _data(giornoPrevisto),
        if (rifiutato) 'no': true,
      };

  static ScambioSedute? fromJson(Map<String, dynamic> json) {
    final DateTime? fatto = DateTime.tryParse(json['fatto'] as String? ?? '');
    final DateTime? previsto =
        DateTime.tryParse(json['previsto'] as String? ?? '');
    if (fatto == null || previsto == null) return null;
    return ScambioSedute(
      giornoFatto: soloGiorno(fatto),
      giornoPrevisto: soloGiorno(previsto),
      rifiutato: json['no'] as bool? ?? false,
    );
  }

  static String _data(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  bool riguarda(DateTime fatto, DateTime previsto) =>
      giorniFra(giornoFatto, fatto) == 0 &&
      giorniFra(giornoPrevisto, previsto) == 0;
}

/// Cosa proporre all'atleta.
class PropostaScambio {
  const PropostaScambio({
    required this.ieri,
    required this.oggi,
    required this.qualita,
    this.facile,
  });

  /// Il giorno in cui e' stata corsa la qualita'.
  final DateTime ieri;

  /// Il giorno in cui la qualita' era in programma.
  final DateTime oggi;

  /// La qualita' prevista oggi, che si considera fatta.
  final PlannedSession qualita;

  /// La seduta facile che c'era ieri e che oggi prende il suo posto. `null`
  /// se ieri era riposo: allora oggi si riposa.
  final PlannedSession? facile;

  ScambioSedute get scambio =>
      ScambioSedute(giornoFatto: ieri, giornoPrevisto: oggi);
}

class ScambioSeduteService {
  const ScambioSeduteService._();

  /// Il piano con gli scambi applicati: le sedute dei due giorni si
  /// scambiano la data. Gli scambi rifiutati non contano.
  static TrainingPlan? applica(
    TrainingPlan? piano,
    List<ScambioSedute> scambi,
  ) {
    final List<ScambioSedute> veri =
        scambi.where((ScambioSedute s) => !s.rifiutato).toList();
    if (piano == null || veri.isEmpty) return piano;
    final List<PlanWeek> settimane = <PlanWeek>[];
    for (final PlanWeek w in piano.weeks) {
      bool cambiata = false;
      final List<PlannedSession> sedute = <PlannedSession>[];
      for (final PlannedSession s in w.sessions) {
        DateTime data = s.date;
        for (final ScambioSedute x in veri) {
          if (giorniFra(x.giornoFatto, s.date) == 0) {
            data = x.giornoPrevisto;
            break;
          }
          if (giorniFra(x.giornoPrevisto, s.date) == 0) {
            data = x.giornoFatto;
            break;
          }
        }
        if (giorniFra(data, s.date) != 0) {
          cambiata = true;
          sedute.add(s.copyWith(date: data));
        } else {
          sedute.add(s);
        }
      }
      if (!cambiata) {
        settimane.add(w);
        continue;
      }
      sedute.sort(
          (PlannedSession a, PlannedSession b) => a.date.compareTo(b.date));
      settimane.add(w.copyWith(sessions: sedute));
    }
    return TrainingPlan(config: piano.config, weeks: settimane);
  }

  /// Se c'e' da proporre lo scambio oggi.
  ///
  /// Tutte queste devono essere vere:
  ///  - oggi c'e' in programma una qualita' (non una gara) e oggi non si e'
  ///    ancora corso;
  ///  - ieri si e' corsa una seduta che il classificatore riconosce come
  ///    qualita' ([eraQualita]), guardando i passi e non il programma;
  ///  - ieri il programma non aveva una qualita' (c'era un facile, un lungo o
  ///    il riposo): se la qualita' era prevista ieri, non c'e' niente da
  ///    scambiare;
  ///  - ieri e oggi sono nella stessa settimana del piano: lo scambio non
  ///    deve spostare sedute fra due settimane diverse;
  ///  - non e' gia' stato scambiato o rifiutato.
  static PropostaScambio? proponi({
    required TrainingPlan? piano,
    required List<RunningActivity> corse,
    required bool Function(RunningActivity) eraQualita,
    required List<ScambioSedute> scambi,
    DateTime? adesso,
  }) {
    if (piano == null) return null;
    final DateTime oggi = soloGiorno(adesso ?? DateTime.now());
    final DateTime ieri = piuGiorni(oggi, -1);

    for (final ScambioSedute s in scambi) {
      if (s.riguarda(ieri, oggi)) return null;
    }

    final List<PlannedSession> diOggi = piano.sessionsOn(oggi);
    PlannedSession? qualita;
    for (final PlannedSession s in diOggi) {
      if (s.isQuality && s.kind != SessionKind.race) qualita = s;
    }
    if (qualita == null) return null;

    bool corsoOggi = false;
    bool qualitaIeri = false;
    for (final RunningActivity a in corse) {
      final int g = giorniFra(a.startTime, oggi);
      if (g == 0) corsoOggi = true;
      if (g == 1 && eraQualita(a)) qualitaIeri = true;
    }
    if (corsoOggi || !qualitaIeri) return null;

    final List<PlannedSession> diIeri = piano.sessionsOn(ieri);
    PlannedSession? facile;
    for (final PlannedSession s in diIeri) {
      if (s.isQuality || s.kind == SessionKind.race) return null;
      facile ??= s;
    }

    final PlanWeek? settimana = piano.weekFor(oggi);
    if (settimana == null) return null;
    if (giorniFra(settimana.startDate, ieri) < 0) return null;

    return PropostaScambio(
      ieri: ieri,
      oggi: oggi,
      qualita: qualita,
      facile: facile,
    );
  }
}
