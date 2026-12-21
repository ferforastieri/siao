import 'dart:async';
import 'dart:math' as math;

import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../landing_content.dart';
import 'floral_backdrop.dart';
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
                const SizedBox(height: 18),
                const _HeroPhoneShowcase(compact: true),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(flex: 6, child: copy),
              const SizedBox(width: 36),
              const Expanded(
                  flex: 5, child: _HeroPhoneShowcase(compact: false)),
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

class _HeroPreview {
  const _HeroPreview({
    required this.asset,
    required this.title,
    required this.semanticsLabel,
  });

  final String asset;
  final String title;
  final String semanticsLabel;
}

const _heroPreviews = [
  _HeroPreview(
    asset: 'assets/brand/landing/mobile-home.webp',
    title: 'Início',
    semanticsLabel: 'Tela inicial do app Sião no celular',
  ),
  _HeroPreview(
    asset: 'assets/brand/landing/mobile-sud.webp',
    title: 'SUD',
    semanticsLabel: 'Tela SUD do app Sião no celular',
  ),
  _HeroPreview(
    asset: 'assets/brand/landing/mobile-memorias.webp',
    title: 'Memórias',
    semanticsLabel: 'Tela Memórias do app Sião no celular',
  ),
  _HeroPreview(
    asset: 'assets/brand/landing/mobile-profile.webp',
    title: 'Perfil',
    semanticsLabel: 'Tela de perfil do app Sião no celular',
  ),
];

class _HeroPhoneShowcase extends StatefulWidget {
  const _HeroPhoneShowcase({required this.compact});

  final bool compact;

  @override
  State<_HeroPhoneShowcase> createState() => _HeroPhoneShowcaseState();
}

