import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/navigation/app_navigation.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/authenticated_media.dart';
import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/update/update_checker.dart';
import 'package:family_ui/family_ui.dart';
import '../../../core/widgets/app_fixed_header_scroll_view.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/love_background.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/family_repository.dart';
import '../../auth/presentation/auth_sheet.dart';
import 'edit_profile_sheet.dart';
import 'navigation_preferences_sheet.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({
    super.key,
    required this.auth,
    required this.repository,
    required this.toast,
    this.updateChecker,
  });

  final AuthController auth;
  final FamilyRepository repository;
  final ToastController toast;
  final UpdateChecker? updateChecker;

  @override
  Widget build(BuildContext context) {
    final user = auth.user;
    return LoveBackground(
      child: AppFixedHeaderScrollView(
        header: const AppPageHeader(
          title: 'Perfil',
          subtitle: 'Conta e preferências.',
          icon: FamilyIcons.tuneOutlined,
        ),
        children: [
          user == null
              ? _GuestProfileCard(
                  onLogin: () => showAppSheet<void>(
                    context: context,
                    builder: (_) => AuthSheet(auth: auth, toast: toast),
                  ),
                )
              : _SignedProfileCard(
                  auth: auth,
                  repository: repository,
                  toast: toast,
                  updateChecker: updateChecker,
                  onEditProfile: () => showAppSheet<void>(
                    context: context,
                    builder: (_) => EditProfileSheet(auth: auth, toast: toast),
                  ),
                  onAdminFamily: () => context.openAppRoute('/admin/familia'),
                  onAdminSite: () => context.openAppRoute('/admin/site'),
                  onSignOut: () async {
                    await auth.signOut();
                    if (context.mounted) context.go('/');
                  },
                ),
        ],
      ),
    );
  }
}

class _SignedProfileCard extends StatefulWidget {
  const _SignedProfileCard({
    required this.auth,
    required this.repository,
    required this.toast,
    required this.updateChecker,
    required this.onEditProfile,
    required this.onAdminFamily,
    required this.onAdminSite,
    required this.onSignOut,
  });

  final AuthController auth;
  final FamilyRepository repository;
  final ToastController toast;
  final UpdateChecker? updateChecker;
  final VoidCallback onEditProfile;
  final VoidCallback onAdminFamily;
  final VoidCallback onAdminSite;
  final Future<void> Function() onSignOut;

  @override
  State<_SignedProfileCard> createState() => _SignedProfileCardState();
}

class _SignedProfileCardState extends State<_SignedProfileCard> {
  bool uploadingAvatar = false;
  bool signingOut = false;
  bool downloadingUpdate = false;

  Future<void> _downloadUpdate() async {
    final checker = widget.updateChecker;
    if (checker == null || downloadingUpdate) return;
    setState(() => downloadingUpdate = true);
    try {
      await checker.downloadUpdate();
    } finally {
      if (mounted) setState(() => downloadingUpdate = false);
    }
  }

  Future<void> _signOut() async {
    if (signingOut) return;
    setState(() => signingOut = true);
    try {
      await widget.onSignOut();
    } finally {
      if (mounted) setState(() => signingOut = false);
    }
  }

