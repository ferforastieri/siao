import 'dart:async';

import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/church/scripture_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/family_repository.dart';
import 'reader_chrome.dart';

class StudyReaderPage extends StatefulWidget {
  const StudyReaderPage({
    super.key,
    required this.repository,
    required this.url,
    this.initialTitle,
  });

  final FamilyRepository repository;
  final String url;
  final String? initialTitle;

  @override
  State<StudyReaderPage> createState() => _StudyReaderPageState();
}

class _StudyReaderPageState extends State<StudyReaderPage> {
  StudyPage? _page;
  bool _loading = true;
  Object? _error;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final request = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.repository.getStudyPage(widget.url);
      if (!mounted || request != _requestId) return;
      setState(() {
        _page = page;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted || request != _requestId) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  void _openLink(StudyLink link) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudyReaderPage(
          repository: widget.repository,
          url: link.url,
          initialTitle: link.title,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.initialTitle ?? _page?.title ?? 'Conteúdo';
    return ReaderScaffold(
      title: title,
      subtitle: 'Conteúdo oficial da Igreja',
      onBack: () => Navigator.of(context).maybePop(),
      child: _loading
          ? const ReaderSkeleton()
          : _error != null
              ? ReaderError(onRetry: _load)
              : _buildPage(context, _page!),
    );
  }

  Widget _buildPage(BuildContext context, StudyPage page) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final desktop = MediaQuery.sizeOf(context).width >= 860;
    return SelectionArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          desktop ? 0 : 20,
          desktop ? 16 : 22,
          desktop ? 0 : 20,
          32 + bottomInset,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    page.title,
                    style: TextStyle(
                      color: palette.foreground,
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      height: 1.18,
                      letterSpacing: -.3,
                    ),
                  ),
                  if (page.subtitle != null) ...[
                    const SizedBox(height: 5),
                    Text(
                      page.subtitle!,
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 15,
                        fontStyle: FontStyle.italic,
                        height: 1.35,
                      ),
                    ),
                  ],
                  if (page.summary != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.only(left: 12),
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(
                            color: palette.primary.withValues(alpha: .35),
                            width: 3,
                          ),
                        ),
                      ),
                      child: Text(
                        page.summary!,
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 14,
                          fontStyle: FontStyle.italic,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                  if (page.links.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      'Conteúdo',
                      style: TextStyle(
                        color: palette.primary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: .2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final link in page.links)
                      _StudyLinkTile(link: link, onTap: () => _openLink(link)),
                  ],
                  if (page.blocks.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    for (final block in page.blocks)
                      _StudyBlockView(block: block),
                  ],
                  const SizedBox(height: 22),
                  Divider(
                    height: 1,
                    color: palette.border.withValues(alpha: .55),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Conteúdo oficial de A Igreja de Jesus Cristo dos Santos dos Últimos Dias • churchofjesuschrist.org',
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StudyLinkTile extends StatelessWidget {
  const _StudyLinkTile({required this.link, required this.onTap});

  final StudyLink link;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: palette.border.withValues(alpha: .45)),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      link.title,
                      style: TextStyle(
                        color: palette.foreground,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                    ),
                    if (link.description != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        link.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(FamilyIcons.chevronRight, color: palette.primary, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudyBlockView extends StatelessWidget {
  const _StudyBlockView({required this.block});

  final StudyBlock block;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    switch (block.type) {
      case 'heading':
        final level = block.level ?? 2;
        final isMajor = level <= 2;
        return Padding(
          padding: EdgeInsets.only(
            top: isMajor ? 20 : 14,
            bottom: isMajor ? 8 : 5,
          ),
          child: Text(
            block.text,
            style: TextStyle(
              color: palette.foreground,
              fontSize: isMajor ? 21 : (level == 3 ? 18 : 16.5),
              fontWeight: FontWeight.w900,
              height: 1.25,
              letterSpacing: isMajor ? -.2 : 0,
            ),
          ),
        );
      case 'list_item':
        final ordered = block.ordered ?? false;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  ordered ? '${block.value ?? 1}.' : '•',
                  style: TextStyle(
                    color: palette.primary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    height: 1.6,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  block.text,
                  style: TextStyle(
                    color: palette.foreground,
                    fontSize: 16.5,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        );
      case 'quote':
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.only(left: 12),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: palette.primary.withValues(alpha: .35),
                width: 3,
              ),
            ),
          ),
          child: Text(
            block.text,
            style: TextStyle(
              color: palette.muted,
              fontSize: 16,
              fontStyle: FontStyle.italic,
              height: 1.55,
            ),
          ),
        );
      default:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            block.text,
            style: TextStyle(
              color: palette.foreground,
              fontSize: 17,
              height: 1.58,
            ),
          ),
        );
    }
  }
}
