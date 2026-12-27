import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app/routes.dart';
import '../app/tokens.dart';
import '../models/athlete_profile.dart';
import '../models/estimate.dart';
import '../models/training_plan.dart';
import '../models/user_settings.dart';
import '../models/weekly_availability.dart';
import '../providers/activity_provider.dart';
import '../providers/heart_strap_provider.dart';
import '../providers/plan_provider.dart';
import '../providers/settings_provider.dart';
import '../services/native_bridge.dart';
import '../services/permission_service.dart';
import '../services/stats_service.dart';
import '../utils/giorni.dart';
import '../widgets/plan_week_view.dart';
import '../widgets/workout_blocks.dart';
import '../l10n/lingua.dart';

/// Un tempo scritto a mano: "47:10" -> 2830 secondi, "1:46:20" -> 6380.
/// `null` se non si legge (lettere, secondi oltre 59, zero).
int? leggiTempoGara(String testo) {
  final List<String> parti = testo.trim().replaceAll('.', ':').split(':');
  if (parti.length < 2 || parti.length > 3) return null;
  final List<int?> n = parti.map(int.tryParse).toList();
  if (n.any((int? x) => x == null || x < 0)) return null;
  if (n.last! >= 60 || (parti.length == 3 && n[1]! >= 60)) return null;
  final int secondi = parti.length == 2
      ? n[0]! * 60 + n[1]!
      : n[0]! * 3600 + n[1]! * 60 + n[2]!;
  return secondi > 0 ? secondi : null;
}

/// IL PRIMO AVVIO
/// ==============
///
/// Prima, chi apriva Falcata la prima volta leggeva cinque vignette, diceva
/// il nome e arrivava a una Home vuota: il piano, la cosa per cui l'app
/// esiste, andava cercato. Adesso in sei tocchi si esce con il proprio piano.
///
///  1. Come ti chiami (e km o miglia).
///  2. Per cosa corri: la distanza, ed eventualmente la data della gara.
///  3. Da dove parti: le corse importate da Garmin o Strava, oppure i km a
///     settimana e un tempo recente. Il tempo diventa un personale nel
///     profilo, e da li' nasce l'indice di forma che da' i passi.
///  4. Quando puoi correre: i giorni, il giorno del lungo, il tempo feriale.
///  5. Cosa serve in corsa: posizione, notifiche, fascia, voce. Ognuna con il
///     suo perche', chiesta qui e non a sorpresa in mezzo alla prima corsa.
///  6. Ecco il tuo piano: le fasi e la prima settimana.
///
/// Ogni schermata si puo' saltare: chi vuole solo correre preme "Lo faccio
/// dopo" fino in fondo, e il piano lo crea quando vuole dalla scheda Piano.
class PrimoAvvioScreen extends StatefulWidget {
  const PrimoAvvioScreen({super.key, this.fromSettings = false});

  /// Aperto da "Rivedi il primo avvio": alla fine si torna indietro invece
  /// di aprire una Home nuova.
  final bool fromSettings;

  @override
  State<PrimoAvvioScreen> createState() => _PrimoAvvioScreenState();
}

class _PrimoAvvioScreenState extends State<PrimoAvvioScreen> {
  static const int _pagine = 6;
  final PageController _pager = PageController();
  int _pagina = 0;

  // 1 · nome
  final TextEditingController _nome = TextEditingController();
  UnitSystem _units = UnitSystem.metric;

  // 2 · obiettivo
  RaceGoal _goal = RaceGoal.tenK;
  DateTime? _dataGara;

  // 3 · da dove parti
  double? _kmSettimana;
  double _metriTempo = 10000;
  final TextEditingController _tempo = TextEditingController();

  // 4 · quando corri
  final Set<int> _giorni = <int>{1, 3, 5, 7};
  int _giornoLungo = 7;
  int _minutiFeriali = 60;

  // 5 · cosa serve
  bool? _posizione;
  bool? _notifiche;

  // 6 · il piano
  bool _creando = false;
  bool _creato = false;
  String? _perche;

