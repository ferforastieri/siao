import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../auth/auth_controller.dart';
import '../auth/authenticated_media.dart';
import '../config/app_config.dart';
import '../theme/app_theme.dart';
import 'family_icon.dart';

/// Bumped after the global platform logo is changed, so every visible logo
/// gets a fresh URL without restarting the app.
final ValueNotifier<int> brandGlobalVersion = ValueNotifier<int>(0);

class AppBrandScope extends InheritedNotifier<AuthController> {
  const AppBrandScope({
    super.key,
    required AuthController auth,
    required super.child,
  }) : super(notifier: auth);

  static AuthController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AppBrandScope>()
        ?.notifier;
  }
}

class AppBrandLogo extends StatelessWidget {
  const AppBrandLogo({
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
  });

  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: brandGlobalVersion,
      builder: (context, _, __) {
        final user = AppBrandScope.maybeOf(context)?.user;
        final isFamilyLogo = user != null;
        if (isFamilyLogo && !user.hasTenantLogo) {
          final option = familyIconOption(user.familyIcon);
          if (option != null) {
            final palette = Theme.of(context).extension<AppPalette>();
            return _FamilyIconBrandMark(
              icon: option.icon,
              color: palette?.primary ?? Theme.of(context).colorScheme.primary,
              width: width,
              height: height,
            );
          }
        }
        final fallback = Image.asset(
          'assets/brand/family-logo.png',
          width: width,
          height: height,
          fit: fit,
        );
        if (!AppConfig.hasApiBaseUrl) return fallback;
        final version = isFamilyLogo
            ? '?v=${user.tenantLogoVersion ?? 0}'
            : '?v=${brandGlobalVersion.value}';
        final path = isFamilyLogo
            ? '/tenant/branding/logo$version'
            : '/public/branding/logo$version';
        return Image.network(
          AppConfig.apiUri(path).toString(),
          width: width,
          height: height,
          cacheWidth: 512,
          fit: fit,
          headers: isFamilyLogo ? authenticatedMediaHeaders() : null,
          errorBuilder: (context, error, stackTrace) => fallback,
        );
      },
    );
  }
}

class _FamilyIconBrandMark extends StatelessWidget {
  const _FamilyIconBrandMark({
    required this.icon,
    required this.color,
    this.width,
    this.height,
  });

  final IconData icon;
  final Color color;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : null;
        final availableHeight =
            constraints.maxHeight.isFinite ? constraints.maxHeight : null;
        final side = width ??
            height ??
            (availableWidth != null && availableHeight != null
                ? math.min(availableWidth, availableHeight)
                : 32.0);
        return SizedBox(
          width: width ?? availableWidth ?? side,
          height: height ?? availableHeight ?? side,
          child: Center(
            child: Icon(
              icon,
              color: color,
              size: (side * .62).clamp(16.0, 48.0),
            ),
          ),
        );
      },
    );
  }
}
