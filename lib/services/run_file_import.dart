import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../models/running_activity.dart';
import 'gpx_import.dart';
import '../l10n/lingua.dart';

/// Legge un file di corsa qualunque: GPX, TCX o FIT.
///
/// PERCHE' TRE FORMATI
/// -------------------
/// Perche' ogni orologio esporta a modo suo. Strava e quasi tutte le app danno
/// il GPX; Garmin Connect, dalla singola attivita', da' il TCX o il file
/// originale, che e' un FIT; e l'archivio completo che Garmin manda per email
/// e' fatto solo di FIT. Leggere solo il GPX voleva dire chiedere a chi ha un
/// Garmin di convertire le corse una per una: e' esattamente la lamentela da
/// cui nasce questo file.
///
/// Il formato si riconosce dal contenuto, non dal nome: un file rinominato
/// male si legge lo stesso.
class RunFileImport {
  const RunFileImport._();

  static GpxResult parse(Uint8List bytes, {String nome = ''}) {
    if (FitImport.isFit(bytes)) return FitImport.parse(bytes);
    final String testo = utf8.decode(bytes, allowMalformed: true);
    if (testo.contains('TrainingCenterDatabase')) return TcxImport.parse(testo);
    if (testo.contains('<gpx') || testo.contains(':gpx') || testo.contains('trkpt')) {
      return GpxImport.parse(testo);
    }
    return GpxResult.failed(
      nome.isEmpty
          ? tr('Questo file non è un GPX, un TCX o un FIT.')
          : tr('{nome} non è un GPX, un TCX o un FIT.', <String, Object?>{'nome': nome}),
    );
  }
}

/// Il TCX di Garmin: un XML con le corse divise in giri e punti.
///
/// Si legge come il GPX - estrattore di punti, non lettore XML completo - e
/// ogni `<Activity>` diventa una corsa. Le espressioni sono compilate una volta
/// sola e scorrono il testo in un passaggio: un TCX di un'ora ha migliaia di
/// punti, e rifare il lavoro punto per punto lo renderebbe lentissimo.
class TcxImport {
  const TcxImport._();

  static final RegExp _punto = RegExp(
    r'<(?:[A-Za-z0-9_.-]+:)?Trackpoint\s*>(.*?)</(?:[A-Za-z0-9_.-]+:)?Trackpoint\s*>',
    dotAll: true,
  );
  static final RegExp _lat = RegExp(
      r'<(?:[A-Za-z0-9_.-]+:)?LatitudeDegrees\s*>\s*([^<\s]+)');
  static final RegExp _lon = RegExp(
      r'<(?:[A-Za-z0-9_.-]+:)?LongitudeDegrees\s*>\s*([^<\s]+)');
  static final RegExp _quota = RegExp(
      r'<(?:[A-Za-z0-9_.-]+:)?AltitudeMeters\s*>\s*([^<\s]+)');
  static final RegExp _ora =
      RegExp(r'<(?:[A-Za-z0-9_.-]+:)?Time\s*>\s*([^<\s]+)');
  static final RegExp _sport = RegExp(r'''Sport\s*=\s*["']([^"']+)["']''');

  /// Il battito del punto: <HeartRateBpm><Value>156</Value></HeartRateBpm>.
  static final RegExp _battito = RegExp(
    r'HeartRateBpm[^>]*>\s*<(?:[A-Za-z0-9_.-]+:)?Value>\s*(\d+)',
  );

