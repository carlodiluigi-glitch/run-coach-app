import 'package:flutter/material.dart';

import '../app/tokens.dart';
import '../models/lap.dart';
import '../models/running_activity.dart';
import '../models/workout_step.dart';
import '../services/elevation_service.dart';
import '../services/session_classifier.dart';
import '../utils/formatters.dart';
import 'route_shape.dart';
import 'workout_blocks.dart';
import '../l10n/lingua.dart';

/// LE LOCANDINE PER I SOCIAL
/// =========================
///
/// Due immagini in formato storia (9:16, 1080 x 1920 una volta esportate):
///
/// - **Tabellone**: fondo scuro, il percorso in lime, i chilometri giganti.
///   Va bene per ogni corsa.
/// - **Seduta**: per le ripetute. I blocchi della seduta, il tempo di ogni
///   ripetuta, e una riga che dice com'e' andata (in progressione, regolari,
///   in calo).
///
/// PERCHE' COLORI FISSI
/// --------------------
/// L'immagine esce dal telefono e va su Instagram o WhatsApp: deve venire
/// uguale con il tema chiaro e con quello scuro, quindi non usa i colori del
/// tema ma quelli di Falcata, scritti qui.
///
/// PERCHE' MISURE FISSE
/// --------------------
/// 360 x 640 punti, esportati a 3x: la stessa immagine su ogni telefono,
/// qualunque sia la larghezza dello schermo.
class PosterSize {
  const PosterSize._();

  static const double width = 360;
  static const double height = 640;
}

const Color _scuro = WorkoutColors.card;
const Color _chiaro = Color(0xFFF4F4F1);
const Color _inchiostro = Color(0xFF0E0F11);
const Color _inchiostroSoft = Color(0xFF4A4F55);
const Color _riga = Color(0xFFE3E4DF);

String _dataOra(DateTime t) {
  const List<String> giorni = <String>[
    'lun', 'mar', 'mer', 'gio', 'ven', 'sab', 'dom',
  ];
  const List<String> mesi = <String>[
    'gen', 'feb', 'mar', 'apr', 'mag', 'giu',
    'lug', 'ago', 'set', 'ott', 'nov', 'dic',
  ];
  const List<String> days = <String>[
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
  ];
  const List<String> months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final DateTime l = t.toLocal();
  if (Lingua.inglese) {
    return '${days[l.weekday - 1]} ${l.day} ${months[l.month - 1]} · '
        '${l.hour.toString().padLeft(2, '0')}:'
        '${l.minute.toString().padLeft(2, '0')}';
  }
  return '${giorni[l.weekday - 1]} ${l.day} ${mesi[l.month - 1]} · '
      '${l.hour.toString().padLeft(2, '0')}:'
      '${l.minute.toString().padLeft(2, '0')}';
}

/// Il colore e il nome di quello che la corsa e' stata davvero.
Color _coloreIntensita(SessionIntensity i) {
  switch (i) {
    case SessionIntensity.recovery:
      return const Color(0xFF9AA0A6);
    case SessionIntensity.easy:
      return WorkoutColors.easy;
    case SessionIntensity.steady:
      return WorkoutColors.long;
    case SessionIntensity.moderate:
      return WorkoutColors.steady;
    case SessionIntensity.hard:
      return WorkoutColors.work;
  }
}

Widget _chip(String testo, Color colore) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: colore,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        testo.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
          color: _inchiostro,
        ),
      ),
    );

TextStyle _num(double size, Color c, {FontWeight w = FontWeight.w600}) =>
    TextStyle(
      fontFamily: AppText.numberFamily,
      fontSize: size,
      fontWeight: w,
      color: c,
      height: 1.0,
    );

TextStyle _lab(Color c) => TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.1,
      color: c,
    );

// ======================================================================
// A · Tabellone
// ======================================================================

class PosterTabellone extends StatelessWidget {
  const PosterTabellone({
    super.key,
    required this.activity,
    required this.elevation,
    this.intensity,
  });

  final RunningActivity activity;
  final ElevationSummary elevation;
  final SessionIntensity? intensity;