class _HeroPhoneShowcaseState extends State<_HeroPhoneShowcase> {
  late final PageController _pageController;
  Timer? _autoplay;
  int _selected = 0;
  bool _animations = true;
  bool _initialized = false;
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animations = !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (!_initialized) {
      _initialized = true;
      _scheduleAutoplay();
    }
  }

  @override
  void dispose() {
    _autoplay?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _scheduleAutoplay() {
    _autoplay?.cancel();
    if (!_animations || _paused) return;
    _autoplay = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_pageController.hasClients) return;
      _goTo((_selected + 1) % _heroPreviews.length);
    });
  }

  void _pauseAutoplay() {
    if (_paused) return;
    _paused = true;
    _autoplay?.cancel();
  }

  void _resumeAutoplay() {
    if (!_paused) return;
    _paused = false;
    _scheduleAutoplay();
  }

  void _goTo(int index) {
    if (!_pageController.hasClients) {
      setState(() => _selected = index);
      return;
    }
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  void _select(int index) {
    _goTo(index);
    _scheduleAutoplay();
  }

  void _next() => _select((_selected + 1) % _heroPreviews.length);

  void _previous() =>
      _select((_selected - 1 + _heroPreviews.length) % _heroPreviews.length);

  Widget _branch(String asset, {required double width}) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Image.asset(
          asset,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }

  Widget _arrow({
    required BuildContext context,
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final size = widget.compact ? 32.0 : 34.0;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Material(
          color: palette.card.withValues(alpha: .94),
          shape: const CircleBorder(),
          elevation: 2,
          shadowColor: palette.primary.withValues(alpha: .24),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(
                icon,
                size: widget.compact ? 20 : 22,
                color: palette.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _carousel({
    required BuildContext context,
    required double width,
    required double height,
    required _HeroPreview active,
  }) {
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Listener(
              onPointerDown: (_) => _pauseAutoplay(),
              onPointerUp: (_) => _resumeAutoplay(),
              onPointerCancel: (_) => _resumeAutoplay(),
              child: Semantics(
                image: true,
                label: active.semanticsLabel,
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _heroPreviews.length,
                  onPageChanged: (index) => setState(() => _selected = index),
                  physics: const PageScrollPhysics(),
                  itemBuilder: (context, index) {
                    final item = _heroPreviews[index];
                    return ExcludeSemantics(
                      child: Image.asset(
                        item.asset,
                        width: width,
                        height: height,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            child: _arrow(
              context: context,
              icon: Icons.chevron_left_rounded,
              tooltip: 'Tela anterior',
              onTap: _previous,
            ),
          ),
          Positioned(
            right: 0,
            child: _arrow(
              context: context,
              icon: Icons.chevron_right_rounded,
              tooltip: 'Próxima tela',
              onTap: _next,
            ),
          ),
        ],
      ),
    );
  }

  Widget _thumb(BuildContext context, int index,
      {required double width, required double height}) {
    final item = _heroPreviews[index];
    return _ShowcaseThumb(
      key: ValueKey('hero-thumb-${item.asset}'),
      item: item,
      width: width,
      height: height,
      selected: index == _selected,
      onTap: () => _select(index),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return LayoutBuilder(
      builder: (context, constraints) {
        const imageAspect = 1749 / 860;
        final active = _heroPreviews[_selected];
        final available = constraints.maxWidth;

        final Widget stage;
        if (widget.compact) {
          const gap = 8.0;
          final mainWidth = math.min(190.0, available * .60);
          final mainHeight = mainWidth * imageAspect;
          final thumbWidth = math.min(82.0, (available - gap * 4) / 4);
          final thumbHeight = thumbWidth * imageAspect;
          stage = SizedBox(
            width: available,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: available,
                  height: mainHeight,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned(
                        left: -mainWidth * .08,
                        bottom: -mainHeight * .02,
                        width: mainWidth * .38,
                        child: _branch(
                          floralBranchLeft,
                          width: mainWidth * .38,
                        ),
                      ),
                      _carousel(
                        context: context,
                        width: mainWidth,
                        height: mainHeight,
                        active: active,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _heroPreviews.length; i++)
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: gap / 2),
                        child: _thumb(
                          context,
                          i,
                          width: thumbWidth,
                          height: thumbHeight,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        } else {
          const gap = 16.0;
          const thumbGap = 10.0;
          const thumbWidth = 92.0;
          final thumbHeight = thumbWidth * imageAspect;
          const gridWidth = thumbWidth * 2 + thumbGap;
          final gridHeight = thumbHeight * 2 + thumbGap;
          final mainWidth = math.max(150.0, available - gap - gridWidth);
          final mainHeight = mainWidth * imageAspect;
          final stageWidth = math.min(available, mainWidth + gap + gridWidth);
          final stageHeight = math.max(mainHeight, gridHeight);
          final mainTop = (stageHeight - mainHeight) / 2;
          final gridTop = (stageHeight - gridHeight) / 2;
          stage = SizedBox(
            width: stageWidth,
            height: stageHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: -mainWidth * .06,
                  bottom: -stageHeight * .03,
                  width: mainWidth * .36,
                  child: _branch(
                    floralBranchLeft,
                    width: mainWidth * .36,
                  ),
                ),
                Positioned(
                  right: -thumbWidth * .08,
                  top: -stageHeight * .01,
                  width: thumbWidth * .8,
                  child: _branch(
                    floralBranchRight,
                    width: thumbWidth * .8,
                  ),
                ),
                Positioned(
                  left: 0,
                  top: mainTop,
                  width: mainWidth,
                  height: mainHeight,
                  child: _carousel(
                    context: context,
                    width: mainWidth,
                    height: mainHeight,
                    active: active,
                  ),
                ),
                Positioned(
                  left: mainWidth + gap,
                  top: gridTop,
                  width: gridWidth,
                  height: gridHeight,
                  child: Wrap(
                    spacing: thumbGap,
                    runSpacing: thumbGap,
                    children: [
                      for (var i = 0; i < _heroPreviews.length; i++)
                        _thumb(
                          context,
                          i,
                          width: thumbWidth,
                          height: thumbHeight,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              stage,
              const SizedBox(height: 10),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: Text(
                  '${active.title} · ${_selected + 1} de ${_heroPreviews.length}',
                  key: ValueKey(active.title),
                  style: TextStyle(
                    color: palette.foreground,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .1,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Text(
                  widget.compact
                      ? 'Arraste ou toque nas miniaturas para ver as telas.'
                      : 'Arraste, use as setas ou toque nas miniaturas para ver as telas.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ShowcaseThumb extends StatefulWidget {
  const _ShowcaseThumb({
    super.key,
    required this.item,
    required this.width,
    required this.height,
    required this.selected,
    required this.onTap,
  });

  final _HeroPreview item;
  final double width;
  final double height;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_ShowcaseThumb> createState() => _ShowcaseThumbState();
}

class _ShowcaseThumbState extends State<_ShowcaseThumb> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final active = widget.selected || _hovered;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: 'Ver ${widget.item.title}',
      child: Tooltip(
        message: 'Ver ${widget.item.title}',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: AnimatedScale(
              scale: _hovered ? 1.04 : 1,
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: widget.width,
                height: widget.height,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: widget.selected
                        ? palette.primary
                        : _hovered
                            ? palette.primary.withValues(alpha: .35)
                            : Colors.transparent,
                    width: widget.selected ? 2 : 1,
                  ),
                  boxShadow: widget.selected
                      ? [
                          BoxShadow(
                            color: palette.primary.withValues(alpha: .18),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ]
                      : null,
                ),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 220),
                  opacity: active ? 1 : .62,
                  child: Image.asset(
                    widget.item.asset,
                    width: widget.width - 8,
                    height: widget.height - 8,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
          ),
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
              final rows = (landingValues.length / columns).ceil();
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var column = 0; column < columns; column++) ...[
                      if (column > 0) const SizedBox(width: gap),
                      Expanded(
                        child: Column(
                          children: [
                            for (var row = 0; row < rows; row++) ...[
                              if (row > 0) const SizedBox(height: gap),
                              Expanded(
                                child: _ValueCard(
                                  value: landingValues[row * columns + column],
                                  icon: _valueIcons[row * columns + column],
                                  palette: palette,
                                  text: text,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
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

class LandingMotivation extends StatelessWidget {
  const LandingMotivation({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    final compact = MediaQuery.sizeOf(context).width < 700;
    return LandingPageWidth(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: FamilyCard(
            padding: EdgeInsets.fromLTRB(
              compact ? 20 : 30,
              compact ? 22 : 28,
              compact ? 20 : 30,
              compact ? 22 : 26,
            ),
            color: Color.lerp(palette.card, palette.primary, .055),
            borderColor: palette.primary.withValues(alpha: .22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const LandingKicker(motivationKicker),
                const SizedBox(height: 12),
                Semantics(
                  header: true,
                  child: Text(
                    motivationTitle,
                    textAlign: TextAlign.center,
                    style: text.display.copyWith(
                      color: palette.foreground,
                      fontSize: compact ? 28 : 34,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.5,
                    ),
                  ),
                ),
                const SizedBox(height: 13),
                Text(
                  motivationBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: compact ? 14 : 15,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
