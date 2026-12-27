import 'package:flutter/material.dart';

import '../services/native_bridge.dart';
import '../l10n/lingua.dart';

/// "L'ultima volta Falcata si e' chiusa per un errore."
///
/// PERCHE'
/// -------
/// Google raccoglie i crash solo dai telefoni con la diagnostica accesa, e un
/// tester a cui l'app si e' interrotta non compariva da nessuna parte. Dalla
/// 2.24 il codice nativo (RegistroErrori.kt) scrive l'errore sul telefono, e
/// qui, alla riapertura, si chiede all'utente se vuole mandarlo. Niente parte
/// da solo: lo manda lui, dove vuole, col pannello di condivisione.
///
/// La domanda si fa una volta sola: qualunque risposta, il rapporto si
/// cancella.
Future<void> proponiRapportoErrore(
  BuildContext context, {
  NativeBridge? bridge,
}) async {
  final NativeBridge b = bridge ?? NativeBridge();
  final String? rapporto = await b.ultimoErrore();
  if (rapporto == null || !context.mounted) return;

  final bool? manda = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(tr('Falcata si è chiusa per un errore')),
      content: Text(
        tr("L'ultima volta l'app si è chiusa all'improvviso. Se mandi il rapporto a "
            'chi sviluppa Falcata, si può capire cosa è successo e '
            "correggerlo.\n\nDentro c'è solo l'errore tecnico, la versione dell'app e il "
            'modello del telefono: niente corse, niente posizioni.'),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(tr('No, grazie')),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(tr('Manda il rapporto')),
        ),
      ],
    ),
  );

  if (manda == true) {
    await b.condividiTesto(
      testoRapporto(rapporto),
      titolo: tr('Manda il rapporto'),
    );
  }
  await b.cancellaErrore();
}

/// Il testo che parte: una riga che dice cos'e', poi il rapporto.
String testoRapporto(String grezzo) =>
    tr('Rapporto di errore di Falcata (puoi aggiungere qui sopra cosa stavi '
        'facendo):\n\n{grezzo}', <String, Object?>{'grezzo': grezzo.trim()});
