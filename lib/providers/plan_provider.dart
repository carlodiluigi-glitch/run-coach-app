import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/coach_week.dart';
import '../models/training_plan.dart';
import '../models/weekly_availability.dart';
import '../services/plan_service.dart';
import '../services/rientro_service.dart';
import '../services/scambio_sedute.dart';
import '../services/storage_service.dart';
import '../utils/giorni.dart';
import '../l10n/lingua.dart';

/// Stato del piano di allenamento attivo.
///
/// Su disco vanno solo i parametri (obiettivo, date, giorni, forma di
/// partenza, gare): le sedute vengono ricalcolate a ogni avvio dal
/// generatore. Un solo posto in cui esiste la verita', e un file di poche
/// righe invece di un centinaio di allenamenti serializzati.
class PlanProvider extends ChangeNotifier {
  PlanProvider({
    required StorageService storage,
    PlanService service = const PlanService(),
  })  : _storage = storage,
        _service = service;

  final StorageService _storage;
  final PlanService _service;

  PlanConfig? _config;
  TrainingPlan? _plan;

  /// Le settimane concordate col coach, appoggiate sopra il piano.
  List<CoachWeek> _coachWeeks = <CoachWeek>[];
  List<ScambioSedute> _scambi = <ScambioSedute>[];
  List<CoachWeek> get coachWeeks => List<CoachWeek>.unmodifiable(_coachWeeks);

  /// Il piano com'e' senza le settimane del coach: per mostrare il "prima".
  TrainingPlan? _basePlan;
  List<PlannedSession> baseSessionsOn(DateTime day) =>
      _basePlan?.sessionsOn(day) ?? <PlannedSession>[];
  bool _loaded = false;
  String? _errorMessage;

  PlanConfig? get config => _config;
  TrainingPlan? get plan => _plan;
  bool get isLoaded => _loaded;
  bool get hasPlan => _plan != null && !_plan!.isEmpty;
  String? get errorMessage => _errorMessage;

  Future<void> load() async {
    _config = await _storage.loadPlanConfig();
    await _loadCoachWeeks();
    await _loadPausa();
    await _loadScambi();
    _recompute();
    _loaded = true;
    notifyListeners();
  }

  /// Crea (o sostituisce) il piano.
  Future<bool> create(PlanConfig config) async {
    final TrainingPlan? generated = _service.generate(config);
    if (generated == null) {
      _errorMessage =
          tr('Serve prima una stima della forma: registra una corsa tirata di almeno 3 '
              'km.');
      notifyListeners();
      return false;
    }

    _config = config;
    _basePlan = generated;
    _plan = _conPausa(_conCoach(generated));
    _errorMessage = null;
    notifyListeners();

    final bool ok = await _storage.savePlanConfig(config);
    if (!ok) {
      _errorMessage = _storage.lastError;
      notifyListeners();
    }
    return ok;
  }

  /// Riscrive le sedute del piano con un indice di forma aggiornato.
  ///
  /// PERCHE' NON SUCCEDE DA SOLO
  /// ---------------------------
  /// L'indice viene congelato alla creazione apposta: se i ritmi cambiassero
  /// a ogni corsa non si capirebbe piu' se stai migliorando o se e' cambiato
  /// il metro di misura. Ma su un piano che dura mesi congelarlo per sempre
  /// e' l'errore opposto: dopo tre mesi ti allena ai ritmi di quando l'hai
  /// creato, e diventa la cosa che ti frena.
  ///
  /// La via di mezzo: il piano si accorge che l'indice si e' mosso, lo dice,
  /// e aggiorna solo se glielo chiedi. Il calendario non cambia - stessi
  /// giorni, stesse settimane, stessa progressione: cambiano i passi e il
  /// numero di ripetizioni.
  Future<bool> updatePaces(double vdot) async {
    final PlanConfig? current = _config;
    if (current == null || vdot <= 0) return false;
    return create(current.copyWith(vdot: vdot));
  }

  /// Cambia il metodo di allenamento del piano in corso (Classico, Norvegese,
  /// 80/20). Il piano si rifa' con la stessa configurazione - stessi giorni,
  /// stesse gare, stessa durata - e cambiano solo le sedute di qualita'. Come
  /// per i passi, e' la via per cambiarlo senza ricominciare da zero.
  Future<bool> cambiaMetodo(PlanMethod metodo) async {
    final PlanConfig? current = _config;
    if (current == null) return false;
    if (current.method == metodo) return true;
    return create(current.copyWith(method: metodo));
  }

