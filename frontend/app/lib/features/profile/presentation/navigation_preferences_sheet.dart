import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../data/models.dart';

class NavigationPreferencesSheet extends StatefulWidget {
  const NavigationPreferencesSheet({
    super.key,
    required this.auth,
    required this.toast,
  });

  final AuthController auth;
  final ToastController toast;

  @override
  State<NavigationPreferencesSheet> createState() =>
      _NavigationPreferencesSheetState();
}

class _FooterOption {
  const _FooterOption({
    required this.key,
    required this.label,
    required this.description,
    required this.icon,
  });

  final String key;
  final String label;
  final String description;
  final IconData icon;
}

class _NavigationPreferencesSheetState
    extends State<NavigationPreferencesSheet> {
  static const _options = [
    _FooterOption(
      key: 'sud',
      label: 'SUD',
      description: 'Conteúdo e músicas da Igreja.',
      icon: Icons.temple_hindu_outlined,
    ),
    _FooterOption(
      key: 'chat',
      label: 'Chat',
      description: 'Conversas da família.',
      icon: FamilyIcons.chatBubbleOutline,
    ),
    _FooterOption(
      key: 'notas',
      label: 'Notas',
      description: 'Ideias, lembretes e registros.',
      icon: FamilyIcons.stickyNote2Outlined,
    ),
    _FooterOption(
      key: 'memorias',
      label: 'Memórias',
      description: 'Fotos, arquivos e músicas.',
      icon: FamilyIcons.photoAlbumOutlined,
    ),
    _FooterOption(
      key: 'localizacao',
      label: 'Localização',
      description: 'Mapa e bateria da família.',
      icon: FamilyIcons.locationOnOutlined,
    ),
  ];
  static const _maxShortcuts = 3;

  late final Set<String> _selected;
  late bool _showNotifications;
  late bool _showChatIcon;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = widget.auth.user;
    _selected =
        resolveFooterItems(user).where((key) => key != 'perfil').toSet();
    _showNotifications = user?.showNotifications ?? true;
    _showChatIcon = user?.showChatIcon ?? true;
  }

  List<_FooterOption> get _availableOptions {
    final hideChurch = widget.auth.user?.hideChurchContent == true;
    return [
      for (final option in _options)
        if (!(option.key == 'sud' && hideChurch)) option,
    ];
  }

  void _toggle(String key) {
    setState(() {
      if (_selected.contains(key)) {
        _selected.remove(key);
      } else if (_selected.length >= _maxShortcuts) {
        widget.toast.error(
          'Você já escolheu $_maxShortcuts atalhos. Desmarque um para adicionar outro.',
        );
      } else {
        _selected.add(key);
      }
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final footerItems = [
        for (final key in appFooterSelectableKeys)
          if (_selected.contains(key)) key,
        'perfil',
      ];
      await widget.auth.updateNavigation(
        footerItems: footerItems,
        showNotifications: _showNotifications,
        showChatIcon: _showChatIcon,
      );
      widget.toast.backendSuccess(widget.auth.takeMessage());
      if (mounted) Navigator.pop(context);
    } catch (error) {
      widget.toast.error(error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppSheetHeader(
            title: 'Menu e atalhos',
            subtitle: 'Escolha o que aparece no rodapé e no topo só para você.',
            icon: FamilyIcons.tuneOutlined,
          ),
          const SizedBox(height: 16),
          Text(
            'Rodapé',
            style: TextStyle(
              color: palette.foreground,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Até $_maxShortcuts atalhos, além do Início e do Perfil.',
            style: TextStyle(color: palette.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 10),
          for (final option in _availableOptions) ...[
            FamilyCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              onTap: _saving ? null : () => _toggle(option.key),
              child: Row(
                children: [
                  Icon(option.icon, color: palette.primary, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.label,
                          style: TextStyle(
                            color: palette.foreground,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          option.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IgnorePointer(
                    child: FamilyCheckbox(
                      value: _selected.contains(option.key),
                      onChanged: (_) {},
                      semanticLabel: option.label,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 8),
          Text(
            'Topo',
            style: TextStyle(
              color: palette.foreground,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          FamilyCard(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  value: _showNotifications,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _showNotifications = value),
                  title: const Text('Notificações'),
                  subtitle:
                      const Text('Mostrar o sino de notificações no topo.'),
                ),
                Divider(color: palette.border.withValues(alpha: .55)),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  value: _showChatIcon,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _showChatIcon = value),
                  title: const Text('Conversas no topo'),
                  subtitle: const Text(
                    'Mostrar o atalho de conversas quando o Chat não estiver no rodapé.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          AppSheetActions(
            onCancel: _saving ? null : () => Navigator.pop(context),
            onSave: _saving ? null : _save,
            loading: _saving,
          ),
        ],
      ),
    );
  }
}