  @override
  Widget build(BuildContext context) {
    final bool conPercorso = RouteShape.canDraw(activity.route);
    final int? fc = activity.heartRateAverage;
    final int? cadenza = activity.dynamics?.cadenceSpm;
    final List<String> piede = <String>[
      if (elevation.isKnown && !elevation.isFlat)
        tr('Dislivello {elevation} m', <String, Object?>{'elevation': elevation.gainMeters.round()}),
      if (cadenza != null) tr('Cadenza {cadenza}', <String, Object?>{'cadenza': cadenza}),
    ];

    return Container(
      width: PosterSize.width,
      height: PosterSize.height,
      color: _scuro,
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'FALCATA',
                style: _num(20, WorkoutColors.cardInk, w: FontWeight.w700)
                    .copyWith(letterSpacing: 2.6),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _dataOra(activity.startTime),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: WorkoutColors.cardInkFaint,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            activity.nomeMostrato.toUpperCase(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _num(38, WorkoutColors.cardInk, w: FontWeight.w700),
          ),
          if (intensity != null) ...<Widget>[
            const SizedBox(height: 8),
            _chip(intensity!.label, _coloreIntensita(intensity!)),
          ],
          const SizedBox(height: 14),
          Expanded(
            child: conPercorso
                ? RouteShape(
                    route: activity.route,
                    height: double.infinity,
                    strokeWidth: 5,
                    color: WorkoutColors.work,
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(height: 12),
          Text(tr('DISTANZA'), style: _lab(WorkoutColors.cardInkFaint)),
          // Una mezza maratona ("21,10") deve starci come un 5 km.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Text(
                  formatDistance(activity.distanceMeters),
                  style: _num(108, WorkoutColors.work, w: FontWeight.w700),
                ),
                const SizedBox(width: 8),
                Text('km', style: _num(30, WorkoutColors.cardInkSoft)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _Valore(
                  label: tr('PASSO'),
                  value: formatPace(activity.averagePaceSecondsPerKm),
                ),
              ),
              Expanded(
                child: _Valore(
                  label: tr('TEMPO'),
                  value: formatDuration(activity.duration),
                ),
              ),
              Expanded(
                child: fc != null
                    ? _Valore(label: tr('BATTITO'), value: '$fc')
                    : elevation.isKnown && !elevation.isFlat
                        ? _Valore(
                            label: tr('DISLIVELLO'),
                            value: '${elevation.gainMeters.round()} m',
                          )
                        : const SizedBox.shrink(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.only(top: 10),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFF23262B))),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    fc != null ? piede.join(' · ') : '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: WorkoutColors.cardInkFaint,
                    ),
                  ),
                ),
                Text(
                  tr('FATTA DA CHI CORRE'),
                  maxLines: 1,
                  style: _num(14, WorkoutColors.work)
                      .copyWith(letterSpacing: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Valore extends StatelessWidget {
  const _Valore({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: _lab(WorkoutColors.cardInkFaint)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: _num(32, WorkoutColors.cardInk)),
        ),
      ],
    );
  }
}

// ======================================================================
// C · La seduta
// ======================================================================

/// Le ripetute di una corsa: i giri che erano fasi di lavoro.
List<Lap> repsOf(RunningActivity a) => <Lap>[
      for (final Lap l in a.laps)
        if (l.stepKind == StepType.interval.storageKey) l,
    ];

/// La locandina della seduta ha senso con almeno due ripetute.
bool canShowSession(RunningActivity a) => repsOf(a).length >= 2;

/// Com'e' andata la serie, in una riga.
///
/// Si guarda il passo, non il tempo, cosi' una serie di ripetute di lunghezza
/// diversa (piramide) si legge lo stesso.
String sessionComment(List<Lap> reps) {
  final List<double> passi = <double>[
    for (final Lap l in reps)
      if (l.paceSecondsPerKm != null) l.paceSecondsPerKm!,
  ];
  if (passi.length < 2) return tr('Seduta completata');
  double piuVeloce = passi.first;
  double piuLento = passi.first;
  int indiceVeloce = 0;
  for (int i = 0; i < passi.length; i++) {
    if (passi[i] < piuVeloce) {
      piuVeloce = passi[i];
      indiceVeloce = i;
    }
    if (passi[i] > piuLento) piuLento = passi[i];
  }
  final double scarto = piuLento - piuVeloce;
  bool progressione = true;
  for (int i = 1; i < passi.length; i++) {
    if (passi[i] > passi[i - 1] + 0.5) progressione = false;
  }
  if (progressione && passi.last < passi.first - 1) {
    return tr('In progressione: ogni ripetuta più veloce della prima');
  }
  if (scarto <= 4) {
    return tr('Regolari: tutte entro {scarto} secondi al km', <String, Object?>{'scarto': scarto.round()});
  }
  if (passi.last > passi.first + 4) {
    return tr('In calo verso la fine: la più veloce è stata la {indiceVeloce}ª', <String, Object?>{'indiceVeloce': indiceVeloce + 1});
  }
  return tr('La più veloce è stata la {indiceVeloce}ª', <String, Object?>{'indiceVeloce': indiceVeloce + 1});
}

class PosterSeduta extends StatelessWidget {
  const PosterSeduta({
    super.key,
    required this.activity,
    this.intensity,
  });

  final RunningActivity activity;
  final SessionIntensity? intensity;

  static const int maxRighe = 6;