  /// Cambia i giorni e i tempi di UNA settimana sola.
  ///
  /// PERCHE' NON CAMBIA LA SETTIMANA NORMALE
  /// ---------------------------------------
  /// Perche' un turno diverso e' un'eccezione, non un trasloco. Se cambiare la
  /// settimana del 12 ottobre cambiasse anche quelle dopo, l'atleta dovrebbe
  /// ricordarsi di rimetterla a posto - e non lo fara', e tre mesi dopo il
  /// piano avra' il lungo nel giorno sbagliato senza che nessuno sappia
  /// perche'.
  ///
  /// Si passa `null` per rimettere quella settimana come le altre.
  Future<bool> setWeekAvailability(
    int weekNumber,
    WeeklyAvailability? availability,
  ) async {
    final PlanConfig? current = _config;
    if (current == null || weekNumber < 1) return false;
    return create(current.withWeekAvailability(weekNumber, availability));
  }

  /// Rimette una settimana sui giorni normali.
  Future<bool> resetWeek(int weekNumber) =>
      setWeekAvailability(weekNumber, null);

  /// Rimette TUTTO il piano sui giorni normali.
  Future<bool> resetAllWeeks() async {
    final PlanConfig? current = _config;
    if (current == null) return false;
    return create(
      current.copyWith(weekOverrides: const <int, WeeklyAvailability>{}),
    );
  }

  /// I giorni in vigore per una settimana: i suoi, se li ha, altrimenti quelli
  /// normali. Un solo posto da cui legge anche la schermata.
  WeeklyAvailability availabilityForWeek(int weekNumber) =>
      _config?.availabilityForWeek(weekNumber) ??
      WeeklyAvailability.suggested();

  bool isWeekChanged(int weekNumber) =>
      _config?.isWeekChanged(weekNumber) ?? false;

  /// Aggiunge una gara al piano e ne ricalcola le settimane intorno.
  Future<bool> addRace(RaceEvent race) async {
    final PlanConfig? current = _config;
    if (current == null) return false;

    final List<RaceEvent> races = List<RaceEvent>.from(current.races)
      ..add(race)
      ..sort((RaceEvent a, RaceEvent b) => a.date.compareTo(b.date));

    return create(current.copyWith(races: races));
  }

  Future<bool> removeRace(String raceId) async {
    final PlanConfig? current = _config;
    if (current == null) return false;

    final List<RaceEvent> races = current.races
        .where((RaceEvent r) => r.id != raceId)
        .toList();

    return create(current.copyWith(races: races));
  }

  /// Elimina il piano attivo.
  Future<void> clear() async {
    _config = null;
    _plan = null;
    _basePlan = null;
    _errorMessage = null;
    notifyListeners();
    await _storage.deletePlanConfig();
  }

  /// Ricalcola il piano dalle sue regole, senza cambiare niente: serve
  /// quando cambia la lingua, perche' titoli e spiegazioni delle sedute
  /// nascono nella lingua del momento.
  void ricalcola() {
    _recompute();
    notifyListeners();
  }

  void _recompute() {
    final PlanConfig? current = _config;
    _basePlan = current == null ? null : _service.generate(current);
    _plan = _conPausa(
        ScambioSeduteService.applica(_conCoach(_basePlan), _scambi));
  }

  // ------------------------------------------------- le sedute scambiate
  //
  // Vedi services/scambio_sedute.dart: la qualita' corsa il giorno prima, al
  // posto del facile. Come le settimane del coach, gli scambi si appoggiano
  // sul piano senza cambiarlo.

  /// Gli scambi salvati (anche quelli rifiutati).
  List<ScambioSedute> get scambi => List<ScambioSedute>.unmodifiable(_scambi);

  /// Scambia i due giorni: la qualita' e' fatta, oggi si corre il facile.
  Future<bool> scambia(ScambioSedute scambio) => _salvaScambio(scambio);

  /// "No, la faccio lo stesso": non si scambia, e non si chiede piu'.
  Future<bool> rifiutaScambio(ScambioSedute scambio) => _salvaScambio(
        ScambioSedute(
          giornoFatto: scambio.giornoFatto,
          giornoPrevisto: scambio.giornoPrevisto,
          rifiutato: true,
        ),
      );

  /// Annulla uno scambio (o un rifiuto) su [giorno].
  Future<bool> annullaScambio(DateTime giorno) async {
    _scambi = _scambi
        .where((ScambioSedute x) =>
            giorniFra(x.giornoFatto, giorno) != 0 &&
            giorniFra(x.giornoPrevisto, giorno) != 0)
        .toList();
    _recompute();
    notifyListeners();
    return _saveScambi();
  }

