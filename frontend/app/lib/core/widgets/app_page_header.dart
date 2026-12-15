import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_brand.dart';
import 'package:family_ui/family_ui.dart';

class AppHeaderActionsScope extends InheritedWidget {
  const AppHeaderActionsScope({
    super.key,
    required this.onNotifications,
    required this.onTheme,
    required this.notificationCount,
    required super.child,
  });

  final VoidCallback onNotifications;
  final VoidCallback onTheme;
  final int notificationCount;

  static AppHeaderActionsScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppHeaderActionsScope>();
  }

  @override
  bool updateShouldNotify(AppHeaderActionsScope oldWidget) {
    return onNotifications != oldWidget.onNotifications ||
        onTheme != oldWidget.onTheme ||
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
                    onPressed: mobileActions?.onNotifications,
                    count: mobileActions?.notificationCount ?? 0,
                    tooltip: 'Notificações',
                    semanticsLabel: (mobileActions?.notificationCount ?? 0) > 0
                        ? 'Notificações, ${mobileActions!.notificationCount} não lidas'
                        : 'Notificações',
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

        if (!desktop) {
          return Container(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(22),
              ),
              border: Border(
                bottom: BorderSide(color: palette.border),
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
    required this.count,
    required this.tooltip,
    required this.semanticsLabel,
  });

  final VoidCallback? onPressed;
  final int count;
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
              if (count > 0)
                Positioned(
                  right: -6,
                  top: -6,
                  child: _BadgeLabel(count: count),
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
                  child: const Icon(
                    FamilyIcons.notificationsOutlined,
                    size: 11,
                    color: Colors.white,
                  ),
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
