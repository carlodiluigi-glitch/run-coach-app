import '../models/running_activity.dart';

/// I numeri di un periodo: settimana, mese, anno o da sempre.
///
/// Puro, senza Flutter: la schermata delle statistiche lo disegna, i test lo
/// controllano.

enum StatsPeriod { week, month, year, all }

extension StatsPeriodLabel on StatsPeriod {
  String get label {
    switch (this) {
      case StatsPeriod.week:
        return 'Settimana';
      case StatsPeriod.month:
        return 'Mese';
      case StatsPeriod.year:
        return 'Anno';
      case StatsPeriod.all:
        return 'Sempre';
    }
  }

  /// Come si chiama il periodo in corso nella scheda grande.
  String get currentLabel {
    switch (this) {
      case StatsPeriod.week:
        return 'questa settimana';
      case StatsPeriod.month:
        return 'questo mese';
      case StatsPeriod.year:
        return 'quest\'anno';
      case StatsPeriod.all:
        return 'in tutto';
    }
  }

  /// Il titolo del grafico.
  String get chartLabel {
    switch (this) {
      case StatsPeriod.week:
        return 'VOLUME · ULTIME 8 SETTIMANE';
      case StatsPeriod.month:
        return 'VOLUME · ULTIMI 12 MESI';
      case StatsPeriod.year:
        return 'VOLUME · ULTIMI 5 ANNI';
      case StatsPeriod.all:
        return 'VOLUME · ANNO PER ANNO';
    }
  }
}

/// Una barra del grafico.
class PeriodBar {
  const PeriodBar({
    required this.label,
    required this.km,
    required this.current,
  });

  final String label;
  final double km;

  /// La barra del periodo in corso.
  final bool current;
}

class PeriodSummary {
  const PeriodSummary({
    required this.period,
    required this.km,
    required this.runs,
    required this.seconds,
    required this.longestMeters,
    required this.bars,
  });

  final StatsPeriod period;
  final double km;
  final int runs;
  final int seconds;
  final double longestMeters;
  final List<PeriodBar> bars;

  /// Passo medio del periodo, in secondi al km, o `null` senza chilometri.
  double? get paceSecPerKm => km <= 0.05 ? null : seconds / km;
}

class PeriodStats {
  const PeriodStats._();

  static const List<String> _mesi = <String>[
    'gen', 'feb', 'mar', 'apr', 'mag', 'giu',
    'lug', 'ago', 'set', 'ott', 'nov', 'dic',
  ];

  static DateTime _giorno(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime _lunedi(DateTime d) =>
      DateTime(d.year, d.month, d.day - (d.weekday - 1));

  static PeriodSummary summarize(
    List<RunningActivity> activities,
    StatsPeriod period, {
    DateTime? now,
  }) {
    final DateTime adesso = now ?? DateTime.now();
    final DateTime oggi = _giorno(adesso);

    // Dove comincia il periodo in corso.
    final DateTime? inizio;
    switch (period) {
      case StatsPeriod.week:
        inizio = _lunedi(oggi);
        break;
      case StatsPeriod.month:
        inizio = DateTime(oggi.year, oggi.month);
        break;
      case StatsPeriod.year:
        inizio = DateTime(oggi.year);
        break;
      case StatsPeriod.all:
        inizio = null;
        break;
    }

    double metri = 0;
    int corse = 0;
    int secondi = 0;
    double lunga = 0;
    for (final RunningActivity a in activities) {
      final DateTime t = a.startTime.toLocal();
      if (inizio != null && t.isBefore(inizio)) continue;
      if (t.isAfter(adesso)) continue;
      metri += a.distanceMeters;
      corse++;
      secondi += a.durationSeconds;
      if (a.distanceMeters > lunga) lunga = a.distanceMeters;
    }

    return PeriodSummary(
      period: period,
      km: metri / 1000,
      runs: corse,
      seconds: secondi,
      longestMeters: lunga,
      bars: _bars(activities, period, oggi),
    );
  }

  static List<PeriodBar> _bars(
    List<RunningActivity> activities,
    StatsPeriod period,
    DateTime oggi,
  ) {
    switch (period) {
      case StatsPeriod.week:
        final DateTime questa = _lunedi(oggi);
        return <PeriodBar>[
          for (int i = 7; i >= 0; i--)
            _barra(
              activities,
              DateTime(questa.year, questa.month, questa.day - 7 * i),
              DateTime(questa.year, questa.month, questa.day - 7 * i + 7),
              '${DateTime(questa.year, questa.month, questa.day - 7 * i).day}/'
                  '${DateTime(questa.year, questa.month, questa.day - 7 * i).month}',
              i == 0,
            ),
        ];
      case StatsPeriod.month:
        return <PeriodBar>[
          for (int i = 11; i >= 0; i--)
            _barra(
              activities,
              DateTime(oggi.year, oggi.month - i),
              DateTime(oggi.year, oggi.month - i + 1),
              _mesi[DateTime(oggi.year, oggi.month - i).month - 1],
              i == 0,
            ),
        ];
      case StatsPeriod.year:
        return <PeriodBar>[
          for (int i = 4; i >= 0; i--)
            _barra(
              activities,
              DateTime(oggi.year - i),
              DateTime(oggi.year - i + 1),
              '${oggi.year - i}',
              i == 0,
            ),
        ];
      case StatsPeriod.all:
        int primo = oggi.year;
        for (final RunningActivity a in activities) {
          final int y = a.startTime.toLocal().year;
          if (y < primo) primo = y;
        }
        // Al massimo otto anni: oltre le barre diventano fili.
        if (oggi.year - primo > 7) primo = oggi.year - 7;
        return <PeriodBar>[
          for (int y = primo; y <= oggi.year; y++)
            _barra(
              activities,
              DateTime(y),
              DateTime(y + 1),
              '$y',
              y == oggi.year,
            ),
        ];
    }
  }

  static PeriodBar _barra(
    List<RunningActivity> activities,
    DateTime da,
    DateTime a,
    String etichetta,
    bool corrente,
  ) {
    double metri = 0;
    for (final RunningActivity x in activities) {
      final DateTime t = x.startTime.toLocal();
      if (t.isBefore(da) || !t.isBefore(a)) continue;
      metri += x.distanceMeters;
    }
    return PeriodBar(label: etichetta, km: metri / 1000, current: corrente);
  }
}