  Future<bool> _salvaScambio(ScambioSedute scambio) async {
    _scambi = <ScambioSedute>[
      for (final ScambioSedute x in _scambi)
        if (!x.riguarda(scambio.giornoFatto, scambio.giornoPrevisto)) x,
      scambio,
    ];
    _recompute();
    notifyListeners();
    return _saveScambi();
  }

  Future<void> _loadScambi() async {
    final String? raw = await _storage.readExtra(StorageService.scambiFileName);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return;
      // Gli scambi di piu' di due mesi fa non servono piu'.
      final DateTime limite = piuGiorni(DateTime.now(), -60);
      _scambi = decoded
          .whereType<Map<dynamic, dynamic>>()
          .map((Map<dynamic, dynamic> e) =>
              ScambioSedute.fromJson(e.cast<String, dynamic>()))
          .whereType<ScambioSedute>()
          .where((ScambioSedute x) => x.giornoPrevisto.isAfter(limite))
          .toList();
    } catch (_) {
      _scambi = <ScambioSedute>[];
    }
  }

  Future<bool> _saveScambi() => _storage.writeExtra(
        StorageService.scambiFileName,
        jsonEncode(_scambi.map((ScambioSedute x) => x.toJson()).toList()),
      );

  // ------------------------------------------------- settimane del coach
  //
  // Il piano si ricalcola a ogni avvio dalle sue regole: una settimana
  // importata non lo modifica, gli si appoggia sopra. Per i sette giorni
  // della settimana del coach valgono le sue sedute; fuori, quelle del
  // piano. Togliere la settimana del coach riporta il piano com'era.

  /// La settimana del coach che copre [day], se c'e'.
  CoachWeek? coachWeekCovering(DateTime day) {
    for (final CoachWeek w in _coachWeeks) {
      if (w.covers(day)) return w;
    }
    return null;
  }

  /// Applica una settimana del coach. Ne sostituisce un'altra che copra
  /// gli stessi giorni.
  Future<bool> applyCoachWeek(CoachWeek week) async {
    _coachWeeks = <CoachWeek>[
      for (final CoachWeek w in _coachWeeks)
        if (giorniFra(w.from, week.from).abs() > 6) w,
      week,
    ]..sort((CoachWeek a, CoachWeek b) => a.from.compareTo(b.from));
    _recompute();
    notifyListeners();
    return _saveCoachWeeks();
  }

  /// Toglie la settimana del coach che copre [day]: tornano le sedute del
  /// piano.
  Future<bool> removeCoachWeek(DateTime day) async {
    _coachWeeks =
        _coachWeeks.where((CoachWeek w) => !w.covers(day)).toList();
    _recompute();
    notifyListeners();
    return _saveCoachWeeks();
  }

  TrainingPlan? _conCoach(TrainingPlan? piano) {
    if (piano == null || _coachWeeks.isEmpty) return piano;
    final List<PlanWeek> settimane = <PlanWeek>[];
    for (final PlanWeek w in piano.weeks) {
      CoachWeek? nota;
      final List<PlannedSession> sedute = <PlannedSession>[];
      for (final PlannedSession s in w.sessions) {
        final CoachWeek? c = coachWeekCovering(s.date);
        if (c == null) sedute.add(s);
      }
      for (final CoachWeek c in _coachWeeks) {
        for (int g = 0; g < 7; g++) {
          final DateTime giorno = piuGiorni(w.startDate, g);
          if (c.covers(giorno)) nota = c;
        }
        for (final PlannedSession s in c.sessions) {
          final int g = giorniFra(w.startDate, s.date);
          if (g >= 0 && g <= 6) sedute.add(s);
        }
      }
      if (nota == null) {
        settimane.add(w);
        continue;
      }
      sedute.sort((PlannedSession a, PlannedSession b) =>
          a.date.compareTo(b.date));
      settimane.add(w.copyWith(
        sessions: sedute,
        note: tr('Concordata col coach ({toLowerCase}){nota}', <String, Object?>{'toLowerCase': nota.decisionLabel.toLowerCase(), 'nota': nota.reason.isEmpty ? '' : ': ${nota.reason}'}),
      ));
    }
    return TrainingPlan(config: piano.config, weeks: settimane);
  }

  Future<void> _loadCoachWeeks() async {
    final String? raw =
        await _storage.readExtra(StorageService.coachWeeksFileName);
    if (raw == null) return;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return;
      // Le settimane passate da piu' di due mesi non servono piu'.
      final DateTime limite = piuGiorni(DateTime.now(), -60);
      _coachWeeks = decoded
          .whereType<Map<dynamic, dynamic>>()
          .map((Map<dynamic, dynamic> e) =>
              CoachWeek.fromJson(e.cast<String, dynamic>()))
          .whereType<CoachWeek>()
          .where((CoachWeek w) => w.to.isAfter(limite))
          .toList();
    } catch (_) {
      _coachWeeks = <CoachWeek>[];
    }
  }

  Future<bool> _saveCoachWeeks() => _storage.writeExtra(
        StorageService.coachWeeksFileName,
        jsonEncode(_coachWeeks.map((CoachWeek w) => w.toJson()).toList()),
      );

  // ------------------------------------------------------------- la pausa
  //
  // Malattia o infortunio: il piano si ferma, e alla ripresa gli si appoggia
  // sopra un rientro graduale (vedi RientroService). Come per le settimane
  // del coach, il piano sotto non cambia: togliere la pausa lo riporta
  // com'era.

  static const RientroService _rientro = RientroService();

  PausaPiano? _pausa;

  /// La pausa in corso, o l'ultima finita da poco (con il suo rientro).
  PausaPiano? get pausa => _pausa;

  /// `true` se sei fermo adesso.
  bool get inPausa => _pausa?.inCorso ?? false;

  /// La settimana di rientro di [giorno] (da 0), o `null`.
  int? settimanaDiRientro(DateTime giorno) {
    final PausaPiano? p = _pausa;
    return p == null ? null : _rientro.settimanaDiRientro(p, giorno);
  }

  /// Quante settimane dura il rientro della pausa finita.
  int settimaneDiRientro() {
    final PausaPiano? p = _pausa;
    final DateTime? al = p?.al;
    if (p == null || al == null) return 0;
    return _rientro.schema(p.giorniDiStop(al), p.motivo).length;
  }

  /// Ferma il piano da [dal].
  Future<bool> mettiInPausa(DateTime dal, MotivoPausa motivo) async {
    _pausa = PausaPiano(dal: soloGiorno(dal), motivo: motivo);
    _recompute();
    notifyListeners();
    return _salvaPausa();
  }

  /// Si riparte [giorno]: comincia il rientro.
  Future<bool> riprendi(DateTime giorno) async {
    final PausaPiano? p = _pausa;
    if (p == null) return false;
    DateTime g = soloGiorno(giorno);
    if (giorniFra(p.dal, g) < 0) g = p.dal;
    _pausa = p.riprendi(g);
    _recompute();
    notifyListeners();
    return _salvaPausa();
  }

  /// Toglie la pausa (e il rientro): il piano torna com'era.
  Future<bool> annullaPausa() async {
    _pausa = null;
    _recompute();
    notifyListeners();
    return _storage.writeExtra(StorageService.pausaFileName, '');
  }

  TrainingPlan? _conPausa(TrainingPlan? piano) =>
      piano == null ? null : _rientro.applica(piano, _pausa);

  Future<void> _loadPausa() async {
    try {
      final String? raw =
          await _storage.readExtra(StorageService.pausaFileName);
      if (raw == null || raw.trim().isEmpty) return;
      final Object? j = jsonDecode(raw);
      if (j is! Map) return;
      final PausaPiano? p = PausaPiano.fromJson(j.cast<String, dynamic>());
      if (p == null) return;
      // Un rientro finito da piu' di un mese non serve piu'.
      final DateTime? fine = _rientro.fineRientro(p);
      final DateTime? al = p.al;
      if (al != null &&
          giorniFra(fine ?? al, DateTime.now()) > 30) {
        return;
      }
      _pausa = p;
    } catch (_) {
      _pausa = null;
    }
  }

  Future<bool> _salvaPausa() {
    final PausaPiano? p = _pausa;
    return _storage.writeExtra(
      StorageService.pausaFileName,
      p == null ? '' : jsonEncode(p.toJson()),
    );
  }

  // ---------------------------------------------------------------- comodita'
  /// Settimana in corso.
  PlanWeek? weekFor(DateTime day) => _plan?.weekFor(day);

  /// Sedute previste in un giorno.
  List<PlannedSession> sessionsOn(DateTime day) =>
      _plan?.sessionsOn(day) ?? <PlannedSession>[];

  /// Prossima seduta da oggi in avanti.
  PlannedSession? nextSession({DateTime? from}) =>
      _plan?.nextSessionFrom(from ?? DateTime.now());

  /// `true` se il piano e' finito (l'ultima settimana e' passata).
  bool isFinished({DateTime? now}) {
    final PlanConfig? current = _config;
    if (current == null) return false;
    final DateTime reference = now ?? DateTime.now();
    return reference.isAfter(piuGiorni(current.endDate, 1));
  }
}
