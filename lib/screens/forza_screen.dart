import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/routes.dart';
import '../app/tokens.dart';
import '../data/esercizi_forza.dart';
import '../models/forza.dart';
import '../providers/forza_provider.dart';
import '../providers/plan_provider.dart';
import '../widgets/corridore.dart';
import '../widgets/workout_blocks.dart';
import '../l10n/lingua.dart';

/// FORZA PER CORRERE
/// =================
///
/// La seduta di potenziamento prima di cominciarla: che tipo, che livello,
/// gli esercizi uno sotto l'altro col corridore che li fa. Sotto, le
/// impostazioni: se la forza sta nel piano e a che livello.
///
/// Si apre con una seduta gia' scelta (quella del piano di oggi), oppure
/// senza: allora propone quella di oggi se c'e', altrimenti una Forza.
class ForzaScreen extends StatefulWidget {
  const ForzaScreen({super.key, this.seduta});

  final SedutaForza? seduta;

  @override
  State<ForzaScreen> createState() => _ForzaScreenState();
}

class _ForzaScreenState extends State<ForzaScreen> {
  TipoForza? _tipo;
  int? _livello;
  bool? _corta;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final ForzaProvider forza = context.watch<ForzaProvider>();
    final PlanProvider plans = context.watch<PlanProvider>();

