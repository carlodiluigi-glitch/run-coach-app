import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/daily_checkin.dart';
import 'package:run_coach_app/models/running_activity.dart';
import 'package:run_coach_app/providers/activity_provider.dart';
import 'package:run_coach_app/providers/shoe_provider.dart';
import 'package:run_coach_app/services/readiness_engine.dart';
import 'package:run_coach_app/services/storage_service.dart';
import 'package:run_coach_app/services/training_load_engine.dart';

/// La prontezza dopo aver corso.
///
/// IL CASO VERO
/// ------------
/// Check-in del mattino: 72, "pronto". Esce, fa il 3 x 2000 del piano, mette
/// fatica e faccine. Torna in Home: 46, "solo facile", e sulla seduta di oggi
/// "sposta questa seduta a domani" - la seduta appena finita.
///
/// La prontezza serve a decidere la seduta di oggi: una volta corsa, resta
/// quella di prima della partenza. La fatica di oggi conta da domani.
void main() {
  /// Un tracciato rettilineo a un passo dato.
  List<RoutePoint> tracciato(double metri, double passoSecPerKm) {
    const double gradiPerMetro = 1 / 111195.0;
    const double passo = 10;
    final List<RoutePoint> punti = <RoutePoint>[
      const RoutePoint(latitude: 45, longitude: 9, elapsedSeconds: 0),
    ];
    double fatti = 0;
    double tempo = 0;
    while (fatti < metri) {
      fatti += passo;
      tempo += passo / 1000.0 * passoSecPerKm;
      punti.add(RoutePoint(
        latitude: 45 + fatti * gradiPerMetro,
        longitude: 9,
        elapsedSeconds: tempo.round(),
      ));
    }
    return punti;
  }

  RunningActivity corsa({
    required String id,
    required DateTime quando,
    required double metri,
    required double passo,
  }) =>
      RunningActivity(
        id: id,
        startTime: quando,
        name: 'Corsa',
        type: ActivityType.free,
        durationSeconds: (metri / 1000.0 * passo).round(),
        distanceMeters: metri,
        route: tracciato(metri, passo),
      );

  group('il motivo si scrive col calendario', () {
    const ReadinessEngine engine = ReadinessEngine();
    final DateTime sera = DateTime(2026, 12, 1, 20);

    test('una qualita\' di stamattina e\' "oggi", non "ieri"', () {
      final Readiness r = engine.compute(
        load: TrainingLoadState.empty(sera),
        lastQualityAt: DateTime(2026, 12, 1, 7),
        now: sera,
      );
      expect(r.reasons.first, contains('Oggi'));
    });

    test('una qualita\' di ieri sera e\' "ieri", anche dopo poche ore', () {
      final Readiness r = engine.compute(
        load: TrainingLoadState.empty(sera),
        lastQualityAt: DateTime(2026, 11, 30, 21),
        now: DateTime(2026, 12, 1, 7),
      );
      expect(r.reasons.first, contains('Ieri'));
    });
  });

  test('dopo la seduta di oggi la prontezza resta quella di prima', () async {
    final Directory dir = await Directory.systemTemp.createTemp('prontezza_');
    addTearDown(() => dir.delete(recursive: true));
    final StorageService storage = StorageService(overrideDirectory: dir);
    final ActivityProvider provider = ActivityProvider(
      storage: storage,
      shoeProvider: ShoeProvider(storage: storage),
    );
    await provider.load();

    // Sei settimane di corse regolari, un giorno si' e uno no: abbastanza
    // per un carico abituale affidabile.
    final DateTime adesso = DateTime.now();
    final DateTime mezzanotte = DateTime(adesso.year, adesso.month, adesso.day);
    for (int g = 2; g <= 42; g += 2) {
      await provider.add(corsa(
        id: 'storia_$g',
        quando: mezzanotte.subtract(Duration(days: g)).add(
              const Duration(hours: 18),
            ),
        metri: 10000,
        passo: 330,
      ));
    }
    await provider.saveCheckIn(DailyCheckIn(
      date: adesso,
      sleep: 4,
      legs: 4,
      motivation: 4,
    ));

    expect(provider.todayRun, isNull);
    final Readiness prima = provider.readiness;

    // Il 3 x 2000 di oggi, corso forte. Parte poco fa, ma sempre oggi.
    DateTime partenza = adesso.subtract(const Duration(hours: 1));
    if (partenza.isBefore(mezzanotte)) {
      partenza = mezzanotte.add(const Duration(minutes: 1));
    }
    await provider.add(corsa(
      id: 'oggi_3x2000',
      quando: partenza,
      metri: 10000,
      passo: 250,
    ));

    expect(provider.todayRun?.id, 'oggi_3x2000');
    final Readiness dopo = provider.readiness;
    expect((dopo.score - prima.score).abs() <= 3, isTrue,
        reason: 'prima ${prima.score}, dopo ${dopo.score}: la seduta di oggi '
            'non deve abbassare la prontezza di oggi');
    expect(
      dopo.reasons.any((String m) => m.contains('Ieri hai fatto')),
      isFalse,
      reason: 'la seduta di oggi non e\' "ieri"',
    );
  });
}
