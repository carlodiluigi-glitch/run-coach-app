import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/running_activity.dart';
import 'package:run_coach_app/services/gpx_import.dart';
import 'package:run_coach_app/services/run_file_import.dart';

/// Importare da Garmin: i file TCX e FIT, e tanti file insieme.
///
/// DA DOVE NASCE QUESTO FILE
/// -------------------------
/// Un tester con un Garmin: "i file vanno importati uno alla volta". Falcata
/// leggeva solo il GPX, un file per volta, e l'archivio che Garmin manda per
/// email e' fatto di FIT dentro uno zip. Qui si prova che i tre formati
/// diventano la stessa corsa, e che cento file insieme non portano doppioni.
void main() {
  /// Un FIT costruito a mano: [punti] punti ogni 2 secondi, verso est di
  /// 6,67 m l'uno (5:00 al km), come il GPX dei test del GPX.
  Uint8List fit({
    int punti = 300,
    int? sport = 1,
    bool conGps = true,
    bool oraCompressa = false,
  }) {
    final BytesBuilder corpo = BytesBuilder();
    void u8(int v) => corpo.addByte(v & 0xFF);
    void u16(int v) {
      u8(v);
      u8(v >> 8);
    }

    void u32(int v) {
      u16(v);
      u16(v >> 16);
    }

    // Definizione locale 0 = record (20): ora, lat, lon, quota estesa.
    u8(0x40);
    u8(0); // riservato
    u8(0); // little endian
    u16(20);
    u8(4);
    for (final List<int> c in <List<int>>[
      <int>[253, 4, 0x86],
      <int>[0, 4, 0x85],
      <int>[1, 4, 0x85],
      <int>[78, 4, 0x86],
    ]) {
      c.forEach(u8);
    }
    // Definizione locale 1 = record senza ora, per le ore compresse.
    if (oraCompressa) {
      u8(0x41);
      u8(0);
      u8(0);
      u16(20);
      u8(3);
      for (final List<int> c in <List<int>>[
        <int>[0, 4, 0x85],
        <int>[1, 4, 0x85],
        <int>[78, 4, 0x86],
      ]) {
        c.forEach(u8);
      }
    }

    // 10 maggio 2026 7:30 UTC, in secondi dall'epoca FIT (1989-12-31).
    final int inizio =
        DateTime.utc(2026, 5, 10, 7, 30).millisecondsSinceEpoch ~/ 1000 -
            631065600;
    const double semi = 2147483648.0 / 180.0; // gradi -> semicerchi
    for (int i = 0; i < punti; i++) {
      final double lon = 9.0 + (i * 6.67) / 78846.0;
      final int lat = conGps ? (45.0 * semi).round() : 0x7FFFFFFF;
      final int lo = conGps ? (lon * semi).round() : 0x7FFFFFFF;
      final int ora = inizio + i * 2;
      if (oraCompressa && i > 0) {
        u8(0x80 | (1 << 5) | (ora & 0x1F));
      } else {
        u8(0x00);
        u32(ora);
      }
      u32(lat);
      u32(lo);
      u32(((120 + 500) * 5).round()); // 120 m di quota
    }

    // Definizione locale 2 = session (18), campo 5 = sport.
    if (sport != null) {
      u8(0x42);
      u8(0);
      u8(0);
      u16(18);
      u8(1);
      <int>[5, 1, 0x00].forEach(u8);
      u8(0x02);
      u8(sport);
    }

    final Uint8List dati = corpo.toBytes();
    final ByteData h = ByteData(12)
      ..setUint8(0, 12)
      ..setUint8(1, 0x10)
      ..setUint16(2, 2132, Endian.little)
      ..setUint32(4, dati.length, Endian.little);
    final Uint8List intestazione = h.buffer.asUint8List()
      ..setRange(8, 12, '.FIT'.codeUnits);
    final BytesBuilder file = BytesBuilder()
      ..add(intestazione)
      ..add(dati);
    file.add(<int>[0, 0]); // CRC, non controllato
    return file.toBytes();
  }

  String tcx({String sport = 'Running', int punti = 300}) {
    final StringBuffer b = StringBuffer(
      '<?xml version="1.0" encoding="UTF-8"?>\n'
      '<TrainingCenterDatabase xmlns="http://www.garmin.com/xmlschemas/'
      'TrainingCenterDatabase/v2">\n<Activities>\n'
      '<Activity Sport="$sport">\n<Id>2026-05-10T07:30:00Z</Id>\n'
      '<Lap StartTime="2026-05-10T07:30:00Z"><Track>\n',
    );
    final DateTime inizio = DateTime.utc(2026, 5, 10, 7, 30);
    for (int i = 0; i < punti; i++) {
      final double lon = 9.0 + (i * 6.67) / 78846.0;
      b.writeln('<Trackpoint>'
          '<Time>${inizio.add(Duration(seconds: i * 2)).toIso8601String()}'
          '</Time>'
          '<Position><LatitudeDegrees>45.0</LatitudeDegrees>'
          '<LongitudeDegrees>${lon.toStringAsFixed(7)}</LongitudeDegrees>'
          '</Position><AltitudeMeters>120.0</AltitudeMeters>'
          '</Trackpoint>');
    }
    b.writeln('</Track></Lap>\n</Activity>\n</Activities>\n'
        '</TrainingCenterDatabase>');
    return b.toString();
  }

  void eUnaCorsaDiDueKm(GpxResult r) {
    expect(r.isOk, isTrue, reason: r.summary);
    expect(r.activities.length, 1);
    final RunningActivity a = r.activities.first;
    expect(a.distanceMeters > 1700 && a.distanceMeters < 2200, isTrue,
        reason: '${a.distanceMeters.toStringAsFixed(0)} m');
    expect(a.durationSeconds, 598);
    expect(
      a.startTime.toUtc(),
      DateTime.utc(2026, 5, 10, 7, 30),
    );
  }

  group('FIT', () {
    test('si riconosce dal contenuto', () {
      expect(FitImport.isFit(fit()), isTrue);
      expect(FitImport.isFit(Uint8List.fromList(utf8.encode('<gpx>'))),
          isFalse);
    });

    test('una corsa diventa una corsa', () {
      eUnaCorsaDiDueKm(FitImport.parse(fit()));
    });

    test('le ore compresse si leggono', () {
      eUnaCorsaDiDueKm(FitImport.parse(fit(oraCompressa: true)));
    });

    test('anche senza sessione (sport sconosciuto) entra', () {
      eUnaCorsaDiDueKm(FitImport.parse(fit(sport: null)));
    });

    test('una pedalata resta fuori, ma non e\' un file rotto', () {
      final GpxResult r = FitImport.parse(fit(sport: 2));
      expect(r.isOk, isTrue);
      expect(r.activities, isEmpty);
      expect(r.skipped, 1);
    });

    test('un tapis roulant (niente GPS) resta fuori', () {
      final GpxResult r = FitImport.parse(fit(conGps: false));
      expect(r.activities, isEmpty);
      expect(r.skipped, 1);
    });

    test('un file tagliato a meta\' non rompe niente', () {
      final Uint8List intero = fit();
      final Uint8List mezzo = Uint8List.sublistView(intero, 0, 1500);
      final GpxResult r = FitImport.parse(mezzo);
      // Con meta' dei punti o niente, ma mai un'eccezione.
      expect(r.activities.length <= 1, isTrue);
    });

    test('spazzatura con l\'etichetta .FIT non rompe niente', () {
      final Uint8List b = Uint8List(200);
      for (int i = 0; i < b.length; i++) {
        b[i] = (i * 37 + 11) & 0xFF;
      }
      b[0] = 12;
      b.setRange(8, 12, '.FIT'.codeUnits);
      expect(() => FitImport.parse(b), returnsNormally);
    });
  });

  group('TCX', () {
    test('una corsa diventa una corsa', () {
      eUnaCorsaDiDueKm(TcxImport.parse(tcx()));
    });

    test('una pedalata resta fuori', () {
      final GpxResult r = TcxImport.parse(tcx(sport: 'Biking'));
      expect(r.activities, isEmpty);
      expect(r.skipped, 1);
    });
  });

  group('un file qualunque', () {
    test('il formato si riconosce dal contenuto', () {
      eUnaCorsaDiDueKm(RunFileImport.parse(fit(), nome: 'corsa.gpx'));
      eUnaCorsaDiDueKm(
        RunFileImport.parse(Uint8List.fromList(utf8.encode(tcx()))),
      );
    });

    test('un file che non e\' una corsa lo dice per nome', () {
      final GpxResult r = RunFileImport.parse(
        Uint8List.fromList(utf8.encode('ciao')),
        nome: 'lista.txt',
      );
      expect(r.isOk, isFalse);
      expect(r.summary, contains('lista.txt'));
    });
  });

  group('tanti file insieme', () {
    test('la stessa corsa in FIT e in TCX entra una volta', () {
      final ImportTally conto = ImportTally(const <RunningActivity>[]);
      conto.aggiungi(RunFileImport.parse(fit()));
      conto.aggiungi(
        RunFileImport.parse(Uint8List.fromList(utf8.encode(tcx()))),
      );
      expect(conto.file, 2);
      expect(conto.nuove.length, 1);
      expect(conto.giaDentro, 1);
    });

    test('quelle gia\' in archivio non rientrano', () {
      final RunningActivity gia = FitImport.parse(fit()).activities.first;
      final ImportTally conto = ImportTally(<RunningActivity>[gia]);
      conto.aggiungi(FitImport.parse(fit()));
      expect(conto.nuove, isEmpty);
      expect(conto.summary, contains('non ho trovato corse nuove'));
    });

    test('pedalate, file rotti e tetto si contano a parte', () {
      final ImportTally conto =
          ImportTally(const <RunningActivity>[], tetto: 1);
      conto.aggiungi(FitImport.parse(fit()));
      conto.aggiungi(FitImport.parse(fit(sport: 2)));
      conto.aggiungi(RunFileImport.parse(
        Uint8List.fromList(utf8.encode('ciao')),
        nome: 'x.txt',
      ));
      conto.nonAperto();
      expect(conto.file, 4);
      expect(conto.nuove.length, 1);
      expect(conto.scartate, 1);
      expect(conto.fileNonLetti, 2);
      expect(conto.summary, contains('Ho letto 4 file: 1 corsa nuova'));
      expect(conto.summary, contains('2 file non si sono potuti leggere'));
    });

    test('il tetto lascia fuori le altre e lo dice', () {
      final ImportTally conto =
          ImportTally(const <RunningActivity>[], tetto: 1);
      conto.aggiungi(FitImport.parse(fit()));
      conto.aggiungi(GpxResult.ok(<RunningActivity>[
        RunningActivity(
          startTime: DateTime(2026, 5, 12, 8),
          name: 'Corsa importata',
          type: ActivityType.free,
          durationSeconds: 1800,
          distanceMeters: 5000,
        ),
      ]));
      expect(conto.nuove.length, 1);
      expect(conto.oltreIlTetto, 1);
      expect(conto.summary, contains('rifai l\'importazione'));
    });

    test('con un file solo si dice perche\' non va', () {
      final ImportTally conto = ImportTally(const <RunningActivity>[]);
      conto.aggiungi(RunFileImport.parse(
        Uint8List.fromList(utf8.encode('ciao')),
        nome: 'x.txt',
      ));
      expect(conto.summary, contains('x.txt non e\''));
    });
  });
}
