import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_brand.dart';
import 'package:family_ui/family_ui.dart';

class AppHeaderActionsScope extends InheritedWidget {
  const AppHeaderActionsScope({
    super.key,
    required this.onNotifications,
    required this.onChat,
    required this.onHome,
    required this.onTheme,
    required this.notificationCount,
    required this.chatUnreadCount,
    this.showChat = true,
    this.showNotifications = true,
    required super.child,
  });

  final VoidCallback onNotifications;
  final VoidCallback onChat;
  final VoidCallback onHome;
  final VoidCallback onTheme;
  final int notificationCount;
  final int chatUnreadCount;
  final bool showChat;
  final bool showNotifications;

  static AppHeaderActionsScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AppHeaderActionsScope>();
  }

  @override
  bool updateShouldNotify(AppHeaderActionsScope oldWidget) {
    return onNotifications != oldWidget.onNotifications ||
        onChat != oldWidget.onChat ||
        onHome != oldWidget.onHome ||
        onTheme != oldWidget.onTheme ||
        notificationCount != oldWidget.notificationCount ||
        chatUnreadCount != oldWidget.chatUnreadCount ||
        showChat != oldWidget.showChat ||
        showNotifications != oldWidget.showNotifications;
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
                : AppHeaderLogoButton(
                    onPressed: mobileActions?.onHome ?? () {},
                    tooltip: 'Início',
                    semanticsLabel: 'Início',
                  );
        final chatAction =
            !desktop && mobileActions != null && mobileActions.showChat
                ? AppHeaderIconButton(
                    onPressed: mobileActions.onChat,
                    icon: _HeaderBadge(
                      count: mobileActions.chatUnreadCount,
                      child: const Icon(FamilyIcons.chatBubbleOutline),
                    ),
                    tooltip: 'Conversas',
                  )
                : null;
        final notification =
            !desktop && mobileActions != null && mobileActions.showNotifications
                ? AppHeaderIconButton(
                    onPressed: mobileActions.onNotifications,
                    icon: _HeaderBadge(
                      count: mobileActions.notificationCount,
                      child: const Icon(FamilyIcons.notificationsOutlined),
                    ),
                    tooltip: 'Notificações',
                  )
                : null;
        final titleBlock = Expanded(
          child: Row(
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
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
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
          ),
        );
        final trailingActions = <Widget>[
          if (chatAction != null) chatAction,
          if (notification != null) notification,
        ];
        final titleRow = Row(
          children: [
            titleBlock,
            for (final trailing in trailingActions) ...[
              const SizedBox(width: 8),
              trailing,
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
                      titleBlock,
                      const SizedBox(width: 8),
                      action,
                      for (final trailing in trailingActions) ...[
                        const SizedBox(width: 8),
                        trailing,
                      ],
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

class AppHeaderLogoButton extends StatelessWidget {
  const AppHeaderLogoButton({
    super.key,
    required this.onPressed,
    required this.tooltip,
    required this.semanticsLabel,
  });

  final VoidCallback onPressed;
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
                width: 40,
                height: 40,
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
                  child: const Icon(
                    FamilyIcons.home,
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
