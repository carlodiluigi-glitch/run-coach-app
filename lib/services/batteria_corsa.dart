import '../l10n/lingua.dart';

/// La batteria durante la corsa.
///
/// La corsa si salva su disco ogni quindici secondi, quindi un telefono che
/// si spegne non la perde: alla riaccensione Falcata propone di recuperarla.
/// Ma chi corre deve saperlo prima, non scoprirlo a casa: a 15% la voce lo
/// dice una volta, a 5% di nuovo, e a 5% si salva subito.
class AvvisoBatteria {
  const AvvisoBatteria({required this.frase, required this.soglia,
      required this.salvaSubito});

  final String frase;

  /// La soglia appena superata: non si ripete.
  final int soglia;

  /// Scrivere la corsa su disco adesso, senza aspettare il prossimo giro.
  final bool salvaSubito;
}

/// L'avviso da dare con la batteria a [livello], sapendo che l'ultima soglia
/// gia' detta e' [giaDetta] (101 = nessuna). `null` = niente da dire.
AvvisoBatteria? avvisoBatteria(int? livello, int giaDetta) {
  if (livello == null) return null;
  if (livello <= 5 && giaDetta > 5) {
    return AvvisoBatteria(
      frase: tr('Batteria al {livello} per cento. La corsa è salvata: se il telefono si '
                 'spegne, la ritrovi quando lo riaccendi.', <String, Object?>{'livello': livello}),
      soglia: 5,
      salvaSubito: true,
    );
  }
  if (livello <= 15 && giaDetta > 15) {
    return AvvisoBatteria(
      frase: tr('Batteria al {livello} per cento. La corsa si salva da sola, non perdi '
                 'niente.', <String, Object?>{'livello': livello}),
      soglia: 15,
      salvaSubito: false,
    );
  }
  return null;
}