  static GpxResult parse(String xml) {
    final List<String> attivita = GpxImport.blocchi(xml, 'Activity');
    if (attivita.isEmpty) {
      return GpxResult.failed(
        tr('Questo TCX non contiene nessuna attività.'),
      );
    }

    // Lo sport sta nel tag di apertura, che blocchi() taglia via: si
    // leggono a parte, nello stesso ordine.
    final List<String> sport = <String>[
      for (final Match m in RegExp(
        r'<(?:[A-Za-z0-9_.-]+:)?Activity(\s[^>]*)?>',
      ).allMatches(xml))
        _sport.firstMatch(m.group(1) ?? '')?.group(1) ?? '',
    ];

    final List<RunningActivity> corse = <RunningActivity>[];
    int scartate = 0;
    final int tetto = math.min(attivita.length, GpxImport.maxPerFile);
    for (int i = 0; i < tetto; i++) {
      final String s = i < sport.length ? sport[i].toLowerCase() : '';
      if (s.isNotEmpty && s != 'running' && s != 'other') {
        scartate++; // una pedalata, una camminata
        continue;
      }
      final List<ImportPoint> punti = <ImportPoint>[];
      for (final Match m in _punto.allMatches(attivita[i])) {
        final String p = m.group(1) ?? '';
        final double? lat = double.tryParse(_lat.firstMatch(p)?.group(1) ?? '');
        final double? lon = double.tryParse(_lon.firstMatch(p)?.group(1) ?? '');
        if (lat == null || lon == null) continue; // tapis roulant: niente GPS
        if (lat.abs() > 90 || lon.abs() > 180) continue;
        punti.add(ImportPoint(
          lat: lat,
          lon: lon,
          quota: double.tryParse(_quota.firstMatch(p)?.group(1) ?? ''),
          quando: DateTime.tryParse(_ora.firstMatch(p)?.group(1) ?? '')?.toLocal(),
          battito: int.tryParse(_battito.firstMatch(p)?.group(1) ?? ''),
        ));
      }
      final RunningActivity? corsa = GpxImport.corsaDa(
        punti,
        tr('Corsa importata'),
        origine: 'TCX',
      );
      if (corsa == null) {
        scartate++;
      } else {
        corse.add(corsa);
      }
    }

    if (corse.isEmpty && scartate == 0) {
      return GpxResult.failed(
        tr("Nel TCX non c'è nessuna corsa all'aperto da importare."),
      );
    }
    return GpxResult.ok(
      corse,
      skipped: scartate,
      overLimit: attivita.length - tetto,
    );
  }
}

/// Il FIT: il formato binario degli orologi Garmin (e di Coros, Suunto,
/// Wahoo...).
///
/// COME E' FATTO, IN BREVE
/// -----------------------
/// Un'intestazione, poi una fila di messaggi. Prima arriva un messaggio di
/// DEFINIZIONE che dice "il tipo locale 0 sono punti traccia, con questi
/// campi di queste dimensioni", poi i messaggi di DATI che seguono quella
/// definizione. Qui si leggono solo due tipi di messaggio:
///
///  - `record` (20): un punto traccia - ora, latitudine, longitudine, quota,
///    battito;
///  - `session` (18): lo sport, per lasciare fuori pedalate e camminate.
///
/// Tutto il resto (potenza, giri, campi degli sviluppatori) si salta
/// sapendone solo la lunghezza, che la definizione dice sempre.
///
/// Come per il GPX, l'errore possibile e' "questo file non si legge", mai
/// "si legge storto": ogni lettura controlla di non uscire dal file.
class FitImport {
  const FitImport._();

  /// Secondi fra il 1 gennaio 1970 e il 31 dicembre 1989, l'anno zero del FIT.
  static const int _epocaFit = 631065600;

  static const int _record = 20;
  static const int _session = 18;

  static bool isFit(Uint8List b) =>
      b.length >= 12 &&
      b[8] == 0x2E && // .
      b[9] == 0x46 && // F
      b[10] == 0x49 && // I
      b[11] == 0x54; // T

