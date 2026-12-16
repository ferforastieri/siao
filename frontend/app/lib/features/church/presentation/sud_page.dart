import 'dart:async';
import 'dart:math' as math;

import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/church/church_covers.dart';
import '../../../core/church/church_models.dart';
import '../../../core/church/hymn_audio_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_fixed_header_scroll_view.dart';
import '../../../core/widgets/app_grid_toggle.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../core/widgets/app_segmented_toggle.dart';
import '../../../core/widgets/love_background.dart';
import '../../../data/family_repository.dart';
import '../../music/presentation/hymns_tab.dart';
import '../../resources/presentation/church_file_viewer_page.dart';
import '../../scriptures/presentation/scripture_reader_page.dart';
import '../../scriptures/presentation/study_reader_page.dart';

const _sudCollections = [
  'hymns',
  'hymns-for-home-and-church',
  'childrens-songbook',
];

class SudPage extends StatefulWidget {
  const SudPage({
    super.key,
    required this.repository,
    required this.toast,
  });

  final FamilyRepository repository;
  final ToastController toast;

  @override
  State<SudPage> createState() => _SudPageState();
}

class _SudPageState extends State<SudPage> {
  final HymnAudioController _hymnAudio = HymnAudioController();
  final _searchController = TextEditingController();
  List<ChurchFileItem> _files = const [];
  bool _loading = true;
  Object? _error;
  bool _twoColumns = true;
  String _query = '';
  int _section = 0;
  String? _collection;

  @override
  void initState() {
    super.initState();
    unawaited(_loadFiles());
  }

