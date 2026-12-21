import '../data/esercizi_forza.dart';
import '../models/forza.dart';
import '../models/training_plan.dart';

/// LE SEDUTE DI FORZA E IL LORO POSTO NEL PIANO
/// =============================================
///
/// Tre tipi di seduta a rotazione (Forza, Molla, Stabilita'), tre livelli.
/// Il piano ne mette:
///
///  - Costruzione: 2 a settimana, Forza + Stabilita'; livello 1, poi 2.
///  - Sviluppo: 2, Forza + Molla, livello 2.
///  - Specifico: 2 corte (si mantiene, non si accumula).
///  - Scarico finale: 1 Molla corta, mai negli ultimi 5 giorni prima della
///    gara.
///  - Settimana di scarico (ogni quarta): 1 sola, corta.
///  - Mantenimento: 1 a settimana, alternando Forza e Molla.
///
/// La forza non toglie chilometri: si aggiunge alla corsa. E non va mai il
/// giorno prima delle ripetute, del lungo o di una gara, quando le gambe
/// servono fresche. Va dopo un lento, oppure in un giorno di riposo.
class ForzaService {
  const ForzaService();

  static Esercizio esercizio(String id) =>
      eserciziForza.firstWhere((Esercizio e) => e.id == id);

  /// Gli esercizi di ogni seduta, per tipo e livello.
  /// Cinque esercizi per seduta; la versione corta tiene i primi quattro.
  /// I tre livelli insieme usano tutta la libreria.
  static const Map<TipoForza, List<List<String>>> schede =
      <TipoForza, List<List<String>>>{
    TipoForza.forza: <List<String>>[
      <String>['affondi_indietro', 'ponte', 'stacco_una_gamba', 'punte_soleo', 'plank_laterale'],
      <String>['squat_bulgaro', 'step_down', 'ponte_una_gamba', 'punte_una_gamba', 'plank_laterale_gamba'],
      <String>['squat_una_gamba', 'squat_bulgaro', 'curl_asciugamano', 'punte_una_gamba', 'copenhagen'],
    ],
    TipoForza.molla: <List<String>>[
      <String>['punte_tese', 'step_up', 'tenuta_punte', 'wall_sit', 'dead_bug'],
      <String>['pogo', 'skip', 'punte_soleo', 'atterraggio', 'tenuta_affondo'],
      <String>['pogo', 'saltelli_una_gamba', 'balzi', 'punte_una_gamba', 'wall_sit'],
    ],
    TipoForza.stabilita: <List<String>>[
      <String>['plank_laterale', 'conchiglia', 'affondo_laterale', 'bird_dog', 'plank'],
      <String>['plank_laterale_gamba', 'affondo_laterale', 'buongiorno', 'bird_dog', 'scalatore'],
      <String>['copenhagen', 'reverse_nordic', 'plank_laterale_gamba', 'curl_asciugamano', 'scalatore'],
    ],
  };

  /// La seduta pronta da fare.
  ///
  /// Corta: 4 esercizi e una serie in meno (minimo 2). Recupero 30 s fra le
  /// serie, 45 s se l'esercizio e' un salto (i salti vogliono gambe fresche).
  SedutaForza seduta(TipoForza tipo, int livello, {bool corta = false}) {
    final int l = livello.clamp(1, 3);
    final List<String> ids = schede[tipo]![l - 1];
    final List<String> scelti = corta ? ids.take(4).toList() : ids;
    return SedutaForza(
      tipo: tipo,
      livello: l,
      corta: corta,
      riscaldamentoSecondi: corta ? 120 : 180,
      blocchi: <BloccoForza>[
        for (final String id in scelti)
          BloccoForza(
            esercizio: esercizio(id),
            serie: corta
                ? (esercizio(id).serie - 1).clamp(2, 5)
                : esercizio(id).serie,
            recuperoSecondi:
                esercizio(id).famiglia == Famiglia.salti ? 45 : 30,
          ),
      ],
    );
  }

  /// Quante sedute di forza in una settimana del piano, e di che tipo.
  List<(TipoForza, bool)> _cosaFare(
    PlanWeek week,
    RaceGoal goal,
    bool scarico,
  ) {
    if (goal == RaceGoal.maintenance) {
      return <(TipoForza, bool)>[
        (week.number.isEven ? TipoForza.molla : TipoForza.forza, false),
      ];
    }
    if (scarico || week.phase == PlanPhase.recovery) {
      return <(TipoForza, bool)>[(TipoForza.forza, true)];
    }
    switch (week.phase) {
      case PlanPhase.base:
        return <(TipoForza, bool)>[
          (TipoForza.forza, false),
          (TipoForza.stabilita, false),
        ];
      case PlanPhase.build:
        return <(TipoForza, bool)>[
          (TipoForza.forza, false),
          (TipoForza.molla, false),
        ];
      case PlanPhase.peak:
        return <(TipoForza, bool)>[
          (TipoForza.forza, true),
          (TipoForza.molla, true),
        ];
      case PlanPhase.taper:
        return <(TipoForza, bool)>[(TipoForza.molla, true)];
      case PlanPhase.recovery:
        return <(TipoForza, bool)>[(TipoForza.forza, true)];
    }
  }