  @override
  Widget build(BuildContext context) {
    final List<Lap> reps = repsOf(activity);
    final List<Lap> mostrate = reps.take(maxRighe).toList();
    final int? fc = activity.heartRateAverage;
    final int? fcMax = activity.heartRateMax;

    return Container(
      width: PosterSize.width,
      height: PosterSize.height,
      color: _chiaro,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'FALCATA',
                style: _num(18, _inchiostro, w: FontWeight.w700)
                    .copyWith(letterSpacing: 2.4),
              ),
              const Spacer(),
              if (intensity != null)
                Flexible(
                  child: _chip(intensity!.label, _coloreIntensita(intensity!)),
                ),
            ],
          ),
          const SizedBox(height: 14),
          // Su una riga sola: se il nome e' lungo si rimpicciolisce, cosi'
          // le ripetute hanno sempre il loro posto.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              activity.nomeMostrato.toUpperCase(),
              maxLines: 1,
              style: _num(52, _inchiostro, w: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            tr('{dataOra} · {formatDistance} km in {formatDuration}', <String, Object?>{'dataOra': _dataOra(activity.startTime), 'formatDistance': formatDistance(activity.distanceMeters), 'formatDuration': formatDuration(activity.duration)}),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: _inchiostroSoft),
          ),
          const SizedBox(height: 14),

          // I blocchi della seduta, dai giri.
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _scuro,
              borderRadius: BorderRadius.circular(18),
            ),
            child: SizedBox(
              height: 56,
              child: _BlocchiDaiGiri(laps: activity.laps),
            ),
          ),
          const SizedBox(height: 14),
          // Le ripetute e il commento. Se per caso non ci stanno (nomi
          // lunghissimi, caratteri enormi), si tagliano in fondo invece di
          // rompere l'immagine.
          Expanded(
            child: ClipRect(
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      reps.length > maxRighe
                          ? tr('LE RIPETUTE · {reps} (le prime {maxRighe})', <String, Object?>{'reps': reps.length, 'maxRighe': maxRighe})
                          : tr('LE RIPETUTE'),
                      style: _lab(_inchiostroSoft),
                    ),
                    for (int i = 0; i < mostrate.length; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          border: i == mostrate.length - 1
                              ? null
                              : const Border(bottom: BorderSide(color: _riga)),
                        ),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 6,
                              height: 24,
                              decoration: BoxDecoration(
                                color: WorkoutColors.work,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${i + 1} · ${_metri(mostrate[i].distanceMeters)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: _inchiostro,
                                ),
                              ),
                            ),
                            Text(
                              formatDuration(
                                Duration(seconds: mostrate[i].durationSeconds),
                              ),
                              style: _num(22, _inchiostro),
                            ),
                            SizedBox(
                              width: 70,
                              child: Text(
                                '${formatPace(mostrate[i].paceSecondsPerKm)} /km',
                                textAlign: TextAlign.right,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: _inchiostroSoft,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: WorkoutColors.long,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Icon(
                              Icons.trending_up_rounded,
                              size: 18,
                              color: _inchiostro,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              sessionComment(reps),
                              style: const TextStyle(
                                fontSize: 13,
                                height: 1.3,
                                color: _inchiostro,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  fc == null
                      ? ''
                      : tr('♥ medio {fc}{fcMax}', <String, Object?>{'fc': fc, 'fcMax': fcMax == null ? '' : ' · max $fcMax'}),
                  style: const TextStyle(fontSize: 11, color: _inchiostroSoft),
                ),
              ),
              Text(
                tr('FATTA DA CHI CORRE'),
                style: _num(14, _inchiostro).copyWith(letterSpacing: 1.4),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _metri(double m) {
    if (m >= 1000 && (m % 1000) < 30) {
      return '${(m / 1000).round()} km';
    }
    return '${(m / 10).round() * 10} m';
  }
}

/// I giri della corsa come blocchi: larghi quanto sono durati, alti e
/// colorati secondo la fase. Gli stessi colori dei blocchi della seduta.
class _BlocchiDaiGiri extends StatelessWidget {
  const _BlocchiDaiGiri({required this.laps});

  final List<Lap> laps;

  @override
  Widget build(BuildContext context) {
    final List<Widget> blocchi = <Widget>[];
    for (int i = 0; i < laps.length; i++) {
      final Lap l = laps[i];
      StepType tipo = StepType.run;
      for (final StepType t in StepType.values) {
        if (t.storageKey == l.stepKind) tipo = t;
      }
      if (i > 0) blocchi.add(const SizedBox(width: 3));
      blocchi.add(
        Expanded(
          flex: l.durationSeconds.clamp(10, 100000).toInt(),
          child: FractionallySizedBox(
            heightFactor: WorkoutColors.heightFor(tipo),
            alignment: Alignment.bottomCenter,
            child: Container(
              decoration: BoxDecoration(
                color: WorkoutColors.forStep(tipo),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: blocchi,
    );
  }
}
