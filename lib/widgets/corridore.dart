import 'package:flutter/material.dart';

import '../models/forza.dart';

/// IL CORRIDORE DI FALCATA
/// =======================
///
/// Una persona disegnata con volumi, non un omino a stecchi: sopra i punti
/// della posa si mettono tratti spessi con le punte tonde, di larghezza
/// diversa (la coscia piu' grossa del polpaccio, il braccio piu' sottile, il
/// busto largo). Maglietta lime, pantaloncini, scarpe, capelli e fascetta.
/// Il muscolo che lavora ha un alone viola dietro; la posa d'arrivo si vede
/// in trasparenza, cosi' si capisce dove va il movimento.
///
/// E' lo stesso disegno della proposta grafica: le pose arrivano da li'.

const Color forzaViola = Color(0xFFB28CFF);
const Color forzaViolaChiaro = Color(0xFFEFE8FF);

const Color _pelle = Color(0xFFE9B48C);
const Color _pelleScura = Color(0xFFD49A72);
const Color _maglia = Color(0xFFD4FF3A);
const Color _magliaScura = Color(0xFFB5DA2C);
const Color _calzoncini = Color(0xFF3D4A63);
const Color _calzonciniScuri = Color(0xFF33405A);
const Color _scarpa = Color(0xFFF5F6F8);
const Color _capelli = Color(0xFF3B2A22);
const Color _occhio = Color(0xFF2A1E18);
const Color _oggetto = Color(0xFF2E3238);
const Color _sedia = Color(0xFF4A4F57);
const Color _pavimento = Color(0xFF2A2D32);

/// Il ciclo di una ripetizione: va (38%), tiene (17%), torna (37%),
/// riposa (8%). La salita e la discesa hanno un'accelerazione morbida.
double faseRipetizione(double t) {
  const Cubic morbida = Cubic(0.45, 0, 0.25, 1);
  final double x = t.clamp(0.0, 1.0);
  if (x < 0.38) return morbida.transform(x / 0.38);
  if (x < 0.55) return 1;
  if (x < 0.92) return 1 - morbida.transform((x - 0.55) / 0.37);
  return 0;
}

Offset _mid(Offset a, Offset b, [double f = 0.5]) =>
    Offset(a.dx + (b.dx - a.dx) * f, a.dy + (b.dy - a.dy) * f);

/// Riempie i punti che una posa non ha: la gamba e il braccio dietro ci sono
/// sempre, danno spessore alla figura.
Map<String, Offset> completaPosa(Map<String, Offset> sorgente) {
  final Map<String, Offset> p = Map<String, Offset>.of(sorgente);
  p.putIfAbsent('collo', () => p['spalla']!);
  p.putIfAbsent('gomito', () => _mid(p['spalla']!, p['mano']!));
  p.putIfAbsent('ginocchio', () => _mid(p['anca']!, p['caviglia']!));
  if (!p.containsKey('punta')) {
    final Offset c = p['caviglia']!;
    p['punta'] = Offset(c.dx + 14, c.dy + 2);
  }
  if (p.containsKey('g2') && p.containsKey('c2') && !p.containsKey('p2')) {
    final Offset c = p['c2']!;
    p['p2'] = Offset(c.dx - 4, c.dy + 6);
  }
  if (!p.containsKey('g2')) {
    p['g2'] = p['ginocchio']! + const Offset(-4, -1);
    p['c2'] = p['caviglia']! + const Offset(-4, 0);
    p['p2'] = p['punta']! + const Offset(-4, 0);
  }
  if (!p.containsKey('m2')) {
    p['s2'] = p['spalla']!;
    p['m2'] = p['mano']! + const Offset(-5, -2);
    p['e2'] = p['gomito']! + const Offset(-4, -1);
  }
  p['short'] = _mid(p['anca']!, p['ginocchio']!, 0.42);
  p['short2'] = _mid(p['anca']!, p['g2']!, 0.42);
  p['maglia_fine'] = _mid(p['collo']!, p['anca']!, 0.86);
  p.putIfAbsent('s2', () => p['spalla']!);
  p.putIfAbsent('e2', () => _mid(p['s2']!, p['m2']!));
  p['manica'] = _mid(p['spalla']!, p['gomito']!, 0.4);
  return p;
}

