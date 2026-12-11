import '../models/running_activity.dart';
import 'heart_rate.dart';

/// Scrive le corse in GPX, per portarle fuori: Garmin Connect, Strava,
/// qualunque altra app.
///
/// PERCHE' IL GPX
/// --------------
/// E' il formato che leggono tutti. Il FIT lo leggerebbe meglio Garmin, ma
/// e' un formato binario pensato per gli orologi; il GPX si apre anche con un
/// editor di testo, e chi lo riceve ci trova esattamente il percorso.
///
/// Gli orari dei punti sono l'inizio della corsa piu' il tempo di corsa: le
/// pause non ci sono, quindi il tempo totale coincide con quello che Falcata
/// mostra. Dopo una pausa comincia un segmento nuovo, cosi' chi legge non
/// traccia una linea dritta fra dove ci si e' fermati e dove si e' ripartiti.
class GpxExport {
  const GpxExport._();

  /// Solo le corse con un percorso: un tapis roulant o una corsa inserita a
  /// mano non hanno niente da mettere in un GPX.
  static bool esportabile(RunningActivity a) => a.route.length >= 2;

  static String _due(int n) => n.toString().padLeft(2, '0');

  /// "Falcata_2026-05-10_0730_10.2km.gpx", nell'ora del telefono.
  static String nomeFile(RunningActivity a) {
    final DateTime t = a.startTime.toLocal();
    final String km = (a.distanceMeters / 1000).toStringAsFixed(1);
    return 'Falcata_${t.year}-${_due(t.month)}-${_due(t.day)}_'
        '${_due(t.hour)}${_due(t.minute)}_${km}km.gpx';
  }

  /// Nomi tutti diversi: due corse nello stesso minuto non si sovrascrivono.
  static List<String> nomiUnici(List<RunningActivity> corse) {
    final Map<String, int> visti = <String, int>{};
    return <String>[
      for (final RunningActivity a in corse)
        () {
          final String base = nomeFile(a);
          final int n = visti.update(base, (int v) => v + 1, ifAbsent: () => 1);
          return n == 1 ? base : base.replaceFirst('.gpx', '_$n.gpx');
        }(),
    ];
  }

  static String _xml(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static String _ora(DateTime t) {
    final DateTime u = t.toUtc();
    return '${u.year.toString().padLeft(4, '0')}-${_due(u.month)}-'
        '${_due(u.day)}T${_due(u.hour)}:${_due(u.minute)}:${_due(u.second)}Z';
  }

  static String gpx(RunningActivity a) {
    final DateTime inizio = a.startTime.toUtc();
    final StringBuffer b = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      // Il secondo spazio dei nomi e' quello di Garmin per il battito: lo
      // leggono Garmin Connect, Strava e quasi tutte le altre app.
      ..writeln('<gpx version="1.1" creator="Falcata" '
          'xmlns="http://www.topografix.com/GPX/1/1" '
          'xmlns:gpxtpx="http://www.garmin.com/xmlschemas/'
          'TrackPointExtension/v1">')
      ..writeln('  <metadata><time>${_ora(inizio)}</time></metadata>')
      ..writeln('  <trk>')
      ..writeln('    <name>${_xml(a.name)}</name>')
      ..writeln('    <type>running</type>')
      ..writeln('    <trkseg>');
    bool primo = true;
    for (final RoutePoint p in a.route) {
      if (p.resumed && !primo) {
        b
          ..writeln('    </trkseg>')
          ..writeln('    <trkseg>');
      }
      primo = false;
      b.write('      <trkpt lat="${p.latitude.toStringAsFixed(7)}" '
          'lon="${p.longitude.toStringAsFixed(7)}">');
      final double? q = p.altitude;
      if (q != null) b.write('<ele>${q.toStringAsFixed(1)}</ele>');
      b.write('<time>'
          '${_ora(inizio.add(Duration(seconds: p.elapsedSeconds)))}'
          '</time>');
      final int? fc = a.heartRateSamples.isEmpty
          ? null
          : HeartRateStats.at(a.heartRateSamples, p.elapsedSeconds);
      if (fc != null) {
        b.write('<extensions><gpxtpx:TrackPointExtension>'
            '<gpxtpx:hr>$fc</gpxtpx:hr>'
            '</gpxtpx:TrackPointExtension></extensions>');
      }
      b.writeln('</trkpt>');
    }
    b
      ..writeln('    </trkseg>')
      ..writeln('  </trk>')
      ..writeln('</gpx>');
    return b.toString();
  }
}