  static GpxResult parse(Uint8List b) {
    if (!isFit(b)) {
      return GpxResult.failed(tr('Questo non è un file FIT.'));
    }
    final ByteData bd = ByteData.sublistView(b);
    final int intestazione = b[0];
    if (intestazione < 12 || intestazione > b.length) {
      return GpxResult.failed(tr('Il file FIT è rovinato.'));
    }
    final int dati = bd.getUint32(4, Endian.little);
    final int fine = math.min(intestazione + dati, b.length);

    final Map<int, _Definizione> definizioni = <int, _Definizione>{};
    final List<ImportPoint> punti = <ImportPoint>[];
    int ultimaOra = -1;
    int? sport;

    int pos = intestazione;
    while (pos < fine) {
      final int h = b[pos++];

      // -------------------------------------------- definizione
      if (h & 0x80 == 0 && h & 0x40 != 0) {
        if (pos + 5 > fine) break;
        final bool sviluppatore = h & 0x20 != 0;
        final int locale = h & 0x0F;
        pos++; // riservato
        final Endian ordine = b[pos++] == 1 ? Endian.big : Endian.little;
        final int globale = bd.getUint16(pos, ordine);
        pos += 2;
        final int quanti = b[pos++];
        if (pos + quanti * 3 > fine) break;
        final List<_Campo> campi = <_Campo>[];
        for (int i = 0; i < quanti; i++) {
          campi.add(_Campo(b[pos], b[pos + 1]));
          pos += 3;
        }
        int extra = 0;
        if (sviluppatore) {
          if (pos >= fine) break;
          final int nd = b[pos++];
          if (pos + nd * 3 > fine) break;
          for (int i = 0; i < nd; i++) {
            extra += b[pos + 1];
            pos += 3;
          }
        }
        definizioni[locale] = _Definizione(globale, ordine, campi, extra);
        continue;
      }

      // ------------------------------------------------- dati
      final bool compresso = h & 0x80 != 0;
      final int locale = compresso ? (h >> 5) & 0x03 : h & 0x0F;
      final _Definizione? d = definizioni[locale];
      if (d == null) break; // dati senza definizione: file rovinato
      if (pos + d.lunghezza > fine) break;

      int? ora;
      if (compresso && ultimaOra >= 0) {
        // L'ora compressa porta solo gli ultimi 5 bit dei secondi.
        final int scarto = h & 0x1F;
        int t = (ultimaOra & ~0x1F) + scarto;
        if (scarto < (ultimaOra & 0x1F)) t += 0x20;
        ora = t;
      }

      int? lat;
      int? lon;
      int? quota;
      int? quotaEstesa;
      int? battito;
      int p = pos;
      for (final _Campo c in d.campi) {
        if (d.globale == _record) {
          if (c.numero == 253 && c.dimensione == 4) {
            final int v = bd.getUint32(p, d.ordine);
            if (v != 0xFFFFFFFF) ora = v;
          } else if (c.numero == 0 && c.dimensione == 4) {
            final int v = bd.getInt32(p, d.ordine);
            if (v != 0x7FFFFFFF) lat = v;
          } else if (c.numero == 1 && c.dimensione == 4) {
            final int v = bd.getInt32(p, d.ordine);
            if (v != 0x7FFFFFFF) lon = v;
          } else if (c.numero == 2 && c.dimensione == 2) {
            final int v = bd.getUint16(p, d.ordine);
            if (v != 0xFFFF) quota = v;
          } else if (c.numero == 78 && c.dimensione == 4) {
            final int v = bd.getUint32(p, d.ordine);
            if (v != 0xFFFFFFFF) quotaEstesa = v;
          } else if (c.numero == 3 && c.dimensione == 1) {
            // Il battito: un byte, 255 = non misurato.
            final int v = b[p];
            if (v != 0xFF) battito = v;
          }
        } else if (d.globale == _session &&
            c.numero == 5 &&
            c.dimensione == 1) {
          final int v = b[p];
          if (v != 0xFF) sport = v;
        } else if (c.numero == 253 && c.dimensione == 4) {
          // Ogni messaggio con l'ora la aggiorna, anche se non e' un punto:
          // le ore compresse che seguono partono da li'.
          final int v = bd.getUint32(p, d.ordine);
          if (v != 0xFFFFFFFF) ultimaOra = v;
        }
        p += c.dimensione;
      }
      pos += d.lunghezza;

      if (d.globale != _record) continue;
      if (ora != null) ultimaOra = ora;
      if (ora == null || lat == null || lon == null) continue;

      const double gradi = 180.0 / 2147483648.0; // semicerchi -> gradi
      final double la = lat * gradi;
      final double lo = lon * gradi;
      if (la.abs() > 90 || lo.abs() > 180) continue;
      final int? q = quotaEstesa ?? quota;
      punti.add(ImportPoint(
        lat: la,
        lon: lo,
        quota: q == null ? null : q / 5.0 - 500.0,
        battito: battito,
        quando: DateTime.fromMillisecondsSinceEpoch(
          (ora + _epocaFit) * 1000,
          isUtc: true,
        ).toLocal(),
      ));
    }

    // 1 = corsa, 0 = generico. Il resto (2 bici, 11 camminata, 5 nuoto...)
    // non e' una corsa e non deve finire nell'indice di forma.
    //
    // Non e' un errore ma una traccia scartata: l'archivio di Garmin mescola
    // corse, pedalate e tapis roulant, e chi lo importa deve leggere "tante
    // scartate", non "tanti file rotti".
    if (sport != null && sport != 0 && sport != 1) {
      return const GpxResult.ok(<RunningActivity>[], skipped: 1);
    }
    if (punti.isEmpty) {
      return const GpxResult.ok(<RunningActivity>[], skipped: 1);
    }
    final RunningActivity? corsa = GpxImport.corsaDa(
      punti,
      tr('Corsa importata'),
      origine: 'FIT',
    );
    if (corsa == null) {
      return const GpxResult.ok(<RunningActivity>[], skipped: 1);
    }
    return GpxResult.ok(<RunningActivity>[corsa]);
  }
}

class _Campo {
  const _Campo(this.numero, this.dimensione);
  final int numero;
  final int dimensione;
}

class _Definizione {
  _Definizione(this.globale, this.ordine, this.campi, this.extra)
      : lunghezza = campi.fold<int>(0, (int s, _Campo c) => s + c.dimensione) +
            extra;

