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
    required this.onHowItWorks,
  });

  final bool loggedIn;
  final VoidCallback onCreate;
  final VoidCallback onOpen;
  final VoidCallback onHowItWorks;

  static const _heroChipIcons = [
    FamilyIcons.lockOutline,
    FamilyIcons.blockOutlined,
    FamilyIcons.photoLibraryOutlined,
  ];

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 900;
    final copy = Column(
      crossAxisAlignment:
          wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        const LandingKicker(heroKicker),
        const SizedBox(height: 18),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Semantics(
            header: true,
            child: Text(
              heroTitle,
              textAlign: wide ? TextAlign.left : TextAlign.center,
              style: text.display.copyWith(
                color: palette.foreground,
                fontSize: wide ? 54 : 35,
                height: 1.04,
                fontWeight: FontWeight.w700,
                letterSpacing: -1.3,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Text(
            heroLede,
            textAlign: wide ? TextAlign.left : TextAlign.center,
            style: TextStyle(
              color: palette.muted,
              fontSize: wide ? 17 : 16,
              height: 1.58,
            ),
          ),
        ),
        const SizedBox(height: 26),
        Wrap(
          alignment: wide ? WrapAlignment.start : WrapAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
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
            FamilyOutlinedButton.icon(
              onPressed: onHowItWorks,
              icon: const Icon(FamilyIcons.arrowDownward, size: 18),
              label: const Text(heroSecondaryCta),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Wrap(
          alignment: wide ? WrapAlignment.start : WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < heroChips.length; i++)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: FamilyChip(
                  icon: _heroChipIcons[i],
                  label: heroChips[i],
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                FamilyIcons.infoOutline,
                size: 17,
                color: palette.muted,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  heroNote,
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (!wide) {
      return LandingPageWidth(
        horizontal: 20,
        child: Column(
          children: [
            copy,
            const SizedBox(height: 34),
            _HeroPreview(compact: true),
          ],
        ),
      );
    }

    return LandingPageWidth(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(flex: 6, child: copy),
          const SizedBox(width: 40),
          const Expanded(flex: 5, child: _HeroPreview()),
        ],
      ),
    );
  }
}

class _HeroPreview extends StatelessWidget {
  const _HeroPreview({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final height = compact ? 286.0 : 382.0;
        final miniWidth = w * .48;
        return SizedBox(
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -18,
                top: -24,
                width: compact ? 82 : 104,
                child: ExcludeSemantics(
                  child: Image.asset(
                    'assets/brand/landing/rose-cluster.png',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 0,
                top: 8,
                height: compact ? 218 : 296,
                child: _MemoriesPreview(
                  palette: palette,
                  text: text,
                  compact: compact,
                ),
              ),
              Positioned(
                left: 0,
                bottom: compact ? 12 : 22,
                width: miniWidth,
                child: _MiniPreviewCard(
                  icon: FamilyIcons.checklistOutlined,
                  title: 'Lista do fim de semana',
                  subtitle: '2 de 5 concluídos',
                  palette: palette,
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                width: miniWidth,
                child: _MiniPreviewCard(
                  icon: FamilyIcons.chatBubbleOutline,
                  title: 'Chat da família',
                  subtitle: 'Boa noite, amo vocês',
                  palette: palette,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MemoriesPreview extends StatelessWidget {
  const _MemoriesPreview({
    required this.palette,
    required this.text,
    required this.compact,
  });

  final AppPalette palette;
  final AppTextThemes text;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? 15 : 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.primary.withValues(alpha: .24)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.card, palette.bgEnd.withValues(alpha: .94)],
        ),
        boxShadow: [
          BoxShadow(
            color: palette.primary.withValues(alpha: .13),
            blurRadius: 28,
            offset: const Offset(0, 15),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: compact ? 34 : 38,
                height: compact ? 34 : 38,
                decoration: BoxDecoration(
                  color: palette.primary.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  FamilyIcons.photoLibraryOutlined,
                  color: palette.primary,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nossas memórias',
                      style: TextStyle(
                        color: palette.foreground,
                        fontWeight: FontWeight.w900,
                        fontSize: compact ? 14 : 16,
                      ),
                    ),
                    Text(
                      '8 anos de histórias',
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: compact ? 11 : 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                FamilyIcons.favorite,
                color: palette.primary.withValues(alpha: .72),
                size: compact ? 18 : 20,
              ),
            ],
          ),
          SizedBox(height: compact ? 12 : 16),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          palette.primary.withValues(alpha: .18),
                          palette.petal.withValues(alpha: .58),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    right: -24,
                    bottom: -28,
                    width: compact ? 130 : 180,
                    child: ExcludeSemantics(
                      child: Opacity(
                        opacity: .34,
                        child: Image.asset(
                          'assets/brand/landing/rose-cluster.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          FamilyIcons.autoAwesomeOutlined,
                          color: palette.primary.withValues(alpha: .72),
                          size: compact ? 22 : 26,
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text(
                            'O dia em que tudo começou',
                            textAlign: TextAlign.center,
                            style: text.display.copyWith(
                              color: palette.foreground,
                              fontSize: compact ? 15 : 18,
                              fontWeight: FontWeight.w600,
                              height: 1.15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniPreviewCard extends StatelessWidget {
  const _MiniPreviewCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.palette,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return FamilyCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      color: palette.card,
      radius: 16,
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: palette.primary, size: 17),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.foreground,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.muted, fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LandingExplanation extends StatelessWidget {
  const LandingExplanation({super.key});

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
          const SizedBox(height: 30),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoColumns = constraints.maxWidth >= 760;
              final itemWidth = twoColumns
                  ? (constraints.maxWidth - 14) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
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
          const SizedBox(height: 18),
          _PrivacyCard(palette: palette, text: text),
          const SizedBox(height: 18),
          FamilyCard(
            color: palette.primary.withValues(alpha: .07),
            borderColor: palette.primary.withValues(alpha: .24),
            padding: const EdgeInsets.all(20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LandingIconBubble(icon: FamilyIcons.peopleOutline, size: 42),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Um app SUD, aberto a todas as famílias',
                        style: text.body.copyWith(
                          color: palette.foreground,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        inclusiveNote,
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 14.5,
                          height: 1.55,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              disclaimer,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.muted,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const _valueIcons = [
    FamilyIcons.favoriteOutline,
    FamilyIcons.menuBookOutlined,
    FamilyIcons.homeWorkOutlined,
    FamilyIcons.peopleOutline,
  ];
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
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LandingIconBubble(icon: icon),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value.title,
                  style: text.display.copyWith(
                    color: palette.foreground,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  value.body,
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 14.5,
                    height: 1.5,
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

class _PrivacyCard extends StatelessWidget {
  const _PrivacyCard({required this.palette, required this.text});

  final AppPalette palette;
  final AppTextThemes text;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                FamilyIcons.shieldOutlined,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                privacyTitle,
                style: text.display.copyWith(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  height: 1.12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          privacyBody,
          style: TextStyle(
            color: Colors.white.withValues(alpha: .86),
            fontSize: 14.5,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 18),
        for (final point in privacyPoints) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                FamilyIcons.checkCircle,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  point,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .92),
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ],
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.primaryDark, palette.primary],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -36,
            bottom: -40,
            width: 190,
            child: ExcludeSemantics(
              child: Opacity(
                opacity: .22,
                child: Image.asset(
                  'assets/brand/landing/rose-cluster.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: content,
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
  const LandingPricing({
    super.key,
    required this.onPlan,
  });

  final ValueChanged<String> onPlan;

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
          const SizedBox(height: 30),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 840) {
                return Column(
                  children: [
                    for (var i = 0; i < landingPlans.length; i++) ...[
                      _PlanCard(
                        plan: landingPlans[i],
                        onPressed: () => onPlan(landingPlans[i].name),
                      ),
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
                      Expanded(
                        child: _PlanCard(
                          plan: landingPlans[i],
                          onPressed: () => onPlan(landingPlans[i].name),
                        ),
                      ),
                      if (i < landingPlans.length - 1)
                        const SizedBox(width: 14),
                    ],
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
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
  const _PlanCard({required this.plan, required this.onPressed});

  final LandingPlan plan;
  final VoidCallback onPressed;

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
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FamilyFilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                backgroundColor: plan.highlighted
                    ? palette.primary
                    : palette.primary.withValues(alpha: .92),
                foregroundColor: Colors.white,
              ),
              child: Text(plan.cta),
            ),
          ),
        ],
      ),
    );
  }
}

class LandingFinalCta extends StatelessWidget {
  const LandingFinalCta({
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
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return LandingPageWidth(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [palette.primaryDark, palette.primary],
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              right: -34,
              top: -52,
              width: 220,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: .2,
                  child: Image.asset(
                    'assets/brand/landing/rose-cluster.png',
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 38),
              child: Column(
                children: [
                  LandingKicker(finalKicker, light: true),
                  const SizedBox(height: 12),
                  Semantics(
                    header: true,
                    child: Text(
                      finalTitle,
                      textAlign: TextAlign.center,
                      style: text.display.copyWith(
                        color: Colors.white,
                        fontSize: 34,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Text(
                      finalLede,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .86),
                        fontSize: 15,
                        height: 1.55,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FamilyFilledButton.icon(
                        onPressed: loggedIn ? onOpen : onCreate,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: palette.primary,
                        ),
                        icon: Icon(
                          loggedIn
                              ? FamilyIcons.homeOutlined
                              : FamilyIcons.personAddAlt1Outlined,
                          size: 18,
                        ),
                        label: Text(
                            loggedIn ? 'Abrir o Sião' : 'Criar minha família'),
                      ),
                      FamilyOutlinedButton.icon(
                        onPressed: () => openExternal(androidDownloadUrl),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: .62),
                          ),
                        ),
                        icon:
                            const Icon(FamilyIcons.downloadOutlined, size: 18),
                        label: const Text('Baixar para Android'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    finalNote,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: .68),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
