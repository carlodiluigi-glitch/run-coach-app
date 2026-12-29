import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/tokens.dart';
import '../providers/plan_provider.dart';
import '../services/rientro_service.dart';
import '../utils/formatters.dart';
import '../utils/giorni.dart';
import '../l10n/lingua.dart';

/// La pausa del piano, vista da Oggi e da Piano.
///
/// - Fermo: "PIANO IN PAUSA da 5 giorni" e il pulsante "Riprendo oggi".
/// - Nel rientro: "RIENTRO, settimana 1 di 2" con cosa vuol dire.
/// - Altrimenti niente.
class PausaCard extends StatelessWidget {
  const PausaCard({super.key});

  @override
  Widget build(BuildContext context) {
    final PlanProvider plans = context.watch<PlanProvider>();
    final PausaPiano? pausa = plans.pausa;
    if (pausa == null) return const SizedBox.shrink();
    final AppPalette p = AppPalette.of(context);
    final DateTime oggi = DateTime.now();

    if (pausa.inCorso) {
      final int giorni = pausa.giorniDiStop(oggi);
      return _Scheda(
        colore: p.red,
        icona: Icons.healing_rounded,
        occhiello: tr('PIANO IN PAUSA · {toUpperCase}', <String, Object?>{'toUpperCase': pausa.motivo.nome.toUpperCase()}),
        titolo: giorni <= 1 ? tr('Fermo da oggi') : tr('Fermo da {giorni} giorni', <String, Object?>{'giorni': giorni}),
        testo: tr('Le sedute sono sospese. Quando stai bene premi "Riprendo": il rientro si '
                   'calcola sui giorni di stop.'),
        azione: tr('Riprendo oggi'),
        onAzione: () => riprendiConRiepilogo(context),
        secondaria: tr('Annulla la pausa'),
        onSecondaria: () => plans.annullaPausa(),
      );
    }

    final int? settimana = plans.settimanaDiRientro(oggi);
    if (settimana == null) return const SizedBox.shrink();
    final int totale = plans.settimaneDiRientro();
    final DateTime al = pausa.al!;
    final List<SettimanaRientro> schema = const RientroService()
        .schema(pausa.giorniDiStop(al), pausa.motivo);
    final SettimanaRientro s = schema[settimana.clamp(0, schema.length - 1)];
    return _Scheda(
      colore: p.green,
      icona: Icons.trending_up_rounded,
      occhiello: tr('RIENTRO · SETTIMANA {settimana} DI {totale}', <String, Object?>{'settimana': settimana + 1, 'totale': totale}),
      titolo: tr('{s}% del piano{s2}', <String, Object?>{'s': (s.volume * 100).round(), 's2': s.qualita == 0 ? tr(', niente qualità') : tr(', una qualità')}),
      testo: tr('Dopo {giorniDiStop} giorni di stop ({toLowerCase}). Se qualcosa fa ancora '
                 'male, fermati di nuovo: un giorno in più adesso vale una settimana dopo.', <String, Object?>{'giorniDiStop': pausa.giorniDiStop(al), 'toLowerCase': pausa.motivo.nome.toLowerCase()}),
      secondaria: tr('Togli il rientro'),
      onSecondaria: () => plans.annullaPausa(),
    );
  }
}

class _Scheda extends StatelessWidget {
  const _Scheda({
    required this.colore,
    required this.icona,
    required this.occhiello,
    required this.titolo,
    required this.testo,
    this.azione,
    this.onAzione,
    this.secondaria,
    this.onSecondaria,
  });

