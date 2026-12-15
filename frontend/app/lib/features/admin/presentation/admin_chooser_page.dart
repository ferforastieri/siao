import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_fixed_header_scroll_view.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../core/widgets/love_background.dart';

class AdminChooserPage extends StatelessWidget {
  const AdminChooserPage({super.key, required this.auth});

  final AuthController auth;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final user = auth.user;
    final canFamily = user?.isAdmin == true;
    final canSite = user?.isPlatformAdmin == true;
    return LoveBackground(
      child: AppFixedHeaderScrollView(
        header: const AppPageHeader(
          title: 'Administração',
          subtitle: 'Escolha o que você quer administrar.',
          icon: FamilyIcons.adminPanelSettingsOutlined,
        ),
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (canFamily)
                  _AdminChoiceCard(
                    icon: FamilyIcons.homeWorkOutlined,
                    title: 'Administrar família',
                    description:
                        'Membros, convites, logo, notificações, jogos, estatísticas e Home.',
                    onTap: () => context.openAppRoute('/admin/familia'),
                  ),
                if (canFamily && canSite) const SizedBox(height: 14),
                if (canSite)
                  _AdminChoiceCard(
                    icon: FamilyIcons.adminPanelSettingsOutlined,
                    title: 'Administrar site',
                    description:
                        'Famílias cadastradas, logo global, termos de uso e privacidade.',
                    onTap: () => context.openAppRoute('/admin/site'),
                  ),
                const SizedBox(height: 18),
                Text(
                  'As opções de cada área ficam separadas para facilitar a gestão.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 12.5,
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

class _AdminChoiceCard extends StatelessWidget {
  const _AdminChoiceCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return FamilyCard(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      borderColor: palette.primary.withValues(alpha: .24),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  palette.primary.withValues(alpha: .20),
                  palette.primary.withValues(alpha: .08),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: palette.primary.withValues(alpha: .20),
              ),
            ),
            child: Icon(icon, color: palette.primary, size: 27),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: text.display.copyWith(
                    color: palette.foreground,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: .10),
              shape: BoxShape.circle,
            ),
            child: Icon(
              FamilyIcons.chevronRight,
              color: palette.primary,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}
