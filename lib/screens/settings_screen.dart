import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/app.dart';
import '../app/routes.dart';
import '../app/tokens.dart';
import '../models/user_settings.dart';
import '../providers/heart_strap_provider.dart';
import '../providers/settings_provider.dart';
import '../services/map_tile_service.dart';
import '../widgets/app_card.dart';
import '../widgets/inset_list.dart';
import '../l10n/lingua.dart';

/// IMPOSTAZIONI A COLPO D'OCCHIO
/// ==============================
///
/// Ogni voce ha il suo riquadro colorato con l'icona, come le impostazioni
/// del telefono: si trova l'occhio prima di leggere. Le scelte a piu' voci
/// (tema, unita', carattere del coach) sono pillole su una riga, non elenchi
/// di cerchietti. In cima un riassunto scuro dice subito com'e' messa l'app:
/// voce, fascia, registrazione a schermo spento.

/// Una scelta fra poche voci, come pillole.
class _Pillole<T> extends StatelessWidget {
  const _Pillole({
    required this.icon,
    required this.color,
    required this.title,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.descriptionOf,
    this.enabled = true,
  });

  final IconData icon;
  final Color color;
  final String title;
  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final String Function(T)? descriptionOf;
  final ValueChanged<T> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              IconSquare(icon: icon, color: color),
              const SizedBox(width: 12),
              Text(title, style: AppText.row.copyWith(color: p.ink)),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final T v in values)
                _Pillola(
                  label: labelOf(v),
                  selected: v == selected,
                  onTap: enabled ? () => onSelected(v) : null,
                ),
            ],
          ),
          if (descriptionOf != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              descriptionOf!(selected),
              style: AppText.caption.copyWith(color: p.inkFaint),
            ),
          ],
        ],
      ),
    );
  }
}

class _Pillola extends StatelessWidget {
  const _Pillola({required this.label, required this.selected, this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final bool spento = onTap == null;
    return Opacity(
      opacity: spento ? 0.45 : 1,
      child: Material(
        color: selected ? p.accent : p.background,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? p.accent : p.separator,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? p.onAccent : p.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Un interruttore con il suo riquadro colorato.
class _Interruttore extends StatelessWidget {
  const _Interruttore({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppListRow(
      leading: IconSquare(icon: icon, color: color),
      title: title,
      subtitle: subtitle,
      showChevron: false,
      onTap: () => onChanged(!value),
      trailing: Switch(value: value, onChanged: onChanged),
    );
  }
}

/// Un cursore: il nome a sinistra, il valore scritto grande a destra.
class _Cursore extends StatelessWidget {
  const _Cursore({
    required this.icon,
    required this.color,
    required this.title,
    required this.valueText,
    required this.slider,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String valueText;
  final Widget slider;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 14, 4),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              IconSquare(icon: icon, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title, style: AppText.row.copyWith(color: p.ink)),
              ),
              Text(valueText, style: AppText.number(19, color: p.ink)),
            ],
          ),
          slider,
        ],
      ),
    );
  }
}

/// Il riassunto in cima: tre caselle, verde se e' a posto.
class _Riassunto extends StatelessWidget {
  const _Riassunto({required this.items});

