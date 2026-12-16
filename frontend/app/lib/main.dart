import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'core/auth/auth_controller.dart';
import 'core/chat/chat_controller.dart';
import 'core/location/location_controller.dart';
import 'core/music/music_playback_controller.dart';
import 'core/notifications/notifications_controller.dart';
import 'core/query/app_query_provider.dart';
import 'core/socket/socket_client.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'core/toast/toast_controller.dart';
import 'core/toast/toast_overlay.dart';
import 'core/update/update_checker.dart';
import 'core/widgets/app_brand.dart';
import 'core/widgets/app_scroll_behavior.dart';
import 'data/family_repository.dart';
import 'features/shell/presentation/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PaintingBinding.instance.imageCache.maximumSize = 200;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 64 << 20;
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarContrastEnforced: false,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  final socket = SocketClient();
  final auth = AuthController(socket);
  final repository = FamilyRepository(socket);
  final chat = ChatController(socket, repository);
  final notifications = NotificationsController(socket);
  final location = LocationController(socket, auth);
  final theme = ThemeController();
  final toast = ToastController();
  final updateChecker = UpdateChecker(toast: toast);
  final queryReset = ValueNotifier(0);
  String? lastSessionKey;
  String? lastPreferencesUserId;
  await auth.restoreCachedUser();
  await theme.bootstrap();
  runApp(AppQueryProvider(
    resetListenable: queryReset,
    child: MyFamilyApp(
        auth: auth,
        notifications: notifications,
        chat: chat,
        theme: theme,
        toast: toast,
        location: location,
        repository: repository,
        updateChecker: updateChecker),
  ));

  if (UpdateChecker.supportsApkUpdates) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(updateChecker.check());
    });
  }

  var protectedServicesStarted = false;
  Future<void> startProtectedServices() async {
    if (auth.user == null) return;
    if (protectedServicesStarted) return;
    protectedServicesStarted = true;
    unawaited(notifications.bootstrap().catchError((_) {}));
    unawaited(location.bootstrap().catchError((_) {}));
    unawaited(chat.bootstrap().catchError((_) {}));
  }

  theme.savePreferences = ({
    String? primaryColor,
    String? fontFamily,
    String? themeMode,
    String? homeScene,
  }) =>
      repository
          .updatePreferences(
            primaryColor: primaryColor,
            fontFamily: fontFamily,
            themeMode: themeMode,
            homeScene: homeScene,
          )
          .then((_) {});

  auth.beforeSignOut = () async {
    await notifications.unsubscribeCurrentDevice();
  };

  auth.addListener(() {
    final user = auth.user;
    final sessionKey =
        user == null ? null : '${user.id}:${user.tenantKey ?? ''}';
    if (sessionKey != lastSessionKey) {
      lastSessionKey = sessionKey;
      if (user == null) {
        protectedServicesStarted = false;
        theme.reset();
      }
      queryReset.value++;
      chat.reset();
      notifications.reset();
      if (user != null) unawaited(startProtectedServices());
    }
    final userId = user?.id;
    if (userId != lastPreferencesUserId) {
      lastPreferencesUserId = userId;
      if (userId != null) {
        unawaited(
          repository
              .getPreferences()
              .then(theme.applyPreferences)
              .catchError((_) {}),
        );
      }
    }
  });

  Future<void>(() async {
    await auth.bootstrap();
    unawaited(startProtectedServices());
  }).catchError((_) {});
}

class MyFamilyApp extends StatefulWidget {
  const MyFamilyApp({
    super.key,
    required this.auth,
    required this.notifications,
    required this.chat,
    required this.theme,
    required this.toast,
    required this.location,
    required this.repository,
    this.updateChecker,
  });

  final AuthController auth;
  final NotificationsController notifications;
  final ChatController chat;
  final ThemeController theme;
  final ToastController toast;
  final LocationController location;
  final FamilyRepository repository;
  final UpdateChecker? updateChecker;

  @override
  State<MyFamilyApp> createState() => _MyFamilyAppState();
}

class _MyFamilyAppState extends State<MyFamilyApp> {
  late final GoRouter _router;
  late final MusicPlaybackController _music;
  ThemeData? _cachedTheme;
  (ThemeMode, AppFontChoice, int, ThemeColorChoice)? _cachedThemeKey;

  @override
  void initState() {
    super.initState();
    _music = MusicPlaybackController(
      widget.auth.socket,
      widget.auth,
      widget.toast,
    );
    _router = buildRouter(
      widget.auth,
      widget.notifications,
      widget.chat,
      widget.theme,
      widget.toast,
      widget.repository,
      widget.location,
      widget.updateChecker,
    );
  }

  @override
  void dispose() {
    _music.dispose();
    super.dispose();
  }

  ThemeData _themeFor(ThemeController themes) {
    final key = (
      themes.mode,
      themes.font,
      themes.primary.toARGB32(),
      themes.color,
    );
    if (_cachedTheme == null || _cachedThemeKey != key) {
      _cachedThemeKey = key;
      _cachedTheme = buildAppTheme(
        color: themes.color,
        mode: themes.mode,
        font: themes.font,
        primary: themes.primary,
      );
    }
    return _cachedTheme!;
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    final themes = widget.theme;
    final toast = widget.toast;
    return ListenableBuilder(
      listenable: Listenable.merge([auth, themes]),
      builder: (context, _) {
        return AppBrandScope(
          auth: auth,
          child: MusicScope(
            controller: _music,
            child: MaterialApp.router(
              title: 'Sião',
              debugShowCheckedModeBanner: false,
              scrollBehavior: const AppScrollBehavior(),
              theme: _themeFor(themes),
              routerConfig: _router,
              builder: (context, child) => _AppTextScale(
                child: ToastOverlay(
                  controller: toast,
                  child: _SystemSafeArea(
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AppTextScale extends StatelessWidget {
  const _AppTextScale({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final textScaler = mediaQuery.textScaler.clamp(
      minScaleFactor: .9,
      maxScaleFactor: 1.3,
    );
    return MediaQuery(
      data: mediaQuery.copyWith(textScaler: textScaler),
      child: child,
    );
  }
}

class _SystemSafeArea extends StatelessWidget {
  const _SystemSafeArea({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final brightness = Theme.of(context).brightness;
    final overlayStyle = brightness == Brightness.dark
        ? SystemUiOverlayStyle.light.copyWith(
            statusBarColor: palette.bgStart,
            systemNavigationBarColor: palette.card,
            systemNavigationBarDividerColor: palette.card,
            systemStatusBarContrastEnforced: false,
            systemNavigationBarContrastEnforced: false,
          )
        : SystemUiOverlayStyle.dark.copyWith(
            statusBarColor: palette.bgStart,
            systemNavigationBarColor: palette.card,
            systemNavigationBarDividerColor: palette.card,
            systemStatusBarContrastEnforced: false,
            systemNavigationBarContrastEnforced: false,
          );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: palette.bgStart),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: MediaQuery.of(context).padding.bottom,
            child: ColoredBox(color: palette.card),
          ),
          SafeArea(
            top: true,
            bottom: true,
            left: false,
            right: false,
            child: child,
          ),
        ],
      ),
    );
  }
}
