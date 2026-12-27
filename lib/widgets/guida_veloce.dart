import 'package:flutter/material.dart';

import '../app/tokens.dart';
import '../services/native_bridge.dart';
import '../services/storage_service.dart';
import '../l10n/lingua.dart';

/// La guida veloce: cinque schermate, una per parte dell'app, saltabili.
///
/// PERCHE'
/// -------
/// Primo suggerimento dei tester (report di dicembre 2026): chi apre Falcata
/// la prima volta non sa dove sono le cose. Il primo avvio crea il piano; la
/// guida dice dove trovare il resto. Si vede una volta da sola dopo il primo
/// avvio (o dopo l'aggiornamento, per chi c'era gia'), si salta con un tocco,
/// e si riapre da Tu > Guida veloce.
class PaginaGuida {
  const PaginaGuida({
    required this.icona,
    required this.titolo,
    required this.testo,
  });

  final IconData icona;
  final String titolo;
  final String testo;
}

/// Una funzione e non una costante: le frasi seguono la lingua dell'app.
List<PaginaGuida> get pagineGuida => <PaginaGuida>[
  PaginaGuida(
    icona: Icons.wb_sunny_rounded,
    titolo: tr('Oggi'),
    testo: tr('La seduta di oggi, la tua forma e la settimana. Ogni giorno si parte da '
               'qui.'),
  ),
  PaginaGuida(
    icona: Icons.play_arrow_rounded,
    titolo: tr('CORRI'),
    testo: tr('Il pulsante in mezzo. La seduta del piano parte già pronta e la voce ti '
               'guida passo per passo. Da qui anche la corsa libera e la forza a casa.'),
  ),
  PaginaGuida(
    icona: Icons.calendar_month_rounded,
    titolo: tr('Piano'),
    testo: tr('Tutte le settimane fino alla gara. Puoi spostare i giorni, aggiungere una '
               'gara, cambiare metodo o dire "Mi sono fermato" se stai male.'),
  ),
  PaginaGuida(
    icona: Icons.show_chart_rounded,
    titolo: tr('Storico'),
    testo: tr('Ogni corsa con passo, battito e salite. Sotto trovi il recupero del cuore '
               'e il confronto con le sedute uguali.'),
  ),
  PaginaGuida(
    icona: Icons.person_rounded,
    titolo: tr('Tu'),
    testo: tr('Forma, record, scarpe, fascia cardio, copia di sicurezza e impostazioni. '
               'Da qui puoi anche riaprire questa guida.'),
  ),
];

const String _fileGuida = 'guida_vista.json';

/// Mostra la guida se non e' mai stata vista.
Future<void> guidaSeMaiVista(BuildContext context) async {
  final StorageService storage = StorageService();
  final String? vista = await storage.readExtra(_fileGuida);
  if (vista != null || !context.mounted) return;
  await mostraGuidaVeloce(context);
}

/// Mostra la guida, e ricorda che e' stata vista.
Future<void> mostraGuidaVeloce(BuildContext context) async {
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => const _GuidaVeloce(),
    ),
  );
  await StorageService().writeExtra(_fileGuida, '{"vista":true}');
}

class _GuidaVeloce extends StatefulWidget {
  const _GuidaVeloce();

  @override
  State<_GuidaVeloce> createState() => _GuidaVeloceState();
}

class _GuidaVeloceState extends State<_GuidaVeloce> {
  final PageController _pagine = PageController();
  int _qui = 0;

  @override
  void dispose() {
    _pagine.dispose();
    super.dispose();
  }

