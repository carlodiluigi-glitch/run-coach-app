import 'dart:convert';

import '../models/forza.dart';
import 'storage_service.dart';

/// Le preferenze del potenziamento e le sedute fatte, in un file solo.
class ForzaStore {
  const ForzaStore(this._storage);

  final StorageService? _storage;

  static const String fileName = 'forza.json';

  /// Quante sedute tenere: due anni abbondanti a due a settimana.
  static const int keep = 250;

  Future<ForzaDati> load() async {
    final StorageService? s = _storage;
    if (s == null) return const ForzaDati();
    try {
      final String? raw = await s.readExtra(fileName);
      if (raw == null || raw.isEmpty) return const ForzaDati();
      final Object? j = jsonDecode(raw);
      if (j is! Map<String, dynamic>) return const ForzaDati();
      return ForzaDati.fromJson(j);
    } catch (_) {
      // Un file rovinato non deve bloccare niente: si riparte da zero.
      return const ForzaDati();
    }
  }

  Future<void> save(ForzaDati dati) async {
    final StorageService? s = _storage;
    if (s == null) return;
    await s.writeExtra(fileName, jsonEncode(dati.toJson()));
  }
}

/// Tutto quello che si salva del potenziamento.
class ForzaDati {
  const ForzaDati({
    this.attiva = true,
    this.livello,
    this.fatte = const <ForzaFatta>[],
  });

  /// La forza compare nel piano.
  final bool attiva;

  /// Il livello scelto a mano; `null` = lo decide il piano.
  final int? livello;

  final List<ForzaFatta> fatte;

  ForzaDati copyWith({
    bool? attiva,
    int? livello,
    bool livelloAutomatico = false,
    List<ForzaFatta>? fatte,
  }) =>
      ForzaDati(
        attiva: attiva ?? this.attiva,
        livello: livelloAutomatico ? null : (livello ?? this.livello),
        fatte: fatte ?? this.fatte,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'attiva': attiva,
        if (livello != null) 'livello': livello,
        'fatte': <Map<String, dynamic>>[
          for (final ForzaFatta f in fatte) f.toJson(),
        ],
      };

  static ForzaDati fromJson(Map<String, dynamic> j) {
    final Object? lista = j['fatte'];
    final List<ForzaFatta> fatte = <ForzaFatta>[];
    if (lista is List) {
      for (final Object? e in lista) {
        if (e is Map<String, dynamic>) {
          final ForzaFatta? f = ForzaFatta.fromJson(e);
          if (f != null) fatte.add(f);
        }
      }
    }
    fatte.sort((ForzaFatta a, ForzaFatta b) => a.data.compareTo(b.data));
    final int? l = (j['livello'] as num?)?.toInt();
    return ForzaDati(
      attiva: j['attiva'] as bool? ?? true,
      livello: l?.clamp(1, 3),
      fatte: fatte.length > ForzaStore.keep
          ? fatte.sublist(fatte.length - ForzaStore.keep)
          : fatte,
    );
  }
}
