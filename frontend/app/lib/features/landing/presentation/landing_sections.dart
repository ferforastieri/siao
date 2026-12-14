import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../landing_content.dart';
import 'landing_widgets.dart';

class LandingHero extends StatelessWidget {
  const LandingHero({
    super.key,
    required this.loggedIn,
    required this.onCreate,
    required this.onOpen,
  });

  final bool loggedIn;
  final VoidCallback onCreate;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return LandingPageWidth(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 860;
          final copy = _HeroCopy(
            loggedIn: loggedIn,
            wide: wide,
            onCreate: onCreate,
            onOpen: onOpen,
          );
          if (!wide) {
            return Column(
              children: [
                copy,
                const SizedBox(height: 28),
                const _PhonePreview(compact: true),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(flex: 6, child: copy),
              const SizedBox(width: 36),
              const Expanded(flex: 5, child: _PhonePreview()),
            ],
          );
        },
      ),
    );
  }
}

class _HeroCopy extends StatelessWidget {
  const _HeroCopy({
    required this.loggedIn,
    required this.wide,
    required this.onCreate,
    required this.onOpen,
  });

  final bool loggedIn;
  final bool wide;
  final VoidCallback onCreate;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return Column(
      crossAxisAlignment:
          wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        const LandingKicker(heroKicker),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Semantics(
            header: true,
            child: Text(
              heroTitle,
              textAlign: wide ? TextAlign.left : TextAlign.center,
              style: text.display.copyWith(
                color: palette.foreground,
                fontSize: wide ? 52 : 35,
                height: 1.05,
                fontWeight: FontWeight.w700,
                letterSpacing: -1.2,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Text(
            heroLede,
            textAlign: wide ? TextAlign.left : TextAlign.center,
            style: TextStyle(
              color: palette.muted,
              fontSize: wide ? 16.5 : 15.5,
              height: 1.55,
            ),
          ),
        ),
        const SizedBox(height: 24),
        FamilyFilledButton.icon(
          onPressed: loggedIn ? onOpen : onCreate,
          icon: Icon(
            loggedIn
                ? FamilyIcons.homeOutlined
                : FamilyIcons.personAddAlt1Outlined,
            size: 19,
          ),
          label: Text(loggedIn ? 'Abrir o Sião' : heroPrimaryCta),
        ),
      ],
    );
  }
}

