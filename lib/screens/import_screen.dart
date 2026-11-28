import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/tokens.dart';
import '../models/running_activity.dart';
import '../providers/activity_provider.dart';
import '../services/gpx_export.dart';
import '../services/gpx_import.dart';
import '../services/native_bridge.dart';
import '../services/run_file_import.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';

/// Portare dentro le corse che hai gia' fatto.
///
/// PERCHE' ESISTE
/// --------------
/// Chi scarica Falcata corre gia' da anni, e quegli anni stanno da un'altra
/// parte. Al primo avvio l'app guarda un archivio vuoto e dice la verita': non
/// ho abbastanza per stimare la tua forma, non posso proporti un volume di
/// partenza, non posso scriverti un piano.
///
/// E' onesto, ed e' anche il momento in cui l'app viene disinstallata.
///
/// COME E' FATTA LA PROCEDURA
/// --------------------------
/// Si scelgono i file - uno, cento, o lo zip dell'archivio Garmin, tutti
/// insieme - si vede **cosa e' stato trovato**, e solo dopo si
/// conferma. Niente entra nell'archivio prima che l'utente abbia letto quante
/// corse sono e quanti chilometri: l'archivio e' la base di ogni stima che
/// l'app fa, e riempirlo alla cieca e' il modo piu' veloce di rovinarlo.
class ImportScreen extends StatefulWidget {
  const ImportScreen({super.key});

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

/// Legge un file fuori dal filo dell'interfaccia: un FIT o un GPX lungo
/// costano qualche decimo di secondo, e con cento file la schermata si
/// bloccherebbe.
GpxResult _leggiFile(List<Object> a) =>
    RunFileImport.parse(a[0] as Uint8List, nome: a[1] as String);

class _ImportScreenState extends State<ImportScreen> {
  final NativeBridge _native = NativeBridge();

  bool _lavorando = false;
  bool _fermati = false;
  String? _progresso;
  ImportTally? _conto;
  List<RunningActivity> _nuove = const <RunningActivity>[];
  String? _esito;
  bool _esitoBuono = true;

  // L'esportazione ha il suo stato: si puo' importare dopo aver esportato
  // senza che un messaggio copra l'altro.
  bool _esportando = false;
  String? _progressoExport;
  String? _esitoExport;
  bool _esitoExportBuono = true;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final ActivityProvider attivita = context.watch<ActivityProvider>();
    final ImportTally? conto = _conto;

