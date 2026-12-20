import 'dart:async';
import '../../../core/widgets/app_brand.dart';

import 'package:flutter/material.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/chat/chat_controller.dart';
import '../../../core/notifications/notifications_controller.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/home_scene.dart';
import '../../../core/widgets/love_background.dart';
import '../../../data/models.dart';
import 'package:family_ui/family_ui.dart';
import '../../auth/presentation/auth_sheet.dart';
import '../../notifications/presentation/notifications_sheet.dart';
import '../../music/presentation/music_host.dart';

class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.auth,
    required this.notifications,
    required this.chat,
    required this.theme,
    required this.child,
    required this.currentLocation,
    required this.toast,
  });

  final AuthController auth;
  final NotificationsController notifications;
  final ChatController chat;
  final ThemeController theme;
  final Widget child;
  final String currentLocation;
  final ToastController toast;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([notifications, chat]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 860;
          final palette = Theme.of(context).extension<AppPalette>()!;
          final footerItems = resolveFooterItems(auth.user);
          final chatInFooter = footerItems.contains('chat');
          final showChat = (auth.user?.showChatIcon ?? true) && !chatInFooter;
          final showNotifications = auth.user?.showNotifications ?? true;
          return Scaffold(
            backgroundColor: palette.bgStart,
            appBar: wide ? _buildDesktopAppBar(context) : null,
            body: Builder(
              builder: (shellContext) => AppHeaderActionsScope(
                onNotifications: () => _openNotificationsSheet(shellContext),
                onChat: () => _openChat(shellContext),
                onHome: () => shellContext.openAppRoute('/inicio'),
                onTheme: () => _openThemeSheet(shellContext),
                notificationCount: notifications.badgeCount,
                chatUnreadCount:
                    auth.user == null || auth.user!.canAccess('chat')
                        ? chat.unreadCount
                        : 0,
                showChat: showChat,
                showNotifications: showNotifications,
                child: MusicHostLayer(
                  currentLocation: currentLocation,
                  child: child,
                ),
              ),
            ),
            bottomNavigationBar: wide
                ? null
                : ColoredBox(
                    color: loveBackgroundBottomColor(context),
                    child: _MobileBottomNavigation(
                      auth: auth,
                      chatUnreadCount: chat.unreadCount,
                      currentLocation: currentLocation,
                      onLogin: () => _openLogin(context),
                    ),
                  ),
          );
        },
      ),
    );
  }

  PreferredSizeWidget _buildDesktopAppBar(BuildContext context) {
    final chatInFooter = resolveFooterItems(auth.user).contains('chat');
    final showChat = (auth.user?.showChatIcon ?? true) && !chatInFooter;
    final showNotifications = auth.user?.showNotifications ?? true;
    return AppBar(
      toolbarHeight: 92,
      titleSpacing: 0,
      leadingWidth: 0,
      leading: const SizedBox.shrink(),
      title: Stack(
        alignment: Alignment.center,
        children: [
          _DesktopMainNavigation(
            auth: auth,
            chatUnreadCount: chat.unreadCount,
            currentLocation: currentLocation,
            onLogin: () => _openLogin(context),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 16),
              child: showChat
                  ? AppHeaderIconButton(
                      onPressed: () => _openChat(context),
                      icon: _BadgeIcon(
                        count: auth.user == null || auth.user!.canAccess('chat')
                            ? chat.unreadCount
                            : 0,
                        child: const Icon(FamilyIcons.chatBubbleOutline),
                      ),
                      tooltip: 'Conversas',
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showNotifications)
                  IconButton(
                    onPressed: () => _openNotificationsSheet(context),
                    icon: _BadgeIcon(
                      count: notifications.badgeCount,
                      child: const Icon(FamilyIcons.notificationsOutlined),
                    ),
                    tooltip: 'Notificações',
                  ),
                const SizedBox(width: 14),
              ],
            ),
          ),
        ],
      ),
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1),
      ),
    );
  }

  void _openLogin(BuildContext context) {
    showAppSheet<void>(
      context: context,
      builder: (context) => AuthSheet(auth: auth, toast: toast),
    );
  }

  void _openChat(BuildContext context) {
    final user = auth.user;
    if (user == null) {
      _openLogin(context);
      return;
    }
    if (!user.canAccess('chat')) {
      toast.error('Seu perfil não tem acesso às conversas.');
      return;
    }
    context.openAppRoute('/chat');
  }

  void _openThemeSheet(BuildContext context) {
    showAppSheet<void>(
      context: context,
      builder: (_) => _ThemeSheet(theme: theme, toast: toast),
    );
  }

  void _openNotificationsSheet(BuildContext context) {
    unawaited(notifications.markAllRead());
    showAppSheet<void>(
      context: context,
      builder: (_) => NotificationsSheet(notifications: notifications),
    );
  }
}

