import 'dart:math' as math;

import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/jade_bloom_flower.dart';
import '../../../core/widgets/love_background.dart';
import '../../auth/presentation/auth_sheet.dart';
import '../landing_content.dart';
import 'floral_backdrop.dart';
import 'landing_sections.dart';
import 'landing_widgets.dart';

class LandingPage extends StatefulWidget {
  const LandingPage({
    super.key,
    required this.auth,
    required this.toast,
  });

  final AuthController auth;
  final ToastController toast;

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage>
    with TickerProviderStateMixin {
  final _scroll = ScrollController();
  final _explanationKey = GlobalKey();
  final _faqKey = GlobalKey();
  final _pricingKey = GlobalKey();
  final _flowerKey = GlobalKey();
  late final AnimationController _ambient;
  late final AnimationController _bloom;
  bool _initialized = false;
  bool _animations = true;

  bool get _loggedIn => widget.auth.user != null;

  @override
  void initState() {
    super.initState();
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    );
    _bloom = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: 0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _animations = !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (_animations) {
      _ambient.repeat();
      _bloom.forward(from: 0);
    } else {
      _ambient.value = .35;
      _bloom.value = 1;
    }
  }

  @override
  void dispose() {
    _ambient.dispose();
    _bloom.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _replayBloom() {
    if (_animations) _bloom.forward(from: 0);
  }

  void _scrollTop() {
    _replayBloom();
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
    );
  }

  void _scrollTo(GlobalKey key) {
    final target = key.currentContext;
    if (target == null) return;
    _replayBloom();
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      alignment: .04,
    );
  }

  void _scrollToFlower() {
    final target = _flowerKey.currentContext;
    if (target == null) return;
    _replayBloom();
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      alignment: .38,
    );
  }

  void _startCreate({String? plan}) {
    if (_loggedIn) {
      context.go('/inicio');
      return;
    }
    final query = GoRouterState.of(context).uri.queryParameters;
    final params = <String, String>{
      if (query['next'] != null) 'next': query['next']!,
      if (query['tenantSlug'] != null) 'tenantSlug': query['tenantSlug']!,
      if (query['invitation'] != null) 'invitation': query['invitation']!,
      if (plan != null) 'plano': plan,
      if (plan == null && query['plano'] != null) 'plano': query['plano']!,
    };
    final suffix =
        params.isEmpty ? '' : '?${Uri(queryParameters: params).query}';
    context.go('/criar-familia$suffix');
  }

  void _openLogin() {
    final query = GoRouterState.of(context).uri.queryParameters;
    final next = query['next'];
    showAppSheet<void>(
      context: context,
      builder: (sheetContext) {
        void close() {
          if (Navigator.of(sheetContext).canPop()) {
            Navigator.of(sheetContext).pop();
          }
        }

        return AuthSheet(
          auth: widget.auth,
          toast: widget.toast,
          allowRegister: false,
          tenantSlug: query['tenantSlug'],
          invitationToken: query['invitation'],
          onAuthenticated: () {
            close();
            if (next != null && next.startsWith('/')) {
              context.go(next);
            } else {
              context.go('/inicio');
            }
          },
        );
      },
    );
  }

  void _openApp() => context.go('/inicio');

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.auth,
      builder: (context, _) => _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 900;
    final sectionGap = wide ? 66.0 : 46.0;

    return Scaffold(
      backgroundColor: palette.bgStart,
      body: LoveBackground(
        child: Stack(
          children: [
            Positioned.fill(
              child: FloralBackdrop(
                ambient: _ambient,
                bloom: _bloom,
                animations: _animations,
                variant: FloralBackdropVariant.landing,
              ),
            ),
            SingleChildScrollView(
              controller: _scroll,
              child: Column(
                children: [
                  LandingPageWidth(
                    child: _LandingHeader(
                      loggedIn: _loggedIn,
                      onCreate: () => _startCreate(),
                      onTop: _scrollTop,
                      onExplanation: () => _scrollTo(_explanationKey),
                      onFaq: () => _scrollTo(_faqKey),
                      onPricing: () => _scrollTo(_pricingKey),
                      bloom: _bloom,
                      animations: _animations,
                    ),
                  ),
                  SizedBox(height: wide ? 36 : 24),
                  LandingHero(
                    loggedIn: _loggedIn,
                    onCreate: () => _startCreate(),
                    onOpen: _openApp,
                  ),
                  SizedBox(height: sectionGap),
                  const LandingDivider(),
                  SizedBox(height: sectionGap),
                  Container(
                    key: _explanationKey,
                    child: const LandingExplanation(),
                  ),
                  SizedBox(height: sectionGap),
                  const LandingDivider(),
                  SizedBox(height: sectionGap),
                  Container(
                    key: _faqKey,
                    child: const LandingFaqSection(),
                  ),
                  SizedBox(height: sectionGap),
                  const LandingDivider(),
                  SizedBox(height: sectionGap),
                  Container(
                    key: _pricingKey,
                    child: const LandingPricing(),
                  ),
                  SizedBox(height: sectionGap),
                  LandingMotivation(onFlower: _scrollToFlower),
                  SizedBox(height: wide ? 46 : 34),
                  _LandingFooter(
                    flowerKey: _flowerKey,
                    loggedIn: _loggedIn,
                    onLogin: _openLogin,
                    onOpen: _openApp,
                    onTerms: () => context.push('/termos'),
                    onPrivacy: () => context.push('/privacidade'),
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

class _LandingHeader extends StatelessWidget {
  const _LandingHeader({
    required this.loggedIn,
    required this.onCreate,
    required this.onTop,
    required this.onExplanation,
    required this.onFaq,
    required this.onPricing,
    required this.bloom,
    required this.animations,
  });

  final bool loggedIn;
  final VoidCallback onCreate;
  final VoidCallback onTop;
  final VoidCallback onExplanation;
  final VoidCallback onFaq;
  final VoidCallback onPricing;
  final Animation<double> bloom;
  final bool animations;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 820;
          final logoSize = wide ? 68.0 : 48.0;
          final navLinks = [
            _HeaderLink(
              label: 'Explicação',
              onPressed: onExplanation,
              compact: !wide,
            ),
            _HeaderLink(
              label: 'Perguntas',
              onPressed: onFaq,
              compact: !wide,
            ),
            _HeaderLink(
              label: 'Preços',
              onPressed: onPricing,
              compact: !wide,
            ),
          ];
          final logo = AnimatedBuilder(
            animation: bloom,
            builder: (context, child) {
              final pulse =
                  animations ? math.sin(bloom.value * math.pi) * .045 : 0.0;
              return Transform.scale(scale: 1 + pulse, child: child);
            },
            child: Semantics(
              button: true,
              label: 'Sião — voltar ao topo',
              child: InkWell(
                onTap: onTop,
                customBorder: const CircleBorder(),
                child: Container(
                  width: logoSize,
                  height: logoSize,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: palette.card,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: palette.primary.withValues(alpha: .22),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: palette.primary.withValues(alpha: .12),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/brand/family-logo.png',
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
              ),
            ),
          );
          final ctaLabel = loggedIn
              ? (wide ? 'Abrir o Sião' : 'Abrir')
              : (wide ? 'Criar família' : 'Criar');
          final compactButtonStyle = RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          );
          final ctaStyle = FilledButton.styleFrom(
            elevation: 2,
            shadowColor: palette.primary.withValues(alpha: .35),
            side: BorderSide(
              color: palette.primaryDark.withValues(alpha: .38),
            ),
            minimumSize: const Size(0, familyFieldHeight),
            padding: EdgeInsets.symmetric(horizontal: wide ? 18 : 14),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: compactButtonStyle,
            textStyle: TextStyle(
              fontSize: wide ? 14 : 13,
              fontWeight: FontWeight.w800,
            ),
          );
          final cta = wide
              ? FamilyFilledButton.icon(
                  onPressed: onCreate,
                  style: ctaStyle,
                  icon: Icon(
                    loggedIn
                        ? FamilyIcons.homeOutlined
                        : FamilyIcons.personAddAlt1Outlined,
                    size: 19,
                  ),
                  label: Text(ctaLabel),
                )
              : FamilyFilledButton(
                  onPressed: onCreate,
                  style: ctaStyle,
                  child: Text(ctaLabel),
                );
          if (wide) {
            return Row(
              children: [
                logo,
                const SizedBox(width: 16),
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: navLinks,
                  ),
                ),
                const SizedBox(width: 12),
                cta,
              ],
            );
          }
          return Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 8,
            children: [logo, ...navLinks, cta],
          );
        },
      ),
    );
  }
}

class _HeaderLink extends StatelessWidget {
  const _HeaderLink({
    required this.label,
    required this.onPressed,
    required this.compact,
  });

  final String label;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.primary,
        backgroundColor: palette.card.withValues(alpha: .88),
        side: BorderSide(
          color: palette.primary.withValues(alpha: .34),
          width: 1.2,
        ),
        minimumSize: Size(compact ? 78 : 0, familyFieldHeight),
        padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 18),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: TextStyle(
          fontSize: compact ? 13 : 14,
          fontWeight: FontWeight.w800,
        ),
      ),
      child: Text(label),
    );
  }
}

