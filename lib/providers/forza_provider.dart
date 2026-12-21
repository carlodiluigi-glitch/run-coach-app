import 'package:flutter/foundation.dart';

import '../models/forza.dart';
import '../models/training_plan.dart';
import '../services/forza_service.dart';
import '../services/forza_store.dart';
import '../services/plan_service.dart';
import '../services/rientro_service.dart';
import '../services/storage_service.dart';

/// Il potenziamento: preferenze, sedute fatte e il posto della forza nel
/// piano.
class ForzaProvider extends ChangeNotifier {
  ForzaProvider({StorageService? storage}) : _store = ForzaStore(storage);

  final ForzaStore _store;
  static const ForzaService _service = ForzaService();
  static const PlanService _plan = PlanService();

  ForzaDati _dati = const ForzaDati();

  bool get attiva => _dati.attiva;
  int? get livelloScelto => _dati.livello;
  List<ForzaFatta> get fatte => List<ForzaFatta>.unmodifiable(_dati.fatte);

  Future<void> load() async {
    _dati = await _store.load();
    notifyListeners();
  }

  Future<void> _salva(ForzaDati d) async {
    _dati = d;
    notifyListeners();
    await _store.save(d);
  }

  Future<void> setAttiva(bool v) => _salva(_dati.copyWith(attiva: v));

  /// `null` torna al livello automatico.
  Future<void> setLivello(int? l) => _salva(
        l == null
            ? _dati.copyWith(livelloAutomatico: true)
            : _dati.copyWith(livello: l.clamp(1, 3)),
      );

  Future<void> registra(ForzaFatta f) async {
    final List<ForzaFatta> tutte = <ForzaFatta>[..._dati.fatte, f]
      ..sort((ForzaFatta a, ForzaFatta b) => a.data.compareTo(b.data));
    await _salva(_dati.copyWith(
      fatte: tutte.length > ForzaStore.keep
          ? tutte.sublist(tutte.length - ForzaStore.keep)
          : tutte,
    ));
  }

  static bool _stessoGiorno(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// La seduta fatta in quel giorno, se c'e'.
  ForzaFatta? fattaIl(DateTime giorno) {
    for (final ForzaFatta f in _dati.fatte.reversed) {
      if (_stessoGiorno(f.data, giorno)) return f;
    }
    return null;
  }

  /// Quante sedute negli ultimi [giorni] giorni.
  int fatteNegliUltimi(int giorni, {DateTime? oggi}) {
    final DateTime o = oggi ?? DateTime.now();
    final DateTime da = DateTime(o.year, o.month, o.day - giorni + 1);
    return _dati.fatte.where((ForzaFatta f) => !f.data.isBefore(da)).length;
  }

  /// I posti della forza in una settimana del piano.
  ///
  /// Con una [pausa]: niente forza mentre sei fermo e nella prima settimana
  /// di rientro.
  List<SlotForza> slotsFor(
    TrainingPlan plan,
    PlanWeek week, {
    PausaPiano? pausa,
  }) {
    if (!_dati.attiva) return const <SlotForza>[];
    final int i = plan.weeks.indexOf(week);
    return _service
        .slotsFor(
          plan,
          week,
          scarico: _plan.isDownWeek(i < 0 ? week.number - 1 : i, week.phase),
          livelloScelto: _dati.livello,
        )
        .where((SlotForza s) => !_rientro.senzaForza(pausa, s.data))
        .toList();
  }

  static const RientroService _rientro = RientroService();

  /// Il posto della forza in quel giorno, se il piano ne ha uno.
  SlotForza? slotIl(TrainingPlan? plan, DateTime giorno, {PausaPiano? pausa}) {
    if (plan == null || !_dati.attiva) return null;
    final PlanWeek? w = plan.weekFor(giorno);
    if (w == null) return null;
    for (final SlotForza s in slotsFor(plan, w, pausa: pausa)) {
      if (_stessoGiorno(s.data, giorno)) return s;
    }
    return null;
  }

  /// La seduta da fare per un posto del piano.
  SedutaForza sedutaPer(SlotForza s) =>
      _service.seduta(s.tipo, s.livello, corta: s.corta);

  /// Una seduta scelta a mano, fuori dal piano.
  SedutaForza seduta(TipoForza tipo, {int? livello, bool corta = false}) =>
      _service.seduta(tipo, livello ?? _dati.livello ?? 1, corta: corta);
}
