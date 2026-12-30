import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app/tokens.dart';
import '../models/forza.dart';
import '../providers/forza_provider.dart';
import '../providers/settings_provider.dart';
import '../services/native_bridge.dart';
import '../widgets/corridore.dart';
import '../widgets/workout_blocks.dart';
import '../l10n/lingua.dart';

/// LA SEDUTA DI FORZA GUIDATA
/// ==========================
///
/// Il corridore fa l'esercizio, la voce conta, tu lo fai insieme a lui.
/// Finita la serie il recupero parte da solo, e alla fine del recupero si
/// riparte. Non si tocca il telefono: si puo' mettere per terra e seguire.
///
/// La seduta e' una fila di passi (riscaldamento, presentazione, lavoro,
/// cambio gamba, recupero) che scorrono col tempo. Il tempo avanza solo
/// quando non sei in pausa; "Piu' lento" allunga ogni ripetizione del 40%.
class ForzaGuidataScreen extends StatefulWidget {
  const ForzaGuidataScreen({super.key, required this.seduta});

  final SedutaForza seduta;

  @override
  State<ForzaGuidataScreen> createState() => _ForzaGuidataScreenState();
}

enum _TipoPasso { riscaldamento, presenta, lavoro, cambioLato, recupero }

class _Passo {
  const _Passo({
    required this.tipo,
    required this.blocco,
    this.secondi = 0,
    this.serie = 0,
    this.lato = 0,
  });

  final _TipoPasso tipo;

  /// Indice dell'esercizio nella seduta (-1 nel riscaldamento).
  final int blocco;

  /// Durata fissa dei passi a tempo (non usata per le ripetizioni).
  final int secondi;
  final int serie;
  final int lato;
}

/// Costruisce la fila dei passi di una seduta. Pubblica per i test.
List<(String, int)> passiDellaSeduta(SedutaForza s) => <(String, int)>[
      for (final _Passo p in _passi(s)) (p.tipo.name, p.blocco),
    ];

List<_Passo> _passi(SedutaForza s) {
  final List<_Passo> out = <_Passo>[
    _Passo(
      tipo: _TipoPasso.riscaldamento,
      blocco: -1,
      secondi: s.riscaldamentoSecondi,
    ),
  ];
  for (int b = 0; b < s.blocchi.length; b++) {
    final BloccoForza blocco = s.blocchi[b];
    out.add(_Passo(
      tipo: _TipoPasso.presenta,
      blocco: b,
      secondi: b == 0 ? 12 : s.cambioSecondi,
    ));
    for (int serie = 0; serie < blocco.serie; serie++) {
      for (int lato = 0; lato < (blocco.esercizio.perLato ? 2 : 1); lato++) {
        if (lato == 1) {
          out.add(_Passo(
            tipo: _TipoPasso.cambioLato,
            blocco: b,
            secondi: 6,
            serie: serie,
            lato: 1,
          ));
        }
        out.add(_Passo(
          tipo: _TipoPasso.lavoro,
          blocco: b,
          serie: serie,
          lato: lato,
        ));
      }
      if (serie < blocco.serie - 1) {
        out.add(_Passo(
          tipo: _TipoPasso.recupero,
          blocco: b,
          secondi: blocco.recuperoSecondi,
          serie: serie,
        ));
      }
    }
  }
  return out;
}

/// Il numero detto a voce durante le ripetizioni: tutti quando il ritmo e'
/// lento, uno ogni cinque quando e' veloce (non si fa in tempo a dirli).
bool siDiceIlNumero(Esercizio e, int numero) =>
    e.ritmo >= 1.2 || numero % 5 == 0;

