import 'en_corsa.dart';
import 'en_forza.dart';
import 'en_piano.dart';
import 'en_principale.dart';
import 'en_resto.dart';
import 'en_storico.dart';

/// Tutte le frasi inglesi, unite in una mappa sola.
///
/// Sono divise in piu' file per parte dell'app, cosi' ogni file resta
/// leggibile. Qui si uniscono a runtime e non come costante: una frase
/// uguale in due file non deve impedire all'app di compilare (vince
/// l'ultima, e il controllo delle doppie lo fa lo strumento di verifica).
final Map<String, String> testiInglesi = <String, String>{
  ...inglesePrincipale,
  ...ingleseCorsa,
  ...inglesePiano,
  ...ingleseStorico,
  ...ingleseForza,
  ...ingleseResto,
};