  @override
  void dispose() {
    _hymnAudio.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFiles() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = <ChurchFileItem>[];
      var page = 1;
      var pages = 1;
      do {
        final catalog = await widget.repository.listChurchFiles(
          page: page,
          limit: 24,
        );
        all.addAll(catalog.items);
        pages = catalog.pages;
        page++;
      } while (page <= pages && page <= 10);
      if (!mounted) return;
      setState(() {
        _files = all;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  Future<void> _openChurchFile(ChurchFileItem file) async {
    final reader = file.reader?.trim() ?? '';
    final Widget page;
    if (reader == 'scripture:library') {
      page = ScriptureLibraryPage(repository: widget.repository);
    } else if (reader.startsWith('scripture:')) {
      final volumeId = reader.substring('scripture:'.length).trim();
      page = ScriptureVolumePage(
        repository: widget.repository,
        volumeId: volumeId,
      );
    } else if (reader == 'study' || reader.startsWith('study:')) {
      final url = reader == 'study'
          ? file.url
          : reader.substring('study:'.length).trim();
      page = StudyReaderPage(
        repository: widget.repository,
        url: url,
        initialTitle: file.title,
      );
    } else {
      page = ChurchFileViewerPage.forFile(file);
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => page),
    );
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final showingCollection = _section == 1 && _collection != null;
    final collectionLabel =
        showingCollection ? hymnCollectionLabel(_collection!) : null;
    final query = _query.trim().toLowerCase();
    final visibleFiles = query.isEmpty
        ? _files
        : _files
            .where(
              (file) =>
                  file.title.toLowerCase().contains(query) ||
                  file.description.toLowerCase().contains(query),
            )
            .toList();
    final visibleCollections = query.isEmpty
        ? _sudCollections
        : _sudCollections
            .where(
              (id) => hymnCollectionLabel(id).toLowerCase().contains(query),
            )
            .toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LoveBackground(
        child: AppFixedHeaderScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 112),
          header: AppPageHeader(
            title: collectionLabel ?? 'SUD',
            subtitle: showingCollection
                ? 'Hinos e músicas da Igreja.'
                : 'Conteúdo e músicas da Igreja.',
            icon: Icons.temple_hindu_outlined,
            onBack: showingCollection
                ? () => setState(() => _collection = null)
                : null,
          ),
          children: [
            if (showingCollection)
              HymnsTab(
                key: ValueKey('sud-hymns-$_collection'),
                collection: _collection!,
                repository: widget.repository,
                controller: _hymnAudio,
                toast: widget.toast,
              )
            else ...[
              AppSegmentedToggle<int>(
                selected: _section,
                onChanged: (value) => setState(() {
                  _section = value;
                  _collection = null;
                }),
                options: const [
                  AppSegmentOption(value: 0, label: 'Materiais'),
                  AppSegmentOption(value: 1, label: 'Músicas'),
                ],
              ),
              const SizedBox(height: 12),
              if (_section == 0) ...[
                Row(
                  children: [
                    Expanded(
                      child: FamilyTextField(
                        controller: _searchController,
                        hint: 'Buscar na Igreja',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                onPressed: _clearSearch,
                                tooltip: 'Limpar busca',
                                icon: const Icon(Icons.close_rounded),
                              ),
                        onChanged: (value) => setState(() => _query = value),
                        textInputAction: TextInputAction.search,
                      ),
                    ),
                    const SizedBox(width: 10),
                    AppGridToggle(
                      twoColumns: _twoColumns,
                      onChanged: (value) => setState(() => _twoColumns = value),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_loading && _files.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 36),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null && _files.isEmpty)
                  FamilyCard(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Text(
                          'Não foi possível carregar o conteúdo da Igreja.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: palette.foreground,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _error.toString(),
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style:
                              TextStyle(color: palette.muted, fontSize: 12.5),
                        ),
                        const SizedBox(height: 12),
                        FamilyOutlinedButton(
                          onPressed: () => unawaited(_loadFiles()),
                          child: const Text('Tentar de novo'),
                        ),
                      ],
                    ),
                  )
                else if (visibleFiles.isEmpty)
                  FamilyCard(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          color: palette.primary,
                          size: 36,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          query.isEmpty
                              ? 'Nenhum conteúdo disponível agora.'
                              : 'Nenhum conteúdo encontrado.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        if (query.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          FamilyOutlinedButton(
                            onPressed: _clearSearch,
                            child: const Text('Limpar busca'),
                          ),
                        ],
                      ],
                    ),
                  )
                else
                  _ChurchCoversGrid(
                    files: visibleFiles,
                    twoColumns: _twoColumns,
                    onOpen: (file) => unawaited(_openChurchFile(file)),
                  ),
              ] else ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 14.0;
                    final columns = constraints.maxWidth >= 1100
                        ? 5
                        : constraints.maxWidth >= 760
                            ? 4
                            : constraints.maxWidth >= 520
                                ? 3
                                : 2;
                    final raw =
                        (constraints.maxWidth - gap * (columns - 1)) / columns;
                    final itemWidth = math.min(200.0, raw);
                    final itemHeight = itemWidth * 1.34 + 64;
                    return Wrap(
                      spacing: gap,
                      runSpacing: 16,
                      children: [
                        for (final id in visibleCollections)
                          SizedBox(
                            width: itemWidth,
                            height: itemHeight,
                            child: _SudCollectionCard(
                              collection: id,
                              onTap: () => setState(() => _collection = id),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _ChurchCoversGrid extends StatelessWidget {
  const _ChurchCoversGrid({
    required this.files,
    required this.twoColumns,
    required this.onOpen,
  });

  final List<ChurchFileItem> files;
  final bool twoColumns;
  final ValueChanged<ChurchFileItem> onOpen;

  @override
  Widget build(BuildContext context) {
    if (!twoColumns) {
      return Column(
        children: [
          for (final file in files)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ChurchCoverListTile(
                file: file,
                onOpen: () => onOpen(file),
              ),
            ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 1000
            ? 6
            : width >= 760
                ? 5
                : width >= 520
                    ? 4
                    : 3;
        const spacing = 14.0;
        final itemWidth = (width - spacing * (columns - 1)) / columns;
        return GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: spacing,
            mainAxisSpacing: 16,
            mainAxisExtent: itemWidth / 0.72,
          ),
          children: [
            for (final file in files)
              _ChurchCoverCard(file: file, onOpen: () => onOpen(file)),
          ],
        );
      },
    );
  }
}

class _ChurchCoverListTile extends StatelessWidget {
  const _ChurchCoverListTile({required this.file, required this.onOpen});

  final ChurchFileItem file;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Material(
      color: palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: palette.border.withValues(alpha: .7)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 64,
                  height: 86,
                  child: Image.asset(
                    'assets/church-files/${file.id}.jpg',
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    errorBuilder: (_, __, ___) => ColoredBox(
                      color: palette.primary.withValues(alpha: .10),
                      child: Icon(
                        Icons.auto_stories_rounded,
                        color: palette.primary,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      file.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.foreground,
                        fontWeight: FontWeight.w900,
                        fontSize: 14.5,
                        height: 1.2,
                      ),
                    ),
                    if (file.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        file.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(FamilyIcons.chevronRight, color: palette.muted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChurchCoverCard extends StatelessWidget {
  const _ChurchCoverCard({required this.file, required this.onOpen});

  final ChurchFileItem file;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Semantics(
      button: true,
      label: file.title,
      child: Tooltip(
        message: file.title,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .14),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Material(
              color: palette.card,
              child: InkWell(
                onTap: onOpen,
                child: Ink(
                  decoration: BoxDecoration(
                    color: palette.primary.withValues(alpha: .08),
                    image: DecorationImage(
                      image: AssetImage('assets/church-files/${file.id}.jpg'),
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      onError: (_, __) {},
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SudCollectionCard extends StatelessWidget {
  const _SudCollectionCard({
    required this.collection,
    required this.onTap,
  });

  final String collection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final label = hymnCollectionLabel(collection);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .16),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(
                  hymnCollectionCoverAsset(collection),
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.foreground,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Hinos da Igreja',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.muted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