    final SlotForza? oggi =
        forza.slotIl(plans.plan, DateTime.now(), pausa: plans.pausa);
    final SedutaForza base = widget.seduta ??
        (oggi != null ? forza.sedutaPer(oggi) : forza.seduta(TipoForza.forza));
    final SedutaForza seduta = forza.seduta(
      _tipo ?? base.tipo,
      livello: _livello ?? base.livello,
      corta: _corta ?? base.corta,
    );
    final int ultime = forza.fatteNegliUltimi(28);
    final bool fattaOggi = forza.fattaIl(DateTime.now()) != null;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Forza per correre'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenSide,
            4,
            AppSpacing.screenSide,
            28,
          ),
          children: <Widget>[
            // ------------------------------------------------ la seduta
            Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              decoration: BoxDecoration(
                color: WorkoutColors.card,
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    oggi != null && widget.seduta == null
                        ? tr('OGGI NEL PIANO')
                        : tr('A CASA · CORPO LIBERO'),
                    style: AppText.label
                        .copyWith(color: forzaViola, letterSpacing: 1.3),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    seduta.tipo.nome.toUpperCase(),
                    style: AppText.number(40, color: WorkoutColors.cardInk)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr('{minuti} min  ·  {esercizi} esercizi  ·  livello {livello}',
                            <String, Object?>{
                              'minuti': seduta.minuti,
                              'esercizi': seduta.blocchi.length,
                              'livello': seduta.livello,
                            }) +
                        (seduta.corta ? tr('  ·  corta') : ''),
                    style: AppText.row.copyWith(color: WorkoutColors.cardInkSoft),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    seduta.tipo.descrizione,
                    style:
                        AppText.caption.copyWith(color: WorkoutColors.cardInkFaint),
                  ),
                  const SizedBox(height: 14),
                  _Pillole<TipoForza>(
                    valori: TipoForza.values,
                    scelto: seduta.tipo,
                    nome: (TipoForza t) => t.nome,
                    onTap: (TipoForza t) => setState(() => _tipo = t),
                  ),
                  const SizedBox(height: 8),
                  _Pillole<int>(
                    valori: const <int>[1, 2, 3],
                    scelto: seduta.livello,
                    nome: (int l) => tr('Livello {l}', <String, Object?>{'l': l}),
                    onTap: (int l) => setState(() => _livello = l),
                  ),
                  const SizedBox(height: 8),
                  _Pillole<bool>(
                    valori: const <bool>[false, true],
                    scelto: seduta.corta,
                    nome: (bool c) => c ? tr('Corta') : tr('Intera'),
                    onTap: (bool c) => setState(() => _corta = c),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            for (int i = 0; i < seduta.blocchi.length; i++)
              _RigaEsercizio(
                numero: i + 1,
                blocco: seduta.blocchi[i],
                onTap: () => mostraEsercizio(context, seduta.blocchi[i].esercizio),
              ),

            const SizedBox(height: 10),
            SizedBox(
              height: 60,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: forzaViola,
                  foregroundColor: WorkoutColors.card,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                ),
                onPressed: () => Navigator.of(context)
                    .pushNamed(AppRoutes.forzaGuidata, arguments: seduta),
                icon: const Icon(Icons.play_arrow, size: 28),
                label: Text(
                  tr('INIZIA'),
                  style: AppText.number(24, color: WorkoutColors.card),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              fattaOggi
                  ? tr("Oggi l'hai già fatta. Se ne fai un'altra, falla leggera.")
                  : tr("Il telefono puoi metterlo per terra: il corridore fa l'esercizio, la voce "
                        'conta, il recupero parte da solo.'),
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: p.inkFaint),
            ),

            // ------------------------------------------------ nel piano
            const SizedBox(height: 22),
            Text(tr('NEL PIANO'), style: AppText.groupHeader.copyWith(color: p.inkFaint)),
            const SizedBox(height: 8),
            Material(
              color: p.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: Column(
                children: <Widget>[
                  SwitchListTile(
                    value: forza.attiva,
                    title: Text(tr('Metti la forza nel piano')),
                    subtitle: Text(
                      tr('Due a settimana, una nello scarico. Mai il giorno prima di ripetute, '
                          'lungo o gara.'),
                    ),
                    onChanged: forza.setAttiva,
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(tr('Livello nel piano'),
                            style: AppText.row.copyWith(color: p.ink)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <Widget>[
                            for (final int? l in <int?>[null, 1, 2, 3])
                              ChoiceChip(
                                label: Text(l == null ? tr('Automatico') : '$l'),
                                selected: forza.livelloScelto == l,
                                selectedColor: forzaViola.withValues(alpha: 0.35),
                                onSelected: (_) => forza.setLivello(l),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          tr('Automatico: livello 1 nella prima metà della costruzione, poi 2. Il 3 lo '
                              'scegli tu, quando il 2 è facile.'),
                          style: AppText.caption.copyWith(color: p.inkFaint),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.grid_view_rounded, color: forzaViola),
                    title: Text(tr('Tutti gli esercizi ({eserciziForza})', <String, Object?>{'eserciziForza': eserciziForza.length})),
                    subtitle: Text(ultime == 0
                        ? tr('Ancora nessuna seduta fatta')
                        : ultime == 1
                            ? tr('1 seduta nelle ultime quattro settimane')
                            : tr('{n} sedute nelle ultime quattro settimane',
                                <String, Object?>{'n': ultime})),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        Navigator.of(context).pushNamed(AppRoutes.forzaLibreria),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pillole<T> extends StatelessWidget {
  const _Pillole({
    required this.valori,
    required this.scelto,
    required this.nome,
    required this.onTap,
  });

  final List<T> valori;
  final T scelto;
  final String Function(T) nome;
  final void Function(T) onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (final T v in valori)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Material(
                color: v == scelto ? forzaViola : const Color(0xFF22252A),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onTap(v),
                  child: SizedBox(
                    height: 38,
                    child: Center(
                      child: Text(
                        nome(v),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(
                          color: v == scelto
                              ? WorkoutColors.card
                              : WorkoutColors.cardInkSoft,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _RigaEsercizio extends StatelessWidget {
  const _RigaEsercizio({
    required this.numero,
    required this.blocco,
    required this.onTap,
  });

  final int numero;
  final BloccoForza blocco;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final Esercizio e = blocco.esercizio;
    final String dose = '${blocco.serie} × ${e.quanti}'
        '${e.aTempo ? ' s' : ''}'
        '${e.perLato ? (e.famiglia == Famiglia.anche || e.famiglia == Famiglia.busto ? ' per lato' : ' per gamba') : ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: <Widget>[
                Container(
                  width: 92,
                  height: 82,
                  decoration: BoxDecoration(
                    color: WorkoutColors.card,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: CorridoreAnimato(esercizio: e),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '$numero · ${e.famiglia.nome.toUpperCase()}',
                        style: AppText.label.copyWith(color: p.inkFaint),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        e.nome,
                        style: AppText.row.copyWith(
                          color: p.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        e.cosa,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption.copyWith(color: p.inkFaint),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  dose,
                  textAlign: TextAlign.right,
                  style: AppText.caption.copyWith(
                    color: p.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// La scheda di un esercizio: il corridore grande, come si fa, a cosa serve.
Future<void> mostraEsercizio(BuildContext context, Esercizio e) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: WorkoutColors.card,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (BuildContext c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF3A3D42),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 220,
              child: CorridoreAnimato(esercizio: e, spessore: 0.8),
            ),
            const SizedBox(height: 8),
            Text(
              tr('{toUpperCase} · LIVELLO {livello}', <String, Object?>{'toUpperCase': e.famiglia.nome.toUpperCase(), 'livello': e.livello}),
              style: AppText.label.copyWith(color: forzaViola, letterSpacing: 1.3),
            ),
            const SizedBox(height: 4),
            Text(
              e.nome.toUpperCase(),
              style: AppText.number(28, color: WorkoutColors.cardInk)
                  .copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              e.dose,
              style: AppText.row.copyWith(color: WorkoutColors.cardInk),
            ),
            const SizedBox(height: 12),
            Text(
              e.come,
              style: AppText.body.copyWith(color: WorkoutColors.cardInkSoft),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(Icons.bolt, size: 18, color: forzaViola),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    tr('Lavora: {cosa}.', <String, Object?>{'cosa': e.cosa}),
                    style:
                        AppText.caption.copyWith(color: WorkoutColors.cardInkFaint),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
