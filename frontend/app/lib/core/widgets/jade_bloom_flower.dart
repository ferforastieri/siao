import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Reprodução fiel em Flutter da flor `.bloom-art` do repositório Jade.
///
/// Mantém a mesma composição, medidas, cores, gradientes, sombras, posições e
/// animações do HTML/CSS original (`src/main.js` / `src/styles.css`).
class JadeBloomFlower extends StatefulWidget {
  const JadeBloomFlower({
    super.key,
    this.width = 250,
    this.height = 212,
    this.animate = true,
  });

  final double width;
  final double height;
  final bool animate;

  @override
  State<JadeBloomFlower> createState() => JadeBloomFlowerState();
}

class JadeBloomFlowerState extends State<JadeBloomFlower>
    with TickerProviderStateMixin {
  late final Ticker _ticker;
  late final AnimationController _bloomController;
  final ValueNotifier<double> _elapsed = ValueNotifier<double>(0);
  bool _animationsEnabled = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      _elapsed.value = elapsed.inMicroseconds / 1000000;
    });
    _bloomController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    _animationsEnabled = widget.animate;
    if (_animationsEnabled) _ticker.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimations();
  }

  @override
  void didUpdateWidget(covariant JadeBloomFlower oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) _syncAnimations();
  }

  void _syncAnimations() {
    final enabled = widget.animate &&
        !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (enabled == _animationsEnabled) return;
    _animationsEnabled = enabled;
    if (enabled) {
      if (!_ticker.isActive) _ticker.start();
    } else {
      _ticker.stop();
      _elapsed.value = 0;
    }
  }

  /// Dispara o "pop" do miolo, como a classe `.is-blooming` no CSS original.
  void bloom() {
    _bloomController.forward(from: 0);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _bloomController.dispose();
    _elapsed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = widget.width;
    final height = widget.height;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox(
          width: width,
          height: height,
          child: ClipRect(
            child: AnimatedBuilder(
              animation: Listenable.merge([_elapsed, _bloomController]),
              builder: (context, _) {
                final elapsed = _elapsed.value;
                final active = _animationsEnabled;

                final stemSway = active
                    ? _cssKeyframes(
                        elapsed,
                        duration: 4.8,
                        delay: 1.0,
                        beforeStart: 2.0,
                        times: const [0, .5, 1],
                        values: const [2.0, -2.5, 2.0],
                      )
                    : 2.0;
                final headSway = active
                    ? _cssKeyframes(
                        elapsed,
                        duration: 5.2,
                        delay: .9,
                        beforeStart: 0.0,
                        times: const [0, .5, 1],
                        values: const [-2.5, 2.5, -2.5],
                      )
                    : 0.0;

                final centerScale = _keyframeAt(
                  _bloomController.value,
                  const [0, .45, 1],
                  const [1.0, 1.42, 1.0],
                  curve: Curves.easeOut,
                );

                const defaultPetalGradient = [
                  Color(0xFFF5D7C9),
                  Color(0xFFE7AAA6),
                  Color(0xFFD58B91),
                ];
                const firstPetalStops = [0.0, .72, 1.0];

                Widget petal({
                  required double top,
                  required double left,
                  required double rotation,
                  required double delay,
                  required List<Color> colors,
                  required List<double> stops,
                }) {
                  final phase =
                      active ? _triProgress(elapsed, 4.8, delay) : null;
                  final saturation =
                      phase == null ? 1.0 : ui.lerpDouble(.92, 1.08, phase)!;
                  final opacity =
                      phase == null ? 1.0 : ui.lerpDouble(.96, 1.0, phase)!;
                  return Positioned(
                    top: top,
                    left: left,
                    width: 34,
                    height: 54,
                    child: Transform.rotate(
                      angle: _degToRad(rotation),
                      child: Opacity(
                        opacity: opacity,
                        child: ColorFiltered(
                          colorFilter: ColorFilter.matrix(
                            _saturationMatrix(saturation),
                          ),
                          child: CustomPaint(
                            size: const Size(34, 54),
                            painter: _PetalPainter(
                              colors: colors,
                              stops: stops,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }

                Widget spark({
                  required String glyph,
                  required double top,
                  required double? right,
                  required double? left,
                  required Color color,
                  required double fontSize,
                  required double delay,
                }) {
                  final progress =
                      active ? _triProgress(elapsed, 2.8, delay) : null;
                  final opacity = progress == null
                      ? 1.0
                      : ui.lerpDouble(.42, 1.0, progress)!;
                  final translateY =
                      progress == null ? 0.0 : ui.lerpDouble(2, -5, progress)!;
                  final scale = progress == null
                      ? 1.0
                      : ui.lerpDouble(.85, 1.1, progress)!;
                  return Positioned(
                    top: top,
                    right: right,
                    left: left,
                    child: Transform.translate(
                      offset: Offset(0, translateY),
                      child: Transform.scale(
                        scale: scale,
                        child: Opacity(
                          opacity: opacity,
                          child: Text(
                            glyph,
                            style: TextStyle(
                              color: color,
                              fontSize: fontSize,
                              height: 1,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Positioned.fill(
                      child: CustomPaint(painter: _BloomBackgroundPainter()),
                    ),
                    Positioned(
                      top: 17,
                      left: width / 2 - 83,
                      width: 166,
                      height: 166,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Color.fromRGBO(143, 119, 106, .14),
                            width: 1,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: width * .25,
                      right: width * .25,
                      bottom: 15,
                      height: 7,
                      child: ClipOval(
                        child: ColoredBox(
                          color: Color.fromRGBO(126, 139, 112, .13),
                        ),
                      ),
                    ),
                    Positioned(
                      left: width / 2 - 3.5,
                      bottom: 22,
                      width: 7,
                      height: 99,
                      child: Transform.rotate(
                        angle: _degToRad(stemSway),
                        alignment: Alignment.bottomCenter,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            const Positioned.fill(
                              child: CustomPaint(painter: _StemPainter()),
                            ),
                            Positioned(
                              top: 42,
                              left: -32,
                              width: 37,
                              height: 20,
                              child: Transform.rotate(
                                angle: _degToRad(18),
                                child: CustomPaint(
                                  size: const Size(37, 20),
                                  painter: _LeafPainter(),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 61,
                              left: 2,
                              width: 37,
                              height: 20,
                              child: Transform.scale(
                                scaleX: -1,
                                alignment: Alignment.center,
                                child: Transform.rotate(
                                  angle: _degToRad(7),
                                  child: CustomPaint(
                                    size: const Size(37, 20),
                                    painter: _LeafPainter(),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 44,
                      left: width / 2 - 61,
                      width: 122,
                      height: 122,
                      child: Transform.rotate(
                        angle: _degToRad(headSway),
                        alignment: const Alignment(0, .5),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            petal(
                              top: 2,
                              left: 44,
                              rotation: 0,
                              delay: -.2,
                              colors: defaultPetalGradient,
                              stops: firstPetalStops,
                            ),
                            petal(
                              top: 12,
                              left: 66,
                              rotation: 45,
                              delay: -.8,
                              colors: const [
                                Color(0xFFF3D4C5),
                                Color(0xFFDFA0A1),
                                Color(0xFFDFA0A1),
                              ],
                              stops: const [0, .78, 1],
                            ),
                            petal(
                              top: 35,
                              left: 76,
                              rotation: 90,
                              delay: -1.4,
                              colors: const [
                                Color(0xFFEFD8D0),
                                Color(0xFFD98F98),
                                Color(0xFFD98F98),
                              ],
                              stops: const [0, .78, 1],
                            ),
                            petal(
                              top: 58,
                              left: 66,
                              rotation: 135,
                              delay: -2.0,
                              colors: const [
                                Color(0xFFF6DBCC),
                                Color(0xFFE4A1A0),
                                Color(0xFFE4A1A0),
                              ],
                              stops: const [0, .78, 1],
                            ),
                            petal(
                              top: 68,
                              left: 44,
                              rotation: 180,
                              delay: -2.6,
                              colors: defaultPetalGradient,
                              stops: firstPetalStops,
                            ),
                            petal(
                              top: 58,
                              left: 22,
                              rotation: 225,
                              delay: -3.2,
                              colors: const [
                                Color(0xFFF3D4C5),
                                Color(0xFFDFA0A1),
                                Color(0xFFDFA0A1),
                              ],
                              stops: const [0, .78, 1],
                            ),
                            petal(
                              top: 35,
                              left: 12,
                              rotation: 270,
                              delay: -3.8,
                              colors: const [
                                Color(0xFFEFD8D0),
                                Color(0xFFD98F98),
                                Color(0xFFD98F98),
                              ],
                              stops: const [0, .78, 1],
                            ),
                            petal(
                              top: 12,
                              left: 22,
                              rotation: 315,
                              delay: -4.4,
                              colors: const [
                                Color(0xFFF6DBCC),
                                Color(0xFFE4A1A0),
                                Color(0xFFE4A1A0),
                              ],
                              stops: const [0, .78, 1],
                            ),
                            Positioned(
                              top: 61 - 12.5,
                              left: 61 - 12.5,
                              width: 25,
                              height: 25,
                              child: Transform.scale(
                                scale: centerScale,
                                child: Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Color.fromRGBO(125, 93, 59, .2),
                                        offset: const Offset(0, 3),
                                        blurRadius: 10,
                                      ),
                                    ],
                                  ),
                                  child: const CustomPaint(
                                    size: Size(25, 25),
                                    painter: _CenterPainter(),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    spark(
                      glyph: '✦',
                      top: 25,
                      right: 34,
                      left: null,
                      color: const Color(0xFFBB9367),
                      fontSize: 16,
                      delay: 0,
                    ),
                    spark(
                      glyph: '✧',
                      top: 91,
                      right: null,
                      left: 21,
                      color: const Color(0xFFAA7777),
                      fontSize: 14,
                      delay: .8,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

double _degToRad(double degrees) => degrees * math.pi / 180;

double _cssKeyframes(
  double elapsed, {
  required double duration,
  required double delay,
  required double beforeStart,
  required List<double> times,
  required List<double> values,
}) {
  final local = elapsed - delay;
  if (local < 0) return beforeStart;
  final progress = (local % duration) / duration;
  return _keyframeAt(progress, times, values);
}

double _keyframeAt(
  double progress,
  List<double> times,
  List<double> values, {
  Curve curve = Curves.easeInOut,
}) {
  final clamped = progress.clamp(0.0, 1.0);
  for (var index = 0; index < times.length - 1; index++) {
    if (clamped <= times[index + 1]) {
      final span = times[index + 1] - times[index];
      final local = span == 0 ? 1.0 : (clamped - times[index]) / span;
      final eased = curve.transform(local.clamp(0.0, 1.0));
      return ui.lerpDouble(values[index], values[index + 1], eased)!;
    }
  }
  return values.last;
}

double? _triProgress(double elapsed, double duration, double delay) {
  final local = elapsed - delay;
  if (local < 0) return null;
  final progress = (local % duration) / duration;
  return _keyframeAt(progress, const [0, .5, 1], const [0.0, 1.0, 0.0]);
}

List<double> _saturationMatrix(double saturation) {
  const lumR = 0.213;
  const lumG = 0.715;
  const lumB = 0.072;
  final inv = 1 - saturation;
  final r = inv * lumR;
  final g = inv * lumG;
  final b = inv * lumB;
  return [
    r + saturation,
    g,
    b,
    0,
    0,
    r,
    g + saturation,
    b,
    0,
    0,
    r,
    g,
    b + saturation,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];
}

ui.Shader _cssLinearGradient(
  Size size,
  double angleDegrees,
  List<Color> colors,
  List<double> stops,
) {
  final radians = _degToRad(angleDegrees);
  final direction = Offset(math.sin(radians), -math.cos(radians));
  final length =
      size.width * direction.dx.abs() + size.height * direction.dy.abs();
  final center = Offset(size.width / 2, size.height / 2);
  final start = center - direction * (length / 2);
  final end = center + direction * (length / 2);
  return ui.Gradient.linear(start, end, colors, stops);
}

class _BloomBackgroundPainter extends CustomPainter {
  const _BloomBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _paintEllipticalRadialGradient(
      canvas,
      size,
      centerFraction: const Offset(.5, .7),
      colors: [
        Color.fromRGBO(230, 211, 193, .65),
        Color.fromRGBO(230, 211, 193, 0),
      ],
      stops: const [0, .53],
    );
    _paintEllipticalRadialGradient(
      canvas,
      size,
      centerFraction: const Offset(.5, 1),
      colors: [
        Color.fromRGBO(136, 158, 129, .1),
        Color.fromRGBO(136, 158, 129, 0),
      ],
      stops: const [0, .46],
    );
    canvas.restore();
  }

  void _paintEllipticalRadialGradient(
    Canvas canvas,
    Size size, {
    required Offset centerFraction,
    required List<Color> colors,
    required List<double> stops,
  }) {
    final cx = size.width * centerFraction.dx;
    final cy = size.height * centerFraction.dy;
    var k = 0.0;
    for (final corner in const [
      Offset(0, 0),
      Offset(1, 0),
      Offset(0, 1),
      Offset(1, 1),
    ]) {
      final dx = corner.dx - centerFraction.dx;
      final dy = corner.dy - centerFraction.dy;
      k = math.max(k, math.sqrt(dx * dx + dy * dy));
    }
    final rx = k * size.width;
    final ry = k * size.height;
    if (rx <= 0) return;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(1, ry / rx);
    final paint = Paint()
      ..shader = ui.Gradient.radial(
        Offset.zero,
        rx,
        colors,
        stops,
      );
    canvas.drawCircle(Offset.zero, rx, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BloomBackgroundPainter oldDelegate) => false;
}

class _PetalPainter extends CustomPainter {
  const _PetalPainter({required this.colors, required this.stops});

  final List<Color> colors;
  final List<double> stops;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: Radius.elliptical(size.width * .52, size.height * .52),
      topRight: Radius.elliptical(size.width * .52, size.height * .52),
      bottomRight: Radius.elliptical(size.width * .45, size.height * .45),
      bottomLeft: Radius.elliptical(size.width * .45, size.height * .45),
    );
    final path = Path()..addRRect(rrect);
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = _cssLinearGradient(size, 150, colors, stops),
    );
    // Aproxima o box-shadow inset branco do CSS original.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size.height * .55),
          [
            Color.fromRGBO(255, 255, 255, .28),
            Color.fromRGBO(255, 255, 255, 0),
          ],
          const [0, 1],
        ),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Color.fromRGBO(174, 111, 117, .14),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PetalPainter oldDelegate) {
    return oldDelegate.colors != colors || oldDelegate.stops != stops;
  }
}

class _LeafPainter extends CustomPainter {
  const _LeafPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: Radius.elliptical(size.width, size.height),
      bottomRight: Radius.elliptical(size.width, size.height),
    );
    final path = Path()..addRRect(rrect);
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = _cssLinearGradient(
          size,
          135,
          const [Color(0xFF9EB18C), Color(0xFF6F8B73)],
          const [0, 1],
        ),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Color.fromRGBO(76, 108, 79, .16),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LeafPainter oldDelegate) => false;
}

class _StemPainter extends CustomPainter {
  const _StemPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(3.5),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width, 0),
          const [Color(0xFF67836C), Color(0xFF91A27D), Color(0xFF728C70)],
          const [0, .55, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(covariant _StemPainter oldDelegate) => false;
}

class _CenterPainter extends CustomPainter {
  const _CenterPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final gradientCenter = Offset(size.width * .35, size.height * .30);
    final dx = math.max(gradientCenter.dx, size.width - gradientCenter.dx);
    final dy = math.max(gradientCenter.dy, size.height - gradientCenter.dy);
    final radius = math.sqrt(dx * dx + dy * dy);
    canvas.drawCircle(
      center,
      size.shortestSide / 2,
      Paint()
        ..shader = ui.Gradient.radial(
          gradientCenter,
          radius,
          const [Color(0xFFF7DFA5), Color(0xFFD4A86A)],
          const [0, .72],
        ),
    );
    canvas.drawCircle(
      center,
      size.shortestSide / 2 - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Color.fromRGBO(255, 249, 224, .8),
    );
  }

  @override
  bool shouldRepaint(covariant _CenterPainter oldDelegate) => false;
}
