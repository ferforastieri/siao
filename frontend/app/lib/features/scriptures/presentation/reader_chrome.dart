import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../core/widgets/love_background.dart';
import '../../../core/widgets/skeleton.dart';

class ReaderScaffold extends StatelessWidget {
  const ReaderScaffold({
    required this.title,
    required this.subtitle,
    required this.onBack,
    required this.child,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;
  final Widget child;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 860;
    final content = SafeArea(
      bottom: false,
      child: Column(
        children: [
          AppPageHeader(
            title: title,
            subtitle: subtitle,
            icon: FamilyIcons.menuBookOutlined,
            onBack: onBack,
            actionLabel: actionLabel,
            actionIcon: actionIcon,
            inlineAction: true,
            onAction: onAction,
          ),
          Expanded(child: child),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LoveBackground(
        child: desktop
            ? Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: content,
                  ),
                ),
              )
            : content,
      ),
    );
  }
}

class ReaderSkeleton extends StatelessWidget {
  const ReaderSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 240, height: 28, borderRadius: 10),
                SizedBox(height: 10),
                SkeletonBox(width: 170, height: 16, borderRadius: 8),
                SizedBox(height: 24),
                SkeletonBox(width: 110, height: 15, borderRadius: 8),
                SizedBox(height: 12),
                SkeletonBox(
                    width: double.infinity, height: 14, borderRadius: 8),
                SizedBox(height: 8),
                SkeletonBox(width: 280, height: 14, borderRadius: 8),
                SizedBox(height: 28),
                SkeletonBox(
                    width: double.infinity, height: 18, borderRadius: 8),
                SizedBox(height: 12),
                SkeletonBox(
                    width: double.infinity, height: 18, borderRadius: 8),
                SizedBox(height: 12),
                SkeletonBox(
                    width: double.infinity, height: 18, borderRadius: 8),
                SizedBox(height: 12),
                SkeletonBox(width: 220, height: 18, borderRadius: 8),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class ReaderError extends StatelessWidget {
  const ReaderError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              FamilyIcons.errorOutline,
              color: palette.primary,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              'Não foi possível carregar o conteúdo agora.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.foreground,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 14),
            FamilyButton(
              label: 'Tentar de novo',
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}