  @override
  void initState() {
    super.initState();
    final SettingsProvider s = context.read<SettingsProvider>();
    _nome.text = s.settings.userName;
    _units = s.settings.units;
  }

  @override
  void dispose() {
    _pager.dispose();
    _nome.dispose();
    _tempo.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------- navigazione

  Future<void> _avanti() async {
    FocusScope.of(context).unfocus();
    // Il nome si salva subito, ma il primo avvio si segna come fatto solo
    // alla fine: chi chiude a meta' lo ritrova al prossimo avvio.
    if (_pagina == 0) {
      final SettingsProvider s = context.read<SettingsProvider>();
      await s.setUserName(_nome.text.trim());
      await s.setUnits(_units);
    }
    if (_pagina == 2) await _salvaTempo();
    if (_pagina == _pagine - 2) {
      _vaiA(_pagine - 1);
      await _creaPiano();
      return;
    }
    if (_pagina < _pagine - 1) _vaiA(_pagina + 1);
  }

  void _vaiA(int n) {
    setState(() => _pagina = n);
    _pager.animateToPage(
      n,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _fine() async {
    final SettingsProvider s = context.read<SettingsProvider>();
    await s.completeGuide(
      name: _nome.text.trim().isEmpty ? s.settings.userName : _nome.text,
      units: _units,
    );
    if (!mounted) return;
    if (widget.fromSettings) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacementNamed(AppRoutes.home);
    }
  }

  // ------------------------------------------------------------- tempo

  Future<void> _salvaTempo() async {
    final int? secondi = leggiTempoGara(_tempo.text);
    if (secondi == null) return;
    // Un tempo fuori dal mondo (un 10 km in 12 minuti) e' un errore di
    // battitura: meglio nessun dato che un piano costruito su un sogno.
    final double passo = secondi / (_metriTempo / 1000);
    if (passo < 150 || passo > 600) return;
    final ActivityProvider a = context.read<ActivityProvider>();
    final AthleteProfile profilo = a.athleteProfile;
    await a.updateAthleteProfile(profilo.copyWith(
      personalBests: <PersonalBest>[
        ...profilo.personalBests.where(
          (PersonalBest b) => (b.meters - _metriTempo).abs() > 1,
        ),
        PersonalBest(
          meters: _metriTempo,
          seconds: secondi,
          date: DateTime.now(),
        ),
      ],
    ));
  }

  // ------------------------------------------------------------- piano

  WeeklyAvailability get _disponibilita {
    final List<int> giorni = _giorni.toList()..sort();
    final int lungo = _giorni.contains(_giornoLungo) ? _giornoLungo : giorni.last;
    return WeeklyAvailability(<int, int>{
      for (final int d in giorni) d: d == lungo ? 120 : _minutiFeriali,
    });
  }

  int _settimaneVerso(DateTime gara) {
    final DateTime inizio = StatsService.startOfWeek(DateTime.now());
    final int giorni = giorniFra(inizio, gara);
    return (giorni / 7).ceil();
  }

  Future<void> _creaPiano() async {
    final PlanProvider plans = context.read<PlanProvider>();
    final ActivityProvider activities = context.read<ActivityProvider>();
    final SettingsProvider settings = context.read<SettingsProvider>();
    if (plans.hasPlan) {
      setState(() => _creato = true);
      return;
    }
    final Estimate<double>? indice = activities.runIndex.index;
    if (indice == null) {
      setState(() => _perche =
          tr('Per i passi del piano mi serve un tempo recente o qualche corsa '
              'registrata. Corri una volta con Falcata, o scrivi un tempo nel profilo, e '
              'il piano lo crei dalla scheda Piano.'));
      return;
    }
    if (_giorni.length < 3) {
      setState(() => _perche =
          tr('Con meno di tre giorni a settimana non si tiene insieme un piano. Lo crei '
              'dalla scheda Piano quando hai più giorni.'));
      return;
    }
    setState(() => _creando = true);

    final WeeklyAvailability disp = _disponibilita;
    await settings.setWeeklyAvailability(disp);

    int settimane = _goal.defaultWeeks;
    final DateTime? gara = _dataGara;
    if (gara != null) settimane = _settimaneVerso(gara);
    settimane = settimane.clamp(_goal.minWeeks, _goal.maxWeeks);

    final double km = activities.stats.suggestedWeeklyKm ??
        _kmSettimana ??
        25;
    final PlanConfig config = PlanConfig(
      goal: _goal,
      startDate: StatsService.startOfWeek(DateTime.now()),
      weeks: settimane,
      daysPerWeek: disp.dayCount,
      availability: disp,
      startPhase: km >= 45 ? PlanPhase.build : PlanPhase.base,
      startWeeklyKm: km.clamp(10.0, 80.0),
      vdot: indice.value,
      races: gara != null && _goal.meters != null
          ? <RaceEvent>[
              RaceEvent(
                name: tr('La mia gara · {label}', <String, Object?>{'label': _goal.label}),
                date: gara,
                meters: _goal.meters!,
                isGoal: true,
              ),
            ]
          : null,
    );
    final bool ok = await plans.create(config);
    if (!mounted) return;
    setState(() {
      _creando = false;
      _creato = ok;
      if (!ok) _perche = plans.errorMessage ?? tr('Il piano non si è creato.');
    });
  }

  // ------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 0),
              child: Row(
                children: <Widget>[
                  for (int i = 0; i < _pagine; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 5),
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        height: 6,
                        decoration: BoxDecoration(
                          color: i <= _pagina ? p.ink : p.separator,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ],
                  if (_pagina < _pagine - 1)
                    TextButton(
                      onPressed: _fine,
                      child: Text(
                        tr('Salta'),
                        style: AppText.caption.copyWith(
                          color: p.inkSoft,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pager,
                physics: const NeverScrollableScrollPhysics(),
                children: <Widget>[
                  _paginaNome(p),
                  _paginaObiettivo(p),
                  _paginaPartenza(p),
                  _paginaGiorni(p),
                  _paginaServe(p),
                  _paginaPiano(p),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// L'impaginazione comune: occhiello, titolo grande, sottotitolo, il
  /// contenuto, e in fondo AVANTI e "Lo faccio dopo".
  Widget _impagina(
    AppPalette p, {
    required String occhiello,
    required String titolo,
    required String sotto,
    required List<Widget> contenuto,
    String? pulsante,
    VoidCallback? onAvanti,
    bool saltabile = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            children: <Widget>[
              Text(occhiello, style: AppText.label.copyWith(color: p.inkSoft)),
              const SizedBox(height: 4),
              Text(
                titolo,
                style: AppText.number(44, color: p.ink).copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 8),
              Text(sotto, style: AppText.body.copyWith(color: p.inkSoft)),
              const SizedBox(height: 18),
              ...contenuto,
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
          child: Column(
            children: <Widget>[
              SizedBox(
                height: 56,
                width: double.infinity,
                child: FilledButton(
                  onPressed: onAvanti ?? _avanti,
                  style: FilledButton.styleFrom(
                    backgroundColor: WorkoutColors.work,
                    foregroundColor: WorkoutColors.card,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    pulsante ?? tr('AVANTI'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ),
              if (saltabile)
                TextButton(
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    if (_pagina == _pagine - 2) {
                      _vaiA(_pagine - 1);
                      _creaPiano();
                    } else {
                      _vaiA(_pagina + 1);
                    }
                  },
                  child: Text(
                    tr('Lo faccio dopo'),
                    style: AppText.row.copyWith(
                      color: p.inkSoft,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _scelta(
    AppPalette p, {
    required String titolo,
    String? sotto,
    required bool scelta,
    required VoidCallback onTap,
    Widget? icona,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scelta ? WorkoutColors.card : p.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            child: Row(
              children: <Widget>[
                if (icona != null) ...<Widget>[icona, const SizedBox(width: 12)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        titolo,
                        style: AppText.row.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scelta ? WorkoutColors.cardInk : p.ink,
                        ),
                      ),
                      if (sotto != null)
                        Text(
                          sotto,
                          style: AppText.caption.copyWith(
                            color: scelta
                                ? WorkoutColors.cardInkSoft
                                : p.inkFaint,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  scelta
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: scelta ? WorkoutColors.work : p.separator,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pillola(AppPalette p, String testo, bool on, VoidCallback onTap) {
    return Material(
      color: on ? p.ink : p.surface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            testo,
            style: TextStyle(
              fontSize: 14,
              fontWeight: on ? FontWeight.w700 : FontWeight.w500,
              color: on ? p.background : p.ink,
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------- 1 · nome

  Widget _paginaNome(AppPalette p) {
    return _impagina(
      p,
      occhiello: tr('BENVENUTO IN FALCATA'),
      titolo: tr('COME TI CHIAMI?'),
      sotto: tr('Serve solo per salutarti. Resta sul telefono.'),
      contenuto: <Widget>[
        TextField(
          controller: _nome,
          textCapitalization: TextCapitalization.words,
          style: AppText.title.copyWith(color: p.ink),
          decoration: InputDecoration(
            hintText: tr('Il tuo nome'),
            filled: true,
            fillColor: p.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          children: <Widget>[
            _pillola(p, tr('Chilometri'), _units == UnitSystem.metric,
                () => setState(() => _units = UnitSystem.metric)),
            _pillola(p, tr('Miglia'), _units == UnitSystem.imperial,
                () => setState(() => _units = UnitSystem.imperial)),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------- 2 · obiettivo

  Widget _paginaObiettivo(AppPalette p) {
    String sotto(RaceGoal g) {
      switch (g) {
        case RaceGoal.fiveK:
          return tr('veloce, per iniziare o per migliorare');
        case RaceGoal.tenK:
          return tr('il classico');
        case RaceGoal.half:
          return '21 km';
        case RaceGoal.marathon:
          return '42 km';
        case RaceGoal.fitness:
          return tr('più forma, meno infortuni, senza una data');
        case RaceGoal.maintenance:
          return tr("tenere la forma fra una gara e l'altra");
      }
    }

    final List<RaceGoal> ordine = <RaceGoal>[
      RaceGoal.fiveK,
      RaceGoal.tenK,
      RaceGoal.half,
      RaceGoal.marathon,
      RaceGoal.fitness,
    ];
    final DateTime? gara = _dataGara;
    return _impagina(
      p,
      occhiello: tr('IL TUO OBIETTIVO'),
      titolo: tr('PER COSA CORRI?'),
      sotto: tr('Il piano si costruisce intorno a questo. Lo cambi quando vuoi.'),
      contenuto: <Widget>[
        for (final RaceGoal g in ordine)
          _scelta(
            p,
            titolo: g == RaceGoal.fitness ? tr('Correre meglio, senza gara') : g.label,
            sotto: sotto(g),
            scelta: _goal == g,
            onTap: () => setState(() {
              _goal = g;
              if (g == RaceGoal.fitness) _dataGara = null;
            }),
          ),
        if (_goal != RaceGoal.fitness) ...<Widget>[
          const SizedBox(height: 6),
          Material(
            color: p.surface,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () async {
                final DateTime oggi = DateTime.now();
                final DateTime? scelta = await showDatePicker(
                  context: context,
                  initialDate: gara ??
                      DateTime(oggi.year, oggi.month, oggi.day + 7 * _goal.defaultWeeks),
                  firstDate: DateTime(oggi.year, oggi.month, oggi.day + 7 * _goal.minWeeks),
                  lastDate: DateTime(oggi.year, oggi.month, oggi.day + 7 * _goal.maxWeeks),
                  helpText: tr('La data della gara'),
                );
                if (scelta != null) setState(() => _dataGara = scelta);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            tr("C'È UNA GARA?"),
                            style: AppText.label.copyWith(color: p.inkSoft),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            gara == null
                                ? tr('Nessuna data: {defaultWeeks} settimane', <String, Object?>{'defaultWeeks': _goal.defaultWeeks})
                                : tr('{giornoLungoNome} {day}/{month}/{year}  ·  {settimaneVerso} settimane', <String, Object?>{'giornoLungoNome': _giornoLungoNome(gara.weekday), 'day': gara.day, 'month': gara.month, 'year': gara.year, 'settimaneVerso': _settimaneVerso(gara).clamp(_goal.minWeeks, _goal.maxWeeks)}),
                            style: AppText.row.copyWith(
                              color: p.ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      gara == null ? tr('Scegli') : tr('Cambia'),
                      style: AppText.caption.copyWith(
                        color: p.blue,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  static String _giornoLungoNome(int weekday) =>
      WeeklyAvailability.dayName(weekday);

  // ---------------------------------------------------------- 3 · partenza

  Widget _paginaPartenza(AppPalette p) {
    final ActivityProvider activities = context.watch<ActivityProvider>();
    final int corse = activities.activities.length;
    final double? proposta = activities.stats.suggestedWeeklyKm;
    const List<(String, double)> fasce = <(String, double)>[
      ('0–10', 8),
      ('10–25', 18),
      ('25–40', 32),
      ('40+', 45),
    ];
    final List<(String, double)> distanze = <(String, double)>[
      ('5 km', 5000),
      ('10 km', 10000),
      (tr('Mezza'), 21097.5),
    ];
    return _impagina(
      p,
      occhiello: tr('DA DOVE PARTI'),
      titolo: tr('COME CORRI ADESSO?'),
      sotto: tr('Così i passi del piano sono i tuoi, non quelli di uno qualunque.'),
      contenuto: <Widget>[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: WorkoutColors.card,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.blue,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.swap_vert_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          tr('Importa le tue corse'),
                          style: AppText.row.copyWith(
                            color: WorkoutColors.cardInk,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          corse == 0
                              ? tr('Da Garmin, Strava, Coros: calcolo io il punto di partenza')
                              : tr('Ho già {corse} corse: il punto di partenza lo calcolo da quelle', <String, Object?>{'corse': corse}),
                          style: AppText.caption.copyWith(
                            color: WorkoutColors.cardInkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 46,
                child: FilledButton(
                  onPressed: () async {
                    await Navigator.of(context).pushNamed(AppRoutes.importa);
                    if (mounted) setState(() {});
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: WorkoutColors.work,
                    foregroundColor: WorkoutColors.card,
                  ),
                  child: Text(corse == 0 ? tr('Scegli i file') : tr('Importane altre')),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            proposta != null
                ? tr('PARTI DA {proposta} KM A SETTIMANA', <String, Object?>{'proposta': proposta.toStringAsFixed(0)})
                : tr('OPPURE DIMMELO TU'),
            style: AppText.label.copyWith(color: p.inkFaint),
          ),
        ),
        const SizedBox(height: 10),
        if (proposta == null)
          Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr('KM A SETTIMANA'),
                    style: AppText.label.copyWith(color: p.inkSoft)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final (String t, double km) in fasce)
                      _pillola(p, t, _kmSettimana == km,
                          () => setState(() => _kmSettimana = km)),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(tr('UN TEMPO RECENTE (FACOLTATIVO)'),
                  style: AppText.label.copyWith(color: p.inkSoft)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: <Widget>[
                  for (final (String t, double m) in distanze)
                    _pillola(p, t, _metriTempo == m,
                        () => setState(() => _metriTempo = m)),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _tempo,
                keyboardType: TextInputType.datetime,
                style: AppText.number(28, color: p.ink),
                decoration: InputDecoration(
                  hintText: _metriTempo > 15000 ? '1:46:20' : '47:10',
                  helperText: tr('Gara o prova a tutta negli ultimi mesi'),
                  isDense: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------- 4 · giorni

  Widget _paginaGiorni(AppPalette p) {
    final List<int> giorni = _giorni.toList()..sort();
    if (giorni.isNotEmpty && !_giorni.contains(_giornoLungo)) {
      _giornoLungo = giorni.last;
    }
    return _impagina(
      p,
      occhiello: tr('LA TUA SETTIMANA'),
      titolo: tr('QUANDO PUOI CORRERE?'),
      sotto: tr('Tocca i giorni. Se i turni cambiano, si cambia la singola settimana dalla '
                 'scheda Piano.'),
      contenuto: <Widget>[
        Row(
          children: <Widget>[
            for (int d = 1; d <= 7; d++) ...<Widget>[
              if (d > 1) const SizedBox(width: 5),
              Expanded(
                child: Material(
                  color: _giorni.contains(d) ? WorkoutColors.card : p.surface,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() {
                      if (!_giorni.remove(d)) _giorni.add(d);
                    }),
                    child: SizedBox(
                      height: 64,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Text(
                            WeeklyAvailability.dayName(d).substring(0, 1),
                            style: AppText.row.copyWith(
                              fontWeight: FontWeight.w700,
                              color: _giorni.contains(d)
                                  ? WorkoutColors.cardInk
                                  : p.inkFaint,
                            ),
                          ),
                          if (d == _giornoLungo && _giorni.contains(d))
                            Container(
                              margin: const EdgeInsets.only(top: 4),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: WorkoutColors.long,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                tr('LUNGO'),
                                style: TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                  color: WorkoutColors.card,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(tr('IL GIORNO DEL LUNGO'),
                  style: AppText.label.copyWith(color: p.inkSoft)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final int d in giorni)
                    _pillola(p, WeeklyAvailability.dayName(d),
                        d == _giornoLungo,
                        () => setState(() => _giornoLungo = d)),
                ],
              ),
              const SizedBox(height: 14),
              Text(tr('TEMPO NEGLI ALTRI GIORNI'),
                  style: AppText.label.copyWith(color: p.inkSoft)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: <Widget>[
                  for (final int m in <int>[45, 60, 75, 90])
                    _pillola(p, tr('{m} min', <String, Object?>{'m': m}), _minutiFeriali == m,
                        () => setState(() => _minutiFeriali = m)),
                ],
              ),
            ],
          ),
        ),
        if (_giorni.length < 3) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            tr('Servono almeno tre giorni per un piano: il lungo e la qualità non devono '
                'stare attaccati.'),
            style: AppText.caption.copyWith(color: p.orange),
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------- 5 · cosa serve

  Widget _paginaServe(AppPalette p) {
    final HeartStrapProvider fascia = context.watch<HeartStrapProvider>();
    Widget riga({
      required IconData icon,
      required Color color,
      required String titolo,
      required String perche,
      required Widget azione,
    }) {
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 20, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    titolo,
                    style: AppText.row.copyWith(
                      color: p.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(perche,
                      style: AppText.caption.copyWith(color: p.inkFaint)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            azione,
          ],
        ),
      );
    }

    Widget fatto() => Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.check_rounded, size: 18, color: p.green),
            Text(
              tr('Fatto'),
              style: AppText.caption.copyWith(
                color: p.green,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        );
    Widget bottone(String t, VoidCallback onTap) => FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: p.ink,
            foregroundColor: p.background,
            visualDensity: VisualDensity.compact,
          ),
          child: Text(t),
        );

    return _impagina(
      p,
      occhiello: tr('QUASI FATTO'),
      titolo: tr('COSA SERVE IN CORSA'),
      sotto: tr('Te lo chiedo una volta, e ti dico perché.'),
      contenuto: <Widget>[
        riga(
          icon: Icons.location_on_rounded,
          color: p.blue,
          titolo: tr('Posizione'),
          perche: tr('Per misurare distanza e passo. Solo mentre registri, e non esce dal '
                      'telefono.'),
          azione: _posizione == true
              ? fatto()
              : bottone(tr('Consenti'), () async {
                  final GpsAvailability g =
                      await PermissionService().checkAndRequest();
                  if (mounted) {
                    setState(() => _posizione = g == GpsAvailability.ready);
                  }
                }),
        ),
        riga(
          icon: Icons.notifications_rounded,
          color: p.orange,
          titolo: tr('Notifiche'),
          perche: tr('Per non perdere la corsa a schermo spento.'),
          azione: _notifiche == true
              ? fatto()
              : bottone(tr('Consenti'), () async {
                  final bool ok =
                      await NativeBridge().requestNotificationPermission();
                  if (mounted) setState(() => _notifiche = ok);
                }),
        ),
        riga(
          icon: Icons.favorite_rounded,
          color: p.red,
          titolo: tr('Fascia cardio'),
          perche: tr('Facoltativa: Polar, Garmin, Coospo, Decathlon...'),
          azione: fascia.hasStrap
              ? fatto()
              : bottone(tr('Cerca'), () => Navigator.of(context)
                  .pushNamed(AppRoutes.fascia)),
        ),
        riga(
          icon: Icons.record_voice_over_rounded,
          color: p.orange,
          titolo: tr('La voce del coach'),
          perche: tr('Ti parla a ogni km e nelle ripetute.'),
          azione: bottone(tr('Prova'),
              () => context.read<SettingsProvider>().testVoice()),
        ),
      ],
    );
  }

  // ---------------------------------------------------------- 6 · il piano

  Widget _paginaPiano(AppPalette p) {
    final PlanProvider plans = context.watch<PlanProvider>();
    final TrainingPlan? plan = plans.plan;
    final List<Widget> contenuto = <Widget>[];

    if (_creando) {
      contenuto.add(const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      ));
    } else if (_creato && plan != null && !plan.isEmpty) {
      final PlanWeek prima = plan.weeks.first;
      contenuto.addAll(<Widget>[
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(22),
          ),
          child: PlanPhaseBar(
            plan: plan,
            current: 1,
            shown: 1,
            onTapWeek: (_) {},
          ),
        ),
        const SizedBox(height: 16),
        Text(tr('LA PRIMA SETTIMANA'),
            style: AppText.label.copyWith(color: p.inkSoft)),
        const SizedBox(height: 8),
        for (final PlannedSession s in prima.sessions)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 40,
                  child: Text(
                    WeeklyAvailability.dayName(s.date.weekday).substring(0, 3),
                    style: AppText.caption.copyWith(color: p.inkSoft),
                  ),
                ),
                Container(
                  width: 7,
                  height: 24,
                  decoration: BoxDecoration(
                    color: WorkoutColors.forKind(s.kind),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    s.title,
                    style: AppText.row.copyWith(
                      color: p.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (s.distanceMeters != null)
                  Text(
                    tr('{s} km', <String, Object?>{'s': (s.distanceMeters! / 1000).toStringAsFixed(0)}),
                    style: AppText.number(18, color: p.ink),
                  ),
              ],
            ),
          ),
      ]);
    } else {
      contenuto.add(
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            _perche ??
                tr('Il piano lo crei quando vuoi dalla scheda Piano. Intanto puoi correre '
                    'subito con il pulsante CORRI.'),
            style: AppText.body.copyWith(color: p.inkSoft),
          ),
        ),
      );
    }

    final bool conPiano = _creato && plan != null && !plan.isEmpty;
    return _impagina(
      p,
      occhiello: conPiano ? tr('PRONTO') : tr('CI SIAMO'),
      titolo: conPiano ? tr('ECCO IL TUO PIANO') : tr('SI PARTE'),
      sotto: conPiano
          ? tr('{plan} settimane verso {plan2}. Si adatta a come vanno le corse.', <String, Object?>{'plan': plan!.weeks.length, 'plan2': plan.config.goal == RaceGoal.fitness ? tr('una forma migliore') : tr('il tuo {label}', <String, Object?>{'label': plan.config.goal.label})})
          : tr('Falcata è pronta. Il primo passo è una corsa.'),
      contenuto: contenuto,
      pulsante: tr('INIZIA CON FALCATA'),
      onAvanti: _creando ? () {} : _fine,
      saltabile: false,
    );
  }
}
