import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:run_coach_app/models/athlete_profile.dart';
import 'package:run_coach_app/models/health_data.dart';
import 'package:run_coach_app/models/lap.dart';
import 'package:run_coach_app/models/run_snapshot.dart';
import 'package:run_coach_app/models/running_activity.dart';
import 'package:run_coach_app/models/user_settings.dart';
import 'package:run_coach_app/providers/heart_strap_provider.dart';
import 'package:run_coach_app/services/coach_phrases.dart';
import 'package:run_coach_app/services/gpx_export.dart';
import 'package:run_coach_app/services/gpx_import.dart';
import 'package:run_coach_app/services/heart_rate.dart';
import 'package:run_coach_app/services/run_file_import.dart';
import 'package:run_coach_app/services/run_profile.dart';

/// La fascia cardio (una Coospo H6, nel caso vero): leggere i byte, le zone,
/// i conti a fine corsa, e il battito che entra ed esce dai file.
void main() {
  group('la misura della fascia', () {
    test('battito su un byte', () {
      final HeartRateReading? r = parseHeartRateMeasurement(<int>[0x00, 152]);
      expect(r?.bpm, 152);
      expect(r?.contact, isNull, reason: 'la fascia non dice del contatto');
    });

    test('battito su due byte', () {
      final HeartRateReading? r =
          parseHeartRateMeasurement(<int>[0x01, 0xA0, 0x00]);
      expect(r?.bpm, 160);
    });

    test('contatto con la pelle: si o no', () {
      expect(parseHeartRateMeasurement(<int>[0x06, 140])?.contact, isTrue);
      expect(parseHeartRateMeasurement(<int>[0x04, 140])?.contact, isFalse);
    });

    test('intervalli RR, saltando l\'energia', () {
      // opzioni: energia (0x08) + RR (0x10); battito 120; energia 2 byte;
      // un RR di 512/1024 s = 500 ms.
      final HeartRateReading? r = parseHeartRateMeasurement(
        <int>[0x18, 120, 0x10, 0x00, 0x00, 0x02],
      );
      expect(r?.bpm, 120);
      expect(r?.rrMillis, <int>[500]);
    });

    test('byte rotti o battiti impossibili non diventano numeri', () {
      expect(parseHeartRateMeasurement(<int>[]), isNull);
      expect(parseHeartRateMeasurement(<int>[0x00]), isNull);
      expect(parseHeartRateMeasurement(<int>[0x01, 0x90]), isNull);
      expect(parseHeartRateMeasurement(<int>[0x00, 0]), isNull);
      expect(parseHeartRateMeasurement(<int>[0x00, 255]), isNull);
    });
  });

  group('le zone', () {
    test('sul massimo: 50-60-70-80-90%', () {
      const HeartZones z = HeartZones(max: 190);
      expect(z.startOf(1), 95);
      expect(z.startOf(4), 152);
      expect(z.zoneOf(150), 3);
      expect(z.zoneOf(152), 4);
      expect(z.zoneOf(185), 5);
      expect(z.zoneOf(80), 0);
      expect(z.rangeOf(5), 'da 171 in su');
    });

    test('con il riposo si usa la riserva', () {
      const HeartZones z = HeartZones(max: 190, resting: 50);
      expect(z.usesReserve, isTrue);
      // 50 + 140 * 0.8 = 162
      expect(z.startOf(4), 162);
      expect(z.zoneOf(155), 3);
    });

    test('dal profilo: misurato vince sulla stima', () {
      final int anno = DateTime.now().year - 40;
      final AthleteProfile stimato = AthleteProfile(birthYear: anno);
      expect(HeartZones.forProfile(stimato)?.max, 180); // 208 - 0.7 x 40
      expect(HeartZones.measuredMax(stimato), isFalse);

      final AthleteProfile misurato =
          AthleteProfile(birthYear: anno, maxHeartRate: 186);
      expect(HeartZones.forProfile(misurato)?.max, 186);
      expect(HeartZones.measuredMax(misurato), isTrue);

      expect(HeartZones.forProfile(const AthleteProfile()), isNull,
          reason: 'senza eta\' ne\' massimo le zone sarebbero inventate');
    });
  });

  group('i conti', () {
    List<HeartRateSample> serie(List<int> bpm, {int ogni = 2}) => <HeartRateSample>[
          for (int i = 0; i < bpm.length; i++)
            HeartRateSample(elapsedSeconds: i * ogni, bpm: bpm[i]),
        ];

    test('media, anche fra due istanti', () {
      final List<HeartRateSample> s = serie(<int>[140, 150, 160, 170]);
      expect(HeartRateStats.average(s), 155);
      expect(HeartRateStats.average(s, fromSeconds: 4, toSeconds: 6), 165);
      expect(HeartRateStats.average(const <HeartRateSample>[]), isNull);
    });

    test('un picco isolato non e\' il massimo', () {
      final List<HeartRateSample> s =
          serie(<int>[150, 152, 221, 153, 155, 154]);
      // Senza il filtro sarebbe 221; con la mediana di tre, il valore piu'
      // alto tenuto davvero.
      expect(HeartRateStats.maximum(s), 155);
      final List<HeartRateSample> vero =
          serie(<int>[170, 182, 184, 183, 175]);
      expect(HeartRateStats.maximum(vero), 183);
    });

    test('il tempo nelle zone, senza contare i buchi', () {
      const HeartZones z = HeartZones(max: 200);
      final List<HeartRateSample> s = <HeartRateSample>[
        const HeartRateSample(elapsedSeconds: 0, bpm: 130), // Z2
        const HeartRateSample(elapsedSeconds: 2, bpm: 130),
        const HeartRateSample(elapsedSeconds: 4, bpm: 170), // Z4
        // buco di un minuto: la fascia era staccata
        const HeartRateSample(elapsedSeconds: 64, bpm: 185), // Z5
      ];
      final List<int> t = HeartRateStats.secondsInZones(s, z);
      expect(t[2], 4);
      expect(t[4], 10, reason: 'il buco vale al massimo dieci secondi');
      expect(t[5], 2);
    });

    test('il battito a un secondo dato', () {
      final List<HeartRateSample> s = serie(<int>[140, 150, 160], ogni: 10);
      expect(HeartRateStats.at(s, 11), 150);
      expect(HeartRateStats.at(s, 16), 160);
      expect(HeartRateStats.at(s, 40), isNull);
    });

    test('durante la corsa: un campione ogni due secondi, niente se tace', () {
      final HeartRateRecorder r = HeartRateRecorder();
      r.offer(second: 0, bpm: 120);
      r.offer(second: 1, bpm: 121);
      r.offer(second: 2, bpm: null);
      r.offer(second: 3, bpm: 130);
      r.offer(second: 4, bpm: 300);
      r.offer(second: 5, bpm: 140);
      expect(r.samples.map((HeartRateSample s) => s.bpm), <int>[120, 130, 140]);
      expect(r.averageBetween(3, 5), 135);
    });
  });

  group('la fascia vista dall\'app', () {
    test('il battito di adesso, e niente senza contatto', () {
      final HeartStrapProvider p = HeartStrapProvider();
      expect(p.liveBpm, isNull);
      p.debugReceive(<int>[0x06, 148]);
      expect(p.liveBpm, 148);
      expect(p.state, StrapState.connected);
      p.debugReceive(<int>[0x04, 148]);
      expect(p.liveBpm, isNull, reason: 'la fascia non sente la pelle');
      expect(p.skinContact, isFalse);
    });
  });

  group('il battito si salva', () {
    test('nel giro', () {
      const Lap l = Lap(
        number: 1,
        distanceMeters: 2000,
        durationSeconds: 480,
        totalTimeSeconds: 1200,
        heartRateAverage: 168,
      );
      expect(Lap.fromJson(l.toJson()).heartRateAverage, 168);
      expect(
        Lap.fromJson(const Lap(
          number: 1,
          distanceMeters: 1000,
          durationSeconds: 300,
          totalTimeSeconds: 300,
        ).toJson())
            .heartRateAverage,
        isNull,
      );
    });

    test('nella corsa in corso, e da li\' nella corsa recuperata', () {
      final RunSnapshot s = RunSnapshot(
        startTime: DateTime(2026, 12, 11, 18),
        savedAt: DateTime(2026, 12, 11, 18, 20),
        elapsedSeconds: 1200,
        distanceMeters: 4000,
        name: 'Corsa libera',
        type: ActivityType.free,
        laps: const <Lap>[],
        route: const <RoutePoint>[],
        heartRateSamples: const <HeartRateSample>[
          HeartRateSample(elapsedSeconds: 0, bpm: 140),
          HeartRateSample(elapsedSeconds: 2, bpm: 150),
          HeartRateSample(elapsedSeconds: 4, bpm: 160),
        ],
      );
      final RunSnapshot letta = RunSnapshot.fromJson(
        jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>,
      );
      expect(letta.heartRateSamples.length, 3);
      final RunningActivity a = letta.toActivity();
      expect(a.heartRateAverage, 150);
      expect(a.heartRateMax, 150);
    });
  });

  group('il battito nei file', () {
    RunningActivity corsaConBattito() {
      final List<RoutePoint> punti = <RoutePoint>[
        for (int i = 0; i < 300; i++)
          RoutePoint(
            latitude: 45.0,
            longitude: 9.0 + (i * 6.67) / 78846.0,
            elapsedSeconds: i * 2,
          ),
      ];
      final List<HeartRateSample> fc = <HeartRateSample>[
        for (int i = 0; i < 300; i++)
          HeartRateSample(elapsedSeconds: i * 2, bpm: 140 + (i ~/ 30)),
      ];
      return RunningActivity(
        startTime: DateTime.utc(2026, 12, 11, 7),
        name: 'Corsa con fascia',
        type: ActivityType.free,
        durationSeconds: 598,
        distanceMeters: 1995,
        route: punti,
        heartRateSamples: fc,
        heartRateAverage: HeartRateStats.average(fc),
        heartRateMax: HeartRateStats.maximum(fc),
      );
    }

    test('esportato in GPX e riletto, il battito torna', () {
      final RunningActivity a = corsaConBattito();
      final String g = GpxExport.gpx(a);
      expect(g, contains('<gpxtpx:hr>140</gpxtpx:hr>'));
      final RunningActivity b = GpxImport.parse(g).activities.single;
      expect(b.heartRateSamples, isNotEmpty);
      expect((b.heartRateAverage! - a.heartRateAverage!).abs() <= 1, isTrue);
      expect(b.heartRateMax, a.heartRateMax);
    });

    test('una corsa senza fascia esce senza battito', () {
      final RunningActivity a = corsaConBattito();
      final RunningActivity senza = RunningActivity(
        startTime: a.startTime,
        name: a.name,
        type: a.type,
        durationSeconds: a.durationSeconds,
        distanceMeters: a.distanceMeters,
        route: a.route,
      );
      final String g = GpxExport.gpx(senza);
      expect(g, isNot(contains('<gpxtpx:hr>')));
      expect(GpxImport.parse(g).activities.single.heartRateAverage, isNull);
    });

    test('dal TCX di Garmin', () {
      final StringBuffer b = StringBuffer(
        '<?xml version="1.0"?><TrainingCenterDatabase><Activities>'
        '<Activity Sport="Running"><Lap><Track>',
      );
      final DateTime t0 = DateTime.utc(2026, 12, 11, 7);
      for (int i = 0; i < 300; i++) {
        b.write('<Trackpoint><Time>'
            '${t0.add(Duration(seconds: i * 2)).toIso8601String()}</Time>'
            '<Position><LatitudeDegrees>45.0</LatitudeDegrees>'
            '<LongitudeDegrees>${(9.0 + i * 6.67 / 78846.0).toStringAsFixed(7)}'
            '</LongitudeDegrees></Position>'
            '<HeartRateBpm><Value>155</Value></HeartRateBpm></Trackpoint>');
      }
      b.write('</Track></Lap></Activity></Activities></TrainingCenterDatabase>');
      final RunningActivity a = TcxImport.parse(b.toString()).activities.single;
      expect(a.heartRateAverage, 155);
    });

    test('dal FIT di un orologio', () {
      final RunningActivity a =
          FitImport.parse(_fitConBattito()).activities.single;
      expect(a.heartRateAverage, 150);
      expect(a.heartRateMax, 150);
    });

    test('nel grafico della corsa', () {
      final RunningActivity a = corsaConBattito();
      final List<ProfileSample> p =
          RunProfile.of(a.route, heartRate: a.heartRateSamples);
      expect(RunProfile.hasHeartRate(p), isTrue);
      expect(RunProfile.hasHeartRate(RunProfile.of(a.route)), isFalse);
    });
  });

  test('la voce dice il battito medio del giro', () {
    final CoachPhrases f = CoachPhrases(CoachPersonality.normal);
    expect(
      f.lapFull(
        lapNumber: 2,
        distanceLabel: 'un chilometro',
        timeLabel: 'cinque minuti',
        standardLength: true,
        heartRate: 152,
      ),
      contains('Battito medio 152.'),
    );
    expect(
      f.stepCompleted(
        stepLabel: 'Ripetuta 1/3',
        distanceLabel: '2 chilometri',
        timeLabel: 'otto minuti',
        heartRate: 171,
      ),
      contains('Battito medio 171.'),
    );
  });
}

