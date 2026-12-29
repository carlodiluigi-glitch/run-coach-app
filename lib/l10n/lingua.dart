import 'dart:ui' show PlatformDispatcher;

import 'inglese.dart';

/// LA LINGUA DELL'APP
/// ==================
///
/// Falcata e' nata in italiano, e l'italiano resta la lingua in cui si scrive
/// il codice: ogni frase che compare sullo schermo o che la voce dice si
/// scrive in italiano dentro `tr('...')`, e qui si cerca la sua versione
/// inglese.
///
/// PERCHE' LA FRASE ITALIANA E' LA CHIAVE
/// --------------------------------------
/// Perche' cosi' il codice si legge come prima: chi apre una schermata vede
/// la frase vera, non un nome come `home_week_title`. E perche' una frase che
/// non ha ancora la traduzione non rompe niente: resta in italiano. Il test
/// `traduzioni_test.dart` controlla che ogni `tr('...')` abbia la sua
/// versione inglese, cosi' non ne sfugge nessuna.
///
/// PERCHE' NON PASSA DAL CONTEXT
/// -----------------------------
/// Perche' molte frasi non nascono in una schermata: i titoli delle sedute
/// del piano, quello che dice la voce, i motivi della prontezza. Quelle parti
/// non hanno un `BuildContext`, e farglielo arrivare vorrebbe dire cambiare
/// mezza app. La lingua invece e' una sola per tutta l'app, e quando cambia
/// l'app intera si ridisegna (vedi `RunCoachApp`).
///
/// I VALORI DENTRO LE FRASI
/// ------------------------
/// Una frase con un numero dentro si scrive con un segnaposto fra graffe:
/// `tr('Hai corso {km} km', <String, Object?>{'km': km})`. L'inglese ha gli
/// stessi segnaposto, anche in un ordine diverso.

/// Come l'utente ha scelto la lingua.
enum LinguaScelta {
  /// Quella del telefono: italiano se il telefono e' in italiano, altrimenti
  /// inglese.
  automatica,
  italiano,
  inglese,
}

extension LinguaSceltaEtichetta on LinguaScelta {
  String get label {
    switch (this) {
      case LinguaScelta.automatica:
        return tr('Come il telefono');
      case LinguaScelta.italiano:
        // I nomi delle lingue restano nella loro lingua: chi non capisce
        // l'italiano deve poter trovare "English" anche in un menu italiano.
        return 'Italiano';
      case LinguaScelta.inglese:
        return 'English';
    }
  }

  String get storageKey => name;

  static LinguaScelta fromStorage(String? value) {
    for (final LinguaScelta l in LinguaScelta.values) {
      if (l.name == value) return l;
    }
    return LinguaScelta.automatica;
  }
}

/// La lingua in uso adesso.
class Lingua {
  Lingua._();

  static bool _inglese = false;

  /// `true` se l'app parla inglese.
  static bool get inglese => _inglese;

  /// Il codice della lingua in uso: `it` oppure `en`.
  static String get codice => _inglese ? 'en' : 'it';

  /// Decide la lingua dalla scelta dell'utente.
  ///
  /// [linguaTelefono] serve ai test; nell'app si legge dal sistema.
  static void applica(LinguaScelta scelta, {String? linguaTelefono}) {
    switch (scelta) {
      case LinguaScelta.italiano:
        _inglese = false;
        break;
      case LinguaScelta.inglese:
        _inglese = true;
        break;
      case LinguaScelta.automatica:
        final String telefono = linguaTelefono ??
            PlatformDispatcher.instance.locale.languageCode;
        _inglese = telefono != 'it';
        break;
    }
  }

  /// Il separatore dei decimali: la virgola in italiano, il punto in
  /// inglese. Si usa come `numero.replaceAll('.', Lingua.virgola)`.
  static String get virgola => _inglese ? '.' : ',';

  /// Per i test: forza una lingua.
  static void imposta({required bool inglese}) {
    _inglese = inglese;
  }

  static Map<String, String>? _dallInglese;

  /// Un nome salvato in una delle due lingue (il nome di una corsa:
  /// "Corsa libera", "Free run") mostrato nella lingua di adesso.
  ///
  /// Le corse prendono il nome nella lingua che c'era quando sono state
  /// fatte; senza questo, cambiando lingua lo Storico resterebbe a meta'.
  /// I nomi che non sono fra le frasi tradotte restano come sono.
  static String nomeSalvato(String nome) {
    if (_inglese) return testiInglesi[nome] ?? nome;
    final Map<String, String> indietro = _dallInglese ??= <String, String>{
      for (final MapEntry<String, String> e in testiInglesi.entries)
        if (!e.key.contains('{')) e.value: e.key,
    };
    return indietro[nome] ?? nome;
  }
}

final RegExp _segnaposto = RegExp(r'\{(\w+)\}');

/// La frase [italiano] nella lingua dell'app, con i valori al loro posto.
String tr(String italiano, [Map<String, Object?> valori = const <String, Object?>{}]) {
  String testo = italiano;
  if (Lingua.inglese) {
    testo = testiInglesi[italiano] ?? italiano;
  }
  if (valori.isEmpty) return testo;
  return testo.replaceAllMapped(_segnaposto, (Match m) {
    final String nome = m.group(1)!;
    if (!valori.containsKey(nome)) return m.group(0)!;
    return '${valori[nome]}';
  });
}