  /// Il livello per una settimana: nella prima meta' della costruzione si
  /// impara il movimento (1), poi si sale (2). Il 3 lo sceglie chi vuole.
  int livelloPer(TrainingPlan plan, PlanWeek week, {int? scelto}) {
    if (scelto != null) return scelto.clamp(1, 3);
    if (week.phase != PlanPhase.base) return 2;
    final int basi =
        plan.weeks.where((PlanWeek w) => w.phase == PlanPhase.base).length;
    final int quale = plan.weeks
        .where((PlanWeek w) =>
            w.phase == PlanPhase.base && w.number <= week.number)
        .length;
    return quale <= (basi / 2).ceil() ? 1 : 2;
  }

  static bool _qualita(SessionKind k) =>
      k != SessionKind.easy && k != SessionKind.long;

  static int _giorno(DateTime inizio, DateTime t) {
    final DateTime g = DateTime(t.year, t.month, t.day);
    return (g.difference(inizio).inHours / 24).round();
  }

  /// I giorni della settimana in cui va la forza.
  ///
  /// Regole, nell'ordine:
  ///  1. mai il giorno prima di una seduta di qualita', del lungo o di una
  ///     gara, e mai lo stesso giorno del lungo o di una gara;
  ///  2. mai negli ultimi 5 giorni prima di una gara;
  ///  3. prima i giorni con un lento (la forza va dopo la corsa), poi i
  ///     giorni di riposo, e se non basta il giorno di una qualita', dopo
  ///     la seduta: "i giorni duri duri, quelli facili facili". Con quattro
  ///     giorni di corsa e due qualita' e' l'unico modo di farne due;
  ///  4. due sedute almeno a un giorno di distanza.
  List<SlotForza> slotsFor(
    TrainingPlan plan,
    PlanWeek week, {
    bool scarico = false,
    int? livelloScelto,
  }) {
    final List<(TipoForza, bool)> cosa =
        _cosaFare(week, plan.config.goal, scarico);
    if (cosa.isEmpty) return const <SlotForza>[];

    final DateTime inizio = DateTime(
      week.startDate.year,
      week.startDate.month,
      week.startDate.day,
    );
    final List<PlannedSession?> sedute = List<PlannedSession?>.filled(7, null);
    for (final PlannedSession s in week.sessions) {
      final int d = _giorno(inizio, s.date);
      if (d >= 0 && d < 7 && sedute[d] == null) sedute[d] = s;
    }

    bool duro(int d) {
      if (d < 0 || d > 6) return false;
      final PlannedSession? s = sedute[d];
      return s != null &&
          (_qualita(s.kind) || s.kind == SessionKind.long);
    }

    // Anche la prima seduta della settimana dopo conta: il lunedi' di
    // ripetute rende pesante la domenica.
    bool duroDomani(int d) {
      if (d < 6) return duro(d + 1);
      final int i = plan.weeks.indexOf(week);
      if (i < 0 || i + 1 >= plan.weeks.length) return false;
      final PlanWeek dopo = plan.weeks[i + 1];
      for (final PlannedSession s in dopo.sessions) {
        if (_giorno(inizio, s.date) == 7) {
          return _qualita(s.kind) || s.kind == SessionKind.long;
        }
      }
      return false;
    }

    bool vicinoGara(int d) {
      final DateTime g = DateTime(inizio.year, inizio.month, inizio.day + d);
      for (final RaceEvent r in plan.config.races) {
        final DateTime rg = DateTime(r.date.year, r.date.month, r.date.day);
        final int prima = rg.difference(g).inHours ~/ 24;
        if (prima >= 0 && prima <= 5) return true;
      }
      return false;
    }

    final List<int> lenti = <int>[];
    final List<int> liberi = <int>[];
    final List<int> qualita = <int>[];
    for (int d = 0; d < 7; d++) {
      if (duroDomani(d) || vicinoGara(d)) continue;
      final PlannedSession? s = sedute[d];
      if (s == null) {
        liberi.add(d);
      } else if (s.kind == SessionKind.easy) {
        lenti.add(d);
      } else if (duro(d) &&
          s.kind != SessionKind.long &&
          s.kind != SessionKind.race) {
        qualita.add(d);
      }
    }

    // Si scelgono i giorni piu' distanti fra loro, prima fra i lenti.
    final List<int> scelti = <int>[];
    for (final List<int> gruppo in <List<int>>[lenti, liberi, qualita]) {
      for (final int d in gruppo) {
        if (scelti.length >= cosa.length) break;
        if (scelti.any((int x) => (x - d).abs() < 2)) continue;
        scelti.add(d);
      }
    }
    scelti.sort();

    final int livello =
        livelloPer(plan, week, scelto: livelloScelto);
    return <SlotForza>[
      for (int i = 0; i < scelti.length; i++)
        SlotForza(
          data: DateTime(inizio.year, inizio.month, inizio.day + scelti[i]),
          tipo: cosa[i].$1,
          livello: cosa[i].$1 == TipoForza.molla && livello < 2 &&
                  week.phase != PlanPhase.base
              ? 2
              : livello,
          corta: cosa[i].$2,
          dopoUnaCorsa: sedute[scelti[i]] != null,
        ),
    ];
  }
}