/// Disegna un esercizio: la posa a [fase] (0 = partenza, 1 = arrivo).
class CorridorePainter extends CustomPainter {
  CorridorePainter({
    required this.esercizio,
    required this.fase,
    this.spessore = 0.62,
    this.fantasma = true,
    this.alone = true,
  });

  final Esercizio esercizio;
  final double fase;

  /// Scala dei tratti: 0.62 nelle schede piccole, 0.8 nella seduta guidata.
  final double spessore;
  final bool fantasma;
  final bool alone;

  // Il riquadro delle pose: x da 0 a 180, y da -6 a 156.
  static const double _w = 180;
  static const double _h = 162;
  static const double _y0 = -6;

  @override
  void paint(Canvas canvas, Size size) {
    final double scala =
        (size.width / _w) < (size.height / _h) ? size.width / _w : size.height / _h;
    canvas.save();
    canvas.translate(
      (size.width - _w * scala) / 2,
      (size.height - _h * scala) / 2,
    );
    canvas.scale(scala);
    canvas.translate(0, -_y0);

    // Pavimento.
    canvas.drawLine(
      const Offset(6, 151),
      const Offset(174, 151),
      Paint()
        ..color = _pavimento
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    for (final Oggetto o in esercizio.oggetti) {
      _disegnaOggetto(canvas, o);
    }

    if (fantasma && !esercizio.statico) {
      canvas.saveLayer(
        const Rect.fromLTWH(0, -6, _w, _h),
        Paint()..color = const Color(0x33000000),
      );
      _disegnaFigura(canvas, completaPosa(esercizio.b.punti), conAlone: false);
      canvas.restore();
    }

    final double f = esercizio.statico ? 0.0 : fase.clamp(0.0, 1.0);
    final Posa posa = esercizio.a.verso(esercizio.b, f);
    _disegnaFigura(canvas, completaPosa(posa.punti), conAlone: alone);
    canvas.restore();
  }

  void _disegnaOggetto(Canvas canvas, Oggetto o) {
    final Paint pieno = Paint()..color = _oggetto;
    switch (o.tipo) {
      case 'sedia':
        final Paint l = Paint()
          ..color = _sedia
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round;
        final double x = o.x;
        final double a = o.y;
        canvas.drawLine(Offset(x, a), Offset(x + 34, a), l);
        canvas.drawLine(Offset(x + 3, a), Offset(x + 3, 150), l);
        canvas.drawLine(Offset(x + 31, a), Offset(x + 31, 150), l);
        canvas.drawLine(Offset(x + 3, a), Offset(x + 3, a - 40), l);
        break;
      case 'gradino':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(o.x, 150 - o.altezza, o.larghezza, o.altezza),
            const Radius.circular(3),
          ),
          pieno,
        );
        break;
      case 'muro':
        canvas.drawRect(Rect.fromLTWH(o.x - 12, 20, 12, 130), pieno);
        break;
      case 'tappetino':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(16, 148, 148, 5),
            const Radius.circular(2.5),
          ),
          pieno,
        );
        break;
    }
  }

  void _disegnaFigura(
    Canvas canvas,
    Map<String, Offset> p, {
    required bool conAlone,
  }) {
    final double s = spessore;
    void tratto(String a, String b, double w, Color c, [double op = 1]) {
      final Offset? pa = p[a];
      final Offset? pb = p[b];
      if (pa == null || pb == null) return;
      canvas.drawLine(
        pa,
        pb,
        Paint()
          ..color = c.withValues(alpha: op)
          ..strokeWidth = w * s
          ..strokeCap = StrokeCap.round
          ..isAntiAlias = true,
      );
    }

    if (conAlone) {
      for (final (String a, String b) in esercizio.lavoro) {
        tratto(a, b, 30, forzaViola, 0.45);
      }
    }
    // Gamba e braccio dietro, piu' scuri.
    tratto('g2', 'c2', 12, _pelleScura);
    tratto('c2', 'p2', 10, _scarpa, 0.85);
    tratto('anca', 'g2', 19, _pelleScura);
    tratto('anca', 'short2', 21, _calzonciniScuri);
    tratto('s2', 'e2', 10, _pelleScura);
    tratto('e2', 'm2', 9, _pelleScura);
    // Gamba davanti.
    tratto('ginocchio', 'caviglia', 13, _pelle);
    tratto('caviglia', 'punta', 11, _scarpa);
    tratto('anca', 'ginocchio', 20, _pelle);
    tratto('anca', 'short', 22, _calzoncini);
    // Busto: maglietta larga dal collo ai fianchi.
    tratto('collo', 'anca', 26, _calzoncini);
    tratto('collo', 'maglia_fine', 27, _maglia);
    tratto('collo', 'testa', 9, _pelle);
    // Braccio davanti, con la manica.
    tratto('spalla', 'gomito', 11, _pelle);
    tratto('gomito', 'mano', 9.5, _pelle);
    tratto('spalla', 'manica', 13, _magliaScura);

    // Testa: viso, capelli, fascetta, occhio.
    final Offset t = p['testa']!;
    final double r = 13 * s;
    canvas.save();
    canvas.translate(t.dx, t.dy);
    canvas.scale(esercizio.verso < 0 ? -1.0 : 1.0, 1.0);
    canvas.drawCircle(Offset.zero, r, Paint()..color = _pelle);
    final Path capelli = Path()
      ..moveTo(-r, -1 * s)
      ..arcToPoint(Offset(r, -1 * s), radius: Radius.circular(r))
      ..lineTo(r * 0.55, -r * 0.35)
      ..lineTo(-r, -r * 0.1)
      ..close();
    canvas.drawPath(capelli, Paint()..color = _capelli);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-r, -r * 0.42, 2 * r, 3.2 * s),
        const Radius.circular(1.6),
      ),
      Paint()..color = _maglia,
    );
    canvas.drawCircle(Offset(r * 0.45, r * 0.05), 1.7 * s, Paint()..color = _occhio);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CorridorePainter old) =>
      old.fase != fase ||
      old.esercizio.id != esercizio.id ||
      old.spessore != spessore ||
      old.fantasma != fantasma ||
      old.alone != alone;
}

/// Il corridore che ripete il movimento da solo, in loop: per le schede
/// della libreria e l'anteprima della seduta.
class CorridoreAnimato extends StatefulWidget {
  const CorridoreAnimato({
    super.key,
    required this.esercizio,
    this.spessore = 0.62,
    this.durata = const Duration(milliseconds: 2800),
    this.fantasma = true,
  });

  final Esercizio esercizio;
  final double spessore;
  final Duration durata;
  final bool fantasma;

  @override
  State<CorridoreAnimato> createState() => _CorridoreAnimatoState();
}

class _CorridoreAnimatoState extends State<CorridoreAnimato>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.durata);

  @override
  void initState() {
    super.initState();
    if (!widget.esercizio.statico) _c.repeat();
  }

  @override
  void didUpdateWidget(CorridoreAnimato old) {
    super.didUpdateWidget(old);
    if (old.durata != widget.durata) _c.duration = widget.durata;
    if (widget.esercizio.statico) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (BuildContext context, Widget? _) => CustomPaint(
          painter: CorridorePainter(
            esercizio: widget.esercizio,
            fase: faseRipetizione(_c.value),
            spessore: widget.spessore,
            fantasma: widget.fantasma,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}