class _DesktopMainNavigation extends StatelessWidget {
  const _DesktopMainNavigation({
    required this.auth,
    required this.chatUnreadCount,
    required this.currentLocation,
    required this.onLogin,
  });

  final AuthController auth;
  final int chatUnreadCount;
  final String currentLocation;
  final VoidCallback onLogin;

  Widget _item(
    BuildContext context,
    String key, {
    required AppUser? user,
    required bool canContent,
    required bool canChat,
  }) {
    switch (key) {
      case 'sud':
        return _DesktopNavPill(
          icon: Icons.temple_hindu_outlined,
          selectedIcon: Icons.temple_hindu,
          label: 'SUD',
          selected: currentLocation == '/sud',
          onTap: () {
            if (user == null) {
              onLogin();
            } else {
              context.openAppRoute('/sud');
            }
          },
        );
      case 'chat':
        return _DesktopNavPill(
          icon: FamilyIcons.chatBubbleOutline,
          selectedIcon: FamilyIcons.chatBubbleOutline,
          label: 'Chat',
          badgeCount: canChat ? chatUnreadCount : 0,
          selected: currentLocation == '/chat',
          onTap: () {
            if (user == null) {
              onLogin();
            } else if (user.canAccess('chat')) {
              context.openAppRoute('/chat');
            }
          },
        );
      case 'notas':
        return _DesktopNavPill(
          icon: FamilyIcons.stickyNote2Outlined,
          selectedIcon: FamilyIcons.stickyNote2Outlined,
          label: 'Notas',
          selected: currentLocation == '/notas',
          onTap: () {
            if (user == null) {
              onLogin();
            } else if (user.canAccess('notas')) {
              context.openAppRoute('/notas');
            }
          },
        );
      case 'memorias':
        return _DesktopNavPill(
          icon: FamilyIcons.photoAlbumOutlined,
          selectedIcon: FamilyIcons.photoAlbumOutlined,
          label: 'Memórias',
          selected: currentLocation == '/conteudo' ||
              currentLocation == '/galeria' ||
              currentLocation == '/playlist',
          onTap: () {
            if (user == null) {
              onLogin();
            } else if (canContent) {
              context.openAppRoute('/conteudo');
            }
          },
        );
      case 'localizacao':
        return _DesktopNavPill(
          icon: FamilyIcons.locationOnOutlined,
          selectedIcon: FamilyIcons.locationOn,
          label: 'Localização',
          selected: currentLocation == '/localizacao',
          onTap: () {
            if (user == null) {
              onLogin();
            } else if (user.canAccess('localizacao')) {
              context.openAppRoute('/localizacao');
            }
          },
        );
      case 'perfil':
        return _DesktopNavPill(
          icon: FamilyIcons.personOutline,
          selectedIcon: FamilyIcons.person,
          label: 'Perfil',
          selected: currentLocation == '/perfil' ||
              currentLocation == '/plano' ||
              currentLocation.startsWith('/admin'),
          onTap: () {
            if (user == null) {
              onLogin();
            } else {
              context.openAppRoute('/perfil');
            }
          },
        );
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = auth.user;
    final canPhotos = user == null || user.canAccess('memorias');
    final canMusic = user == null || user.canAccess('playlist');
    final canChat = user == null || user.canAccess('chat');
    final canContent = canPhotos || canMusic;
    final items = resolveFooterItems(user);
    final leftCount = (items.length + 1) ~/ 2;
    final left = items.take(leftCount).toList();
    final right = items.skip(leftCount).toList();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 700),
      child: Row(
        children: [
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                for (final key in left)
                  Flexible(
                    child: _item(
                      context,
                      key,
                      user: user,
                      canContent: canContent,
                      canChat: canChat,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _DesktopHomeLogo(
              selected: currentLocation == '/inicio',
              onTap: () => context.openAppRoute('/inicio'),
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                for (final key in right)
                  Flexible(
                    child: _item(
                      context,
                      key,
                      user: user,
                      canContent: canContent,
                      canChat: canChat,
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

class _DesktopHomeLogo extends StatelessWidget {
  const _DesktopHomeLogo({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Tooltip(
      message: 'Início',
      child: Semantics(
        button: true,
        label: 'Início',
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 54,
            height: 54,
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: palette.card,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? palette.primary : palette.border,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: palette.primary.withValues(alpha: .16),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const AppBrandLogo(fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}

class _DesktopNavPill extends StatelessWidget {
  const _DesktopNavPill({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final color = selected ? palette.primary : palette.foreground;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FamilyTextButton.icon(
        onPressed: onTap,
        icon: _BadgeIcon(
          count: badgeCount,
          child: Icon(selected ? selectedIcon : icon, size: 20),
        ),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        style: TextButton.styleFrom(
          foregroundColor: color,
          backgroundColor:
              selected ? palette.primary.withValues(alpha: .08) : null,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
        ),
      ),
    );
  }
}

class _ThemeSheet extends StatelessWidget {
  const _ThemeSheet({required this.theme, required this.toast});

  final ThemeController theme;
  final ToastController toast;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: theme,
      builder: (context, _) {
        final palette = Theme.of(context).extension<AppPalette>()!;
        return SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Aparência',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.primary,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Estas preferências são só suas e acompanham sua conta.',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.muted, height: 1.35),
              ),
              const SizedBox(height: 20),
              Text(
                'Cor',
                style: TextStyle(
                  color: palette.foreground,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final option in themePrimaryOptions)
                    InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () {
                        theme.setPrimary(option.color);
                        toast.success(
                            'Cor ${option.label.toLowerCase()} ativada.');
                      },
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: option.color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: theme.primary.toARGB32() ==
                                    option.color.toARGB32()
                                ? palette.foreground
                                : Colors.white,
                            width: 2,
                          ),
                        ),
                        child:
                            theme.primary.toARGB32() == option.color.toARGB32()
                                ? const Icon(FamilyIcons.check,
                                    color: Colors.white, size: 18)
                                : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Cenário da Home',
                style: TextStyle(
                  color: palette.foreground,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final option in HomeScene.values)
                    FamilyChip(
                      label: option.label,
                      icon: option.icon,
                      selected: theme.scene == option,
                      onTap: () {
                        theme.setScene(option);
                        toast.success(
                            'Cenário ${option.label.toLowerCase()} ativado.');
                      },
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Fonte',
                style: TextStyle(
                  color: palette.foreground,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<AppFontChoice>(
                segments: const [
                  ButtonSegment(
                    value: AppFontChoice.moderna,
                    label: Text('Moderna'),
                  ),
                  ButtonSegment(
                    value: AppFontChoice.logo,
                    label: Text('Clássica'),
                  ),
                ],
                selected: {theme.font},
                onSelectionChanged: (value) {
                  theme.setFont(value.first);
                  toast.success('Fonte atualizada.');
                },
              ),
              const SizedBox(height: 18),
              Text(
                'Modo',
                style: TextStyle(
                  color: palette.foreground,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(FamilyIcons.lightModeOutlined),
                    label: Text('Claro'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(FamilyIcons.darkModeOutlined),
                    label: Text('Escuro'),
                  ),
                ],
                selected: {theme.mode},
                onSelectionChanged: (value) {
                  theme.setMode(value.first);
                  toast.success(
                    value.first == ThemeMode.dark
                        ? 'Modo escuro ativado.'
                        : 'Modo claro ativado.',
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MobileBottomNavigation extends StatelessWidget {
  const _MobileBottomNavigation({
    required this.auth,
    required this.chatUnreadCount,
    required this.currentLocation,
    required this.onLogin,
  });

  final AuthController auth;
  final int chatUnreadCount;
  final String currentLocation;
  final VoidCallback onLogin;

  Widget _item(
    BuildContext context,
    String key, {
    required AppUser? user,
    required bool canContent,
  }) {
    switch (key) {
      case 'sud':
        return _MobileNavButton(
          icon: Icons.temple_hindu_outlined,
          selectedIcon: Icons.temple_hindu,
          label: 'SUD',
          selected: currentLocation == '/sud',
          onTap: () {
            if (user == null) {
              onLogin();
            } else {
              context.openAppRoute('/sud');
            }
          },
        );
      case 'chat':
        return _MobileNavButton(
          icon: FamilyIcons.chatBubbleOutline,
          selectedIcon: FamilyIcons.chatBubbleOutline,
          label: 'Chat',
          badgeCount:
              user == null || user.canAccess('chat') ? chatUnreadCount : 0,
          selected: currentLocation == '/chat',
          onTap: () {
            if (user == null) {
              onLogin();
            } else if (user.canAccess('chat')) {
              context.openAppRoute('/chat');
            }
          },
        );
      case 'notas':
        return _MobileNavButton(
          icon: FamilyIcons.stickyNote2Outlined,
          selectedIcon: FamilyIcons.stickyNote2Outlined,
          label: 'Notas',
          selected: currentLocation == '/notas',
          onTap: () {
            if (user == null) {
              onLogin();
            } else if (user.canAccess('notas')) {
              context.openAppRoute('/notas');
            }
          },
        );
      case 'memorias':
        return _MobileNavButton(
          icon: FamilyIcons.photoAlbumOutlined,
          selectedIcon: FamilyIcons.photoAlbumOutlined,
          label: 'Memórias',
          selected: currentLocation == '/conteudo' ||
              currentLocation == '/galeria' ||
              currentLocation == '/playlist',
          onTap: () {
            if (user == null) {
              onLogin();
            } else if (canContent) {
              context.openAppRoute('/conteudo');
            }
          },
        );
      case 'localizacao':
        return _MobileNavButton(
          icon: FamilyIcons.locationOnOutlined,
          selectedIcon: FamilyIcons.locationOn,
          label: 'Localização',
          selected: currentLocation == '/localizacao',
          onTap: () {
            if (user == null) {
              onLogin();
            } else if (user.canAccess('localizacao')) {
              context.openAppRoute('/localizacao');
            }
          },
        );
      case 'perfil':
        return _MobileNavButton(
          icon: FamilyIcons.personOutline,
          selectedIcon: FamilyIcons.person,
          label: 'Perfil',
          selected: currentLocation == '/perfil' ||
              currentLocation == '/plano' ||
              currentLocation.startsWith('/admin'),
          onTap: () {
            if (user == null) {
              onLogin();
            } else {
              context.openAppRoute('/perfil');
            }
          },
        );
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final user = auth.user;
    final canPhotos = user == null || user.canAccess('memorias');
    final canMusic = user == null || user.canAccess('playlist');
    final canContent = canPhotos || canMusic;
    final items = resolveFooterItems(user);
    final leftCount = (items.length + 1) ~/ 2;
    final left = items.take(leftCount).toList();
    final right = items.skip(leftCount).toList();
    return SafeArea(
      top: false,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            border: Border(top: BorderSide(color: palette.border)),
            boxShadow: [
              BoxShadow(
                color: palette.primary.withValues(alpha: .12),
                blurRadius: 18,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          child: SizedBox(
            height: 76,
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      for (final key in left)
                        Expanded(
                          child: _item(
                            context,
                            key,
                            user: user,
                            canContent: canContent,
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 72,
                  child: Center(
                    child: Tooltip(
                      message: 'Início',
                      child: Semantics(
                        button: true,
                        label: 'Início',
                        child: InkWell(
                          onTap: () {
                            if (user == null) {
                              onLogin();
                            } else {
                              context.openAppRoute('/inicio');
                            }
                          },
                          customBorder: const CircleBorder(),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 58,
                            height: 58,
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: palette.card,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: currentLocation == '/inicio'
                                    ? palette.primary
                                    : palette.border,
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: palette.primary.withValues(alpha: .14),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const AppBrandLogo(fit: BoxFit.contain),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Row(
                    children: [
                      for (final key in right)
                        Expanded(
                          child: _item(
                            context,
                            key,
                            user: user,
                            canContent: canContent,
                          ),
                        ),
                    ],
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

class _MobileNavButton extends StatelessWidget {
  const _MobileNavButton({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final color = selected ? palette.primary : palette.muted;
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _BadgeIcon(
              count: badgeCount,
              child: Icon(
                selected ? selectedIcon : icon,
                color: color,
                size: 23,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 10,
                height: 1.05,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BadgeIcon extends StatelessWidget {
  const _BadgeIcon({required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return child;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(right: -7, top: -7, child: _BadgeLabel(count: count)),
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
        border: Border.all(color: palette.card, width: 1.5),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        style: TextStyle(
          color: palette.onPrimary,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
    );
  }
}
