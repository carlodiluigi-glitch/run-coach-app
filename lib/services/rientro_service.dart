import '../models/training_plan.dart';
import '../utils/giorni.dart';
import '../l10n/lingua.dart';

/// LA PAUSA DEL PIANO E IL RIENTRO
/// ===============================
///
/// Ci si ferma per un'influenza o per un dolore, e il piano non lo sa: il
/// giorno dopo propone le ripetute come se niente fosse. Chi le fa rischia di
/// ricadere; chi non le fa si ritrova con un piano che non c'entra piu' niente
/// con le sue gambe.
///
/// Qui il piano si mette in pausa, e alla ripresa si appoggia sopra un
/// **rientro graduale** che dipende da quanto e' durato lo stop. Le regole
/// sono quelle classiche del ritorno dopo una sosta (Daniels): fino a tre
/// giorni non si perde niente; da una a quattro settimane si riparte da
/// meta' del carico e si sale; oltre il mese si ricostruisce.
///
///  | stop          | settimane di rientro | volume              | qualita'            |
///  |---------------|----------------------|---------------------|---------------------|
///  | fino a 3 gg   | nessuna              | 100%                | come da piano       |
///  | 4-7 gg        | 1                    | 75%                 | nessuna             |
///  | 8-14 gg       | 2                    | 60%, 80%            | 0, poi 1            |
///  | 15-28 gg      | 3                    | 50%, 70%, 85%       | 0, 0, 1             |
///  | oltre 28 gg   | 4                    | 40%, 55%, 70%, 85%  | 0, 0, 0, 1          |
///
/// Dopo un infortunio si aggiunge una settimana in testa, la piu' leggera:
/// il tessuto che ha fatto male e' l'ultimo a tornare pronto, anche quando
/// il fiato c'e' gia'.
///
/// Il piano non viene riscritto: come le settimane del coach, la pausa gli si
/// appoggia sopra. Togliere la pausa riporta il piano com'era.

/// Perche' ci si e' fermati.
enum MotivoPausa { malattia, infortunio, altro }

extension MotivoPausaInfo on MotivoPausa {
  String get nome {
    switch (this) {
      case MotivoPausa.malattia:
        return tr('Malattia');
      case MotivoPausa.infortunio:
        return tr('Infortunio');
      case MotivoPausa.altro:
        return tr('Altro');
    }
  }

  static MotivoPausa fromStorage(String? s) {
    for (final MotivoPausa m in MotivoPausa.values) {
      if (m.name == s) return m;
    }
    return MotivoPausa.altro;
  }
}

/// Una pausa del piano: da quando, fino a quando (null = ancora fermo).
class PausaPiano {
  const PausaPiano({required this.dal, this.al, required this.motivo});

  /// Il primo giorno senza correre.
  final DateTime dal;

  /// Il giorno in cui si riprende; `null` finche' sei fermo.
  final DateTime? al;

  final MotivoPausa motivo;

  bool get inCorso => al == null;

  /// Giorni di stop: da [dal] al giorno prima della ripresa (o a [oggi]).
  int giorniDiStop(DateTime oggi) {
    final DateTime fine = al ?? piuGiorni(oggi, 1);
    final int g = giorniFra(dal, fine);
    return g < 0 ? 0 : g;
  }

  PausaPiano riprendi(DateTime giorno) =>
      PausaPiano(dal: dal, al: soloGiorno(giorno), motivo: motivo);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'dal': soloGiorno(dal).toIso8601String(),
        if (al != null) 'al': soloGiorno(al!).toIso8601String(),
        'motivo': motivo.name,
      };

  static PausaPiano? fromJson(Map<String, dynamic> j) {
    final DateTime? dal = DateTime.tryParse(j['dal'] as String? ?? '');
    if (dal == null) return null;
    final DateTime? al = DateTime.tryParse(j['al'] as String? ?? '');
    return PausaPiano(
      dal: soloGiorno(dal),
      al: al == null ? null : soloGiorno(al),
      motivo: MotivoPausaInfo.fromStorage(j['motivo'] as String?),
    );
  }
}

/// Una settimana del rientro: quanto volume e quante qualita'.
class SettimanaRientro {
  const SettimanaRientro(this.volume, this.qualita);

  /// Frazione del volume previsto dal piano (0.4 = 40%).
  final double volume;

  /// Quante sedute di qualita' si tengono (le altre diventano lenti).
  final int qualita;
}

class RientroService {
  const RientroService();

  /// Le settimane di rientro per [giorni] di stop.
  List<SettimanaRientro> schema(int giorni, MotivoPausa motivo) {
    List<SettimanaRientro> s;
    if (giorni <= 3) {
      s = const <SettimanaRientro>[];
    } else if (giorni <= 7) {
      s = const <SettimanaRientro>[SettimanaRientro(0.75, 0)];
    } else if (giorni <= 14) {
      s = const <SettimanaRientro>[
        SettimanaRientro(0.60, 0),
        SettimanaRientro(0.80, 1),
      ];
    } else if (giorni <= 28) {
      s = const <SettimanaRientro>[
        SettimanaRientro(0.50, 0),
        SettimanaRientro(0.70, 0),
        SettimanaRientro(0.85, 1),
      ];
    } else {
      s = const <SettimanaRientro>[
        SettimanaRientro(0.40, 0),
        SettimanaRientro(0.55, 0),
        SettimanaRientro(0.70, 0),
        SettimanaRientro(0.85, 1),
      ];
    }
    if (motivo == MotivoPausa.infortunio && giorni > 3) {
      final double primo = s.isEmpty ? 0.75 : s.first.volume;
      s = <SettimanaRientro>[
        SettimanaRientro((primo - 0.15).clamp(0.3, 1.0), 0),
        ...s,
      ];
    }
    return s;
  }

