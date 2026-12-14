import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

const floralBranchLeft = 'assets/brand/landing/branch-left-v2.png';
const floralBranchRight = 'assets/brand/landing/branch-right-v2.png';
const floralRoseCluster = 'assets/brand/landing/rose-cluster-v2.png';

enum FloralBackdropVariant { flow, landing }

/// Shared blooming floral scene used by the public landing and by the family
/// setup flow.
///
/// [ambient] drives the continuous sway and drifting petals. [bloom] is a
/// one-shot progress (0 -> 1) that makes the branches grow in and the roses
/// bloom; callers can replay it whenever a new step or section is opened.
class FloralBackdrop extends StatelessWidget {
  const FloralBackdrop({
    super.key,
    required this.ambient,
    required this.bloom,
    required this.animations,
    required this.variant,
  });

  final Animation<double> ambient;
  final Animation<double> bloom;
  final bool animations;
  final FloralBackdropVariant variant;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            return RepaintBoundary(
              child: AnimatedBuilder(
                animation: Listenable.merge([ambient, bloom]),
                builder: (context, _) {
                  final t = ambient.value;
                  final wave = math.sin(t * math.pi * 2);
                  final waveB = math.sin((t + .32) * math.pi * 2);
                  final progress = bloom.value;

                  double reveal(
                    double start,
                    double end, [
                    Curve curve = Curves.easeOutCubic,
                  ]) {
                    if (!animations) return 1;
                    final local = ((progress - start) / (end - start)).clamp(
                      0.0,
                      1.0,
                    );
                    return curve.transform(local);
                  }

                  final leftReveal = reveal(0, .78);
                  final rightReveal = reveal(.12, .92);
                  final topBloom = reveal(.2, .88, Curves.easeOutBack);
                  final bottomBloom = reveal(.32, 1, Curves.easeOutBack);
                  final sprigReveal = reveal(.42, 1);

                  Widget branchImage(String asset) => Image.asset(
                        asset,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      );

                  Widget branch({
                    required String asset,
                    required double width,
                    required bool fromLeft,
                    required bool horizontal,
                    required double revealValue,
                    required double anchorAngle,
                    required double waveValue,
                    required double hideAngle,
                    required Alignment alignment,
                  }) {
                    final rotate = Transform.rotate(
                      angle: anchorAngle +
                          (fromLeft ? 1 : -1) * waveValue * .022 +
                          (fromLeft ? -1 : 1) * (1 - revealValue) * hideAngle,
                      alignment: alignment,
                      child: Transform.translate(
                        offset: horizontal
                            ? Offset(
                                (fromLeft ? -1 : 1) *
                                    (1 - revealValue) *
                                    width *
                                    .35,
                                0,
                              )
                            : Offset(0, (1 - revealValue) * 70),
                        child: Transform.scale(
                          scale: .8 + revealValue * .2,
                          alignment: alignment,
                          child: branchImage(asset),
                        ),
                      ),
                    );
                    return rotate;
                  }

                  Widget rose({
                    required double bloomValue,
                    required double angle,
                    required double waveValue,
                    required double hideAngle,
                  }) {
                    return Transform.rotate(
                      angle: angle +
                          waveValue * .07 +
                          (1 - bloomValue) * hideAngle,
                      alignment: Alignment.center,
                      child: Transform.scale(
                        scale: bloomValue * (.94 + wave * .05),
                        child: branchImage(floralRoseCluster),
                      ),
                    );
                  }

                  Widget sprig({
                    required double angle,
                    required double waveValue,
                    required double hideAngle,
                    required bool show,
                  }) {
                    if (!show) return const SizedBox.shrink();
                    return Transform.rotate(
                      angle: angle +
                          waveValue * .09 +
                          (1 - sprigReveal) * hideAngle,
                      child: Transform.scale(
                        scale: sprigReveal * (.9 + waveB * .06),
                        child: branchImage(floralRoseCluster),
                      ),
                    );
                  }

                  final petals = Positioned.fill(
                    child: CustomPaint(
                      painter: _PetalPainter(
                        t: animations ? t : .3,
                        color: palette.primary,
                        deepColor: palette.primaryDark,
                        scale: (width / 390).clamp(.85, 1.55),
                      ),
                    ),
                  );

                  if (variant == FloralBackdropVariant.flow) {
                    final wide = width >= 900;
                    final branchWidth = wide ? 360.0 : 236.0;
                    final contentStart =
                        width >= 760 ? (width - 680) / 2 : 20.0;
                    final edge = wide
                        ? math.max(
                            contentStart - branchWidth + 34,
                            -branchWidth * .25,
                          )
                        : -branchWidth * .46;
                    return Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        petals,
                        if (wide) ...[
                          Positioned(
                            left: edge,
                            top: 22,
                            width: branchWidth,
                            child: branch(
                              asset: floralBranchLeft,
                              width: branchWidth,
                              fromLeft: true,
                              horizontal: true,
                              revealValue: leftReveal,
                              anchorAngle: -.04,
                              waveValue: wave,
                              hideAngle: .16,
                              alignment: Alignment.bottomLeft,
                            ),
                          ),
                          Positioned(
                            right: edge,
                            bottom: 14,
                            width: branchWidth,
                            child: branch(
                              asset: floralBranchRight,
                              width: branchWidth,
                              fromLeft: false,
                              horizontal: true,
                              revealValue: rightReveal,
                              anchorAngle: .04,
                              waveValue: waveB,
                              hideAngle: .16,
                              alignment: Alignment.topRight,
                            ),
                          ),
                          Positioned(
                            right: 26,
                            top: 18,
                            width: 200,
                            child: rose(
                              bloomValue: topBloom,
                              angle: .06,
                              waveValue: waveB,
                              hideAngle: -.35,
                            ),
                          ),
                          Positioned(
                            left: 26,
                            bottom: 16,
                            width: 215,
                            child: rose(
                              bloomValue: bottomBloom,
                              angle: -.06,
                              waveValue: -wave,
                              hideAngle: .35,
                            ),
                          ),
                          Positioned(
                            left: edge + branchWidth * .6,
                            top: 270,
                            width: 92,
                            child: sprig(
                              angle: .18,
                              waveValue: wave,
                              hideAngle: .5,
                              show: true,
                            ),
                          ),
                          Positioned(
                            right: edge + branchWidth * .55,
                            bottom: 250,
                            width: 104,
                            child: sprig(
                              angle: -.16,
                              waveValue: -waveB,
                              hideAngle: -.4,
                              show: true,
                            ),
                          ),
                        ] else ...[
                          Positioned(
                            left: edge,
                            bottom: 2,
                            width: branchWidth,
                            child: branch(
                              asset: floralBranchLeft,
                              width: branchWidth,
                              fromLeft: true,
                              horizontal: false,
                              revealValue: leftReveal,
                              anchorAngle: .05,
                              waveValue: wave,
                              hideAngle: .16,
                              alignment: Alignment.bottomCenter,
                            ),
                          ),
                          Positioned(
                            right: edge,
                            bottom: 2,
                            width: branchWidth,
                            child: branch(
                              asset: floralBranchRight,
                              width: branchWidth,
                              fromLeft: false,
                              horizontal: false,
                              revealValue: rightReveal,
                              anchorAngle: -.05,
                              waveValue: waveB,
                              hideAngle: .16,
                              alignment: Alignment.bottomCenter,
                            ),
                          ),
                          Positioned(
                            left: -16,
                            top: 42,
                            width: 112,
                            child: rose(
                              bloomValue: topBloom,
                              angle: -.04,
                              waveValue: waveB,
                              hideAngle: -.35,
                            ),
                          ),
                          Positioned(
                            right: -14,
                            top: 42,
                            width: 112,
                            child: rose(
                              bloomValue: topBloom,
                              angle: -.04,
                              waveValue: waveB,
                              hideAngle: -.35,
                            ),
                          ),
                        ],
                      ],
                    );
                  }

                  final landingWide = width >= 1180;
                  if (landingWide) {
                    const maxContent = 1040.0;
                    final sideSpace = math.max((width - maxContent) / 2, 0.0);
                    final branchWidth = (sideSpace + 60).clamp(190.0, 340.0);
                    final branchLeft = sideSpace - branchWidth - 10;
                    final roseTopWidth = (sideSpace * .92).clamp(120.0, 200.0);
                    final roseTopRight = sideSpace - roseTopWidth - 10;
                    final roseBottomWidth = (sideSpace * .96).clamp(
                      130.0,
                      215.0,
                    );
                    final roseBottomLeft = sideSpace - roseBottomWidth - 10;
                    final sprigWidth = (sideSpace * .45).clamp(64.0, 104.0);
                    final sprigInset = sideSpace - sprigWidth - 26;
                    final showSprigs = sideSpace >= 160;
                    return Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        petals,
                        Positioned(
                          left: branchLeft,
                          top: 22,
                          width: branchWidth,
                          child: branch(
                            asset: floralBranchLeft,
                            width: branchWidth,
                            fromLeft: true,
                            horizontal: true,
                            revealValue: leftReveal,
                            anchorAngle: -.04,
                            waveValue: wave,
                            hideAngle: .16,
                            alignment: Alignment.bottomLeft,
                          ),
                        ),
                        Positioned(
                          right: branchLeft,
                          bottom: 14,
                          width: branchWidth,
                          child: branch(
                            asset: floralBranchRight,
                            width: branchWidth,
                            fromLeft: false,
                            horizontal: true,
                            revealValue: rightReveal,
                            anchorAngle: .04,
                            waveValue: waveB,
                            hideAngle: .16,
                            alignment: Alignment.topRight,
                          ),
                        ),
                        Positioned(
                          right: roseTopRight,
                          top: 20,
                          width: roseTopWidth,
                          child: rose(
                            bloomValue: topBloom,
                            angle: .06,
                            waveValue: waveB,
                            hideAngle: -.35,
                          ),
                        ),
                        Positioned(
                          left: roseBottomLeft,
                          bottom: 18,
                          width: roseBottomWidth,
                          child: rose(
                            bloomValue: bottomBloom,
                            angle: -.06,
                            waveValue: -wave,
                            hideAngle: .35,
                          ),
                        ),
                        if (showSprigs) ...[
                          Positioned(
                            left: sprigInset,
                            top: height * .48,
                            width: sprigWidth,
                            child: sprig(
                              angle: .18,
                              waveValue: wave,
                              hideAngle: .5,
                              show: true,
                            ),
                          ),
                          Positioned(
                            right: sprigInset,
                            bottom: height * .28,
                            width: sprigWidth,
                            child: sprig(
                              angle: -.16,
                              waveValue: -waveB,
                              hideAngle: -.4,
                              show: true,
                            ),
                          ),
                        ],
                      ],
                    );
                  }

                  // Compact landing: branches frame the lower corners like the
                  // family setup screen, keeping the header area clear.
                  final branchWidth = width >= 700 ? 280.0 : 236.0;
                  final edge = -branchWidth * .46;
                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      petals,
                      Positioned(
                        left: edge,
                        bottom: 2,
                        width: branchWidth,
                        child: branch(
                          asset: floralBranchLeft,
                          width: branchWidth,
                          fromLeft: true,
                          horizontal: false,
                          revealValue: leftReveal,
                          anchorAngle: .05,
                          waveValue: wave,
                          hideAngle: .16,
                          alignment: Alignment.bottomCenter,
                        ),
                      ),
                      Positioned(
                        right: edge,
                        bottom: 2,
                        width: branchWidth,
                        child: branch(
                          asset: floralBranchRight,
                          width: branchWidth,
                          fromLeft: false,
                          horizontal: false,
                          revealValue: rightReveal,
                          anchorAngle: -.05,
                          waveValue: waveB,
                          hideAngle: .16,
                          alignment: Alignment.bottomCenter,
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PetalPainter extends CustomPainter {
  const _PetalPainter({
    required this.t,
    required this.color,
    required this.deepColor,
    required this.scale,
  });

  final double t;
  final Color color;
  final Color deepColor;
  final double scale;

  static const _petals = <({
    double x,
    double start,
    double phase,
    double size,
    double sway,
    double spin,
  })>[
    (x: .08, start: .14, phase: .02, size: 8.0, sway: 22, spin: -.5),
    (x: .19, start: .63, phase: .27, size: 5.5, sway: 16, spin: .35),
    (x: .31, start: .38, phase: .61, size: 6.5, sway: 18, spin: -.25),
    (x: .46, start: .85, phase: .14, size: 5.0, sway: 14, spin: .4),
    (x: .57, start: .22, phase: .49, size: 7.0, sway: 20, spin: -.35),
    (x: .69, start: .71, phase: .82, size: 5.0, sway: 15, spin: .3),
    (x: .81, start: .47, phase: .33, size: 8.0, sway: 21, spin: -.45),
    (x: .92, start: .05, phase: .7, size: 6.0, sway: 17, spin: .25),
    (x: .13, start: .53, phase: .9, size: 5.0, sway: 16, spin: .5),
    (x: .74, start: .93, phase: .56, size: 5.5, sway: 18, spin: -.3),
    (x: .39, start: .29, phase: .18, size: 4.5, sway: 13, spin: .45),
    (x: .63, start: .58, phase: .44, size: 4.5, sway: 14, spin: -.55),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _petals.length; i++) {
      final petal = _petals[i];
      final progress = (t + petal.phase) % 1.0;
      final y = size.height * 1.09 - progress * size.height * 1.22;
      if (y < -size.height * .08) continue;
      final drift =
          math.sin((progress * 2 + petal.start) * math.pi * 2) * petal.sway;
      final x = size.width * petal.x + drift;
      final angle =
          petal.spin + math.sin((progress + petal.start) * math.pi * 2) * .55;
      final base = i.isEven ? color : deepColor;
      final paint = Paint()
        ..color = base.withValues(alpha: i.isEven ? .24 : .17);
      final s = petal.size * scale;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      final path = Path()
        ..moveTo(0, -s)
        ..quadraticBezierTo(s * .95, -s * .25, 0, s)
        ..quadraticBezierTo(-s * .95, -s * .25, 0, -s)
        ..close();
      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PetalPainter oldDelegate) {
    return oldDelegate.t != t ||
        oldDelegate.color != color ||
        oldDelegate.deepColor != deepColor ||
        oldDelegate.scale != scale;
  }
}