  final int globale;
  final Endian ordine;
  final List<_Campo> campi;
  final int extra;
  final int lunghezza;
}

/// Il conto di un'importazione di molti file insieme.
///
/// Si riempie un file alla volta con [aggiungi] e alla fine dice, in
/// italiano, cosa e' successo. Sta qui e non nella schermata perche' e' la
/// parte che decide cosa entra in archivio, e va provata senza telefono.
class ImportTally {
  ImportTally(List<RunningActivity> archivio, {this.tetto = GpxImport.maxPerFile})
      : _gia = List<RunningActivity>.of(archivio);

  /// Quante corse nuove si prendono al massimo in una volta.
  final int tetto;

  /// Archivio piu' corse gia' raccolte: serve a riconoscere i doppioni,
  /// anche fra un file e l'altro (lo stesso allenamento in GPX e in FIT).
  final List<RunningActivity> _gia;

  final List<RunningActivity> nuove = <RunningActivity>[];
  int file = 0;
  int fileNonLetti = 0;
  int giaDentro = 0;
  int scartate = 0;
  int oltreIlTetto = 0;

  /// Il motivo, se un solo file non si e' letto: con un file solo si dice
  /// perche', con tanti si dice quanti.
  String? primoErrore;

  void aggiungi(GpxResult r) {
    file++;
    if (!r.isOk) {
      fileNonLetti++;
      primoErrore ??= r.error;
      return;
    }
    scartate += r.skipped;
    oltreIlTetto += r.overLimit;
    for (final RunningActivity a in r.activities) {
      if (GpxImport.nuoveFra(<RunningActivity>[a], _gia).isEmpty) {
        giaDentro++;
        continue;
      }
      if (nuove.length >= tetto) {
        oltreIlTetto++;
        continue;
      }
      nuove.add(a);
      _gia.add(a);
    }
  }

  /// Un file che non si e' riusciti nemmeno ad aprire.
  void nonAperto() {
    file++;
    fileNonLetti++;
  }

  double get metriNuovi {
    double m = 0;
    for (final RunningActivity a in nuove) {
      m += a.distanceMeters;
    }
    return m;
  }

  /// Le corse nuove, dalla piu' recente.
  List<RunningActivity> get nuoveInOrdine => List<RunningActivity>.of(nuove)
    ..sort((RunningActivity a, RunningActivity b) =>
        b.startTime.compareTo(a.startTime));

  String get summary {
    final List<String> righe = <String>[];
    final String files = file == 1 ? tr('1 file') : tr('{file} file', <String, Object?>{'file': file});
    final int n = nuove.length;
    if (n == 0) {
      righe.add(tr('Ho letto {files} e non ho trovato corse nuove.', <String, Object?>{'files': files}));
    } else {
      final String corse = n == 1 ? tr('1 corsa nuova') : tr('{n} corse nuove', <String, Object?>{'n': n});
      righe.add(tr('Ho letto {files}: {corse}, {metriNuovi} km in tutto.', <String, Object?>{'files': files, 'corse': corse, 'metriNuovi': (metriNuovi / 1000).toStringAsFixed(1)}));
    }
    if (giaDentro > 0) {
      righe.add(giaDentro == 1
          ? tr('Una era già nel tuo archivio.')
          : tr('{giaDentro} erano già nel tuo archivio o doppie.', <String, Object?>{'giaDentro': giaDentro}));
    }
    if (scartate > 0) {
      righe.add(scartate == 1
          ? tr("Una traccia lasciata fuori: non era una corsa all'aperto (bici, "
                'camminata, tapis roulant) o era troppo corta.')
          : tr("{scartate} tracce lasciate fuori: non erano corse all'aperto (bici, "
                'camminata, tapis roulant) o erano troppo corte.', <String, Object?>{'scartate': scartate}));
    }
    if (fileNonLetti > 0) {
      if (file == 1 && primoErrore != null) {
        righe.add(primoErrore!);
      } else {
        righe.add(fileNonLetti == 1
            ? tr('Un file non si è potuto leggere.')
            : tr('{fileNonLetti} file non si sono potuti leggere.', <String, Object?>{'fileNonLetti': fileNonLetti}));
      }
    }
    if (oltreIlTetto > 0) {
      righe.add(tr('Ne sono rimaste fuori {oltreIlTetto} per non caricarne troppe in una '
                    "volta: rifai l'importazione per prenderle.", <String, Object?>{'oltreIlTetto': oltreIlTetto}));
    }
    return righe.join(' ');
  }
}
