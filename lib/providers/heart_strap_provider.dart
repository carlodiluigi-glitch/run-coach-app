import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../services/heart_rate.dart';
import '../services/storage_service.dart';
import '../l10n/lingua.dart';

/// A che punto e' la fascia.
enum StrapState {
  /// Non si sta usando: nessun collegamento, nessuna batteria consumata.
  off,

  /// Ci si sta collegando.
  connecting,

  /// Collegata: il battito arriva.
  connected,

  /// Era collegata e si e' staccata: si riprova da soli.
  lost,

  /// Il dispositivo scelto non manda il battito: non e' una fascia.
  notAStrap,
}

/// Una fascia trovata nella ricerca.
class FoundStrap {
  const FoundStrap({required this.id, required this.name, this.rssi});

  final String id;
  final String name;

  /// Quanto e' forte il segnale: piu' vicino a zero, piu' vicina la fascia.
  final int? rssi;
}

/// La fascia cardio: quale si usa, se e' collegata, che battito manda.
///
/// QUANDO SI COLLEGA
/// -----------------
/// Non all'avvio dell'app: la fascia si accende solo quando la si indossa, e
/// cercarla tutto il giorno consumerebbe batteria per niente. Si collega
/// aprendo la schermata della corsa (cosi' quando si preme START il battito
/// c'e' gia') e dalla schermata della fascia nelle impostazioni. Si lascia a
/// corsa finita.
class HeartStrapProvider extends ChangeNotifier {
  HeartStrapProvider({StorageService? storage}) : _storage = storage;

  static const MethodChannel _channel =
      MethodChannel('com.runcoachapp.run_coach_app/heart');
  static const EventChannel _events =
      EventChannel('com.runcoachapp.run_coach_app/heart_events');

  /// Dove si ricorda la fascia scelta.
  static const String fileName = 'fascia_cardio.json';

  final StorageService? _storage;
  StreamSubscription<dynamic>? _sub;

  String? _savedId;
  String? _savedName;
  StrapState _state = StrapState.off;

  int? _bpm;
  DateTime? _bpmAt;
  bool? _contact;

  // Gli intervalli fra un battito e l'altro (per il controllo nel
  // riscaldamento). Si accumulano qui finche' la corsa non li ritira.
  final List<int> _rr = <int>[];
  int _packets = 0;
  int _packetsWithRr = 0;
  static const int _maxRrBuffer = 1200;

  bool _scanning = false;
  final Map<String, FoundStrap> _found = <String, FoundStrap>{};

  // ----------------------------------------------------------------- getter
  bool get hasStrap => _savedId != null;
  String? get strapName => _savedName;
  String? get strapId => _savedId;
  StrapState get state => _state;
  bool get isScanning => _scanning;

  List<FoundStrap> get found {
    final List<FoundStrap> l = _found.values.toList()
      ..sort((FoundStrap a, FoundStrap b) =>
          (b.rssi ?? -200).compareTo(a.rssi ?? -200));
    return l;
  }

  /// `false` se la fascia dice di non sentire la pelle.
  bool get skinContact => _contact != false;

  /// La fascia manda gli intervalli fra un battito e l'altro?
  ///
  /// `null` finche' non sono arrivate abbastanza misure per dirlo (una
  /// decina di secondi di collegamento). Alcune fasce li mandano solo ogni
  /// tanto: basta uno su venti per dire si'.
  bool? get sendsRr {
    if (_packetsWithRr > 0) return true;
    if (_packets < 10) return null;
    return false;
  }

  /// Ritira gli intervalli arrivati dall'ultima volta, in millisecondi.
  List<int> takeRr() {
    if (_rr.isEmpty) return const <int>[];
    final List<int> out = List<int>.from(_rr);
    _rr.clear();
    return out;
  }

  /// Il battito di adesso, o `null` se non c'e' una misura recente e buona.
  ///
  /// Una misura vecchia di piu' di cinque secondi non e' "adesso": mostrarla
  /// farebbe credere che il battito sia fermo, quando invece la fascia tace.
  int? get liveBpm {
    final DateTime? quando = _bpmAt;
    if (quando == null || _bpm == null) return null;
    if (DateTime.now().difference(quando) > HeartRateRules.staleAfter) {
      return null;
    }
    if (_contact == false) return null;
    return _bpm;
  }

  // ---------------------------------------------------------------- avvio
  Future<void> load() async {
    _listen();
    final StorageService? storage = _storage;
    if (storage == null) return;
    try {
      final String? raw = await storage.readExtra(fileName);
      if (raw == null) return;
      final Object? j = jsonDecode(raw);
      if (j is Map<String, dynamic> && j['id'] is String) {
        _savedId = j['id'] as String;
        _savedName = j['name'] as String? ?? tr('Fascia cardio');
      }
    } catch (_) {
      // Un file rovinato vuol dire solo "nessuna fascia": si ricerca.
    }
    notifyListeners();
  }

  void _listen() {
    if (_sub != null) return;
    try {
      _sub = _events.receiveBroadcastStream().listen(
            _onEvent,
            onError: (Object _) {},
          );
    } catch (_) {
      // Nei test e sui sistemi senza il codice nativo il canale non c'e'.
    }
  }

