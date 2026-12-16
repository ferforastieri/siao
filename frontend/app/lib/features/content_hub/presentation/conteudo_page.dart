import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/chat/chat_controller.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../core/widgets/app_segmented_toggle.dart';
import '../../../core/widgets/hub_header_controller.dart';
import '../../../core/widgets/love_background.dart';
import '../../../data/family_repository.dart';
import '../../music/presentation/music_page.dart';
import '../../resources/presentation/resource_page.dart';

class ConteudoPage extends StatefulWidget {
  const ConteudoPage({
    super.key,
    required this.auth,
    required this.repository,
    required this.chat,
    required this.toast,
    this.initialSection = 0,
    this.initialTrackId,
  });

  final AuthController auth;
  final FamilyRepository repository;
  final ChatController chat;
  final ToastController toast;
  final int initialSection;
  final String? initialTrackId;

  @override
  State<ConteudoPage> createState() => _ConteudoPageState();
}

class _ConteudoPageState extends State<ConteudoPage> {
  final _filesController = HubHeaderController();
  final _musicController = HubHeaderController();
  int _section = 0;

  bool get _canFiles => widget.auth.user?.canAccess('memorias') ?? true;
  bool get _canMusic => widget.auth.user?.canAccess('playlist') ?? true;

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
    if (!_canFiles && _canMusic) _section = 1;
    if (!_canMusic && _canFiles) _section = 0;
    _filesController.addListener(_handleHeaderChanged);
    _musicController.addListener(_handleHeaderChanged);
  }

  @override
  void dispose() {
    _filesController.removeListener(_handleHeaderChanged);
    _musicController.removeListener(_handleHeaderChanged);
    _filesController.dispose();
    _musicController.dispose();
    super.dispose();
  }

  void _handleHeaderChanged() {
    if (mounted) setState(() {});
  }

  Widget _buildHeader(BuildContext context, Widget header) {
    if (MediaQuery.sizeOf(context).width < 860) return header;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: header,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canFiles = _canFiles;
    final canMusic = _canMusic;
    final active = _section == 0 ? _filesController : _musicController;
    final showToggle = canFiles && canMusic;
    final title = active.title ?? 'Memórias';
    final subtitle = active.subtitle ??
        (_section == 0
            ? 'Fotos, arquivos e álbuns da família.'
            : 'Músicas e playlists da família.');
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LoveBackground(
        child: Column(
          children: [
            _buildHeader(
              context,
              AppPageHeader(
                title: title,
                subtitle: subtitle,
                icon: _section == 0
                    ? FamilyIcons.photoLibraryOutlined
                    : FamilyIcons.musicNoteOutlined,
                actionLabel: active.actionLabel,
                actionIcon: active.actionIcon ?? FamilyIcons.add,
                inlineAction: active.inlineAction,
                onAction: active.onAction,
                onBack: active.onBack,
              ),
            ),
            if (showToggle)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: AppSegmentedToggle<int>(
                      selected: _section,
                      onChanged: (value) {
                        if (value == _section) return;
                        setState(() => _section = value);
                      },
                      options: const [
                        AppSegmentOption(value: 0, label: 'Fotos e arquivos'),
                        AppSegmentOption(value: 1, label: 'Músicas'),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: IndexedStack(
                index: _section,
                children: [
                  ResourcePage(
                    embedded: true,
                    headerController: _filesController,
                    title: 'Arquivos',
                    resource: 'fotos',
                    repository: widget.repository,
                    toast: widget.toast,
                  ),
                  MusicPage(
                    embedded: true,
                    headerController: _musicController,
                    auth: widget.auth,
                    repository: widget.repository,
                    chat: widget.chat,
                    toast: widget.toast,
                    initialTrackId: widget.initialTrackId,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
