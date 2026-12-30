import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app/tokens.dart';
import '../models/athlete_profile.dart';
import '../providers/activity_provider.dart';
import '../providers/heart_strap_provider.dart';
import '../providers/running_provider.dart';
import '../services/heart_model.dart';
import '../services/heart_rate.dart';
import '../widgets/app_card.dart';
import '../widgets/heart_zones_view.dart';
import '../l10n/lingua.dart';

/// La fascia cardio: sceglierla, vederla funzionare, dire il proprio massimo.
///
/// Si fa una volta sola. Dopo, la fascia scelta si collega da sola ogni volta
/// che si apre la schermata della corsa.
class HeartStrapScreen extends StatefulWidget {
  const HeartStrapScreen({super.key});

  @override
  State<HeartStrapScreen> createState() => _HeartStrapScreenState();
}

class _HeartStrapScreenState extends State<HeartStrapScreen> {
  late final HeartStrapProvider _strap;
  late final RunningProvider _run;

  bool? _supported;
  String? _problema;

  final TextEditingController _max = TextEditingController();
  final TextEditingController _riposo = TextEditingController();

  @override
  void initState() {
    super.initState();
    _strap = context.read<HeartStrapProvider>();
    _run = context.read<RunningProvider>();
    final AthleteProfile profilo =
        context.read<ActivityProvider>().athleteProfile;
    if (profilo.maxHeartRate != null) _max.text = '${profilo.maxHeartRate}';
    if (profilo.restingHeartRate != null) {
      _riposo.text = '${profilo.restingHeartRate}';
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _avvia());
  }

  Future<void> _avvia() async {
    final bool ok = await _strap.isSupported();
    if (!mounted) return;
    setState(() => _supported = ok);
    // Con una fascia gia' scelta ci si collega subito, cosi' si vede il
    // battito arrivare: e' la prova che funziona.
    if (ok && _strap.hasStrap) await _prepara(poi: _strap.connectSaved);
  }

  @override
  void dispose() {
    // Uscendo si lascia la fascia, a meno che non si stia correndo: in quel
    // caso e' la corsa a tenerla.
    if (!_run.isActive) _strap.release();
    _strap.stopScan();
    _max.dispose();
    _riposo.dispose();
    super.dispose();
  }