class _PhonePreview extends StatelessWidget {
  const _PhonePreview({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final width = compact ? 226.0 : 270.0;
    final imageWidth = width * 860 / 780;
    final imageHeight = imageWidth * 1749 / 860;
    return Center(
      child: SizedBox(
        width: imageWidth + 24,
        height: imageHeight + 16,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Positioned(
              left: 0,
              bottom: 10,
              width: width * .5,
              child: ExcludeSemantics(
                child: Image.asset(
                  'assets/brand/landing/rose-cluster-v2.png',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
            Positioned(
              right: 0,
              top: 12,
              width: width * .5,
              child: ExcludeSemantics(
                child: Image.asset(
                  'assets/brand/landing/branch-right-v2.png',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
            Semantics(
              image: true,
              label: 'Tela inicial do app Sião no celular',
              child: Image.asset(
                'assets/brand/landing/mobile-home.webp',
                width: imageWidth,
                height: imageHeight,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LandingExplanation extends StatelessWidget {
  const LandingExplanation({super.key});

  static const _valueIcons = [
    FamilyIcons.favoriteOutline,
    FamilyIcons.menuBookOutlined,
    FamilyIcons.homeWorkOutlined,
    FamilyIcons.peopleOutline,
  ];

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return LandingPageWidth(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LandingSectionHeading(
            kicker: explanationKicker,
            title: explanationTitle,
            lede: explanationLede,
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 900
                  ? 4
                  : constraints.maxWidth >= 600
                      ? 2
                      : 1;
              const gap = 12.0;
              final itemWidth =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (var i = 0; i < landingValues.length; i++)
                    SizedBox(
                      width: itemWidth,
                      child: _ValueCard(
                        value: landingValues[i],
                        icon: _valueIcons[i],
                        palette: palette,
                        text: text,
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          FamilyCard(
            color: palette.primary.withValues(alpha: .07),
            borderColor: palette.primary.withValues(alpha: .2),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const LandingIconBubble(
                      icon: FamilyIcons.shieldOutlined,
                      size: 36,
                      iconSize: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        privacyTitle,
                        style: text.display.copyWith(
                          color: palette.foreground,
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  privacyBody,
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 10),
                for (final point in privacyPoints)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(
                            FamilyIcons.checkCircle,
                            color: palette.primary,
                            size: 15,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            point,
                            style: TextStyle(
                              color: palette.foreground,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              inclusiveNote,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.muted,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ValueCard extends StatelessWidget {
  const _ValueCard({
    required this.value,
    required this.icon,
    required this.palette,
    required this.text,
  });

  final LandingValue value;
  final IconData icon;
  final AppPalette palette;
  final AppTextThemes text;

  @override
  Widget build(BuildContext context) {
    return FamilyCard(
      padding: const EdgeInsets.all(15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LandingIconBubble(icon: icon, size: 38, iconSize: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value.title,
                  style: text.display.copyWith(
                    color: palette.foreground,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  value.body,
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LandingFaqSection extends StatelessWidget {
  const LandingFaqSection({super.key});

  @override
  Widget build(BuildContext context) {
    return LandingPageWidth(
      child: Column(
        children: [
          const LandingSectionHeading(
            kicker: faqKicker,
            title: faqTitle,
            lede: faqLede,
            align: CrossAxisAlignment.center,
          ),
          const SizedBox(height: 28),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoColumns = constraints.maxWidth >= 820;
              final itemWidth = twoColumns
                  ? (constraints.maxWidth - 14) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (final faq in landingFaq)
                    SizedBox(
                      width: itemWidth,
                      child: _FaqCard(faq: faq),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _FaqCard extends StatelessWidget {
  const _FaqCard({required this.faq});

  final LandingFaq faq;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return FamilyCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          maintainState: true,
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
          childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          iconColor: palette.primary,
          collapsedIconColor: palette.muted,
          leading: const LandingIconBubble(
            icon: FamilyIcons.infoOutline,
            size: 34,
            iconSize: 17,
          ),
          title: Text(
            faq.question,
            style: TextStyle(
              color: palette.foreground,
              fontWeight: FontWeight.w800,
              fontSize: 15,
              height: 1.3,
            ),
          ),
          children: [
            Text(
              faq.answer,
              style: TextStyle(
                color: palette.muted,
                fontSize: 14.5,
                height: 1.58,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LandingPricing extends StatelessWidget {
  const LandingPricing({super.key});

  @override
  Widget build(BuildContext context) {
    return LandingPageWidth(
      child: Column(
        children: [
          const LandingSectionHeading(
            kicker: pricingKicker,
            title: pricingTitle,
            lede: pricingLede,
            align: CrossAxisAlignment.center,
          ),
          const SizedBox(height: 28),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 840) {
                return Column(
                  children: [
                    for (var i = 0; i < landingPlans.length; i++) ...[
                      _PlanCard(plan: landingPlans[i]),
                      if (i < landingPlans.length - 1)
                        const SizedBox(height: 14),
                    ],
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < landingPlans.length; i++) ...[
                      Expanded(child: _PlanCard(plan: landingPlans[i])),
                      if (i < landingPlans.length - 1)
                        const SizedBox(width: 14),
                    ],
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            pricingNote,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).extension<AppPalette>()!.muted,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan});

  final LandingPlan plan;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return FamilyCard(
      padding: const EdgeInsets.all(22),
      color: plan.highlighted
          ? Color.lerp(palette.card, palette.primary, .07)
          : palette.card,
      borderColor: plan.highlighted
          ? palette.primary
          : palette.border.withValues(alpha: .7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            plan.name,
            style: text.display.copyWith(
              color: plan.highlighted ? palette.primary : palette.foreground,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 6,
            runSpacing: 2,
            children: [
              Text(
                plan.price,
                style: text.display.copyWith(
                  color: palette.foreground,
                  fontSize: 32,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.6,
                ),
              ),
              Text(
                plan.cadence,
                style: TextStyle(color: palette.muted, fontSize: 12.5),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            plan.description,
            style: TextStyle(
              color: palette.muted,
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Divider(color: palette.border.withValues(alpha: .6), height: 1),
          const SizedBox(height: 14),
          for (final feature in plan.features)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    FamilyIcons.checkCircle,
                    color: palette.primary,
                    size: 17,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      feature,
                      style: TextStyle(
                        color: palette.foreground,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
