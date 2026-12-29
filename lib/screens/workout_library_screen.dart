import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/routes.dart';
import '../models/workout.dart';
import '../models/workout_step.dart';
import '../providers/workout_provider.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/empty_state.dart';
import '../l10n/lingua.dart';

/// Libreria degli allenamenti programmati.
class WorkoutLibraryScreen extends StatelessWidget {
  const WorkoutLibraryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final WorkoutProvider provider = context.watch<WorkoutProvider>();
    final List<Workout> workouts = provider.workouts;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Allenamenti')),
        actions: <Widget>[
          IconButton(
            tooltip: tr('Aggiungi esempio'),
            icon: const Icon(Icons.auto_awesome_outlined),
            onPressed: () async {
              await provider.save(WorkoutProvider.sampleIntervalWorkout());
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                    content: Text(tr('Allenamento di esempio aggiunto.'))),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            Navigator.of(context).pushNamed(AppRoutes.workoutBuilder),
        icon: const Icon(Icons.add),
        label: Text(tr('Nuovo')),
      ),
      body: workouts.isEmpty
          ? EmptyState(
              icon: Icons.list_alt,
              title: tr('Nessun allenamento salvato'),
              message:
                  tr('Crea il tuo primo allenamento a intervalli, oppure aggiungi quello di '
                      'esempio dal pulsante in alto a destra.'),
              actionLabel: tr('Crea allenamento'),
              onAction: () =>
                  Navigator.of(context).pushNamed(AppRoutes.workoutBuilder),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: workouts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (BuildContext context, int index) {
                final Workout workout = workouts[index];
                return _WorkoutCard(workout: workout);
              },
            ),
    );
  }
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.workout});

  final Workout workout;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final WorkoutProvider provider = context.read<WorkoutProvider>();

    return AppCard(
      onTap: () => Navigator.of(context)
          .pushNamed(AppRoutes.workoutBuilder, arguments: workout),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  workout.name,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (String value) async {
                  switch (value) {
                    case 'edit':
                      Navigator.of(context).pushNamed(
                        AppRoutes.workoutBuilder,
                        arguments: workout,
                      );
                      break;
                    case 'duplicate':
                      await provider.duplicate(workout);
                      break;
                    case 'delete':
                      final bool? ok = await showDialog<bool>(
                        context: context,
                        builder: (BuildContext ctx) => AlertDialog(
                          title: Text(tr("Eliminare l'allenamento?")),
                          content: Text(
                              tr('L\'allenamento "{name}" verra rimosso.', <String, Object?>{'name': workout.name})),
                          actions: <Widget>[
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: Text(tr('Annulla')),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.of(ctx).pop(true),
                              child: Text(tr('Elimina')),
                            ),
                          ],
                        ),
                      );
                      if (ok == true) await provider.remove(workout.id);
                      break;
                  }
                },
                itemBuilder: (BuildContext ctx) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(value: 'edit', child: Text(tr('Modifica'))),
                  PopupMenuItem<String>(
                      value: 'duplicate', child: Text(tr('Duplica'))),
                  PopupMenuItem<String>(
                      value: 'delete', child: Text(tr('Elimina'))),
                ],
              ),
            ],
          ),
          Text(
            tr('{totalSteps} fasi - stima {formatDistanceWithUnit} / {formatDurationShort}', <String, Object?>{'totalSteps': workout.totalSteps, 'formatDistanceWithUnit': formatDistanceWithUnit(workout.estimatedMeters, decimals: 1), 'formatDurationShort': formatDurationShort(workout.estimatedSeconds)}),
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              for (final WorkoutBlock block in workout.blocks)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    block.isRepeated
                        ? '${block.repeat}x ${_blockSummary(block)}'
                        : _blockSummary(block),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: () => Navigator.of(context)
                  .pushNamed(AppRoutes.run, arguments: workout),
              icon: const Icon(Icons.play_arrow),
              label: Text(tr('AVVIA ALLENAMENTO')),
            ),
          ),
        ],
      ),
    );
  }

  static String _blockSummary(WorkoutBlock block) {
    if (block.steps.isEmpty) return tr('vuoto');
    return block.steps.map((WorkoutStep s) => s.goalLabel).join(' + ');
  }
}
