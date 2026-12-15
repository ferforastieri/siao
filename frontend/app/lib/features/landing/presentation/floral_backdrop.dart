import 'dart:math' as math;

import 'package:flutter/material.dart';

const floralBranchLeft = 'assets/brand/landing/branch-left-v2.png';
const floralBranchRight = 'assets/brand/landing/branch-right-v2.png';

enum FloralBackdropVariant { flow, landing }

/// Shared floral scene used by the public landing and by the family setup
/// flow. Only the branches are rendered: they sway with [ambient] and grow in
/// with the one-shot [bloom] progress. No flowers or petals are drawn.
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
    return IgnorePointer(
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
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
                    return Transform.rotate(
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
                  }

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
                    return Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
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
