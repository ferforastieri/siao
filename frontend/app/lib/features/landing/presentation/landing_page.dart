import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/love_background.dart';
import '../../auth/presentation/auth_sheet.dart';
import '../landing_content.dart';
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

class _LandingPageState extends State<LandingPage> {
  final _scroll = ScrollController();
  final _explanationKey = GlobalKey();

  bool get _loggedIn => widget.auth.user != null;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _howItWorks() {
    final target = _explanationKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      alignment: .08,
    );
  }

  void _openAuth({required bool register, String? plan}) {
    final query = GoRouterState.of(context).uri.queryParameters;
    final next = query['next'];
    final tenantSlug = query['tenantSlug'];
    final invitationToken = query['invitation'];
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
          initialRegisterMode: register,
          tenantSlug: tenantSlug,
          invitationToken: invitationToken,
          onAuthenticated: () {
            close();
            if (next != null && next.startsWith('/')) {
              context.go(next);
            } else {
              context.go('/inicio');
            }
          },
          onRegistered: () {
            close();
            if (invitationToken != null) {
              if (next != null && next.startsWith('/')) {
                context.go(next);
              } else {
                context.go('/inicio');
              }
              return;
            }
            final onboardingQuery = <String, String>{
              if (plan != null) 'plano': plan,
              if (next != null && next.startsWith('/')) 'next': next,
            };
            final suffix = onboardingQuery.isEmpty
                ? ''
                : '?${Uri(queryParameters: onboardingQuery).query}';
            context.go('/comecar$suffix');
          },
        );
      },
    );
  }

  void _createFamily({String? plan}) {
    if (_loggedIn) {
      context.go('/inicio');
      return;
    }
    _openAuth(register: true, plan: plan);
  }

  void _openApp() => context.go('/inicio');

  void _enter() {
    if (_loggedIn) {
      _openApp();
    } else {
      _openAuth(register: false);
    }
  }

  void _plan(String name) {
    if (_loggedIn) {
      context.go('/plano');
      return;
    }
    _openAuth(register: true, plan: name);
  }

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
    final sectionGap = wide ? 76.0 : 54.0;

    return Scaffold(
      backgroundColor: palette.bgStart,
      body: LoveBackground(
        child: SingleChildScrollView(
          controller: _scroll,
          child: ClipRect(
            child: Stack(
              children: [
                const Positioned.fill(child: LandingVineBackdrop()),
                Column(
                  children: [
                    LandingPageWidth(
                      horizontal: 20,
                      child: _LandingHeader(
                        loggedIn: _loggedIn,
                        onEnter: _enter,
                      ),
                    ),
                    SizedBox(height: wide ? 48 : 32),
                    LandingHero(
                      loggedIn: _loggedIn,
                      onCreate: () => _createFamily(),
                      onOpen: _openApp,
                      onHowItWorks: _howItWorks,
                    ),
                    SizedBox(height: sectionGap),
                    const LandingRoseDivider(),
                    SizedBox(height: sectionGap),
                    Container(
                      key: _explanationKey,
                      child: const LandingExplanation(),
                    ),
                    SizedBox(height: sectionGap),
                    const LandingRoseDivider(),
                    SizedBox(height: sectionGap),
                    const LandingFaqSection(),
                    SizedBox(height: sectionGap),
                    const LandingRoseDivider(),
                    SizedBox(height: sectionGap),
                    LandingPricing(onPlan: _plan),
                    SizedBox(height: sectionGap),
                    LandingFinalCta(
                      loggedIn: _loggedIn,
                      onCreate: () => _createFamily(),
                      onOpen: _openApp,
                    ),
                    SizedBox(height: wide ? 54 : 40),
                    _LandingFooter(
                      onTerms: () => context.push('/termos'),
                      onPrivacy: () => context.push('/privacidade'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LandingHeader extends StatelessWidget {
  const _LandingHeader({required this.loggedIn, required this.onEnter});

  final bool loggedIn;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 760;
          return Row(
            children: [
              Container(
                width: 46,
                height: 46,
                padding: const EdgeInsets.all(3),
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
                  child: Semantics(
                    label: 'Sião',
                    image: true,
                    child: Image.asset(
                      'assets/brand/family-logo.png',
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                fit: FlexFit.loose,
                child: Text(
                  'Sião',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.display.copyWith(
                    color: palette.foreground,
                    fontSize: 25,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.3,
                  ),
                ),
              ),
              if (wide) ...[
                const SizedBox(width: 16),
                Container(
                  width: 1,
                  height: 20,
                  color: palette.border.withValues(alpha: .6),
                ),
                const SizedBox(width: 16),
                Flexible(
                  child: Text(
                    'Memórias e rotina em um espaço privado',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: palette.muted, fontSize: 12.5),
                  ),
                ),
              ],
              const Spacer(),
              FamilyOutlinedButton.icon(
                onPressed: onEnter,
                icon: Icon(
                  loggedIn ? FamilyIcons.homeOutlined : FamilyIcons.login,
                  size: 18,
                ),
                label: Text(
                  loggedIn ? (wide ? 'Abrir o Sião' : 'Abrir') : 'Entrar',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LandingFooter extends StatelessWidget {
  const _LandingFooter({required this.onTerms, required this.onPrivacy});

  final VoidCallback onTerms;
  final VoidCallback onPrivacy;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 760;
    final links = Column(
      crossAxisAlignment:
          wide ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 2,
          children: [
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
        const SizedBox(height: 8),
        Text(
          footerCopyright,
          style: TextStyle(color: palette.muted, fontSize: 12),
        ),
      ],
    );

    return LandingPageWidth(
      child: Column(
        children: [
          Divider(color: palette.border.withValues(alpha: .6), height: 1),
          const SizedBox(height: 24),
          wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: _FooterBrand(palette: palette, text: text),
                    ),
                    const SizedBox(width: 24),
                    Flexible(flex: 4, child: links),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FooterBrand(palette: palette, text: text),
                    const SizedBox(height: 18),
                    links,
                  ],
                ),
          const SizedBox(height: 18),
          Text(
            disclaimer,
            style: TextStyle(
              color: palette.muted,
              fontSize: 11.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
        ],
      ),
    );
  }
}

class _FooterBrand extends StatelessWidget {
  const _FooterBrand({required this.palette, required this.text});

  final AppPalette palette;
  final AppTextThemes text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ExcludeSemantics(
          child: Image.asset(
            'assets/brand/family-logo.png',
            width: 58,
            height: 58,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sião',
                style: text.display.copyWith(
                  color: palette.foreground,
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                footerTagline,
                style: TextStyle(color: palette.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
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
        minimumSize: Size.zero,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}
