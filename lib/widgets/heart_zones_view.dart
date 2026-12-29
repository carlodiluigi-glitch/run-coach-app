import 'package:flutter/material.dart';

import '../app/tokens.dart';
import '../services/heart_rate.dart';
import '../utils/formatters.dart';
import '../l10n/lingua.dart';

/// Il colore di una zona: dal freddo del recupero al rosso del massimo, come
/// sugli orologi, cosi' si legge senza leggere.
Color heartZoneColor(int zone, AppPalette p) {
  switch (zone) {
    case 1:
      return p.inkSoft;
    case 2:
      return p.blue;
    case 3:
      return p.green;
    case 4:
      return p.orange;
    case 5:
      return p.red;
    default:
      return p.inkFaint;
  }
}

/// Il tempo passato in ogni zona, una barra per zona.
///
/// PERCHE' BARRE ORIZZONTALI E NON UNA TORTA
/// -----------------------------------------
/// Perche' la domanda e' "quanto in ogni zona", e le lunghezze sulla stessa
/// riga di partenza si confrontano a colpo d'occhio; gli spicchi di una torta
/// no. E accanto c'e' il tempo vero, non solo la percentuale: "18 minuti in
/// zona 4" dice di piu' di "34%".
class HeartZonesBars extends StatelessWidget {
  const HeartZonesBars({
    super.key,
    required this.secondsInZones,
    required this.zones,
  });

  /// Indice 0 = sotto la zona 1, 1-5 = zone (vedi [HeartRateStats]).
  final List<int> secondsInZones;
  final HeartZones zones;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final int totale = secondsInZones.fold(0, (int a, int b) => a + b);
    if (totale <= 0) return const SizedBox.shrink();
    int massimo = 1;
    for (final int s in secondsInZones) {
      if (s > massimo) massimo = s;
    }

    return Column(
      children: <Widget>[
        for (int z = 5; z >= 1; z--)
          _riga(
            p,
            etichetta: 'Z$z  ${HeartZones.nameOf(z)}',
            secondi: secondsInZones[z],
            totale: totale,
            massimo: massimo,
            colore: heartZoneColor(z, p),
          ),
        if (secondsInZones[0] > 0)
          _riga(
            p,
            etichetta: tr('Sotto Z1'),
            secondi: secondsInZones[0],
            totale: totale,
            massimo: massimo,
            colore: p.inkFaint,
          ),
      ],
    );
  }

  Widget _riga(
    AppPalette p, {
    required String etichetta,
    required int secondi,
    required int totale,
    required int massimo,
    required Color colore,
  }) {
    final int percento = (secondi * 100 / totale).round();
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 104,
            child: Text(
              etichetta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: p.inkSoft),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) {
                final double w = secondi <= 0
                    ? 0
                    : (c.maxWidth * secondi / massimo).clamp(3.0, c.maxWidth);
                return Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: w,
                    height: 10,
                    decoration: BoxDecoration(
                      color: colore,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 84,
            child: Text(
              secondi <= 0
                  ? '-'
                  : '${formatDurationShort(secondi)} · $percento%',
              textAlign: TextAlign.right,
              maxLines: 1,
              style: AppText.number(12, color: p.ink),
            ),
          ),
        ],
      ),
    );
  }
}