  Future<void> _changeAvatar() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
      maxWidth: 1400,
    );
    if (file == null) return;
    setState(() => uploadingAvatar = true);
    try {
      await widget.auth.updateAvatar(file);
      widget.toast.backendSuccess(widget.auth.takeMessage());
    } catch (error) {
      widget.toast.error(error.toString());
    } finally {
      if (mounted) setState(() => uploadingAvatar = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final user = widget.auth.user!;
    final displayName =
        user.name?.trim().isNotEmpty == true ? user.name!.trim() : 'Sem nome';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProfileHero(
          displayName: displayName,
          email: user.email,
          role: _roleLabel(user.role),
          initial: _initialFor(user.name ?? user.email),
          avatarPath: user.avatarPath,
          uploadingAvatar: uploadingAvatar,
          signingOut: signingOut,
          onChangeAvatar: _changeAvatar,
          onEditProfile: widget.onEditProfile,
          onSignOut: _signOut,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 18, 0, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (user.isAdmin || user.isPlatformAdmin) ...[
                Text(
                  'Administração',
                  style: TextStyle(
                    color: palette.foreground,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                if (user.isAdmin) ...[
                  _ProfileActionTile(
                    icon: FamilyIcons.homeWorkOutlined,
                    label: 'Administrar família',
                    description:
                        'Membros, convites, logo, notificações, jogos, estatísticas e Home.',
                    onTap: widget.onAdminFamily,
                  ),
                  if (user.isPlatformAdmin) const SizedBox(height: 10),
                ],
                if (user.isPlatformAdmin)
                  _ProfileActionTile(
                    icon: FamilyIcons.adminPanelSettingsOutlined,
                    label: 'Administrar site',
                    description:
                        'Famílias cadastradas, logo global, termos de uso e privacidade.',
                    onTap: widget.onAdminSite,
                  ),
                const SizedBox(height: 18),
              ],
              Text(
                'Preferências',
                style: TextStyle(
                  color: palette.foreground,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              _ProfileActionTile(
                icon: FamilyIcons.paletteOutlined,
                label: 'Aparência',
                description:
                    'Cor, fonte, modo e cenário — preferências só suas.',
                onTap: () => AppHeaderActionsScope.maybeOf(context)?.onTheme(),
              ),
              const SizedBox(height: 10),
              _ProfileActionTile(
                icon: FamilyIcons.starRounded,
                label: 'Plano',
                description:
                    'Grátis, mensal ou anual. Veja os limites e assine.',
                onTap: () => context.openAppRoute('/plano'),
              ),
              const SizedBox(height: 10),
              _ProfileActionTile(
                icon: FamilyIcons.tuneOutlined,
                label: 'Menu e atalhos',
                description:
                    'Escolha o que aparece no rodapé, notificações e atalhos.',
                onTap: () => showAppSheet<void>(
                  context: context,
                  builder: (_) => NavigationPreferencesSheet(
                    auth: widget.auth,
                    toast: widget.toast,
                  ),
                ),
              ),
              if (widget.updateChecker != null)
                ListenableBuilder(
                  listenable: widget.updateChecker!,
                  builder: (context, _) {
                    final checker = widget.updateChecker!;
                    final release = checker.latestRelease;
                    if (release == null ||
                        !checker.updateAvailable ||
                        !UpdateChecker.supportsApkUpdates) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: _ProfileActionTile(
                        icon: FamilyIcons.downloadOutlined,
                        label: 'Nova versão ${release.version} disponível',
                        description: downloadingUpdate
                            ? 'Iniciando download do APK...'
                            : 'Baixar o APK atualizado direto do GitHub.',
                        onTap: () => _downloadUpdate(),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

String _roleLabel(String role) {
  return switch (role) {
    'husband' => 'Marido',
    'wife' => 'Esposa',
    'children' => 'Filhos',
    'friends' => 'Amigos',
    _ => 'Perfil',
  };
}

class _GuestProfileCard extends StatelessWidget {
  const _GuestProfileCard({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: .12),
              shape: BoxShape.circle,
              border: Border.all(
                color: palette.primary.withValues(alpha: .22),
                width: 2,
              ),
            ),
            child: Icon(
              FamilyIcons.accountCircleOutlined,
              color: palette.primary,
              size: 56,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Seu espaço da família',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.primary,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Entre para acessar memórias, perfil, administração e conversas privadas.',
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted, height: 1.45),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: FamilyButton(
              onPressed: onLogin,
              label: 'Entrar',
              icon: FamilyIcons.login,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({
    required this.displayName,
    required this.email,
    required this.role,
    required this.initial,
    required this.avatarPath,
    required this.uploadingAvatar,
    required this.signingOut,
    required this.onChangeAvatar,
    required this.onEditProfile,
    required this.onSignOut,
  });

  final String displayName;
  final String email;
  final String role;
  final String initial;
  final String? avatarPath;
  final bool uploadingAvatar;
  final bool signingOut;
  final VoidCallback onChangeAvatar;
  final VoidCallback onEditProfile;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.primary.withValues(alpha: .18),
            palette.primaryDark.withValues(alpha: .08),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: palette.card,
                      shape: BoxShape.circle,
                      border: Border.all(color: palette.primary, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: palette.primary.withValues(alpha: .18),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    alignment: Alignment.center,
                    child: avatarPath?.isNotEmpty == true
                        ? Image.network(
                            _avatarUrl(avatarPath!),
                            headers: authenticatedMediaHeaders(),
                            width: 62,
                            height: 62,
                            cacheWidth: 160,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _InitialAvatar(
                              initial: initial,
                              color: palette.primary,
                            ),
                          )
                        : _InitialAvatar(
                            initial: initial, color: palette.primary),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Material(
                      color: palette.primary,
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: uploadingAvatar ? null : onChangeAvatar,
                        customBorder: const CircleBorder(),
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: uploadingAvatar
                              ? const Center(
                                  child: SkeletonBox(
                                    width: 16,
                                    height: 16,
                                    borderRadius: 8,
                                  ),
                                )
                              : Icon(
                                  FamilyIcons.photoCameraOutlined,
                                  color: palette.onPrimary,
                                  size: 18,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.foreground,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: palette.muted),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: palette.card.withValues(alpha: .74),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: palette.border),
                          ),
                          child: Text(
                            role,
                            style: TextStyle(
                              color: palette.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onEditProfile,
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.primary,
                    foregroundColor: palette.onPrimary,
                    elevation: 0,
                    minimumSize: const Size(0, familyFieldHeight),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                  icon: const Icon(FamilyIcons.editOutlined, size: 18),
                  label: const Text(
                    'Editar perfil',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: signingOut ? null : onSignOut,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  backgroundColor: palette.card.withValues(alpha: .78),
                  side: BorderSide(
                    color: Colors.redAccent.withValues(alpha: .28),
                  ),
                  minimumSize: const Size(0, familyFieldHeight),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                icon: signingOut
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(FamilyIcons.logout, size: 18),
                label: Text(signingOut ? 'Saindo...' : 'Sair'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InitialAvatar extends StatelessWidget {
  const _InitialAvatar({required this.initial, required this.color});

  final String initial;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      initial,
      style: TextStyle(
        color: color,
        fontSize: 30,
        fontWeight: FontWeight.w900,
      ),
    );
  }
}

class _ProfileActionTile extends StatelessWidget {
  const _ProfileActionTile({
    required this.icon,
    required this.label,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final color = palette.primary;
    return FamilyActionCard(
      title: label,
      description: description,
      icon: icon,
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      trailing: Icon(FamilyIcons.chevronRight, color: color),
    );
  }
}

String _initialFor(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return '?';
  return trimmed.substring(0, 1).toUpperCase();
}

String _avatarUrl(String path) {
  return AppConfig.apiUri('/auth/avatar?path=${Uri.encodeQueryComponent(path)}')
      .toString();
}
