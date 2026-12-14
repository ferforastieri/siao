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

/// Signed-out entry point of the app.
///
/// It is a native landing built only with the app theme and family_ui widgets.
/// Any sign-in or registration opens the existing [AuthSheet]; the animated
/// family creation flow is a later delivery.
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
    final text = Theme.of(context).extension<AppTextThemes>()!;
    final routerState = GoRouterState.of(context);
    final tenantSlug = routerState.uri.queryParameters['tenantSlug'];
    final invitationToken = routerState.uri.queryParameters['invitation'];
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 900;
    final compact = width < 480;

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
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  compact ? 18 : 28,
                  18,
                  compact ? 18 : 28,
                  34,
                ),
                children: [
                  _LandingHeader(
                    wide: wide,
                    palette: palette,
                    text: text,
                    onLogin: login,
                  ),
                  SizedBox(height: wide ? 66 : 42),
                  _LandingHero(
                    wide: wide,
                    compact: compact,
                    palette: palette,
                    text: text,
                    onCreate: create,
                    onLogin: login,
                  ),
                  SizedBox(height: wide ? 58 : 44),
                  _SudSection(wide: wide, palette: palette, text: text),
                  SizedBox(height: wide ? 54 : 42),
                  _FeaturesSection(wide: wide, palette: palette, text: text),
                  SizedBox(height: wide ? 54 : 42),
                  _PricingSection(
                    wide: wide,
                    palette: palette,
                    text: text,
                    onCreate: create,
                  ),
                  SizedBox(height: wide ? 54 : 42),
                  _FaqSection(wide: wide, palette: palette, text: text),
                  SizedBox(height: wide ? 54 : 42),
                  _FinalCta(
                    wide: wide,
                    palette: palette,
                    text: text,
                    onCreate: create,
                    onLogin: login,
                  ),
                  SizedBox(height: wide ? 34 : 28),
                  _LandingFooter(
                    palette: palette,
                    onTerms: () => _openLegal(context, 'termos'),
                    onPrivacy: () => _openLegal(context, 'privacidade'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LandingHeader extends StatelessWidget {
  const _LandingHeader({
    required this.wide,
    required this.palette,
    required this.text,
    required this.onLogin,
  });

  final bool wide;
  final AppPalette palette;
  final AppTextThemes text;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final title = Text(
      'Sião',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: text.display.copyWith(
        color: palette.foreground,
        fontSize: 23,
        fontWeight: FontWeight.w700,
        letterSpacing: -.4,
      ),
    );
    final login = FamilyOutlinedButton.icon(
      onPressed: onLogin,
      icon: const Icon(FamilyIcons.login, size: 18),
      label: const Text('Entrar'),
    );

    if (!wide) {
      return Row(
        children: [
          const AppBrandLogo(width: 44, height: 44),
          const SizedBox(width: 11),
          Flexible(child: title),
          const Spacer(),
          login,
        ],
      );
    }

    return Row(
      children: [
        const AppBrandLogo(width: 44, height: 44),
        const SizedBox(width: 11),
        title,
        const SizedBox(width: 14),
        Container(
          width: 1,
          height: 18,
          color: palette.border.withValues(alpha: .55),
        ),
        const SizedBox(width: 14),
        Flexible(
          child: Text(
            'Memórias e rotina em um espaço privado',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.muted, fontSize: 13),
          ),
        ),
        const Spacer(),
        login,
      ],
    );
  }
}

class _LandingHero extends StatelessWidget {
  const _LandingHero({
    required this.wide,
    required this.compact,
    required this.palette,
    required this.text,
    required this.onCreate,
    required this.onLogin,
  });

  final bool wide;
  final bool compact;
  final AppPalette palette;
  final AppTextThemes text;
  final VoidCallback onCreate;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Kicker('Um app para famílias Santos dos Últimos Dias'),
        const SizedBox(height: 18),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Semantics(
            header: true,
            child: Text(
              'A memória da sua família, guardada com reverência.',
              textAlign: TextAlign.center,
              style: text.display.copyWith(
                color: palette.foreground,
                fontSize: wide ? 48 : (compact ? 30 : 36),
                height: 1.06,
                fontWeight: FontWeight.w700,
                letterSpacing: wide ? -1.4 : -.8,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 690),
          child: Text(
            'O Sião é um app religioso independente para famílias SUD '
            'reunirem fotos, cartas, história familiar e a rotina de casa '
            'em um espaço privado.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.muted,
              fontSize: wide ? 17 : 15.5,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 26),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            FamilyFilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(FamilyIcons.personAddAlt1Outlined),
              label: const Text('Criar nosso espaço'),
            ),
            FamilyOutlinedButton.icon(
              onPressed: onLogin,
              icon: const Icon(FamilyIcons.login),
              label: const Text('Entrar'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _HeroNote(palette: palette),
      ],
    );
  }
}

class _HeroNote extends StatelessWidget {
  const _HeroNote({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 720),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.primary.withValues(alpha: .14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            FamilyIcons.infoOutline,
            color: palette.primary,
            size: 18,
          ),
          const SizedBox(width: 9),
          Flexible(
            child: Text(
              'Projeto independente, sem vínculo ou endosso oficial da Igreja.',
              style: TextStyle(
                color: palette.muted,
                fontSize: 13,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SudSection extends StatelessWidget {
  const _SudSection({
    required this.wide,
    required this.palette,
    required this.text,
  });

  final bool wide;
  final AppPalette palette;
  final AppTextThemes text;

  @override
  Widget build(BuildContext context) {
    const values = [
      (
        FamilyIcons.favoriteOutline,
        'Família',
        'A rotina, as conversas e os pequenos rituais que fortalecem o lar.',
      ),
      (
        FamilyIcons.autoStoriesOutlined,
        'História familiar',
        'Fotos, cartas e nomes organizados para a próxima geração '
            'encontrar o caminho de volta.',
      ),
      (
        FamilyIcons.homeWorkOutlined,
        'Convênio e templo',
        'Um lugar para guardar as memórias e os propósitos que acompanham '
            'a vida de convênio.',
      ),
      (
        FamilyIcons.shieldOutlined,
        'Valores que edificam',
        'Conteúdo privado, sem feed público, para cultivar o que aproxima '
            'a família.',
      ),
    ];

    return FamilyCard(
      padding: EdgeInsets.all(wide ? 28 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeading(
            kicker: 'Público e propósito',
            title: 'Feito para famílias SUD, com a família no centro.',
            description:
                'O Sião é um app religioso pensado para Santos dos Últimos '
                'Dias. Reunimos memórias, história familiar e rotina em um '
                'espaço privado, inspirado nos valores de família, convênio '
                'e templo.',
            palette: palette,
            text: text,
            wide: wide,
          ),
          const SizedBox(height: 22),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 760 ? 2 : 1;
              const gap = 20.0;
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: 18,
                children: [
                  for (final value in values)
                    SizedBox(
                      width: width,
                      child: _ValueItem(
                        icon: value.$1,
                        title: value.$2,
                        description: value.$3,
                        palette: palette,
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 22),
          Text.rich(
            TextSpan(
              style: TextStyle(
                color: palette.muted,
                fontSize: 13.5,
                height: 1.45,
              ),
              children: [
                TextSpan(
                  text: 'Um projeto independente. ',
                  style: TextStyle(
                    color: palette.foreground,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const TextSpan(
                  text: 'O Sião não é afiliado, endossado ou operado pela '
                      'Igreja de Jesus Cristo dos Santos dos Últimos Dias.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ValueItem extends StatelessWidget {
  const _ValueItem({
    required this.icon,
    required this.title,
    required this.description,
    required this.palette,
  });

  final IconData icon;
  final String title;
  final String description;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: palette.primary.withValues(alpha: .10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: palette.primary, size: 21),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: palette.foreground,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FeaturesSection extends StatelessWidget {
  const _FeaturesSection({
    required this.wide,
    required this.palette,
    required this.text,
  });

  final bool wide;
  final AppPalette palette;
  final AppTextThemes text;

  @override
  Widget build(BuildContext context) {
    const features = [
      (
        FamilyIcons.photoLibraryOutlined,
        'Memórias em fotos e vídeos',
        'Álbuns privados para os momentos que vocês não querem perder.',
      ),
      (
        FamilyIcons.mailOutlined,
        'Cartas e história da família',
        'Notas, cartas e capítulos para guardar a voz de cada geração.',
      ),
      (
        FamilyIcons.checklistOutlined,
        'Listas e rotina compartilhada',
        'O que precisa ser feito, sem virar mais um grupo perdido no '
            'celular.',
      ),
      (
        FamilyIcons.chatBubbleOutline,
        'Chat e presença',
        'Conversa, respostas e leitura em um só lugar, com a família certa.',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeading(
          kicker: 'O que cabe no Sião',
          title: 'Uma casa digital para a vida real da família.',
          description:
              'Menos ruído, mais presença. O Sião reúne o que a família '
              'guarda, organiza e vive junta, sem transformar a intimidade '
              'de vocês em conteúdo público.',
          palette: palette,
          text: text,
          wide: wide,
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 760 ? 2 : 1;
            const gap = 16.0;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final feature in features)
                  SizedBox(
                    width: width,
                    child: _FeatureCard(
                      icon: feature.$1,
                      title: feature.$2,
                      description: feature.$3,
                      palette: palette,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.palette,
  });

  final IconData icon;
  final String title;
  final String description;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return FamilyCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: palette.primary, size: 23),
          ),
          const SizedBox(height: 13),
          Text(
            title,
            style: TextStyle(
              color: palette.foreground,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            description,
            style: TextStyle(
              color: palette.muted,
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _PricingSection extends StatelessWidget {
  const _PricingSection({
    required this.wide,
    required this.palette,
    required this.text,
    required this.onCreate,
  });

  final bool wide;
  final AppPalette palette;
  final AppTextThemes text;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    const plans = [
      (
        'Free',
        'R\$ 0',
        'para sempre',
        'Comece sem pagar nada.',
        [
          'Funções essenciais',
          'Até 10 fotos',
          'Localização em tempo real',
        ],
        'Começar grátis',
        false,
      ),
      (
        'Mensal',
        'R\$ 30,00',
        'por mês',
        'Para viver o Sião sem limites.',
        [
          'Todas as funções liberadas',
          'Fotos sem limite',
          'Cancele quando quiser',
        ],
        'Criar conta e assinar',
        true,
      ),
      (
        'Anual',
        'R\$ 300,00',
        'por ano',
        'A melhor escolha para a família.',
        [
          'Todas as funções liberadas',
          'Fotos sem limite',
          'Melhor custo-benefício',
        ],
        'Criar conta e assinar',
        false,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeading(
          kicker: 'Planos',
          title: 'Comece grátis. Amplie quando fizer sentido.',
          description:
              'O plano Free cobre o essencial. Os planos mensal e anual '
              'liberam todas as funções e as fotos sem limite.',
          palette: palette,
          text: text,
          wide: wide,
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900 ? 3 : 1;
            const gap = 16.0;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final plan in plans)
                  SizedBox(
                    width: width,
                    child: _PlanCard(
                      title: plan.$1,
                      price: plan.$2,
                      cadence: plan.$3,
                      description: plan.$4,
                      features: plan.$5,
                      action: plan.$6,
                      highlighted: plan.$7,
                      palette: palette,
                      onCreate: onCreate,
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Text(
          'Planos e valores atuais do app.',
          style: TextStyle(color: palette.muted, fontSize: 13),
        ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.price,
    required this.cadence,
    required this.description,
    required this.features,
    required this.action,
    required this.highlighted,
    required this.palette,
    required this.onCreate,
  });

  final String title;
  final String price;
  final String cadence;
  final String description;
  final List<String> features;
  final String action;
  final bool highlighted;
  final AppPalette palette;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return FamilyCard(
      padding: const EdgeInsets.all(20),
      color: highlighted ? palette.bgEnd : null,
      borderColor: highlighted ? palette.primary.withValues(alpha: .55) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: palette.foreground,
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            price,
            style: TextStyle(
              color: palette.primary,
              fontSize: 28,
              fontWeight: FontWeight.w900,
              letterSpacing: -.5,
            ),
          ),
          Text(cadence, style: TextStyle(color: palette.muted)),
          const SizedBox(height: 8),
          Text(
            description,
            style: TextStyle(color: palette.muted, height: 1.4),
          ),
          const SizedBox(height: 16),
          for (final feature in features)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(FamilyIcons.check, color: palette.primary, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      feature,
                      style: TextStyle(
                        color: palette.foreground,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FamilyFilledButton(
              onPressed: onCreate,
              child: Text(action),
            ),
          ),
        ],
      ),
    );
  }
}

class _FaqSection extends StatelessWidget {
  const _FaqSection({
    required this.wide,
    required this.palette,
    required this.text,
  });

  final bool wide;
  final AppPalette palette;
  final AppTextThemes text;

  @override
  Widget build(BuildContext context) {
    const questions = [
      (
        'O que é o Sião?',
        'É um app para a família guardar memórias, organizar a rotina e '
            'conversar em um espaço privado. Fotos, cartas, listas, chat, '
            'localização, músicas e jogos ficam no mesmo lugar.',
      ),
      (
        'O Sião é oficial da Igreja?',
        'Não. O Sião é um projeto independente, sem vínculo ou endosso '
            'oficial da Igreja de Jesus Cristo dos Santos dos Últimos Dias.',
      ),
      (
        'É só para famílias SUD?',
        'O foco é o público SUD, com valores de família, história familiar, '
            'convênio e templo. Qualquer família que se identifique com esses '
            'valores pode usar.',
      ),
      (
        'Onde ficam as fotos e as memórias?',
        'Em armazenamento privado. Cada família vê apenas o próprio espaço, '
            'e o acesso à mídia usa links temporários. Não existe feed '
            'público.',
      ),
      (
        'Preciso instalar algo?',
        'Não. O Sião funciona no navegador e também tem aplicativo para '
            'Android. Os dois usam a mesma conta e o mesmo espaço da família.',
      ),
      (
        'Quanto custa?',
        'Há um plano Free e planos mensal e anual. Os valores atuais estão '
            'na seção de planos e dentro do app.',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeading(
          kicker: 'Dúvidas',
          title: 'O que costumam perguntar.',
          description:
              'Se a sua dúvida não estiver aqui, entre ou crie o espaço da '
              'sua família para conhecer o app.',
          palette: palette,
          text: text,
          wide: wide,
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 760 ? 2 : 1;
            const gap = 14.0;
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final question in questions)
                  SizedBox(
                    width: width,
                    child: _FaqCard(
                      question: question.$1,
                      answer: question.$2,
                      palette: palette,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FaqCard extends StatelessWidget {
  const _FaqCard({
    required this.question,
    required this.answer,
    required this.palette,
  });

  final String question;
  final String answer;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return FamilyCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question,
            style: TextStyle(
              color: palette.foreground,
              fontSize: 15.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            answer,
            style: TextStyle(
              color: palette.muted,
              height: 1.45,
              fontSize: 13.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _FinalCta extends StatelessWidget {
  const _FinalCta({
    required this.wide,
    required this.palette,
    required this.text,
    required this.onCreate,
    required this.onLogin,
  });

  final bool wide;
  final AppPalette palette;
  final AppTextThemes text;
  final VoidCallback onCreate;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return FamilyCard(
      padding: EdgeInsets.all(wide ? 30 : 22),
      color: palette.bgEnd,
      borderColor: palette.primary.withValues(alpha: .32),
      child: Column(
        children: [
          _Kicker('Comece pela sua família'),
          const SizedBox(height: 12),
          Semantics(
            header: true,
            child: Text(
              'O lugar de vocês já tem nome.',
              textAlign: TextAlign.center,
              style: text.display.copyWith(
                color: palette.foreground,
                fontSize: wide ? 32 : 26,
                height: 1.1,
                fontWeight: FontWeight.w700,
                letterSpacing: -.5,
              ),
            ),
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Text(
              'Crie o espaço da sua família ou abra o app para continuar '
              'de onde parou.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.muted,
                fontSize: 15,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              FamilyFilledButton.icon(
                onPressed: onCreate,
                icon: const Icon(FamilyIcons.personAddAlt1Outlined),
                label: const Text('Criar nosso espaço'),
              ),
              FamilyOutlinedButton.icon(
                onPressed: onLogin,
                icon: const Icon(FamilyIcons.login),
                label: const Text('Entrar no Sião'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'App religioso independente para famílias Santos dos Últimos Dias.',
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

class _LandingFooter extends StatelessWidget {
  const _LandingFooter({
    required this.palette,
    required this.onTerms,
    required this.onPrivacy,
  });

  final AppPalette palette;
  final VoidCallback onTerms;
  final VoidCallback onPrivacy;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Divider(color: palette.border.withValues(alpha: .75), height: 1),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 2,
          children: [
            Text(
              '© 2026 Sião',
              style: TextStyle(color: palette.muted, fontSize: 12),
            ),
            const SizedBox(width: 8),
            _FooterLink(label: 'Termos', onTap: onTerms),
            _FooterLink(label: 'Privacidade', onTap: onPrivacy),
          ],
        ),
      ],
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return FamilyTextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: palette.primary,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.kicker,
    required this.title,
    required this.description,
    required this.palette,
    required this.text,
    required this.wide,
  });

  final String kicker;
  final String title;
  final String description;
  final AppPalette palette;
  final AppTextThemes text;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Kicker(kicker),
        const SizedBox(height: 10),
        Semantics(
          header: true,
          child: Text(
            title,
            style: text.display.copyWith(
              color: palette.foreground,
              fontSize: wide ? 30 : 24,
              height: 1.12,
              fontWeight: FontWeight.w700,
              letterSpacing: -.5,
            ),
          ),
        ),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Text(
            description,
            style: TextStyle(
              color: palette.muted,
              fontSize: 15.5,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _Kicker extends StatelessWidget {
  const _Kicker(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 9,
      runSpacing: 4,
      children: [
        Container(
          width: 26,
          height: 1.5,
          color: palette.primary.withValues(alpha: .55),
        ),
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: palette.primary,
            fontSize: 11,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}