  /// In che giorno finisce il rientro (escluso); `null` se non c'e' rientro
  /// o se la pausa e' ancora in corso.
  DateTime? fineRientro(PausaPiano p) {
    final DateTime? al = p.al;
    if (al == null) return null;
    final int n = schema(p.giorniDiStop(al), p.motivo).length;
    return n == 0 ? null : piuGiorni(al, n * 7);
  }

  /// La settimana di rientro in cui cade [giorno] (da 0), o `null`.
  int? settimanaDiRientro(PausaPiano p, DateTime giorno) {
    final DateTime? al = p.al;
    final DateTime? fine = fineRientro(p);
    if (al == null || fine == null) return null;
    final int g = giorniFra(al, giorno);
    if (g < 0 || giorniFra(giorno, fine) <= 0) return null;
    return g ~/ 7;
  }

  /// `true` se in [giorno] la forza va lasciata stare: durante lo stop e
  /// nella prima settimana di rientro.
  bool senzaForza(PausaPiano? p, DateTime giorno) {
    if (p == null) return false;
    final int dallInizio = giorniFra(p.dal, giorno);
    if (dallInizio < 0) return false;
    final DateTime? al = p.al;
    if (al == null) return true;
    final int dallaRipresa = giorniFra(al, giorno);
    return dallaRipresa < 0 ||
        (dallaRipresa < 7 && p.giorniDiStop(al) > 3);
  }

  /// Il piano con la pausa appoggiata sopra.
  ///
  /// - Dal primo giorno di stop alla ripresa (o per sempre, se sei ancora
  ///   fermo) le sedute spariscono.
  /// - Nelle settimane di rientro: le qualita' oltre quelle permesse
  ///   diventano lenti, e tutte le distanze e i tempi scendono al volume
  ///   della settimana. Le gare restano: quelle le decidi tu.
  TrainingPlan applica(TrainingPlan plan, PausaPiano? p) {
    if (p == null) return plan;
    final DateTime? al = p.al;
    final int stop = al == null ? 0 : p.giorniDiStop(al);
    final List<SettimanaRientro> rientro =
        al == null ? const <SettimanaRientro>[] : schema(stop, p.motivo);

    bool ferma(DateTime d) =>
        giorniFra(p.dal, d) >= 0 && (al == null || giorniFra(d, al) > 0);

    final List<PlanWeek> settimane = <PlanWeek>[];
    for (final PlanWeek w in plan.weeks) {
      final List<PlannedSession> sedute = <PlannedSession>[];
      String? nota;
      // Quante qualita' gia' tenute, per settimana di rientro.
      final Map<int, int> tenute = <int, int>{};
      for (final PlannedSession s in w.sessions) {
        if (ferma(s.date)) {
          nota = al == null
              ? tr('Piano in pausa ({toLowerCase})', <String, Object?>{'toLowerCase': p.motivo.nome.toLowerCase()})
              : tr('Ferma per {toLowerCase}: {stop} giorni', <String, Object?>{'toLowerCase': p.motivo.nome.toLowerCase(), 'stop': stop});
          continue;
        }
        final int? r = al == null ? null : _indice(al, s.date, rientro.length);
        if (r == null) {
          sedute.add(s);
          continue;
        }
        final SettimanaRientro sr = rientro[r];
        nota = tr('Rientro dopo {stop} giorni di stop · settimana {r} di {rientro} · '
                   '{sr}%{sr2}', <String, Object?>{'stop': stop, 'r': r + 1, 'rientro': rientro.length, 'sr': (sr.volume * 100).round(), 'sr2': sr.qualita == 0 ? tr(', niente qualità') : ''});
        if (s.kind == SessionKind.race) {
          sedute.add(s);
          continue;
        }
        if (s.isQuality) {
          final int gia = tenute[r] ?? 0;
          if (gia < sr.qualita) {
            tenute[r] = gia + 1;
            sedute.add(s);
            continue;
          }
          sedute.add(_lentoAlPosto(s, sr.volume));
          continue;
        }
        sedute.add(_ridotta(s, sr.volume));
      }
      settimane.add(
        nota == null ? w : w.copyWith(sessions: sedute, note: nota),
      );
    }
    return TrainingPlan(config: plan.config, weeks: settimane);
  }

  static int? _indice(DateTime al, DateTime d, int n) {
    final int g = giorniFra(al, d);
    if (g < 0) return null;
    final int i = g ~/ 7;
    return i < n ? i : null;
  }

  static PlannedSession _ridotta(PlannedSession s, double f) {
    final double? m = s.distanceMeters;
    final int? sec = s.durationSeconds;
    return s.copyWith(
      distanceMeters: m == null ? null : (m * f / 100).round() * 100.0,
      durationSeconds: sec == null ? null : (sec * f / 60).round() * 60,
      detail: tr('Rientro: {f}% del previsto. {detail}', <String, Object?>{'f': (f * 100).round(), 'detail': s.detail}),
      clearWorkout: true,
    );
  }

  static PlannedSession _lentoAlPosto(PlannedSession s, double f) {
    // Un lento della stessa durata della seduta, ridotta come il resto; se
    // la seduta non dice quanto dura, 40 minuti.
    final int base = s.durationSeconds ?? 2400;
    final int secondi = ((base * f) / 60).round().clamp(20, 70) * 60;
    return PlannedSession(
      date: s.date,
      kind: SessionKind.easy,
      title: tr('Lento di rientro {secondi} minuti', <String, Object?>{'secondi': secondi ~/ 60}),
      detail: tr('Al posto di "{title}": nel rientro il veloce aspetta. Tutto facile, devi '
                  'poter parlare.', <String, Object?>{'title': s.title}),
      durationSeconds: secondi,
    );
  }
}