/// Un FIT minimo: 300 punti ogni 2 s, verso est a 5:00/km, battito 150.
Uint8List _fitConBattito() {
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

  // Definizione locale 0 = record (20): ora, lat, lon, battito.
  u8(0x40);
  u8(0);
  u8(0);
  u16(20);
  u8(4);
  for (final List<int> c in <List<int>>[
    <int>[253, 4, 0x86],
    <int>[0, 4, 0x85],
    <int>[1, 4, 0x85],
    <int>[3, 1, 0x02],
  ]) {
    c.forEach(u8);
  }
  final int inizio =
      DateTime.utc(2026, 12, 11, 7).millisecondsSinceEpoch ~/ 1000 - 631065600;
  const double semi = 2147483648.0 / 180.0;
  for (int i = 0; i < 300; i++) {
    u8(0x00);
    u32(inizio + i * 2);
    u32((45.0 * semi).round());
    u32(((9.0 + i * 6.67 / 78846.0) * semi).round());
    u8(150);
  }
  final Uint8List dati = corpo.toBytes();
  final ByteData h = ByteData(12)
    ..setUint8(0, 12)
    ..setUint8(1, 0x10)
    ..setUint16(2, 2132, Endian.little)
    ..setUint32(4, dati.length, Endian.little);
  final Uint8List intestazione = h.buffer.asUint8List()
    ..setRange(8, 12, '.FIT'.codeUnits);
  return (BytesBuilder()
        ..add(intestazione)
        ..add(dati)
        ..add(<int>[0, 0]))
      .toBytes();
}
