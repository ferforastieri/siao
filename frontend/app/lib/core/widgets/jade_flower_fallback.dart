import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Reprodução Flutter simplificada do jardim noturno de flores azuis do
/// CodePen (usada em Android/desktop e nos testes; na web o original é
/// embutido em iframe).
class JadeNightFlowerFallback extends StatefulWidget {
  const JadeNightFlowerFallback({
    super.key,
    required this.width,
    required this.height,
    required this.animate,
  });

  final double width;
  final double height;
  final bool animate;

  @override
  State<JadeNightFlowerFallback> createState() =>
      _JadeNightFlowerFallbackState();
}

class _JadeNightFlowerFallbackState extends State<JadeNightFlowerFallback>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant JadeNightFlowerFallback oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final enabled = widget.animate &&
        !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (enabled == _running) return;
    _running = enabled;
    if (enabled) {
      _controller.repeat();
    } else {
      _controller.stop();
      _controller.value = .72;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: RepaintBoundary(
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final seconds = _running ? _controller.value * 8 : 6.0;
              return CustomPaint(
                painter: _NightGardenPainter(seconds),
                size: Size(widget.width, widget.height),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NightGardenPainter extends CustomPainter {
  _NightGardenPainter(this.seconds);

  final double seconds;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final vmin = math.min(w, h) / 100;

    // Fundo noturno com brilho azulado vindo de baixo.
    final night = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF010507), Color(0xFF021317), Color(0xFF02090A)],
        stops: [0, .55, 1],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, night);

    final glow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, .85),
        radius: .95,
        colors: [
          const Color(0xFF2BC4D1).withValues(alpha: .26),
          const Color(0xFF0A464D).withValues(alpha: .12),
          Colors.transparent,
        ],
        stops: const [0, .45, 1],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, glow);

    // Estrelas determinísticas com leve cintilação.
    final rnd = math.Random(7);
    final twinkle = math.sin(seconds * 1.7) * .5 + .5;
    for (var i = 0; i < 90; i++) {
      final x = rnd.nextDouble() * w;
      final y = rnd.nextDouble() * h * .72;
      final r = (rnd.nextDouble() * .8 + .25) * vmin * .18;
      final phase = rnd.nextDouble() * 6.28;
      final alpha =
          .16 + .28 * (math.sin(seconds * 1.3 + phase) * .5 + .5) * twinkle;
      final star = Paint()
        ..color = Color.lerp(
          const Color(0xFFB8F4FF),
          const Color(0xFFFFFFFF),
          rnd.nextDouble(),
        )!
            .withValues(alpha: alpha);
      canvas.drawCircle(Offset(x, y), r, star);
    }

    final base = Offset(w / 2, h - 10 * vmin);
    final scale = vmin * 90;

    // Grama e folhas longas ao fundo.
    final grassGrow = _easeOut((seconds - 1.8) / 1.4);
    if (grassGrow > 0) {
      _paintGrass(canvas, base, scale, grassGrow, seconds);
    }

    // Três flores, com crescimento e floração escalonados.
    _paintFlower(
      canvas,
      base + Offset(-2 * scale, 0),
      scale * .78,
      grow: _easeOut((seconds - 2.8) / 1.8),
      bloom: _easeOut((seconds - 3.6) / 1.8),
      sway: math.sin(seconds * 1.3) * .055 - .08,
      headDelay: 0,
    );
    _paintFlower(
      canvas,
      base + Offset(2 * scale, 0),
      scale * .72,
      grow: _easeOut((seconds - 2.4) / 1.8),
      bloom: _easeOut((seconds - 3.3) / 1.8),
      sway: math.sin(seconds * 1.25 + .7) * .05 + .12,
      headDelay: .5,
    );
    _paintFlower(
      canvas,
      base + Offset(0, 0),
      scale,
      grow: _easeOut((seconds - 1.7) / 2.2),
      bloom: _easeOut((seconds - 2.6) / 2),
      sway: math.sin(seconds * 1.45) * .045,
      headDelay: 0,
    );

    // Poeira luminosa subindo das flores.
    _paintLights(canvas, base, scale, seconds);
  }

  double _easeOut(double t) {
    final v = t.clamp(0.0, 1.0);
    return 1 - math.pow(1 - v, 3).toDouble();
  }

  void _paintGrass(
      Canvas canvas, Offset base, double scale, double grow, double t) {
    final stem = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [Color(0xFF0B4F56), Color(0xFF35BCCA)],
      ).createShader(Rect.fromCircle(center: base, radius: scale * .9))
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.4, scale * .014)
      ..strokeCap = StrokeCap.round;
    final leaf = Paint()..color = const Color(0xFF1FA6B2);

    for (final side in [-1.0, 1.0]) {
      final angle = side * (.72 + math.sin(t * 1.2 + side) * .03);
      final length = scale * .62 * grow;
      final top =
          base + Offset(math.sin(angle) * length, -math.cos(angle) * length);
      final mid = base +
          Offset(
              math.sin(angle) * length * .55, -math.cos(angle) * length * .55);
      final path = Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(mid.dx, mid.dy + length * .08, top.dx, top.dy);
      canvas.drawPath(path, stem);
      for (var i = 1; i <= 5; i++) {
        final f = i / 5.5;
        final p = Offset(
          base.dx + (top.dx - base.dx) * f,
          base.dy + (top.dy - base.dy) * f,
        );
        final leafLen = scale * (.075 + (5 - i) * .008) * grow;
        _drawLeaf(
          canvas,
          p,
          side > 0 ? -0.9 : 0.9,
          leafLen,
          leaf,
          teardrop: true,
        );
      }
    }
  }

  void _paintFlower(
    Canvas canvas,
    Offset base,
    double s, {
    required double grow,
    required double bloom,
    required double sway,
    required double headDelay,
  }) {
    if (grow <= 0) return;
    final stemH = s * .70 * grow;
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.rotate(sway);
    canvas.translate(-base.dx, -base.dy);

    final stemPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [Color(0xFF0B4D53), Color(0xFF2CAAB8), Color(0xFF6BE6EE)],
      ).createShader(
        Rect.fromLTWH(base.dx, base.dy - stemH, s * .05, stemH),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.0, s * .024)
      ..strokeCap = StrokeCap.round;
    final stemTop = Offset(base.dx, base.dy - stemH);
    canvas.drawLine(base, stemTop, stemPaint);

    final leafPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [Color(0xFF167C85), Color(0xFF55DCE6)],
      ).createShader(Rect.fromCircle(center: stemTop, radius: s * .4));
    final leafGrow = _easeOut((grow - .18) / .82);
    if (leafGrow > 0) {
      for (var i = 0; i < 5; i++) {
        final f = .18 + i * .14;
        final p = Offset(base.dx, base.dy - stemH * f);
        final side = i.isEven ? 1 : -1;
        _drawLeaf(
          canvas,
          p,
          side * (.72 - i * .04),
          s * (.135 - i * .012) * leafGrow,
          leafPaint,
        );
      }
    }

    if (bloom > 0) {
      final head = Offset(stemTop.dx, stemTop.dy);
      final glow = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF6BF0FF).withValues(alpha: .35 * bloom),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: head, radius: s * .24));
      canvas.drawCircle(head, s * .24, glow);

      for (var i = 0; i < 4; i++) {
        final angle = (-.78 + i * .52) * (1 + (headDelay * .02));
        _drawLeaf(
          canvas,
          head + Offset(math.sin(angle) * s * .03, s * .015),
          angle,
          s * .145 * bloom,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [Color(0xFF50BDB2), Color(0xFFB5FFF2)],
            ).createShader(Rect.fromCircle(center: head, radius: s * .35)),
          width: .5,
        );
      }
      // Círculo branco/amarelo do miolo.
      final center = Paint()..color = const Color(0xFFFFFBEA);
      canvas.drawOval(
        Rect.fromCenter(
          center: head + Offset(0, s * .035),
          width: s * .11 * bloom,
          height: s * .045 * bloom,
        ),
        center,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: head + Offset(0, s * .038),
          width: s * .07 * bloom,
          height: s * .022 * bloom,
        ),
        Paint()..color = const Color(0xFFFFD51A),
      );
    }
    canvas.restore();
  }

  void _drawLeaf(
    Canvas canvas,
    Offset origin,
    double angle,
    double length,
    Paint paint, {
    double width = .38,
    bool teardrop = false,
  }) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.rotate(angle);
    final path = Path();
    if (teardrop) {
      final p = Paint()
        ..color = paint.color
        ..style = PaintingStyle.fill;
      path
        ..moveTo(0, 0)
        ..quadraticBezierTo(length * .6, -length * .55, length * .2, -length)
        ..quadraticBezierTo(-length * .25, -length * .35, 0, 0);
      canvas.drawPath(path, p);
    } else {
      final w = length * width;
      path
        ..moveTo(0, 0)
        ..cubicTo(length * .35, -w, length * .9, -w * .9, length, 0)
        ..cubicTo(length * .75, w * .85, length * .25, w, 0, 0)
        ..close();
      canvas.drawPath(path, paint..style = PaintingStyle.fill);
    }
    canvas.restore();
  }

  void _paintLights(Canvas canvas, Offset base, double scale, double t) {
    final colors = const [
      Color(0xFFFFFB00),
      Color(0xFF23F0FF),
    ];
    for (var i = 0; i < 8; i++) {
      final period = 4.0;
      final phase = (t + i * .47) % period;
      final f = phase / period;
      final alpha = math.sin(f * math.pi).clamp(0.0, 1.0);
      if (alpha <= 0) continue;
      final dx = ((i % 4) - 1.5) * scale * .035 +
          math.sin((f * 2 + i) * math.pi) * scale * .025;
      final y = base.dy - scale * (.70 + f * .40);
      final paint = Paint()
        ..color = colors[i.isOdd ? 1 : 0].withValues(alpha: alpha * .95);
      canvas.drawCircle(
          Offset(base.dx + dx, y), math.max(1.2, scale * .018), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _NightGardenPainter oldDelegate) =>
      oldDelegate.seconds != seconds;
}
