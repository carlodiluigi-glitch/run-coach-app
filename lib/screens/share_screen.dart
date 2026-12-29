import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../app/tokens.dart';
import '../models/running_activity.dart';
import '../providers/activity_provider.dart';
import '../services/elevation_service.dart';
import '../services/native_bridge.dart';
import '../widgets/app_card.dart';
import '../services/session_classifier.dart';
import '../widgets/share_card.dart';
import '../widgets/share_posters.dart';
import '../l10n/lingua.dart';

/// Guarda l'immagine della corsa, poi mandala.
///
/// PERCHE' SI VEDE PRIMA
/// ---------------------
/// Perche' quello che esce da qui finisce in una chat di gruppo, e non si manda
/// alla cieca una cosa che parla di te. Vedere l'immagine prima serve anche a
/// un'altra cosa: a controllare che il percorso disegnato non dica piu' di
/// quanto si vuole dire.
///
/// COME SI TRASFORMA IN IMMAGINE
/// -----------------------------
/// La scheda e' avvolta in un RepaintBoundary, cioe' un pezzo di schermo che
/// Flutter sa ridisegnare per conto suo. Da quello si ottiene l'immagine vera,
/// a tripla risoluzione, e quella e' la figura che parte - identica a quella
/// che si sta guardando, perche' e' proprio quella.
class ShareScreen extends StatefulWidget {
  const ShareScreen({super.key, required this.activityId});

  final String activityId;

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  /// Una chiave per locandina: si cattura quella che si sta guardando.
  final List<GlobalKey> _keys = <GlobalKey>[GlobalKey(), GlobalKey()];
  final NativeBridge _native = NativeBridge();
  final PageController _pages = PageController(viewportFraction: 0.86);

  bool _working = false;
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Quanto piu' grande dello schermo viene generata l'immagine.
  ///
  /// Tre volte: su un telefono moderno la scheda da 360 punti diventa 1080
  /// pixel di larghezza, che e' la misura che le chat non sgranano.
  static const double pixelRatio = 3.0;

  @override
  Widget build(BuildContext context) {
    final ActivityProvider provider = context.watch<ActivityProvider>();
    final RunningActivity? activity = provider.byId(widget.activityId);
    final AppPalette p = AppPalette.of(context);

    if (activity == null) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Condividi'))),
        body: Center(child: Text(tr("Questa corsa non c'è più."))),
      );
    }

    final ElevationSummary dislivello =
        const ElevationService().of(activity.route);
    final SessionIntensity? intensita =
        provider.analysisOf(activity)?.intensity;
    final bool seduta = canShowSession(activity);
    final List<Widget> locandine = <Widget>[
      if (seduta) PosterSeduta(activity: activity, intensity: intensita),
      PosterTabellone(
        activity: activity,
        elevation: dislivello,
        intensity: intensita,
      ),
    ];
    final List<String> nomi = <String>[
      if (seduta) tr('La seduta · scorri per il tabellone'),
      seduta ? tr('Il tabellone · scorri per la seduta') : tr('Il tabellone'),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(tr('Condividi la corsa'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenSide,
            12,
            AppSpacing.screenSide,
            32,
          ),
          children: <Widget>[
            // LE LOCANDINE, UNA DOPO L'ALTRA
            // ------------------------------
            // Prima "La seduta" (se ci sono ripetute), poi il "Tabellone".
            // Si scorre col dito; parte quella che si sta guardando.
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) {
                final double largo = c.maxWidth * 0.86 - 12;
                final double alto =
                    largo * PosterSize.height / PosterSize.width;
                return SizedBox(
                  height: alto,
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: locandine.length,
                    onPageChanged: (int i) => setState(() => _page = i),
                    itemBuilder: (BuildContext context, int i) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: RepaintBoundary(
                            key: _keys[i],
                            child: locandine[i],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            if (locandine.length > 1) ...<Widget>[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  for (int i = 0; i < locandine.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _page ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page ? p.ink : p.separator,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  nomi[_page.clamp(0, nomi.length - 1)],
                  style: AppText.caption.copyWith(color: p.inkFaint),
                ),
              ),
            ],

            const SizedBox(height: 20),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _working ? null : () => _share(activity),
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                ),
                icon: const Icon(Icons.ios_share, size: 19),
                label: Text(_working ? tr('Preparo...') : tr('Condividi')),
              ),
            ),

            const SizedBox(height: 16),
            AppCard(
              child: Text(
                tr("L'immagine è in formato storia (9:16): va bene per Instagram, WhatsApp e "
                    'Facebook. Viene salvata nella galleria, cartella Falcata, e poi Android '
                    'ti chiede dove mandarla.\n\nIl disegno del percorso è in scala relativa: si '
                    "vede la forma del giro, non il posto in cui l'hai fatto. Nessuna "
                    'coordinata e nessuna mappa escono da qui.'),
                style: AppText.caption.copyWith(color: p.inkFaint),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _share(RunningActivity activity) async {
    setState(() => _working = true);
    final Uint8List? png = await _capture();
    if (!mounted) return;

    final bool ok = await _native.shareRunImage(
      png: png ?? Uint8List(0),
      text: ShareCard.textFor(activity),
    );
    if (!mounted) return;
    setState(() => _working = false);

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('Questo telefono non ha niente con cui condividere.')),
        ),
      );
    }
  }

  /// La scheda, diventata immagine. `null` se la cattura non riesce: in quel
  /// caso parte la condivisione del solo testo.
  Future<Uint8List?> _capture() async {
    try {
      final RenderObject? object =
          _keys[_page.clamp(0, _keys.length - 1)].currentContext?.findRenderObject();
      if (object is! RenderRepaintBoundary) return null;
      final ui.Image image = await object.toImage(pixelRatio: pixelRatio);
      final ByteData? data =
          await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data?.buffer.asUint8List();
    } catch (error) {
      debugPrint('ShareScreen: immagine non generata ($error)');
      return null;
    }
  }
}
