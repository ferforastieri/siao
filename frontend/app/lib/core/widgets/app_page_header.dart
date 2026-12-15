import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_brand.dart';
import 'package:family_ui/family_ui.dart';

class AppHeaderActionsScope extends InheritedWidget {
  const AppHeaderActionsScope({
    super.key,
    required this.onNotifications,
    required this.onTheme,
    required this.onProfile,
    required this.notificationCount,
    required super.child,
  });

  final VoidCallback onNotifications;
  final VoidCallback onTheme;
  final VoidCallback onProfile;
  final int notificationCount;

  static AppHeaderActionsScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppHeaderActionsScope>();
  }

  @override
  bool updateShouldNotify(AppHeaderActionsScope oldWidget) {
    return onNotifications != oldWidget.onNotifications ||
        onTheme != oldWidget.onTheme ||
        onProfile != oldWidget.onProfile ||
        notificationCount != oldWidget.notificationCount;
  }
}

class AppPageHeader extends StatelessWidget {
  const AppPageHeader({
    super.key,
    required this.title,
    required this.icon,
    this.subtitle,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.onBack,
    this.inlineAction = false,
    this.showBackButton = true,
    this.mobileSurface = false,
  });

  final String title;
  final IconData icon;
  final String? subtitle;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final VoidCallback? onBack;
  final bool inlineAction;
  final bool showBackButton;
  final bool mobileSurface;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final desktop = MediaQuery.sizeOf(context).width >= 860;
    final action = onAction == null || actionLabel == null
        ? null
        : inlineAction
            ? AppHeaderIconButton(
                onPressed: onAction!,
                icon: Icon(actionIcon ?? FamilyIcons.moreHoriz),
                tooltip: actionLabel!,
              )
            : FamilyButton(
                onPressed: onAction,
                label: actionLabel!,
                icon: actionIcon,
              );

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;
        final mobileActions =
            desktop ? null : AppHeaderActionsScope.maybeOf(context);
        final showBack = onBack != null && showBackButton;
        final leading = showBack
            ? AppHeaderIconButton(
                onPressed: onBack!,
                icon: const Icon(FamilyIcons.chevronLeft),
                tooltip: 'Voltar',
              )
            : desktop
                ? _PageIconBubble(
                    icon: icon,
                    palette: palette,
                    desktop: desktop,
                  )
                : _AppHeaderLogoButton(
                    onPressed: mobileActions?.onProfile,
                    icon: FamilyIcons.personOutline,
                    tooltip: 'Perfil',
                    semanticsLabel: 'Perfil',
                  );
        final titleRow = Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            leading,
            const SizedBox(width: 12),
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
                      fontSize: desktop ? 24 : 21,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.35,
                      height: 1.1,
                    ),
                  ),
                  if (!desktop && subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle!,
                      softWrap: true,
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (!desktop) ...[
              const SizedBox(width: 10),
              if (mobileActions != null)
                AppHeaderIconButton(
                  onPressed: mobileActions.onNotifications,
                  icon: _HeaderBadge(
                    count: mobileActions.notificationCount,
                    child: const Icon(FamilyIcons.notificationsOutlined),
                  ),
                  tooltip: 'Notificações',
                ),
            ],
          ],
        );

        final content = action == null
            ? titleRow
            : compact && !inlineAction
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      titleRow,
                      const SizedBox(height: 10),
                      action,
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: titleRow),
                      const SizedBox(width: 12),
                      action,
                    ],
                  );

        if (!desktop && mobileSurface) {
          return Container(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(22),
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.primary.withValues(alpha: .12),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: content,
          );
        }

        return Container(
          padding: const EdgeInsets.fromLTRB(0, 2, 0, 14),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: palette.border.withValues(alpha: .45),
              ),
            ),
          ),
          child: content,
        );
      },
    );
  }
}

class _AppHeaderLogoButton extends StatelessWidget {
  const _AppHeaderLogoButton({
    required this.onPressed,
    required this.icon,
    required this.tooltip,
    required this.semanticsLabel,
  });

  final VoidCallback? onPressed;
  final IconData icon;
  final String tooltip;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: semanticsLabel,
        child: InkResponse(
          onTap: onPressed,
          radius: 28,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: palette.card.withValues(alpha: .92),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: palette.primary.withValues(alpha: .22),
                  ),
                ),
                child: const ClipOval(
                  child: AppBrandLogo(fit: BoxFit.cover),
                ),
              ),
              Positioned(
                right: -3,
                bottom: -2,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: palette.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: palette.card, width: 1.5),
                  ),
                  child: Icon(icon, size: 12, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageIconBubble extends StatelessWidget {
  const _PageIconBubble({
    required this.icon,
    required this.palette,
    required this.desktop,
  });

  final IconData icon;
  final AppPalette palette;
  final bool desktop;

  @override
  Widget build(BuildContext context) {
    final size = desktop ? 46.0 : 44.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.primary.withValues(alpha: .18),
            palette.primary.withValues(alpha: .08),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.primary.withValues(alpha: .18)),
      ),
      child: Icon(icon, color: palette.primary, size: desktop ? 23 : 22),
    );
  }
}

class _HeaderBadge extends StatelessWidget {
  const _HeaderBadge({required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          right: -8,
          top: -8,
          child: _BadgeLabel(count: count),
        ),
      ],
    );
  }
}

class _BadgeLabel extends StatelessWidget {
  const _BadgeLabel({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final text = count > 99 ? '99+' : count.toString();
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Container(
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: palette.primary,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
    );
  }
}

class AppHeaderIconButton extends StatelessWidget {
  const AppHeaderIconButton({
    super.key,
    required this.onPressed,
    required this.icon,
    required this.tooltip,
  });

  final VoidCallback onPressed;
  final Widget icon;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.primary.withValues(alpha: .10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: palette.primary.withValues(alpha: .16)),
        ),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: IconTheme(
            data: IconThemeData(color: palette.foreground, size: 21),
            child: SizedBox(
              width: 40,
              height: 40,
              child: Center(child: icon),
            ),
          ),
        ),
      ),
    );
  }
}