  void _onEvent(dynamic raw) {
    if (raw is! Map) return;
    final Map<dynamic, dynamic> e = raw;
    switch (e['type']) {
      case 'state':
        _state = _stateFrom(e['state'] as String?);
        if (_state != StrapState.connected) {
          _bpm = null;
          _bpmAt = null;
          _rr.clear();
          _packets = 0;
          _packetsWithRr = 0;
        }
        notifyListeners();
        break;
      case 'hr':
        final Object? data = e['data'];
        if (data is! List<int>) break;
        final HeartRateReading? r = parseHeartRateMeasurement(data);
        if (r == null) break;
        _bpm = r.bpm;
        _contact = r.contact;
        _bpmAt = DateTime.now();
        _packets++;
        if (r.rrMillis.isNotEmpty) {
          _packetsWithRr++;
          // Con la fascia senza pelle gli intervalli sono rumore.
          if (r.contact != false) _rr.addAll(r.rrMillis);
          if (_rr.length > _maxRrBuffer) {
            _rr.removeRange(0, _rr.length - _maxRrBuffer);
          }
        }
        if (_state != StrapState.connected) _state = StrapState.connected;
        notifyListeners();
        break;
      case 'found':
        final String? id = e['id'] as String?;
        if (id == null) break;
        _found[id] = FoundStrap(
          id: id,
          name: e['name'] as String? ?? tr('Fascia cardio'),
          rssi: (e['rssi'] as num?)?.toInt(),
        );
        notifyListeners();
        break;
      case 'scanEnd':
        _scanning = false;
        notifyListeners();
        break;
    }
  }

  static StrapState _stateFrom(String? s) {
    switch (s) {
      case 'connecting':
        return StrapState.connecting;
      case 'connected':
        return StrapState.connected;
      case 'lost':
        return StrapState.lost;
      case 'noservice':
        return StrapState.notAStrap;
      default:
        return StrapState.off;
    }
  }

  // ----------------------------------------------------- telefono e permessi
  Future<bool> isSupported() => _ask<bool>('supported', fallback: false);
  Future<bool> isBluetoothOn() => _ask<bool>('bluetoothOn', fallback: false);
  Future<bool> hasPermission() => _ask<bool>('hasPermission', fallback: false);
  Future<bool> requestPermission() =>
      _ask<bool>('requestPermission', fallback: false);
  Future<bool> enableBluetooth() =>
      _ask<bool>('enableBluetooth', fallback: false);

  Future<T> _ask<T>(String method,
      {required T fallback, Map<String, dynamic>? args}) async {
    try {
      final T? r = await _channel.invokeMethod<T>(method, args);
      return r ?? fallback;
    } catch (error) {
      debugPrint('Fascia: $method non disponibile ($error)');
      return fallback;
    }
  }

  // --------------------------------------------------------------- ricerca
  /// Cerca le fasce vicine. `false` se non si e' potuto cominciare.
  Future<bool> scan() async {
    _listen();
    _found.clear();
    _scanning = true;
    notifyListeners();
    final bool ok = await _ask<bool>('scan', fallback: false);
    if (!ok) {
      _scanning = false;
      notifyListeners();
    }
    return ok;
  }

  Future<void> stopScan() async {
    await _ask<bool>('stopScan', fallback: false);
    _scanning = false;
    notifyListeners();
  }

  // ------------------------------------------------------------ collegamento
  /// Sceglie [strap] come la propria fascia e ci si collega.
  Future<bool> choose(FoundStrap strap) async {
    _savedId = strap.id;
    _savedName = strap.name;
    notifyListeners();
    await _storage?.writeExtra(
      fileName,
      jsonEncode(<String, String>{'id': strap.id, 'name': strap.name}),
    );
    return connectSaved();
  }

  /// Si collega alla fascia scelta, se c'e', e se il telefono lo permette
  /// senza chiedere niente: dalla schermata della corsa non si aprono
  /// finestre di sistema, ci pensa la schermata della fascia.
  Future<bool> connectSaved() async {
    final String? id = _savedId;
    if (id == null) return false;
    _listen();
    if (!await hasPermission()) return false;
    if (!await isBluetoothOn()) return false;
    if (_state == StrapState.connected || _state == StrapState.connecting) {
      return true;
    }
    _state = StrapState.connecting;
    notifyListeners();
    final bool ok = await _ask<bool>(
      'connect',
      fallback: false,
      args: <String, dynamic>{'id': id},
    );
    if (!ok) {
      _state = StrapState.off;
      notifyListeners();
    }
    return ok;
  }

  /// Lascia la fascia (resta scelta: la prossima volta ci si ricollega).
  Future<void> release() async {
    if (_state == StrapState.off) return;
    await _ask<bool>('disconnect', fallback: false);
    _state = StrapState.off;
    _bpm = null;
    _bpmAt = null;
    notifyListeners();
  }

  /// Dimentica la fascia scelta.
  Future<void> forget() async {
    await release();
    _savedId = null;
    _savedName = null;
    notifyListeners();
    await _storage?.writeExtra(fileName, '{}');
  }

  /// Solo per i test: finge una misura arrivata adesso.
  @visibleForTesting
  void debugReceive(List<int> data) =>
      _onEvent(<String, Object>{'type': 'hr', 'data': Uint8List.fromList(data)});

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }
}