    return Scaffold(
      appBar: AppBar(title: const Text('Importa ed esporta')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenSide,
            8,
            AppSpacing.screenSide,
            32,
          ),
          children: <Widget>[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Se corri gia\' da prima',
                    style: AppText.title.copyWith(color: p.ink),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Falcata ricava la tua forma, i ritmi di allenamento e il '
                    'volume di partenza del piano dalle corse che ha in '
                    'archivio. Appena installata non ne ha nessuna, e per '
                    'qualche settimana non puo\' dirti granche\'.\n\n'
                    'Se hai le tue corse in file GPX, TCX o FIT - Strava, '
                    'Garmin, Polar, Suunto e quasi tutti li esportano cosi\' - '
                    'portale dentro e l\'app parte sapendo chi sei.\n\n'
                    'Puoi sceglierne tanti insieme, oppure lo zip con '
                    'l\'archivio completo che Garmin ti manda per email: '
                    'leggo io tutto quello che c\'e\' dentro.',
                    style: AppText.body.copyWith(color: p.inkSoft),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _lavorando || _esportando ? null : _scegli,
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                ),
                icon: const Icon(Icons.file_open_outlined, size: 19),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _lavorando
                        ? (_progresso ?? 'Leggo...')
                        : 'Scegli i file (GPX, TCX, FIT o ZIP)',
                  ),
                ),
              ),
            ),
            if (_lavorando && _progresso != null && conto == null) ...<Widget>[
              const SizedBox(height: 10),
              Align(
                child: TextButton(
                  onPressed: _fermati
                      ? null
                      : () => setState(() => _fermati = true),
                  child: Text(_fermati ? 'Mi fermo...' : 'Fermati qui'),
                ),
              ),
            ],

            // ------------------------------------------- cosa ho trovato
            if (conto != null) ...<Widget>[
              const SectionTitle('Cosa ho trovato'),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      conto.summary,
                      style: AppText.body.copyWith(color: p.ink),
                    ),
                    if (_nuove.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 14),
                      for (final RunningActivity a in _nuove.take(5))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  formatDateShort(a.startTime),
                                  style: AppText.caption
                                      .copyWith(color: p.inkSoft),
                                ),
                              ),
                              Text(
                                '${formatDistance(a.distanceMeters)} km  ·  '
                                '${formatDuration(a.duration)}',
                                style: AppText.number(13, color: p.ink),
                              ),
                            ],
                          ),
                        ),
                      if (_nuove.length > 5)
                        Text(
                          '... e altre ${_nuove.length - 5}',
                          style: AppText.caption.copyWith(color: p.inkFaint),
                        ),
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 50,
                        child: FilledButton(
                          onPressed: _lavorando ? null : _conferma,
                          style: FilledButton.styleFrom(
                            backgroundColor: p.green,
                            foregroundColor: p.on(p.green),
                          ),
                          child: Text(
                            _lavorando
                                ? (_progresso ?? 'Aggiungo...')
                                : _nuove.length == 1
                                    ? 'Aggiungi questa corsa'
                                    : 'Aggiungi ${_nuove.length} corse',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            if (_esito != null) ...<Widget>[
              const SizedBox(height: 18),
              AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      _esitoBuono ? Icons.check_circle : Icons.error_outline,
                      size: 19,
                      color: _esitoBuono ? p.green : p.orange,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _esito!,
                        style: AppText.body.copyWith(color: p.ink),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // ------------------------------------------------ esportare
            const SectionTitle('Portale fuori'),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Tutte le corse insieme, in GPX: si caricano su Garmin '
                    'Connect, Strava o qualunque altra app. Le corse senza '
                    'GPS (tapis roulant, inserite a mano) non hanno un '
                    'percorso da esportare e restano fuori.',
                    style: AppText.body.copyWith(color: p.inkSoft),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _esportando || _lavorando
                          ? null
                          : () => _esporta('zip'),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: p.onAccent,
                      ),
                      icon: const Icon(Icons.archive_outlined, size: 19),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _esportando
                              ? (_progressoExport ?? 'Preparo...')
                              : 'Esporta tutto in un file ZIP',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: _esportando || _lavorando
                          ? null
                          : () => _esporta('folder'),
                      icon: const Icon(Icons.folder_outlined, size: 19),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Esporta in una cartella, un file per corsa'),
                      ),
                    ),
                  ),
                  if (_esitoExport != null) ...<Widget>[
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          _esitoExportBuono
                              ? Icons.check_circle
                              : Icons.error_outline,
                          size: 19,
                          color: _esitoExportBuono ? p.green : p.orange,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _esitoExport!,
                            style: AppText.body.copyWith(color: p.ink),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 22),
            AppCard(
              child: Text(
                'La distanza delle corse importate viene ricalcolata con lo '
                'stesso metodo che Falcata usa durante una corsa, non copiata '
                'dal file: cosi\' una corsa importata e una registrata si '
                'possono confrontare. Pedalate, camminate, tapis roulant e '
                'tracce in macchina vengono riconosciute e lasciate fuori; '
                'la stessa corsa in due file diversi entra una volta sola.\n\n'
                'Hai ${attivita.activities.length} '
                '${attivita.activities.length == 1 ? 'corsa' : 'corse'} in '
                'archivio adesso.',
                style: AppText.caption.copyWith(color: p.inkFaint),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _scegli() async {
    setState(() {
      _lavorando = true;
      _fermati = false;
      _progresso = null;
      _esito = null;
      _conto = null;
      _nuove = const <RunningActivity>[];
    });

    final List<String>? nomi = await _native.pickRunFiles();
    if (!mounted) return;
    if (nomi == null || nomi.isEmpty) {
      setState(() {
        _lavorando = false;
        _esito = nomi == null
            ? 'Nessun file scelto.'
            : 'In quello che hai scelto non ho trovato file di corse '
                '(GPX, TCX o FIT).';
        _esitoBuono = false;
      });
      return;
    }

    final ImportTally conto =
        ImportTally(context.read<ActivityProvider>().activities);

    for (int i = 0; i < nomi.length; i++) {
      if (_fermati) break;
      setState(() => _progresso = nomi.length == 1
          ? 'Leggo il file...'
          : 'Leggo ${i + 1} di ${nomi.length}...');
      final Uint8List? bytes = await _native.readRunFile(i);
      if (!mounted) return;
      if (bytes == null || bytes.isEmpty) {
        conto.nonAperto();
        continue;
      }
      GpxResult r;
      try {
        r = await compute(_leggiFile, <Object>[bytes, nomi[i]]);
      } catch (_) {
        r = GpxResult.failed('${nomi[i]} non si e\' potuto leggere.');
      }
      if (!mounted) return;
      conto.aggiungi(r);
    }
    final bool fermato = _fermati && conto.file < nomi.length;
    await _native.clearRunFiles();
    if (!mounted) return;

    setState(() {
      _lavorando = false;
      _fermati = false;
      _progresso = null;
      _conto = conto;
      _nuove = conto.nuoveInOrdine;
      if (fermato) {
        _esito = 'Ti sei fermato: ho letto ${conto.file} file su '
            '${nomi.length}. Le corse trovate fin qui le puoi aggiungere lo '
            'stesso.';
        _esitoBuono = true;
      }
    });
  }

  Future<void> _esporta(String modo) async {
    final List<RunningActivity> corse = context
        .read<ActivityProvider>()
        .activities
        .where(GpxExport.esportabile)
        .toList()
      ..sort((RunningActivity a, RunningActivity b) =>
          a.startTime.compareTo(b.startTime));
    final int senzaGps =
        context.read<ActivityProvider>().activities.length - corse.length;

    if (corse.isEmpty) {
      setState(() {
        _esitoExport = 'Non c\'e\' nessuna corsa con il GPS da esportare.';
        _esitoExportBuono = false;
      });
      return;
    }

    setState(() {
      _esportando = true;
      _progressoExport = null;
      _esitoExport = null;
    });

    final DateTime oggi = DateTime.now();
    String due(int n) => n.toString().padLeft(2, '0');
    final bool aperto = await _native.exportRunsBegin(
      mode: modo,
      name: 'Falcata-corse-${oggi.year}-${due(oggi.month)}-${due(oggi.day)}.zip',
    );
    if (!mounted) return;
    if (!aperto) {
      setState(() {
        _esportando = false;
        _esitoExport = 'Esportazione annullata.';
        _esitoExportBuono = false;
      });
      return;
    }

    final List<String> nomi = GpxExport.nomiUnici(corse);
    int scritte = 0;
    int fallite = 0;
    for (int i = 0; i < corse.length; i++) {
      if (corse.length == 1 || i % 5 == 0 || i == corse.length - 1) {
        setState(() =>
            _progressoExport = 'Scrivo ${i + 1} di ${corse.length}...');
      }
      final bool ok = await _native.exportRunsAdd(
        name: nomi[i],
        content: GpxExport.gpx(corse[i]),
      );
      if (!mounted) return;
      if (ok) {
        scritte++;
      } else {
        fallite++;
        // Se non ne entra nessuna, la destinazione non funziona: inutile
        // provarci mille volte.
        if (scritte == 0 && fallite >= 3) break;
      }
    }
    final bool chiuso = await _native.exportRunsEnd();
    if (!mounted) return;

    final String quante = scritte == 1 ? '1 corsa' : '$scritte corse';
    final String dove = modo == 'zip'
        ? 'Lo zip si apre sul computer; poi su Garmin Connect ("Importa '
            'dati") o su Strava ("Carica attivita\'") scegli i file tutti '
            'insieme.'
        : 'Su Garmin Connect ("Importa dati") o su Strava ("Carica '
            'attivita\'") puoi sceglierli tutti insieme.';
    final List<String> righe = <String>[
      if (scritte > 0) 'Esportate $quante in GPX. $dove',
      if (scritte == 0) 'Non sono riuscito a scrivere i file.',
      if (fallite > 0 && scritte > 0)
        fallite == 1
            ? 'Una non si e\' potuta scrivere.'
            : '$fallite non si sono potute scrivere.',
      if (!chiuso && scritte > 0 && modo == 'zip')
        'Lo zip potrebbe essere incompleto: riprova.',
      if (senzaGps > 0)
        senzaGps == 1
            ? 'Una corsa senza GPS e\' rimasta fuori.'
            : '$senzaGps corse senza GPS sono rimaste fuori.',
    ];

    setState(() {
      _esportando = false;
      _progressoExport = null;
      _esitoExportBuono = scritte > 0 && fallite == 0 && chiuso;
      _esitoExport = righe.join(' ');
    });
  }

  Future<void> _conferma() async {
    setState(() => _lavorando = true);
    final ActivityProvider provider = context.read<ActivityProvider>();
    final int fatte = await provider.addMany(_nuove);
    if (!mounted) return;

    setState(() {
      _lavorando = false;
      _progresso = null;
      _conto = null;
      _nuove = const <RunningActivity>[];
      _esitoBuono = fatte > 0;
      _esito = fatte == 0
          ? 'Non sono riuscito ad aggiungerle.'
          : fatte == 1
              ? 'Aggiunta 1 corsa. L\'indice di forma si aggiorna da solo.'
              : 'Aggiunte $fatte corse. L\'indice di forma e i ritmi si '
                  'aggiornano da soli.';
    });
  }
}