  /// Permesso e Bluetooth acceso, poi [poi]. Se manca qualcosa lo dice.
  Future<void> _prepara({required Future<bool> Function() poi}) async {
    setState(() => _problema = null);
    if (!await _strap.requestPermission()) {
      if (!mounted) return;
      setState(() => _problema =
          tr('Serve il permesso per i "dispositivi nelle vicinanze". Se hai detto di '
              'no, lo trovi nelle impostazioni del telefono, alla voce Falcata > '
              'Autorizzazioni.'));
      return;
    }
    if (!await _strap.isBluetoothOn()) {
      await _strap.enableBluetooth();
      if (!mounted) return;
      setState(() => _problema =
          tr('Il Bluetooth è spento. Accendilo e premi di nuovo il pulsante.'));
      return;
    }
    final bool ok = await poi();
    if (!mounted) return;
    if (!ok) {
      setState(() => _problema = tr('Non sono riuscito a cominciare. Riprova.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final HeartStrapProvider strap = context.watch<HeartStrapProvider>();
    final AthleteProfile profilo =
        context.watch<ActivityProvider>().athleteProfile;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Fascia cardio'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenSide,
            8,
            AppSpacing.screenSide,
            32,
          ),
          children: <Widget>[
            if (_supported == false)
              AppCard(
                child: Text(
                  tr('Questo telefono non ha il Bluetooth adatto alle fasce cardio (Bluetooth '
                      'Low Energy).'),
                  style: AppText.body.copyWith(color: p.ink),
                ),
              )
            else ...<Widget>[
              if (strap.hasStrap) _laTuaFascia(p, strap),
              if (strap.hasStrap) const SizedBox(height: 18),
              _cerca(p, strap),
            ],
            if (_problema != null) ...<Widget>[
              const SizedBox(height: 14),
              AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.info_outline, size: 19, color: p.orange),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _problema!,
                        style: AppText.body.copyWith(color: p.ink),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            SectionTitle(tr('Il tuo massimo e le zone')),
            _zone(p, profilo),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------- la tua fascia
  Widget _laTuaFascia(AppPalette p, HeartStrapProvider strap) {
    final int? bpm = strap.liveBpm;
    final String stato;
    final Color coloreStato;
    switch (strap.state) {
      case StrapState.connected:
        stato = bpm != null
            ? tr('Collegata')
            : (strap.skinContact
                ? tr('Collegata, aspetto il battito...')
                : tr('Collegata, ma non sente la pelle: inumidisci gli elettrodi'));
        coloreStato = bpm != null ? p.green : p.orange;
        break;
      case StrapState.connecting:
        stato = tr('Mi collego... (indossala: si accende a contatto con la pelle)');
        coloreStato = p.inkSoft;
        break;
      case StrapState.lost:
        stato = tr('Persa: la sto cercando di nuovo');
        coloreStato = p.orange;
        break;
      case StrapState.notAStrap:
        stato = tr('Questo dispositivo non manda il battito: scegline un altro');
        coloreStato = p.red;
        break;
      case StrapState.off:
        stato = tr('Non collegata');
        coloreStato = p.inkFaint;
        break;
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.favorite_rounded, color: p.red, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strap.strapName ?? tr('Fascia cardio'),
                  style: AppText.title.copyWith(color: p.ink),
                ),
              ),
              if (bpm != null)
                Text(
                  '$bpm',
                  style: AppText.number(40, color: p.ink),
                ),
              if (bpm != null) ...<Widget>[
                const SizedBox(width: 4),
                Text('bpm', style: AppText.caption.copyWith(color: p.inkSoft)),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(stato, style: AppText.body.copyWith(color: coloreStato)),
          // MANDA L'HRV?
          //
          // Il controllo nel riscaldamento ha bisogno degli intervalli fra
          // un battito e l'altro. Non tutte le fasce li mandano a tutte le
          // app: qui si vede subito se la tua li manda a Falcata.
          if (strap.state == StrapState.connected) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    strap.sendsRr == true
                        ? Icons.check_circle_rounded
                        : strap.sendsRr == false
                            ? Icons.cancel_rounded
                            : Icons.hourglass_top_rounded,
                    size: 20,
                    color: strap.sendsRr == true
                        ? p.green
                        : strap.sendsRr == false
                            ? p.orange
                            : p.inkFaint,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      strap.sendsRr == true
                          ? tr("Manda l'HRV: il controllo nel riscaldamento funziona.")
                          : strap.sendsRr == false
                              ? tr("Non manda l'HRV: il battito funziona, il controllo nel riscaldamento no.")
                              : tr("Controllo se manda l'HRV..."),
                      style: AppText.caption.copyWith(color: p.ink),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              if (strap.state == StrapState.off ||
                  strap.state == StrapState.notAStrap)
                Expanded(
                  child: FilledButton(
                    onPressed: () => _prepara(poi: strap.connectSaved),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: p.onAccent,
                    ),
                    child: Text(tr('Collega')),
                  ),
                ),
              if (strap.state == StrapState.off ||
                  strap.state == StrapState.notAStrap)
                const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => strap.forget(),
                  child: Text(tr('Dimentica questa fascia')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            tr('Da qui in avanti si collega da sola quando apri la schermata della corsa, '
                'e si scollega a corsa finita.'),
            style: AppText.caption.copyWith(color: p.inkFaint),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ cerca
  Widget _cerca(AppPalette p, HeartStrapProvider strap) {
    final List<FoundStrap> trovate = strap.found;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            strap.hasStrap ? tr("Usa un'altra fascia") : tr('Collega la tua fascia'),
            style: AppText.title.copyWith(color: p.ink),
          ),
          const SizedBox(height: 8),
          Text(
            tr('Indossala e inumidisci gli elettrodi (la parte in gomma a contatto con la '
                'pelle): la fascia si accende solo quando sente il battito. Non serve '
                "abbinarla nelle impostazioni del telefono, e se è collegata a un'altra "
                'app (Polar, Garmin...) chiudila prima.'),
            style: AppText.body.copyWith(color: p.inkSoft),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 48,
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: strap.isScanning
                  ? () => strap.stopScan()
                  : () => _prepara(poi: strap.scan),
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: p.onAccent,
              ),
              icon: Icon(
                strap.isScanning
                    ? Icons.stop_rounded
                    : Icons.bluetooth_searching_rounded,
                size: 20,
              ),
              label: Text(strap.isScanning ? tr('Cerco... (tocca per fermare)')
                  : tr('Cerca la fascia')),
            ),
          ),
          if (strap.isScanning && trovate.isEmpty) ...<Widget>[
            const SizedBox(height: 12),
            const LinearProgressIndicator(minHeight: 2),
          ],
          for (final FoundStrap f in trovate)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: InkWell(
                onTap: () async {
                  await strap.stopScan();
                  await strap.choose(f);
                },
                borderRadius: BorderRadius.circular(AppRadius.small + 2),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
                  decoration: BoxDecoration(
                    color: p.surface,
                    border: Border.all(
                      color: f.id == strap.strapId ? p.accent : p.separator,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.small + 2),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.monitor_heart_outlined,
                          size: 20, color: p.red),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          f.name,
                          style: AppText.body.copyWith(color: p.ink),
                        ),
                      ),
                      Text(
                        f.id == strap.strapId ? tr('scelta') : tr('usa questa'),
                        style: AppText.caption.copyWith(color: p.accent),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (!strap.isScanning &&
              trovate.isEmpty &&
              _problema == null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              tr("Se la ricerca non trova niente: stringi un po' la fascia, bagna gli "
                  'elettrodi e riprova.'),
              style: AppText.caption.copyWith(color: p.inkFaint),
            ),
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------------------- zone
  Widget _zone(AppPalette p, AthleteProfile profilo) {
    final ActivityProvider attivita = context.watch<ActivityProvider>();
    final HeartZones? zone = attivita.heartZones;
    final bool misurato = attivita.heartBasics?.maxMeasured ?? false;
    final HeartModel? modello = attivita.heartModel;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            zone == null
                ? tr("Per le zone serve il tuo battito massimo, oppure l'anno di nascita nel "
                      'profilo (da lì si stima).')
                : misurato
                    ? (zone.usesReserve
                        ? tr('Zone calcolate sul tuo massimo, {max} battiti e '
                            'sul tuo battito a riposo, {riposo}.',
                            <String, Object?>{
                              'max': zone.max,
                              'riposo': zone.resting,
                            })
                        : tr('Zone calcolate sul tuo massimo, {max} battiti.',
                            <String, Object?>{'max': zone.max}))
                    : tr("Zone calcolate su un massimo stimato, {max}: dall'età, alzato se nelle "
                          'corse hai toccato di più. Può sbagliare di dieci battiti: se conosci il '
                          'tuo (il più alto visto in una gara o in un test), scrivilo qui sotto.', <String, Object?>{'max': zone.max}),
            style: AppText.body.copyWith(color: p.inkSoft),
          ),
          if (modello != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              modello.thresholdLearned
                  ? tr('Soglia cardiaca: {threshold}, imparata dalle tue corse con la fascia. È '
                        'il battito che tieni a ritmo soglia, e con questo si calcola la fatica.', <String, Object?>{'threshold': modello.threshold})
                  : tr('Soglia cardiaca: {threshold}, per ora stimata (88% del massimo). Dopo '
                        'qualche corsa con la fascia, a ritmi diversi, la imparo dalle tue.', <String, Object?>{'threshold': modello.threshold}),
              style: AppText.caption.copyWith(color: p.inkFaint),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(child: _campo(p, _max, tr('Battito massimo'))),
              const SizedBox(width: 12),
              Expanded(child: _campo(p, _riposo, tr('A riposo (facoltativo)'))),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => _salvaZone(profilo),
              child: Text(tr('Salva')),
            ),
          ),
          if (zone != null) ...<Widget>[
            const SizedBox(height: 4),
            for (int z = 5; z >= 1; z--)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: heartZoneColor(z, p),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Z$z  ${HeartZones.nameOf(z)}',
                        style: AppText.body.copyWith(color: p.ink),
                      ),
                    ),
                    Text(
                      zone.rangeOf(z),
                      style: AppText.number(14, color: p.inkSoft),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _campo(AppPalette p, TextEditingController c, String etichetta) {
    return TextField(
      controller: c,
      keyboardType: TextInputType.number,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(3),
      ],
      decoration: InputDecoration(
        labelText: etichetta,
        suffixText: tr('bpm'),
        isDense: true,
      ),
    );
  }

  Future<void> _salvaZone(AthleteProfile profilo) async {
    final int? max = int.tryParse(_max.text.trim());
    final int? riposo = int.tryParse(_riposo.text.trim());
    if (max != null && (max < 130 || max > 230)) {
      _avviso('Un battito massimo fra 130 e 230, per favore.');
      return;
    }
    if (riposo != null && (riposo < 30 || riposo > 100)) {
      _avviso(tr('Un battito a riposo fra 30 e 100, per favore.'));
      return;
    }
    FocusScope.of(context).unfocus();
    final bool ok = await context.read<ActivityProvider>().updateAthleteProfile(
          profilo.copyWith(
            maxHeartRate: max,
            clearMaxHeartRate: max == null,
            restingHeartRate: riposo,
            clearRestingHeartRate: riposo == null,
          ),
        );
    if (!mounted) return;
    _avviso(ok ? tr('Salvato.') : tr('Non sono riuscito a salvare.'));
  }

  void _avviso(String testo) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(testo)));
  }
}