  final Color colore;
  final IconData icona;
  final String occhiello;
  final String titolo;
  final String testo;
  final String? azione;
  final VoidCallback? onAzione;
  final String? secondaria;
  final VoidCallback? onSecondaria;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: colore.withValues(alpha: 0.6), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icona, size: 18, color: colore),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    occhiello,
                    style: AppText.label.copyWith(color: colore),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(titolo, style: AppText.title.copyWith(color: p.ink)),
            const SizedBox(height: 4),
            Text(testo, style: AppText.caption.copyWith(color: p.inkSoft)),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                if (azione != null)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: colore,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: onAzione,
                    child: Text(azione!),
                  ),
                const Spacer(),
                if (secondaria != null)
                  TextButton(
                    onPressed: onSecondaria,
                    child: Text(secondaria!),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Il foglio "Mi sono fermato": perche' e da quando.
Future<void> apriPausa(BuildContext context) {
  final PlanProvider plans = context.read<PlanProvider>();
  if (plans.inPausa) return riprendiConRiepilogo(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (BuildContext ctx) => const _FoglioPausa(),
  );
}

class _FoglioPausa extends StatefulWidget {
  const _FoglioPausa();

  @override
  State<_FoglioPausa> createState() => _FoglioPausaState();
}

class _FoglioPausaState extends State<_FoglioPausa> {
  MotivoPausa _motivo = MotivoPausa.malattia;
  DateTime _dal = soloGiorno(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final DateTime oggi = soloGiorno(DateTime.now());
    final DateTime ieri = piuGiorni(oggi, -1);

    Widget chip(String testo, bool scelto, VoidCallback onTap) => ChoiceChip(
          label: Text(testo),
          selected: scelto,
          onSelected: (_) => onTap(),
        );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(tr('MI SONO FERMATO'),
                style: AppText.label.copyWith(color: p.inkSoft)),
            const SizedBox(height: 4),
            Text(
              tr('Il piano aspetta. Quando riprendi, ti fa rientrare piano.'),
              style: AppText.body.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 16),
            Text(tr('Perché'), style: AppText.row.copyWith(color: p.ink)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: <Widget>[
                for (final MotivoPausa m in MotivoPausa.values)
                  chip(m.nome, _motivo == m,
                      () => setState(() => _motivo = m)),
              ],
            ),
            const SizedBox(height: 16),
            Text(tr('Da quando'), style: AppText.row.copyWith(color: p.ink)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: <Widget>[
                chip(tr('Oggi'), giorniFra(_dal, oggi) == 0,
                    () => setState(() => _dal = oggi)),
                chip(tr('Ieri'), giorniFra(_dal, ieri) == 0,
                    () => setState(() => _dal = ieri)),
                chip(
                  giorniFra(_dal, oggi) > 1
                      ? formatDateShort(_dal)
                      : tr('Un altro giorno'),
                  giorniFra(_dal, oggi) > 1,
                  () async {
                    final DateTime? d = await showDatePicker(
                      context: context,
                      initialDate: piuGiorni(oggi, -2),
                      firstDate: piuGiorni(oggi, -90),
                      lastDate: oggi,
                    );
                    if (d != null) setState(() => _dal = soloGiorno(d));
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              _motivo == MotivoPausa.malattia
                  ? tr('Con la febbre, o con tosse e petto chiuso, non si corre. Un raffreddore '
                        'leggero di solito si può correre piano.')
                  : _motivo == MotivoPausa.infortunio
                      ? tr('Dopo un infortunio il rientro ha una settimana in più, la più leggera. Se '
                            'il dolore resta, senti un medico.')
                      : tr('Viaggio, lavoro, un periodo pieno: il rientro si calcola solo sui giorni '
                            'di stop.'),
              style: AppText.caption.copyWith(color: p.inkFaint),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: p.red),
                onPressed: () async {
                  final NavigatorState nav = Navigator.of(context);
                  await context
                      .read<PlanProvider>()
                      .mettiInPausa(_dal, _motivo);
                  nav.pop();
                },
                child: Text(tr('Metti in pausa il piano')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Riprendo oggi": calcola il rientro e lo dice prima di applicarlo.
Future<void> riprendiConRiepilogo(BuildContext context) async {
  final PlanProvider plans = context.read<PlanProvider>();
  final PausaPiano? pausa = plans.pausa;
  if (pausa == null) return;
  final DateTime oggi = soloGiorno(DateTime.now());
  final int giorni = pausa.giorniDiStop(oggi);
  final List<SettimanaRientro> schema =
      const RientroService().schema(giorni, pausa.motivo);
  final String righe = schema.isEmpty
      ? tr("Tre giorni o meno: non hai perso niente, il piano riparte com'era.")
      : <String>[
          for (int i = 0; i < schema.length; i++)
            tr('Settimana {i}: {schema}%{schema2}', <String, Object?>{'i': i + 1, 'schema': (schema[i].volume * 100).round(), 'schema2': schema[i].qualita == 0 ? tr(', solo lenti') : tr(', una qualità')}),
        ].join('\n');
  final bool? ok = await showDialog<bool>(
    context: context,
    builder: (BuildContext c) => AlertDialog(
      title: Text(tr('{giorni} {giorni2} di stop', <String, Object?>{'giorni': giorni, 'giorni2': giorni == 1 ? tr('giorno') : tr('giorni')})),
      content: Text(
        schema.isEmpty
            ? righe
            : tr('Il rientro dura {schema} {schema2}:\n\n{righe}\n\nLe gare in calendario '
                  'restano.', <String, Object?>{'schema': schema.length, 'schema2': schema.length == 1 ? tr('settimana') : tr('settimane'), 'righe': righe}),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(c).pop(false),
          child: Text(tr('Non ancora')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(c).pop(true),
          child: Text(tr('Riprendo oggi')),
        ),
      ],
    ),
  );
  if (ok == true) await plans.riprendi(oggi);
}
