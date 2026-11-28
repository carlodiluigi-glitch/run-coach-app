import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/running_activity.dart';
import 'package:run_coach_app/services/gpx_export.dart';
import 'package:run_coach_app/services/gpx_import.dart';

/// Portare fuori tutte le corse in GPX, per Garmin Connect o Strava.
///
/// La prova che conta e' il giro completo: una corsa scritta in GPX e
/// riletta deve tornare la stessa corsa - stesso inizio, stessa durata,
/// stessa distanza a meno del rumore.
void main() {
  RunningActivity corsa({
    String nome = 'Corsa del mattino',
    DateTime? inizio,
    bool pausa = false,
  }) {
    final List<RoutePoint> punti = <RoutePoint>[
      for (int i = 0; i < 300; i++)
        RoutePoint(
          latitude: 45.0,
          longitude: 9.0 + (i * 6.67) / 78846.0,
          elapsedSeconds: i * 2,
          altitude: 120.0,
          resumed: pausa && i == 150,
        ),
    ];
    return RunningActivity(
      startTime: inizio ?? DateTime.utc(2026, 5, 10, 7, 30),
      name: nome,
      type: ActivityType.free,
      durationSeconds: 598,
      distanceMeters: 1995,
      route: punti,
    );
  }

  test('scritta e riletta torna la stessa corsa', () {
    final RunningActivity a = corsa();
    final GpxResult r = GpxImport.parse(GpxExport.gpx(a));
    expect(r.isOk, isTrue, reason: r.summary);
    expect(r.activities.length, 1);
    final RunningActivity b = r.activities.first;
    expect(b.startTime.toUtc(), a.startTime.toUtc());
    expect(b.durationSeconds, 598);
    expect(b.distanceMeters > 1700 && b.distanceMeters < 2200, isTrue,
        reason: '${b.distanceMeters.toStringAsFixed(0)} m');
    expect(b.name, 'Corsa del mattino');
  });

  test('dopo una pausa comincia un segmento nuovo', () {
    final String g = GpxExport.gpx(corsa(pausa: true));
    expect('<trkseg>'.allMatches(g).length, 2);
    expect(GpxImport.parse(g).activities.length, 1,
        reason: 'due segmenti, una corsa sola');
  });

  test('un nome con caratteri speciali non rompe il file', () {
    final String g = GpxExport.gpx(corsa(nome: 'Lungo <Po> & "colline"'));
    expect(g, contains('Lungo &lt;Po&gt; &amp; &quot;colline&quot;'));
    expect(GpxImport.parse(g).activities.first.name,
        'Lungo <Po> & "colline"');
  });

  test('senza GPS non si esporta', () {
    expect(GpxExport.esportabile(corsa()), isTrue);
    expect(
      GpxExport.esportabile(RunningActivity(
        startTime: DateTime.utc(2026, 5, 10),
        name: 'Tapis roulant',
        type: ActivityType.treadmill,
        durationSeconds: 1800,
        distanceMeters: 5000,
      )),
      isFalse,
    );
  });

  test('due corse nello stesso minuto hanno nomi diversi', () {
    final DateTime t = DateTime(2026, 5, 10, 7, 30);
    final List<String> nomi = GpxExport.nomiUnici(<RunningActivity>[
      corsa(inizio: t),
      corsa(inizio: t),
      corsa(inizio: t.add(const Duration(days: 1))),
    ]);
    expect(nomi.toSet().length, 3);
    expect(nomi.first, 'Falcata_2026-05-10_0730_2.0km.gpx');
    expect(nomi[1], 'Falcata_2026-05-10_0730_2.0km_2.gpx');
  });
}