class _LandingFooter extends StatelessWidget {
  const _LandingFooter({
    required this.flowerKey,
    required this.loggedIn,
    required this.onLogin,
    required this.onOpen,
    required this.onTerms,
    required this.onPrivacy,
  });

  final Key flowerKey;
  final bool loggedIn;
  final VoidCallback onLogin;
  final VoidCallback onOpen;
  final VoidCallback onTerms;
  final VoidCallback onPrivacy;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return LandingPageWidth(
      child: Column(
        children: [
          Padding(
            key: flowerKey,
            padding: const EdgeInsets.only(top: 4, bottom: 2),
            child: Column(
              children: [
                const Center(child: JadeBloomFlower()),
                const SizedBox(height: 4),
                Text(
                  flowerCaption,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: .3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Divider(color: palette.border.withValues(alpha: .6), height: 1),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 2,
            runSpacing: 2,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ExcludeSemantics(
                  child: Image.asset(
                    'assets/brand/family-logo.png',
                    width: 40,
                    height: 40,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
              _FooterLink(
                label: loggedIn ? 'Abrir o Sião' : 'Entrar',
                onPressed: loggedIn ? onOpen : onLogin,
              ),
              _FooterLink(label: 'Termos', onPressed: onTerms),
              _FooterLink(label: 'Privacidade', onPressed: onPrivacy),
              _FooterLink(
                label: 'Android',
                onPressed: () => openExternal(androidDownloadUrl),
              ),
              _FooterLink(
                label: 'Versões',
                onPressed: () => openExternal(releasesUrl),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            footerCopyright,
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Text(
            disclaimer,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.muted,
              fontSize: 11.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: palette.muted,
        minimumSize: const Size(0, familyFieldHeight),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}