  final List<(IconData, String, String, bool)> items;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0E0F11),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < items.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1C20),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(items[i].$1,
                            size: 18,
                            color: items[i].$4 ? p.green : p.orange),
                        const Spacer(),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: items[i].$4 ? p.green : p.orange,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      items[i].$2.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: Color(0xFF8B9096),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      items[i].$3,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFF2F3F5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Impostazioni dell'app.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: context.read<SettingsProvider>().settings.userName,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _editName(SettingsProvider provider) async {
    _nameController.text = provider.settings.userName;
    final String? nome = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(tr('Il tuo nome')),
        content: TextField(
          controller: _nameController,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            helperText: tr('Compare nella schermata iniziale'),
          ),
          onSubmitted: (String v) => Navigator.of(ctx).pop(v),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(tr('Annulla')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(_nameController.text),
            child: Text(tr('Salva')),
          ),
        ],
      ),
    );
    if (nome == null) return;
    await provider.setUserName(nome.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Nome salvato.'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final SettingsProvider provider = context.watch<SettingsProvider>();
    final UserSettings settings = provider.settings;
    final HeartStrapProvider fascia = context.watch<HeartStrapProvider>();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppPalette p = AppPalette.of(context);
    final bool voce = settings.audioCoachEnabled;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Impostazioni'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: <Widget>[
            // ----------------------------------------------------- riassunto
            _Riassunto(
              items: <(IconData, String, String, bool)>[
                (
                  Icons.record_voice_over_rounded,
                  tr('Voce'),
                  voce ? tr('Attiva') : tr('Spenta'),
                  voce,
                ),
                (
                  Icons.favorite_rounded,
                  tr('Fascia'),
                  fascia.hasStrap ? tr('Scelta') : tr('Nessuna'),
                  fascia.hasStrap,
                ),
                (
                  Icons.screen_lock_portrait_rounded,
                  tr('In tasca'),
                  settings.backgroundTrackingEnabled ? tr('Registra') : tr('Si ferma'),
                  settings.backgroundTrackingEnabled,
                ),
              ],
            ),

            // ---------------------------------------------------------- tu
            SectionTitle(tr("Tu e l'aspetto")),
            InsetList(
              children: <Widget>[
                AppListRow(
                  leading: IconSquare(icon: Icons.person_rounded, color: p.blue),
                  title: tr('Il tuo nome'),
                  subtitle: settings.hasUserName
                      ? null
                      : tr("Per salutarti quando apri l'app"),
                  value: settings.hasUserName ? settings.userName : null,
                  onTap: () => _editName(provider),
                ),
                _Pillole<ThemeChoice>(
                  icon: Icons.contrast_rounded,
                  color: const Color(0xFF6E5BD8),
                  title: tr('Tema'),
                  values: ThemeChoice.values,
                  selected: settings.theme,
                  labelOf: (ThemeChoice t) => t.label,
                  descriptionOf: (ThemeChoice t) =>
                      tr('{description} La schermata di corsa resta nera sempre: al sole si legge '
                          'meglio.', <String, Object?>{'description': t.description}),
                  onSelected: provider.setTheme,
                ),
                _Pillole<UnitSystem>(
                  icon: Icons.straighten_rounded,
                  color: const Color(0xFF2BB3A3),
                  title: tr('Unità di misura'),
                  values: UnitSystem.values,
                  selected: settings.units,
                  labelOf: (UnitSystem u) =>
                      u == UnitSystem.metric ? tr('Chilometri') : tr('Miglia'),
                  descriptionOf: (UnitSystem u) => u == UnitSystem.metric
                      ? tr('Distanze in km, passo in min/km.')
                      : tr('Distanze in mi, passo in min/mi. Le ripetute restano in metri.'),
                  onSelected: provider.setUnits,
                ),
                _Pillole<LinguaScelta>(
                  icon: Icons.translate_rounded,
                  color: const Color(0xFF3E7BFA),
                  // "Lingua · Language": chi ha l'app nella lingua sbagliata
                  // deve riconoscere la voce anche senza capire l'altra.
                  title: 'Lingua · Language',
                  values: LinguaScelta.values,
                  selected: settings.lingua,
                  labelOf: (LinguaScelta l) => l.label,
                  descriptionOf: (LinguaScelta l) {
                    switch (l) {
                      case LinguaScelta.automatica:
                        return tr('Italiano se il telefono è in italiano, altrimenti inglese.');
                      case LinguaScelta.italiano:
                        return 'Falcata in italiano.';
                      case LinguaScelta.inglese:
                        return 'Falcata in English.';
                    }
                  },
                  onSelected: provider.setLingua,
                ),
              ],
            ),

            // ------------------------------------------------- coach vocale
            SectionTitle(tr('Coach vocale')),
            InsetList(
              children: <Widget>[
                _Interruttore(
                  icon: Icons.record_voice_over_rounded,
                  color: p.orange,
                  title: tr('Voce in corsa'),
                  subtitle: tr('Ti parla a ogni chilometro e nelle ripetute'),
                  value: voce,
                  onChanged: provider.setAudioCoachEnabled,
                ),
                _Cursore(
                  icon: Icons.volume_up_rounded,
                  color: p.orange,
                  title: tr('Volume'),
                  valueText: '${(settings.coachVolume * 100).round()}%',
                  slider: Slider(
                    value: settings.coachVolume,
                    min: 0.1,
                    max: 1.0,
                    divisions: 9,
                    onChanged: voce ? provider.setCoachVolume : null,
                  ),
                ),
                _Cursore(
                  icon: Icons.speed_rounded,
                  color: p.orange,
                  title: tr('Velocità della voce'),
                  valueText: settings.speechRate.toStringAsFixed(1),
                  slider: Slider(
                    value: settings.speechRate,
                    min: 0.2,
                    max: 1.0,
                    divisions: 8,
                    onChanged: voce ? provider.setSpeechRate : null,
                  ),
                ),
                _Pillole<CoachPersonality>(
                  icon: Icons.emoji_people_rounded,
                  color: p.orange,
                  title: tr('Carattere'),
                  values: CoachPersonality.values,
                  selected: settings.coachPersonality,
                  labelOf: (CoachPersonality c) => c.label,
                  descriptionOf: (CoachPersonality c) => c.description,
                  enabled: voce,
                  onSelected: provider.setCoachPersonality,
                ),
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.play_arrow_rounded,
                    color: p.green,
                  ),
                  title: tr('Prova la voce'),
                  showChevron: false,
                  onTap: voce ? provider.testVoice : null,
                ),
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.tune_rounded,
                    color: p.orange,
                  ),
                  title: tr('La voce'),
                  subtitle: tr('Quale voce, quanto dice a ogni km'),
                  onTap: () => Navigator.of(context).pushNamed(AppRoutes.voce),
                ),
              ],
            ),

            // ------------------------------------------------ in corsa
            SectionTitle(tr('In corsa')),
            InsetList(
              children: <Widget>[
                _Interruttore(
                  icon: Icons.flag_rounded,
                  color: p.blue,
                  title: tr('Lap automatico'),
                  subtitle: tr('Chiude un giro alla distanza scelta'),
                  value: settings.autoLapEnabled,
                  onChanged: provider.setAutoLapEnabled,
                ),
                _Pillole<double>(
                  icon: Icons.linear_scale_rounded,
                  color: p.blue,
                  title: tr('Distanza del lap'),
                  values: const <double>[500, 1000, 2000],
                  selected: settings.autoLapDistanceMeters,
                  labelOf: (double m) => m >= 1000
                      ? tr('{m} km', <String, Object?>{'m': (m / 1000).toStringAsFixed(0)})
                      : '${m.round()} m',
                  enabled: settings.autoLapEnabled,
                  onSelected: provider.setAutoLapDistance,
                ),
                _Interruttore(
                  icon: Icons.notifications_active_rounded,
                  color: p.red,
                  title: tr('Avvisi di ritmo'),
                  subtitle: tr('Se sei fuori dal passo della fase'),
                  value: settings.paceAlertsEnabled,
                  onChanged: provider.setPaceAlertsEnabled,
                ),
                _Cursore(
                  icon: Icons.timer_rounded,
                  color: p.red,
                  title: tr('Pausa fra due avvisi'),
                  valueText: '${settings.paceAlertCooldownSeconds} s',
                  slider: Slider(
                    value: settings.paceAlertCooldownSeconds.toDouble(),
                    min: 15,
                    max: 60,
                    divisions: 9,
                    onChanged: settings.paceAlertsEnabled
                        ? (double value) =>
                            provider.setPaceAlertCooldown(value.round())
                        : null,
                  ),
                ),
              ],
            ),

            // ---------------------------------------------------- sensori
            SectionTitle(tr('Sensori')),
            InsetList(
              children: <Widget>[
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.favorite_rounded,
                    color: p.red,
                  ),
                  title: tr('Fascia cardio'),
                  subtitle: fascia.hasStrap
                      ? tr('{strapName} · si collega da sola', <String, Object?>{'strapName': fascia.strapName})
                      : tr('Polar, Garmin, Coospo, Decathlon...'),
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.fascia),
                ),
              ],
            ),

            // ------------------------------------------------- i tuoi dati
            SectionTitle(tr('I tuoi dati')),
            InsetList(
              children: <Widget>[
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.swap_vert_rounded,
                    color: p.blue,
                  ),
                  title: tr('Importa ed esporta'),
                  subtitle: tr('Da Garmin, Strava e altri · GPX, TCX, FIT, zip'),
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.importa),
                ),
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.save_rounded,
                    color: p.green,
                  ),
                  title: tr('Copia di sicurezza'),
                  subtitle: tr('Le corse stanno solo in questo telefono'),
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.backup),
                ),
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.forum_rounded,
                    color: const Color(0xFF6E5BD8),
                  ),
                  title: tr('Parla col coach'),
                  subtitle: tr('Le ultime due settimane, da incollare in una chat'),
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.coach),
                ),
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.menu_book_rounded,
                    color: p.orange,
                  ),
                  title: tr('Rivedi il primo avvio'),
                  subtitle: tr('Obiettivo, giorni, permessi; tornano anche i fumetti'),
                  onTap: () async {
                    await context.read<SettingsProvider>().resetTips();
                    if (!context.mounted) return;
                    Navigator.of(context)
                        .pushNamed(AppRoutes.primoAvvio, arguments: true);
                  },
                ),
              ],
            ),

            // LA MAPPA (dalla 2.22, con TomTom).
            //
            // Spenta finche' non la accendi: e' l'unica cosa di Falcata che
            // usa internet. Se la build non ha la chiave TomTom l'interruttore
            // non compare proprio.
            if (MapTileService.disponibile) ...<Widget>[
              SectionTitle(tr('Mappa')),
              InsetList(
                children: <Widget>[
                  _Interruttore(
                    icon: Icons.map_rounded,
                    color: p.blue,
                    title: tr('Mappa vera sotto il percorso'),
                    subtitle: settings.mapEnabled
                        ? tr('Usa internet solo per scaricare la mappa della corsa. Poi resta nel '
                              'telefono.')
                        : tr('Spenta: Falcata non usa internet.'),
                    value: settings.mapEnabled,
                    onChanged: provider.setMapEnabled,
                  ),
                  ListTile(
                    leading: Icon(Icons.network_check_rounded, color: p.blue),
                    title: Text(tr('Prova la mappa')),
                    subtitle: Text(
                        tr('Scarica un pezzo di mappa e dice se arriva')),
                    onTap: () async {
                      final ScaffoldMessengerState m =
                          ScaffoldMessenger.of(context);
                      m.showSnackBar(SnackBar(
                        content: Text(tr('Provo a scaricare la mappa…')),
                        duration: Duration(seconds: 2),
                      ));
                      final String esito = await const MapTileService().prova();
                      m.hideCurrentSnackBar();
                      m.showSnackBar(SnackBar(
                        content: Text(esito),
                        duration: const Duration(seconds: 8),
                      ));
                    },
                  ),
                ],
              ),
            ],

            // ------------------------------------------------ registrazione
            SectionTitle(tr('Registrazione')),
            InsetList(
              children: <Widget>[
                _Interruttore(
                  icon: Icons.screen_lock_portrait_rounded,
                  color: p.green,
                  title: tr('Registra a schermo spento'),
                  subtitle: tr("Con il telefono in tasca. C'è una notifica."),
                  value: settings.backgroundTrackingEnabled,
                  onChanged: provider.setBackgroundTracking,
                ),
                _Interruttore(
                  icon: Icons.light_mode_rounded,
                  color: p.blue,
                  title: tr('Schermo sempre acceso'),
                  subtitle: tr('Solo mentre registri'),
                  value: settings.keepScreenOn,
                  onChanged: provider.setKeepScreenOn,
                ),
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.battery_alert_rounded,
                    color: p.orange,
                  ),
                  title: tr('Corse che si interrompono'),
                  subtitle: tr("Come impedire al telefono di chiudere l'app"),
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.battery),
                ),
              ],
            ),
            if (!settings.backgroundTrackingEnabled)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.warning_amber_rounded,
                        size: 18, color: p.red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tr("Spenta: se esci dall'app o spegni lo schermo, la corsa si interrompe."),
                        style: AppText.caption.copyWith(color: p.red),
                      ),
                    ),
                  ],
                ),
              ),

            // ---------------------------------------------- falcata completa
            SectionTitle(tr('Falcata completa')),
            InsetList(
              children: <Widget>[
                AppListRow(
                  leading: IconSquare(
                    icon: Icons.workspace_premium_rounded,
                    color: p.accent,
                  ),
                  title: tr('Cosa è gratis e cosa si paga'),
                  subtitle: tr('Il piano, i passi e il carico: una volta sola'),
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRoutes.unlock),
                ),
              ],
            ),

            if (provider.errorMessage != null) ...<Widget>[
              const SizedBox(height: 20),
              AppCard(
                color: scheme.errorContainer,
                child: Text(
                  provider.errorMessage!,
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
              ),
            ],

            const SizedBox(height: 28),
            Center(
              child: Column(
                children: <Widget>[
                  Text(
                    tr('{appName} · versione {version}', <String, Object?>{'appName': RunCoachApp.appName, 'version': RunCoachApp.version}),
                    style: AppText.caption.copyWith(color: p.inkFaint),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr('Creata da Carlo Di Luigi'),
                    style: AppText.caption.copyWith(color: p.inkFaint),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
