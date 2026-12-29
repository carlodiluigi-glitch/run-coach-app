import 'package:flutter/material.dart';

import '../app/tokens.dart';
import '../models/training_plan.dart';
import '../models/workout.dart';
import '../models/workout_step.dart';
import '../l10n/lingua.dart';

/// I colori delle sedute e dei blocchi di un allenamento.
///
/// PERCHE' COLORI FISSI E NON QUELLI DEL TEMA
/// ------------------------------------------
/// Sono un codice, come i colori delle zone sugli orologi: azzurro facile,
/// lime lavoro, grigio recupero, arancio medio, verde lungo. Lo stesso
/// tratto deve avere lo stesso colore sulla Home, nel dettaglio della seduta,
/// nella settimana e durante la corsa, chiaro o scuro che sia il tema; e i
/// blocchi stanno quasi sempre su una scheda scura, dove questi colori si
/// leggono tutti.
class WorkoutColors {
  const WorkoutColors._();

  static const Color easy = Color(0xFF8EA8FF);
  static const Color work = Color(0xFFD4FF3A);
  static const Color recovery = Color(0xFF4A4F55);
  static const Color steady = Color(0xFFFFB020);
  static const Color long = Color(0xFF3DDC84);
  static const Color race = Color(0xFFFF6B5E);

  /// La scheda scura su cui stanno i blocchi.
  static const Color card = Color(0xFF0E0F11);
  static const Color cardInk = Color(0xFFF2F3F5);
  static const Color cardInkSoft = Color(0xFFB9BEC4);
  static const Color cardInkFaint = Color(0xFF8B9096);

  /// Il colore di una seduta del piano.
  static Color forKind(SessionKind kind) {
    switch (kind) {
      case SessionKind.easy:
        return easy;
      case SessionKind.long:
        return long;
      case SessionKind.racePace:
      case SessionKind.fartlek:
        return steady;
      case SessionKind.threshold:
      case SessionKind.intervals:
      case SessionKind.repetitions:
        return work;
      case SessionKind.race:
        return race;
    }
  }

  /// Il colore di un passo di un allenamento. Un tratto "corsa" continuo
  /// prende il colore della seduta: in un lento e' facile, in un medio medio.
  static Color forStep(StepType type, {SessionKind? kind}) {
    switch (type) {
      case StepType.warmup:
      case StepType.cooldown:
        return easy;
      case StepType.interval:
        return work;
      case StepType.recovery:
        return recovery;
      case StepType.run:
      case StepType.generic:
        if (kind == null) return steady;
        return kind == SessionKind.threshold ||
                kind == SessionKind.intervals ||
                kind == SessionKind.repetitions
            ? steady
            : forKind(kind);
    }
  }

  /// Quanto e' alto un blocco: piu' e' duro, piu' e' alto. Si legge la forma
  /// della seduta a colpo d'occhio, come un profilo altimetrico.
  static double heightFor(StepType type) {
    switch (type) {
      case StepType.interval:
        return 1.0;
      case StepType.run:
      case StepType.generic:
        return 0.68;
      case StepType.warmup:
      case StepType.cooldown:
        return 0.4;
      case StepType.recovery:
        return 0.22;
    }
  }
}

/// L'allenamento disegnato come una fila di blocchi.
///
/// Ogni blocco e' un passo: largo quanto dura, alto quanto e' duro, del
/// colore del suo tipo. Durante la corsa [currentIndex] e [currentProgress]
/// segnano dove si e': i blocchi fatti restano pieni, quello in corso si
/// riempie, quelli da fare sono spenti.
class WorkoutBlocksBar extends StatelessWidget {
  const WorkoutBlocksBar({
    super.key,
    required this.workout,
    this.kind,
    this.height = 46,
    this.currentIndex,
    this.currentProgress = 0,
    this.flat = false,
  });

  final Workout workout;
  final SessionKind? kind;
  final double height;

