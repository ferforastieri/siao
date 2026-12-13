import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_brand.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/love_background.dart';
import 'auth_sheet.dart';

/// Entry point of the app: a plain authentication screen.
///
/// The marketing landing lives in the Jaspr site at the public root, so this
/// page must not repeat it. It only opens the existing [AuthSheet] for sign in
/// or registration.
class WelcomePage extends StatelessWidget {
  const WelcomePage({
    super.key,
    required this.auth,
    required this.toast,
  });

  final AuthController auth;
  final ToastController toast;

  void _openAuth(
    BuildContext context, {
    required bool register,
    String? tenantSlug,
    String? invitationToken,
  }) {
    showAppSheet<void>(
      context: context,
      builder: (sheetContext) => AuthSheet(
        auth: auth,
        toast: toast,
        initialRegisterMode: register,
        tenantSlug: tenantSlug,
        invitationToken: invitationToken,
        onAuthenticated: () => Navigator.of(sheetContext).pop(),
      ),
    );
  }

  void _openLegal(BuildContext context, String path) {
    context.push('/$path');
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final routerState = GoRouterState.of(context);
    final tenantSlug = routerState.uri.queryParameters['tenantSlug'];
    final invitationToken = routerState.uri.queryParameters['invitation'];

    void create() => _openAuth(
          context,
          register: true,
          tenantSlug: tenantSlug,
          invitationToken: invitationToken,
        );
    void login() => _openAuth(
          context,
          register: false,
          tenantSlug: tenantSlug,
        );

    return Scaffold(
      body: LoveBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppBrandLogo(width: 68, height: 68),
                    const SizedBox(height: 14),
                    Text(
                      'Sião',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.foreground,
                        fontFamily: 'Georgia',
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Entre ou crie sua conta para continuar.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 15.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 26),
                    FamilyCard(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FamilyFilledButton.icon(
                            onPressed: login,
                            icon: const Icon(FamilyIcons.login, size: 18),
                            label: const Text('Entrar'),
                          ),
                          const SizedBox(height: 12),
                          FamilyOutlinedButton.icon(
                            onPressed: create,
                            icon: const Icon(
                              FamilyIcons.personAddAlt1Outlined,
                              size: 18,
                            ),
                            label: const Text('Criar conta'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 2,
                      children: [
                        TextButton(
                          onPressed: () => _openLegal(context, 'termos'),
                          child: const Text('Termos de uso'),
                        ),
                        Text(
                          '·',
                          style: TextStyle(color: palette.muted, fontSize: 14),
                        ),
                        TextButton(
                          onPressed: () => _openLegal(context, 'privacidade'),
                          child: const Text('Política de privacidade'),
                        ),
                      ],
                    ),
                    Text(
                      '© 2026 Sião',
                      style: TextStyle(color: palette.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
