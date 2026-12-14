import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';

const landingMaxWidth = 1040.0;

class LandingKicker extends StatelessWidget {
  const LandingKicker(this.label, {super.key, this.light = false});

  final String label;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final color = light ? Colors.white : palette.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Image.asset(
            'assets/brand/landing/rose-cluster.png',
            width: 30,
            height: 21,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label.toUpperCase(),
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.15,
              height: 1.2,
            ),
          ),
        ),
      ],
    );
  }
}

class LandingSectionHeading extends StatelessWidget {
  const LandingSectionHeading({
    super.key,
    required this.kicker,
    required this.title,
    this.lede,
    this.align = CrossAxisAlignment.start,
    this.titleSize,
    this.maxWidth = 760,
  });

  final String kicker;
  final String title;
  final String? lede;
  final CrossAxisAlignment align;
  final double? titleSize;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    final centered = align == CrossAxisAlignment.center;
    final size = titleSize ?? _titleSize(context);
    return Column(
      crossAxisAlignment: align,
      children: [
        LandingKicker(kicker),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Semantics(
            header: true,
            child: Text(
              title,
              textAlign: centered ? TextAlign.center : TextAlign.left,
              style: text.display.copyWith(
                color: palette.foreground,
                fontSize: size,
                height: 1.12,
                fontWeight: FontWeight.w700,
                letterSpacing: -.7,
              ),
            ),
          ),
        ),
        if (lede != null) ...[
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Text(
              lede!,
              textAlign: centered ? TextAlign.center : TextAlign.left,
              style: TextStyle(
                color: palette.muted,
                fontSize: 16,
                height: 1.55,
              ),
            ),
          ),
        ],
      ],
    );
  }

  double _titleSize(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= 1000) return 38;
    if (width >= 700) return 32;
    return 27;
  }
}

class LandingRoseDivider extends StatelessWidget {
  const LandingRoseDivider({super.key, this.width = 92});

  final double width;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: Row(
          children: [
            Expanded(
              child: Divider(
                color: palette.border.withValues(alpha: .55),
                height: 1,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: ExcludeSemantics(
                child: Image.asset(
                  'assets/brand/landing/rose-cluster.png',
                  width: width,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
            Expanded(
              child: Divider(
                color: palette.border.withValues(alpha: .55),
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Real crops of the logo vines, tiled down the whole page.
///
/// The images are decorative and never intercept pointers. On smaller screens
/// the side columns are hidden; the sections keep the same roses in their
/// dividers and cards.
class LandingVineBackdrop extends StatelessWidget {
  const LandingVineBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final sideSpace = (width - landingMaxWidth) / 2;
    final vineWidth = sideSpace >= 240
        ? 300.0
        : sideSpace >= 170
            ? 220.0
            : 170.0;
    if (sideSpace < 92) return const SizedBox.shrink();
    final offset = math.max(sideSpace - vineWidth - 12, -vineWidth * .55);
    final step = vineWidth * 1.43;
    final opacity = sideSpace >= 240 ? .52 : .34;

    return LayoutBuilder(
      builder: (context, constraints) {
        final count = (constraints.maxHeight / step).ceil() + 1;
        return IgnorePointer(
          child: ExcludeSemantics(
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (var i = 0; i < count; i++) ...[
                  Positioned(
                    top: i * step - 46,
                    left: offset,
                    width: vineWidth,
                    child: Opacity(
                      opacity: opacity,
                      child: Transform.flip(
                        flipY: i.isOdd,
                        child: Image.asset(
                          'assets/brand/landing/branch-left.png',
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: i * step - 46 + step * .52,
                    right: offset,
                    width: vineWidth,
                    child: Opacity(
                      opacity: opacity,
                      child: Transform.flip(
                        flipY: i.isOdd,
                        child: Image.asset(
                          'assets/brand/landing/branch-right.png',
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class LandingPageWidth extends StatelessWidget {
  const LandingPageWidth({
    super.key,
    required this.child,
    this.horizontal = 24,
  });

  final Widget child;
  final double horizontal;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: landingMaxWidth),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontal),
          child: child,
        ),
      ),
    );
  }
}

class LandingIconBubble extends StatelessWidget {
  const LandingIconBubble({
    super.key,
    required this.icon,
    this.size = 46,
    this.iconSize = 22,
  });

  final IconData icon;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: .11),
        borderRadius: BorderRadius.circular(size * .28),
        border: Border.all(color: palette.primary.withValues(alpha: .16)),
      ),
      child: Icon(icon, color: palette.primary, size: iconSize),
    );
  }
}

Future<void> openExternal(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
