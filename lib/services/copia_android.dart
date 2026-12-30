import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../utils/formatters.dart';
import '../utils/giorni.dart';
import '../l10n/lingua.dart';

/// La copia automatica che Android fa su Google Drive.
///
/// COME FUNZIONA
/// -------------
/// Android copia da solo i dati dell'app, di solito una volta al giorno, di
/// notte, col telefono in carica e in Wi-Fi, se nelle impostazioni del
/// telefono il backup Google e' attivo. Su un telefono nuovo, accedendo con lo
/// stesso account Google, i dati tornano da soli quando si installa l'app.
///
/// Dalla 2.23 Falcata dice ad Android di copiare solo l'archivio (le corse, il
/// piano, le impostazioni...) e non i riquadri della mappa, e un piccolo
/// agente nativo (FalcataBackupAgent.kt) segna in tre file quando la copia e'
/// stata fatta, se si e' fermata per lo spazio, e quando e' stata rimessa.
/// Questa classe li legge e li racconta.
///
/// Lo spazio di Google per ogni app e' 25 MB: oltre, la copia si ferma del
/// tutto. Per questo la pagina mostra anche quanto pesa l'archivio.
class StatoCopiaAndroid {
  const StatoCopiaAndroid({
    this.fatta,
    this.troppoIl,
    this.byteTroppo,
    this.rimessa,
  });

  /// L'ultima copia preparata da Android. `null` se non e' mai successo
  /// (o non da quando c'e' la 2.23).
  final DateTime? fatta;

  /// L'ultima volta che l'archivio ha superato lo spazio.
  final DateTime? troppoIl;

  /// Quanto pesava l'archivio quella volta, in byte.
  final int? byteTroppo;

  /// L'ultimo ripristino da una copia automatica.
  final DateTime? rimessa;

  /// La copia si e' fermata per lo spazio, e dopo non ce n'e' stata una buona.
  bool get ferma {
    final DateTime? t = troppoIl;
    if (t == null) return false;
    final DateTime? f = fatta;
    return f == null || t.isAfter(f);
  }

  /// Dai testi dei tre file, cosi' come li scrive l'agente.
  factory StatoCopiaAndroid.daTesti({
    String? fatta,
    String? troppo,
    String? rimessa,
  }) {
    DateTime? ora(String? s) {
      final int? ms = int.tryParse((s ?? '').trim().split(' ').first);
      if (ms == null || ms <= 0) return null;
      return DateTime.fromMillisecondsSinceEpoch(ms);
    }

    final List<String> parti = (troppo ?? '').trim().split(' ');
    return StatoCopiaAndroid(
      fatta: ora(fatta),
      troppoIl: ora(troppo),
      byteTroppo: parti.length > 1 ? int.tryParse(parti[1]) : null,
      rimessa: ora(rimessa),
    );
  }
}

class CopiaAndroid {
  CopiaAndroid._();

  /// Lo spazio che Google tiene per ogni app.
  static const int quotaByte = 25 * 1024 * 1024;

  static const String fileFatta = 'copia_android_fatta.txt';
  static const String fileTroppo = 'copia_android_troppo.txt';
  static const String fileRimessa = 'copia_android_rimessa.txt';

  /// Legge i tre file. Su Android `getApplicationSupportDirectory` e' la
  /// cartella "files" dell'app, dove li scrive l'agente.
  static Future<StatoCopiaAndroid> leggi() async {
    try {
      final Directory d = await getApplicationSupportDirectory();
      Future<String?> testo(String nome) async {
        final File f = File('${d.path}/$nome');
        if (!await f.exists()) return null;
        return f.readAsString();
      }

      return StatoCopiaAndroid.daTesti(
        fatta: await testo(fileFatta),
        troppo: await testo(fileTroppo),
        rimessa: await testo(fileRimessa),
      );
    } catch (_) {
      return const StatoCopiaAndroid();
    }
  }

  /// "3,2 MB".
  static String peso(int byte) {
    final double mb = byte / (1024 * 1024);
    if (mb < 0.1) return tr('meno di 0,1 MB');
    return '${mb.toStringAsFixed(1).replaceAll('.', Lingua.virgola)} MB';
  }

  /// La frase per la pagina "Copia di sicurezza".
  ///
  /// [byteArchivio] e' quanto pesa adesso l'archivio, `null` se non si sa.
  static String racconta(
    StatoCopiaAndroid s, {
    int? byteArchivio,
    DateTime? adesso,
  }) {
    final DateTime ora = adesso ?? DateTime.now();
    final List<String> righe = <String>[];

    if (s.ferma) {
      final int? b = s.byteTroppo;
      righe.add(
        tr("La copia automatica si è fermata: l'archivio {b}supera i 25 MB che Google "
            'tiene per ogni app. Usa "Salva una copia" qui sotto.', <String, Object?>{'b': b == null ? '' : '(${peso(b)}) '}),
      );
    } else {
      final DateTime? f = s.fatta;
      if (f == null) {
        righe.add(
          tr('Android non ha ancora fatto una copia automatica di Falcata. Di solito la '
              'fa una volta al giorno, di notte, col telefono in carica e in Wi-Fi, se '
              'nelle impostazioni del telefono il backup Google è attivo.'),
        );
      } else {
        final String quando = formatRelativeDay(f, now: ora);
        final String alle = formatTimeShort(f);
        righe.add(tr('Ultima copia automatica: {quando} alle {alle}.', <String, Object?>{'quando': quando, 'alle': alle}));
        if (giorniFra(f, ora) > 3) {
          righe.add(
            tr("È passato un po': controlla che nelle impostazioni del telefono il backup "
                'Google sia attivo.'),
          );
        }
      }
    }

    final int? b = byteArchivio;
    if (b != null && !s.ferma) {
      final int percento = (b * 100 / quotaByte).round();
      righe.add(
        percento >= 80
            ? tr("L'archivio pesa {peso}: è vicino al limite di 25 MB. Salva anche una "
                  'copia a mano.', <String, Object?>{'peso': peso(b)})
            : tr("L'archivio pesa {peso} su 25 MB disponibili.", <String, Object?>{'peso': peso(b)}),
      );
    }

    final DateTime? r = s.rimessa;
    if (r != null && giorniFra(r, ora) <= 30) {
      righe.add(
        tr("L'archivio è stato rimesso da una copia automatica il {formatDateShort}.", <String, Object?>{'formatDateShort': formatDateShort(r)}),
      );
    }
    return righe.join(' ');
  }
}