class _ForzaGuidataScreenState extends State<ForzaGuidataScreen>
    with SingleTickerProviderStateMixin {
  late final List<_Passo> _fila = _passi(widget.seduta);
  late final Ticker _ticker = createTicker(_tick);

  int _i = 0;

  /// Secondi passati nel passo corrente.
  double _t = 0;

  /// Secondi di seduta, pause escluse.
  double _totale = 0;
  Duration _ultimo = Duration.zero;

  bool _pausa = false;
  bool _finita = false;
  double _lento = 1.0;

  /// L'ultima cosa detta in questo passo, per non ripeterla a ogni tick.
  int _ultimoDetto = -1;
  int? _fatica;
  bool _salvata = false;

  final NativeBridge _bridge = NativeBridge();

  @override
  void initState() {
    super.initState();
    _bridge.setKeepScreenOn(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _annuncia();
      _ticker.start();
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _bridge.setKeepScreenOn(false);
    super.dispose();
  }

  SettingsProvider get _voce => context.read<SettingsProvider>();

  void _di(String s) => _voce.say(s);

  _Passo get _passo => _fila[_i];

  BloccoForza? get _blocco =>
      _passo.blocco < 0 ? null : widget.seduta.blocchi[_passo.blocco];

  /// Durata del passo corrente, in secondi.
  double get _durata {
    final _Passo p = _passo;
    if (p.tipo != _TipoPasso.lavoro) return p.secondi.toDouble();
    final Esercizio e = _blocco!.esercizio;
    return e.aTempo ? e.quanti.toDouble() : e.quanti * e.ritmo * _lento;
  }

  void _tick(Duration elapsed) {
    final double dt = (elapsed - _ultimo).inMicroseconds / 1e6;
    _ultimo = elapsed;
    if (_pausa || _finita) return;
    // Un salto grosso (app in secondo piano) non deve bruciare un passo.
    final double passo = dt.clamp(0.0, 0.25);
    _t += passo;
    _totale += passo;
    _parla();
    if (_t >= _durata) {
      _avanza();
    } else {
      setState(() {});
    }
  }

  /// Le frasi dentro un passo: il conto, gli ultimi secondi.
  void _parla() {
    final _Passo p = _passo;
    final double resta = _durata - _t;
    if (p.tipo == _TipoPasso.lavoro) {
      final Esercizio e = _blocco!.esercizio;
      if (e.aTempo) {
        if (e.quanti >= 20 && resta <= 10 && _ultimoDetto < 10) {
          _ultimoDetto = 10;
          _di(tr('Dieci secondi'));
        } else if (resta <= 3 && _ultimoDetto < 13) {
          _ultimoDetto = 13;
          _di(tr('Tre, due, uno'));
        }
        return;
      }
      final int rip = (_t / (e.ritmo * _lento)).floor() + 1;
      if (rip > _ultimoDetto && rip <= e.quanti) {
        _ultimoDetto = rip;
        if (siDiceIlNumero(e, rip)) _di('$rip');
        HapticFeedback.selectionClick();
      }
      return;
    }
    if ((p.tipo == _TipoPasso.recupero || p.tipo == _TipoPasso.presenta) &&
        resta <= 3 &&
        _ultimoDetto < 3) {
      _ultimoDetto = 3;
      _di(tr('Pronti'));
    }
  }

  /// Quello che si dice entrando in un passo.
  void _annuncia() {
    _ultimoDetto = -1;
    final _Passo p = _passo;
    final BloccoForza? b = _blocco;
    switch (p.tipo) {
      case _TipoPasso.riscaldamento:
        _di(tr('Riscaldamento: {minuti} minuti. Corsa leggera sul posto, '
            'poi cerchi con le caviglie e con le anche.',
            <String, Object?>{'minuti': (p.secondi / 60).round()}));
        break;
      case _TipoPasso.presenta:
        final Esercizio e = b!.esercizio;
        final Map<String, Object?> v = <String, Object?>{
          'nome': e.nome,
          'serie': b.serie,
          'quanti': e.quanti,
          'secondi': e.aTempo ? tr(' secondi') : '',
          'lato': e.perLato
              ? (_perLato(e) ? tr(' per lato') : tr(' per gamba'))
              : '',
        };
        _di(p.blocco == 0
            ? tr('Si comincia: {nome}. {serie} serie da {quanti}{secondi}{lato}.', v)
            : tr('Recupero. Poi: {nome}. {serie} serie da {quanti}{secondi}{lato}.', v));
        break;
      case _TipoPasso.lavoro:
        final Esercizio e = b!.esercizio;
        if (e.aTempo) _di(e.statico ? tr('Tieni') : tr('Via'));
        HapticFeedback.mediumImpact();
        break;
      case _TipoPasso.cambioLato:
        _di(_perLato(b!.esercizio) ? tr('Cambia lato') : tr('Cambia gamba'));
        break;
      case _TipoPasso.recupero:
        _di(p.serie + 2 == b!.serie ? tr('Recupero. Ultima serie dopo') : tr('Recupero'));
        break;
    }
  }

  static bool _perLato(Esercizio e) =>
      e.famiglia == Famiglia.anche || e.famiglia == Famiglia.busto;

  void _avanza() {
    if (_i >= _fila.length - 1) {
      _finisci();
      return;
    }
    setState(() {
      _i++;
      _t = 0;
    });
    _annuncia();
  }

  void _finisci() {
    _ticker.stop();
    _voce.say(tr('Fatto. Bel lavoro.'));
    setState(() => _finita = true);
  }

  void _salta() {
    _voce.stopVoice();
    _avanza();
  }

  void _pausaORiprendi() {
    setState(() => _pausa = !_pausa);
    if (_pausa) {
      _voce.stopVoice();
    } else {
      _di(tr('Si riparte'));
    }
  }

  void _cambiaLento() {
    final double nuovo = _lento == 1.0 ? 1.4 : 1.0;
    // Dentro una serie a ripetizioni si tiene il punto in cui sei: stessa
    // ripetizione, stesso punto del movimento.
    if (_passo.tipo == _TipoPasso.lavoro && !_blocco!.esercizio.aTempo) {
      _t = _t * nuovo / _lento;
    }
    setState(() => _lento = nuovo);
  }

  Future<bool> _vuoleUscire() async {
    if (_finita) return true;
    final bool eraInPausa = _pausa;
    setState(() => _pausa = true);
    _voce.stopVoice();
    final bool? esci = await showDialog<bool>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        title: Text(tr('Interrompere la seduta?')),
        content: Text(tr('Quello che hai fatto finora non viene salvato.')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(tr('Continua')),
          ),
          TextButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(tr('Esci')),
          ),
        ],
      ),
    );
    if (esci != true && mounted) setState(() => _pausa = eraInPausa);
    return esci == true;
  }

  Future<void> _salva() async {
    if (_salvata) return;
    _salvata = true;
    final ForzaProvider forza = context.read<ForzaProvider>();
    final NavigatorState nav = Navigator.of(context);
    await forza.registra(ForzaFatta(
      data: DateTime.now(),
      tipo: widget.seduta.tipo,
      livello: widget.seduta.livello,
      secondi: _totale.round(),
      fatica: _fatica,
    ));
    if (mounted) nav.pop(true);
  }

  // ------------------------------------------------------------ disegno

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _finita,
      onPopInvokedWithResult: (bool fatto, Object? _) async {
        if (fatto) return;
        final NavigatorState nav = Navigator.of(context);
        if (await _vuoleUscire()) {
          _voce.stopVoice();
          _finita = true;
          nav.pop();
        }
      },
      child: Scaffold(
        backgroundColor: WorkoutColors.card,
        body: SafeArea(child: _finita ? _fine() : _inCorso()),
      ),
    );
  }

  Widget _inCorso() {
    final _Passo p = _passo;
    final BloccoForza? b = _blocco;
    final double resta = (_durata - _t).clamp(0.0, 9999.0);
    final bool lavoro = p.tipo == _TipoPasso.lavoro;
    final Esercizio? e = b?.esercizio;

    // Cosa fa il corridore: nel lavoro il movimento a tempo, altrimenti
    // ripete l'esercizio che viene (piano, come anteprima).
    Widget figura;
    if (e == null) {
      figura = const _Riscaldamento();
    } else if (lavoro && !e.aTempo) {
      final double durRip = e.ritmo * _lento;
      final double fase = faseRipetizione((_t % durRip) / durRip);
      figura = CustomPaint(
        painter: CorridorePainter(esercizio: e, fase: fase, spessore: 0.8),
        size: Size.infinite,
      );
    } else if (lavoro) {
      // A tempo: fermo nella posa d'arrivo (le tenute), oppure il
      // movimento in loop al suo ritmo (skip, plank in movimento).
      figura = e.statico
          ? CustomPaint(
              painter: CorridorePainter(
                  esercizio: e, fase: 0, spessore: 0.8, fantasma: false),
              size: Size.infinite,
            )
          : CustomPaint(
              painter: CorridorePainter(
                esercizio: e,
                fase: faseRipetizione((_t % e.ritmo) / e.ritmo),
                spessore: 0.8,
              ),
              size: Size.infinite,
            );
    } else {
      figura = Opacity(
        opacity: 0.7,
        child: CorridoreAnimato(
          key: ValueKey<String>(e.id),
          esercizio: e,
          spessore: 0.8,
        ),
      );
    }
    if (e != null && p.lato == 1) {
      figura = Transform.flip(flipX: true, child: figura);
    }

    String occhiello;
    String grande;
    String sotto;
    switch (p.tipo) {
      case _TipoPasso.riscaldamento:
        occhiello = tr('RISCALDAMENTO');
        grande = _mmss(resta);
        sotto = tr('Corsa leggera sul posto, cerchi con le caviglie e le anche, qualche '
                    'slancio delle gambe.');
        break;
      case _TipoPasso.presenta:
        occhiello = p.blocco == 0 ? tr('SI COMINCIA') : tr('RECUPERO · POI');
        grande = _mmss(resta);
        sotto = e!.come;
        break;
      case _TipoPasso.lavoro:
        final String lato = !e!.perLato
            ? ''
            : _perLato(e)
                ? (p.lato == 0 ? tr(' · PRIMA PARTE') : tr(' · SECONDA PARTE'))
                : (p.lato == 0 ? tr(' · PRIMA GAMBA') : tr(' · SECONDA GAMBA'));
        occhiello = tr('SERIE {numero} DI {serie}{lato}', <String, Object?>{
          'numero': p.serie + 1,
          'serie': b!.serie,
          'lato': lato,
        });
        if (e.aTempo) {
          grande = '${resta.ceil()}';
          sotto = e.statico ? tr('secondi · tieni la posizione') : tr('secondi');
        } else {
          final int rip =
              ((_t / (e.ritmo * _lento)).floor() + 1).clamp(1, e.quanti);
          grande = '$rip';
          sotto = tr('di {quanti}', <String, Object?>{'quanti': e.quanti});
        }
        break;
      case _TipoPasso.cambioLato:
        occhiello = _perLato(e!) ? tr('CAMBIA LATO') : tr('CAMBIA GAMBA');
        grande = '${resta.ceil()}';
        sotto = tr("Stesso esercizio, dall'altra parte.");
        break;
      case _TipoPasso.recupero:
        occhiello = tr('RECUPERO');
        grande = '${resta.ceil()}';
        sotto = tr('Poi serie {numero} di {serie}. Respira.', <String, Object?>{
          'numero': p.serie + 2,
          'serie': b!.serie,
        });
        break;
    }

    final double avanzamento = (_i + (_t / _durata).clamp(0.0, 1.0)) /
        _fila.length.toDouble();

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
          child: Row(
            children: <Widget>[
              IconButton(
                icon: const Icon(Icons.close, color: WorkoutColors.cardInkSoft),
                onPressed: () async {
                  final NavigatorState nav = Navigator.of(context);
                  if (await _vuoleUscire()) {
                    _voce.stopVoice();
                    setState(() => _finita = true);
                    nav.pop();
                  }
                },
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: avanzamento,
                    minHeight: 6,
                    backgroundColor: const Color(0xFF22252A),
                    color: forzaViola,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _mmss(_totale),
                style: AppText.number(16, color: WorkoutColors.cardInkFaint),
              ),
            ],
          ),
        ),
        if (e != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    e.nome.toUpperCase(),
                    maxLines: 2,
                    style: AppText.number(24, color: WorkoutColors.cardInk)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  tr('ESERCIZIO {p}/{seduta}', <String, Object?>{'p': p.blocco + 1, 'seduta': widget.seduta.blocchi.length}),
                  style: AppText.label.copyWith(color: forzaViola),
                ),
              ],
            ),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: figura,
          ),
        ),
        Text(
          occhiello,
          textAlign: TextAlign.center,
          style: AppText.label.copyWith(
            color: lavoro ? forzaViola : WorkoutColors.cardInkFaint,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          grande,
          style: AppText.number(lavoro ? 96.0 : 72.0,
              color: lavoro ? WorkoutColors.cardInk : WorkoutColors.cardInkSoft),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 6, 28, 0),
          child: Text(
            sotto,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: AppText.body.copyWith(color: WorkoutColors.cardInkSoft),
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Row(
            children: <Widget>[
              Expanded(
                child: _Comando(
                  icona: _lento == 1.0 ? Icons.slow_motion_video : Icons.speed,
                  testo: _lento == 1.0 ? tr('Più lento') : tr('Normale'),
                  acceso: _lento != 1.0,
                  onTap: _cambiaLento,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 64,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: forzaViola,
                      foregroundColor: WorkoutColors.card,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.card),
                      ),
                    ),
                    onPressed: _pausaORiprendi,
                    icon: Icon(_pausa ? Icons.play_arrow : Icons.pause, size: 28),
                    label: Text(
                      _pausa ? tr('RIPRENDI') : tr('PAUSA'),
                      style: AppText.number(22, color: WorkoutColors.card),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Comando(
                  icona: Icons.skip_next,
                  testo: tr('Salta'),
                  onTap: _salta,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _fine() {
    final int esercizi = widget.seduta.blocchi.length;
    int serie = 0;
    for (final BloccoForza b in widget.seduta.blocchi) {
      serie += b.serie;
    }
    Widget scelta(String testo, int valore) {
      final bool sel = _fatica == valore;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Material(
            color: sel ? forzaViola : const Color(0xFF22252A),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _fatica = valore),
              child: SizedBox(
                height: 48,
                child: Center(
                  child: Text(
                    testo,
                    style: AppText.row.copyWith(
                      color: sel ? WorkoutColors.card : WorkoutColors.cardInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
      children: <Widget>[
        Text(
          tr('FORZA PER CORRERE · {toUpperCase}', <String, Object?>{'toUpperCase': widget.seduta.tipo.nome.toUpperCase()}),
          style: AppText.label.copyWith(color: forzaViola, letterSpacing: 1.4),
        ),
        const SizedBox(height: 8),
        Text(
          tr('FATTO'),
          style: AppText.number(64, color: WorkoutColors.cardInk)
              .copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            _Numero(valore: _mmss(_totale), etichetta: tr('TEMPO')),
            _Numero(valore: '$esercizi', etichetta: tr('ESERCIZI')),
            _Numero(valore: '$serie', etichetta: tr('SERIE')),
          ],
        ),
        const SizedBox(height: 28),
        Text(
          tr("Com'è andata?"),
          style: AppText.title.copyWith(color: WorkoutColors.cardInk),
        ),
        const SizedBox(height: 4),
        Text(
          tr('Se è stata facile per due volte di fila, alza il livello.'),
          style: AppText.caption.copyWith(color: WorkoutColors.cardInkFaint),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            scelta(tr('Facile'), 3),
            scelta(tr('Giusta'), 6),
            scelta(tr('Dura'), 8),
          ],
        ),
        const SizedBox(height: 32),
        SizedBox(
          height: 58,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: forzaViola,
              foregroundColor: WorkoutColors.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
            ),
            onPressed: _salva,
            child: Text(
              tr('SALVA'),
              style: AppText.number(22, color: WorkoutColors.card),
            ),
          ),
        ),
      ],
    );
  }

  static String _mmss(double secondi) {
    final int s = secondi.round();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }
}

class _Comando extends StatelessWidget {
  const _Comando({
    required this.icona,
    required this.testo,
    required this.onTap,
    this.acceso = false,
  });

  final IconData icona;
  final String testo;
  final VoidCallback onTap;
  final bool acceso;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: acceso ? const Color(0xFF3A2F55) : const Color(0xFF22252A),
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icona,
                  color: acceso ? forzaViola : WorkoutColors.cardInkSoft,
                  size: 22),
              const SizedBox(height: 3),
              Text(
                testo,
                style: AppText.caption.copyWith(
                  color: acceso ? forzaViola : WorkoutColors.cardInkSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Numero extends StatelessWidget {
  const _Numero({required this.valore, required this.etichetta});

  final String valore;
  final String etichetta;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(valore, style: AppText.number(34, color: WorkoutColors.cardInk)),
          const SizedBox(height: 2),
          Text(etichetta,
              style: AppText.label.copyWith(color: WorkoutColors.cardInkFaint)),
        ],
      ),
    );
  }
}

/// Nel riscaldamento il corridore fa lo skip sul posto, piano.
class _Riscaldamento extends StatelessWidget {
  const _Riscaldamento();

  @override
  Widget build(BuildContext context) {
    return const CorridoreAnimato(
      esercizio: _skip,
      spessore: 0.8,
      durata: Duration(milliseconds: 1400),
      fantasma: false,
    );
  }
}

const Esercizio _skip = Esercizio(
  id: 'riscaldamento',
  nome: 'Riscaldamento',
  famiglia: Famiglia.salti,
  cosa: '',
  come: '',
  livello: 1,
  serie: 1,
  quanti: 1,
  aTempo: true,
  perLato: false,
  statico: false,
  verso: 1,
  lavoro: <(String, String)>[],
  oggetti: <Oggetto>[],
  a: Posa(<String, Offset>{
    'testa': Offset(90, 28),
    'collo': Offset(90, 42),
    'spalla': Offset(90, 48),
    'gomito': Offset(98, 66),
    'mano': Offset(106, 56),
    'anca': Offset(90, 92),
    'ginocchio': Offset(108, 98),
    'caviglia': Offset(104, 124),
    'punta': Offset(116, 126),
    'g2': Offset(89, 120),
    'c2': Offset(88, 146),
    'p2': Offset(101, 148),
    's2': Offset(90, 48),
    'e2': Offset(82, 68),
    'm2': Offset(78, 86),
  }),
  b: Posa(<String, Offset>{
    'testa': Offset(90, 28),
    'collo': Offset(90, 42),
    'spalla': Offset(90, 48),
    'gomito': Offset(82, 68),
    'mano': Offset(78, 86),
    'anca': Offset(90, 92),
    'ginocchio': Offset(91, 120),
    'caviglia': Offset(90, 146),
    'punta': Offset(104, 148),
    'g2': Offset(106, 98),
    'c2': Offset(102, 124),
    'p2': Offset(114, 126),
    's2': Offset(90, 48),
    'e2': Offset(98, 66),
    'm2': Offset(106, 56),
  }),
);