  /// Il passo in corso (indice in [Workout.expand]), durante la corsa.
  final int? currentIndex;

  /// Quanto del passo in corso e' fatto, da 0 a 1.
  final double currentProgress;

  /// Tutti i blocchi della stessa altezza (la barra sottile della corsa).
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final List<ResolvedStep> passi = workout.expand();
    if (passi.isEmpty) return SizedBox(height: height);

    final List<Widget> blocchi = <Widget>[];
    for (int i = 0; i < passi.length; i++) {
      final ResolvedStep r = passi[i];
      final Color colore = WorkoutColors.forStep(r.step.type, kind: kind);
      final double alto =
          flat ? height : height * WorkoutColors.heightFor(r.step.type);
      final int flex = r.step.estimatedSeconds.clamp(20, 100000).toInt();

      Widget blocco;
      final int? corrente = currentIndex;
      if (corrente != null && i == corrente) {
        blocco = _BloccoInCorso(
          colore: colore,
          altezza: alto,
          fatto: currentProgress.clamp(0.0, 1.0),
        );
      } else {
        final bool spento = corrente != null && i > corrente;
        blocco = Container(
          height: alto,
          decoration: BoxDecoration(
            color: spento ? colore.withValues(alpha: 0.28) : colore,
            borderRadius: BorderRadius.circular(5),
          ),
        );
      }

      if (i > 0) blocchi.add(const SizedBox(width: 3));
      blocchi.add(Expanded(flex: flex, child: blocco));
    }

    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: blocchi,
      ),
    );
  }
}

class _BloccoInCorso extends StatelessWidget {
  const _BloccoInCorso({
    required this.colore,
    required this.altezza,
    required this.fatto,
  });

  final Color colore;
  final double altezza;
  final double fatto;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: altezza,
      decoration: BoxDecoration(
        color: colore.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: WorkoutColors.cardInk, width: 1.5),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: fatto <= 0 ? 0.001 : fatto,
          heightFactor: 1,
          child: Container(
            decoration: BoxDecoration(
              color: colore,
              borderRadius: BorderRadius.circular(3.5),
            ),
          ),
        ),
      ),
    );
  }
}

/// Una seduta senza allenamento a passi (un lento, un lungo): un blocco solo.
class SessionBlockBar extends StatelessWidget {
  const SessionBlockBar({super.key, required this.kind, this.height = 46});

  final SessionKind kind;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          height: height * (kind.isQuality ? 0.68 : 0.4),
          decoration: BoxDecoration(
            color: WorkoutColors.forKind(kind),
            borderRadius: BorderRadius.circular(5),
          ),
        ),
      ),
    );
  }
}

/// La legenda dei blocchi: solo i colori che compaiono davvero.
class WorkoutBlocksLegend extends StatelessWidget {
  const WorkoutBlocksLegend({super.key, required this.workout, this.kind});

  final Workout workout;
  final SessionKind? kind;

  @override
  Widget build(BuildContext context) {
    final Map<Color, String> voci = <Color, String>{};
    for (final ResolvedStep r in workout.expand()) {
      final Color c = WorkoutColors.forStep(r.step.type, kind: kind);
      voci.putIfAbsent(c, () => _nome(c));
    }
    if (voci.length < 2) return const SizedBox.shrink();
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: <Widget>[
        for (final MapEntry<Color, String> v in voci.entries)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: v.key,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                v.value,
                style: AppText.caption.copyWith(
                  fontSize: 11,
                  color: WorkoutColors.cardInkFaint,
                ),
              ),
            ],
          ),
      ],
    );
  }

  static String _nome(Color c) {
    if (c == WorkoutColors.easy) return tr('Facile');
    if (c == WorkoutColors.work) return tr('Ripetuta');
    if (c == WorkoutColors.recovery) return tr('Recupero');
    if (c == WorkoutColors.long) return tr('Lungo');
    if (c == WorkoutColors.race) return tr('Gara');
    return tr('Medio');
  }
}
