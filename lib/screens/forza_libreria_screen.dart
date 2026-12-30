import 'package:flutter/material.dart';

import '../app/tokens.dart';
import '../data/esercizi_forza.dart';
import '../models/forza.dart';
import '../widgets/corridore.dart';
import '../widgets/workout_blocks.dart';
import 'forza_screen.dart';
import '../l10n/lingua.dart';

/// LA LIBRERIA DEGLI ESERCIZI
/// ==========================
///
/// Tutti gli esercizi di Falcata per famiglia, ognuno col corridore che lo
/// fa. Tocchi una scheda e si apre: come si fa, a cosa serve, la dose.
class ForzaLibreriaScreen extends StatefulWidget {
  const ForzaLibreriaScreen({super.key});

  @override
  State<ForzaLibreriaScreen> createState() => _ForzaLibreriaScreenState();
}

class _ForzaLibreriaScreenState extends State<ForzaLibreriaScreen> {
  Famiglia? _famiglia;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final List<Famiglia> famiglie =
        _famiglia == null ? Famiglia.values : <Famiglia>[_famiglia!];

    return Scaffold(
      appBar: AppBar(title: Text(tr('Esercizi ({eserciziForza})', <String, Object?>{'eserciziForza': eserciziForza.length}))),
      body: SafeArea(
        child: CustomScrollView(
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenSide, 6, AppSpacing.screenSide, 6),
                  children: <Widget>[
                    for (final Famiglia? f in <Famiglia?>[null, ...Famiglia.values])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(f == null ? tr('Tutti') : f.nome),
                          selected: _famiglia == f,
                          selectedColor: forzaViola.withValues(alpha: 0.35),
                          onSelected: (_) => setState(() => _famiglia = f),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            for (final Famiglia f in famiglie) ...<Widget>[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenSide + 2, 14, AppSpacing.screenSide, 2),
                  child: Text(
                    f.nome.toUpperCase(),
                    style: AppText.groupHeader.copyWith(color: p.ink),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenSide + 2, 0, AppSpacing.screenSide, 8),
                  child: Text(
                    f.perche,
                    style: AppText.caption.copyWith(color: p.inkFaint),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenSide),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.82,
                  ),
                  delegate: SliverChildListDelegate(<Widget>[
                    for (final Esercizio e in eserciziForza)
                      if (e.famiglia == f) _Carta(esercizio: e),
                  ]),
                ),
              ),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }
}

class _Carta extends StatelessWidget {
  const _Carta({required this.esercizio});

  final Esercizio esercizio;

  @override
  Widget build(BuildContext context) {
    final Esercizio e = esercizio;
    return Material(
      color: WorkoutColors.card,
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => mostraEsercizio(context, e),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  for (int i = 1; i <= 3; i++)
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.only(right: 3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i <= e.livello
                            ? forzaViola
                            : const Color(0xFF3A3D42),
                      ),
                    ),
                  const Spacer(),
                  Text(
                    e.dose,
                    style: AppText.label
                        .copyWith(color: WorkoutColors.cardInkFaint),
                  ),
                ],
              ),
              Expanded(child: CorridoreAnimato(esercizio: e)),
              Text(
                e.nome,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.row.copyWith(
                  color: WorkoutColors.cardInk,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                e.cosa,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(color: WorkoutColors.cardInkFaint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