  void _avanti() {
    if (_qui >= pagineGuida.length - 1) {
      Navigator.of(context).pop();
      return;
    }
    _pagine.nextPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette p = AppPalette.of(context);
    final bool ultima = _qui == pagineGuida.length - 1;
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(tr('Salta')),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pagine,
                onPageChanged: (int i) => setState(() => _qui = i),
                children: <Widget>[
                  for (final PaginaGuida g in pagineGuida)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              color: p.accent.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(g.icona, size: 48, color: p.accent),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            g.titolo,
                            textAlign: TextAlign.center,
                            style: AppText.title.copyWith(color: p.ink),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            g.testo,
                            textAlign: TextAlign.center,
                            style: AppText.body.copyWith(color: p.inkSoft),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                for (int i = 0; i < pagineGuida.length; i++)
                  Container(
                    width: i == _qui ? 18 : 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i == _qui ? p.accent : p.separator,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: _avanti,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: p.onAccent,
                  ),
                  child: Text(ultima ? tr('Inizia') : tr('Avanti')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------- valuta e consiglia

/// L'indirizzo di Falcata sul Play Store.
const String linkFalcata =
    'https://play.google.com/store/apps/details?id=com.runcoachapp.run_coach_app';

/// Il messaggio per consigliare Falcata a un amico.
String testoConsiglio() =>
    tr('Corro con Falcata: un coach di corsa con il piano fino alla gara, la voce '
        'che ti guida e la fascia cardio. Prova: {linkFalcata}', <String, Object?>{'linkFalcata': linkFalcata});

/// Apre il pannello di condivisione con il messaggio.
Future<void> consigliaFalcata({NativeBridge? bridge}) =>
    (bridge ?? NativeBridge())
        .condividiTesto(testoConsiglio(), titolo: tr('Consiglia Falcata'));

/// Apre Falcata sul Play Store, per una recensione. Nessun premio in cambio:
/// Google lo vieta, e una recensione vale se e' sincera.
Future<bool> valutaFalcata({NativeBridge? bridge}) =>
    (bridge ?? NativeBridge()).apriStore();

// ------------------------------------------- il passaparola, in Home

/// Dopo quante corse si chiede la recensione: abbastanza per avere
/// un'opinione vera, presto abbastanza da non essere dimenticata.
const int corsePerPassaparola = 5;

/// Dopo "Non ora", fra quanti giorni si richiede.
const int giorniDopoNonOra = 30;

const String _filePassaparola = 'passaparola.json';

/// La scheda in Home si vede? [stato] e' il contenuto del file: `null` mai
/// risposto, "fatto" (mai piu'), "dopo:<millisecondi>" (non prima di 30
/// giorni da li').
bool passaparolaDaMostrare({
  required int corse,
  String? stato,
  DateTime? adesso,
}) {
  if (corse < corsePerPassaparola) return false;
  final String s = (stato ?? '').trim();
  if (s.isEmpty) return true;
  if (s == 'fatto') return false;
  if (s.startsWith('dopo:')) {
    final int? ms = int.tryParse(s.substring(5));
    if (ms == null) return true;
    final DateTime quando = DateTime.fromMillisecondsSinceEpoch(ms);
    return (adesso ?? DateTime.now()).difference(quando).inDays >=
        giorniDopoNonOra;
  }
  return true;
}

/// "Ti piace Falcata?" in Home, dopo cinque corse. I pulsanti in Tu li
/// trova solo chi li cerca (osservazione di Carlo): qui li vede chiunque, una
/// volta, al momento giusto. Valutare e consigliare chiudono la scheda per
/// sempre; "Non ora" la rimanda di un mese.
class PassaparolaCard extends StatefulWidget {
  const PassaparolaCard({super.key, required this.corse});

  final int corse;

  @override
  State<PassaparolaCard> createState() => _PassaparolaCardState();
}

class _PassaparolaCardState extends State<PassaparolaCard> {
  final StorageService _storage = StorageService();
  bool _letto = false;
  String? _stato;

  @override
  void initState() {
    super.initState();
    _storage.readExtra(_filePassaparola).then((String? s) {
      if (!mounted) return;
      setState(() {
        _stato = s;
        _letto = true;
      });
    });
  }

  Future<void> _segna(String stato) async {
    setState(() => _stato = stato);
    await _storage.writeExtra(_filePassaparola, stato);
  }

  @override
  Widget build(BuildContext context) {
    if (!_letto ||
        !passaparolaDaMostrare(corse: widget.corse, stato: _stato)) {
      return const SizedBox.shrink();
    }
    final AppPalette p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              tr('Ti piace Falcata?'),
              style: AppText.body.copyWith(
                color: p.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tr('Hai già fatto {corse} corse. Una recensione sincera o un messaggio a chi '
                  'corre con te aiutano Falcata a crescere.', <String, Object?>{'corse': widget.corse}),
              style: AppText.caption.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: () async {
                    await valutaFalcata();
                    await _segna('fatto');
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: p.onAccent,
                  ),
                  icon: const Icon(Icons.star_rounded, size: 18),
                  label: Text(tr('Valuta')),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await consigliaFalcata();
                    await _segna('fatto');
                  },
                  icon: const Icon(Icons.share_rounded, size: 18),
                  label: Text(tr('Consiglia')),
                ),
                TextButton(
                  onPressed: () => _segna(
                    'dopo:${DateTime.now().millisecondsSinceEpoch}',
                  ),
                  child: Text(tr('Non ora')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
