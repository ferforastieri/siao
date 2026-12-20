import 'dart:async';

import 'package:file_selector/file_selector.dart' as file_selector;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/auth/authenticated_media.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import 'package:family_ui/family_ui.dart';
import '../../../core/widgets/app_fixed_header_scroll_view.dart';
import '../../../core/widgets/app_grid_toggle.dart';
import '../../../core/widgets/hub_header_controller.dart';
import '../../../core/widgets/app_infinite_loader.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/love_background.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/family_repository.dart';
import '../../../data/models.dart';

class ResourcePage extends StatefulWidget {
  const ResourcePage({
    super.key,
    required this.title,
    required this.resource,
    required this.repository,
    required this.toast,
    this.embedded = false,
    this.headerController,
  });

  final String title;
  final String resource;
  final FamilyRepository repository;
  final ToastController toast;
  final bool embedded;
  final HubHeaderController? headerController;

  @override
  State<ResourcePage> createState() => _ResourcePageState();
}

class _ResourcePageState extends State<ResourcePage> {
  static const _pageLimit = 24;

  List<FamilyItem> items = const [];
  List<PhotoAlbumSummary> albums = const [];
  int page = 0;
  int pages = 0;
  int total = 0;
  bool loading = true;
  bool loadingMore = false;
  Object? error;
  int requestId = 0;

  String _filesQuery = '';
  String? _selectedAlbum;
  bool _filesTwoColumns = true;
  bool _initialized = false;
  Timer? _filesSearchDebounce;
  final _filesSearch = TextEditingController();

  bool get hasMore => page < pages;

  String? get _currentAlbum => _selectedAlbum;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    unawaited(_load(reset: true));
  }

  @override
  void dispose() {
    _filesSearchDebounce?.cancel();
    _filesSearch.dispose();
    super.dispose();
  }

  Future<void> _load({required bool reset}) async {
    if (!reset && (loadingMore || !hasMore)) return;
    final request = reset ? ++requestId : requestId;
    setState(() {
      if (reset) {
        loading = true;
        loadingMore = false;
        error = null;
        page = 0;
        pages = 0;
        total = 0;
        items = const [];
      } else {
        loadingMore = true;
      }
    });
    try {
      final albumsFuture =
          reset && widget.resource == 'fotos' && _filesQuery.trim().isEmpty
              ? widget.repository.listPhotoAlbums()
              : Future.value(albums);
      final resultFuture = widget.repository.listPage(
        widget.resource,
        reset ? 1 : page + 1,
        _pageLimit,
        album: widget.resource == 'fotos' ? _selectedAlbum : null,
        query: widget.resource == 'fotos' ? _filesQuery : null,
      );
      final loadedAlbums = await albumsFuture;
      final result = await resultFuture;
      if (!mounted || request != requestId) return;
      var selectedMissing = false;
      if (reset &&
          widget.resource == 'fotos' &&
          _selectedAlbum != null &&
          _filesQuery.trim().isEmpty &&
          !loadedAlbums.any((album) => album.album == _selectedAlbum)) {
        _selectedAlbum = null;
        selectedMissing = true;
      }
      setState(() {
        albums = loadedAlbums;
        page = result.page;
        pages = result.pages;
        total = result.total;
        items = reset ? List.of(result.items) : [...items, ...result.items];
        loading = false;
        loadingMore = false;
        error = null;
      });
      if (selectedMissing) {
        unawaited(_load(reset: true));
      }
    } catch (caught) {
      if (!mounted || request != requestId) return;
      setState(() {
        loading = false;
        loadingMore = false;
        if (reset || items.isEmpty) error = caught;
      });
      if (!reset && items.isNotEmpty) {
        widget.toast.error(caught.toString());
      }
    }
  }

  void _selectAlbum(String? album) {
    final value = (album ?? '').trim();
    _filesSearchDebounce?.cancel();
    _filesSearch.clear();
    setState(() {
      _selectedAlbum = value.isEmpty ? null : value;
      _filesQuery = '';
    });
    unawaited(_load(reset: true));
  }

  void _onFilesQueryChanged(String value) {
    setState(() => _filesQuery = value);
    _filesSearchDebounce?.cancel();
    _filesSearchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      unawaited(_load(reset: true));
    });
  }

  void _clearFilesSearch() {
    _filesSearchDebounce?.cancel();
    _filesSearch.clear();
    setState(() => _filesQuery = '');
    unawaited(_load(reset: true));
  }

  void _loadMoreFiles() {
    if (hasMore) unawaited(_load(reset: false));
  }

  void _reload() {
    unawaited(_load(reset: true));
  }

  void _syncHeader(BuildContext context) {
    final controller = widget.headerController;
    if (!widget.embedded || controller == null) return;
    final album = _selectedAlbum;
    final rootTitle = widget.resource == 'fotos' ? 'Memórias' : widget.title;
    final rootSubtitle = widget.resource == 'fotos'
        ? 'Fotos, arquivos e álbuns da família.'
        : _subtitleFor(widget.resource);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      controller.update(
        title: album ?? rootTitle,
        subtitle: album != null
            ? '${items.length} ${items.length == 1 ? 'item' : 'itens'} • Álbum'
            : rootSubtitle,
        actionLabel: _actionLabelFor(widget.resource),
        actionIcon: FamilyIcons.add,
        inlineAction: true,
        onAction: () => _openCreate(context),
        onBack: album != null
            ? () {
                _filesSearchDebounce?.cancel();
                _filesSearch.clear();
                setState(() {
                  _selectedAlbum = null;
                  _filesQuery = '';
                });
                unawaited(_load(reset: true));
              }
            : null,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.resource == 'fotos') return _buildFilesPage(context);
    return _buildResourcePage(context);
  }

  Widget _buildResourcePage(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LoveBackground(
        child: AppFixedHeaderScrollView(
          header: _ResourceHero(
            resource: widget.resource,
            title: _titleFor(widget.resource, widget.title),
            subtitle: _subtitleFor(widget.resource),
            actionLabel: _actionLabelFor(widget.resource),
            onPressed: () => _openCreate(context),
          ),
          onEndReached: hasMore ? () => _load(reset: false) : null,
          children: [
            if (loading && items.isEmpty)
              _ResourceLoadingSkeleton(
                showMetrics: widget.resource != 'musicas' &&
                    widget.resource != 'cartas' &&
                    widget.resource != 'notas',
                showAlbums: false,
              )
            else if (error != null && items.isEmpty)
              _ResourceErrorState(
                error: error!,
                onRetry: _reload,
              )
            else ...[
              if (widget.resource != 'musicas' &&
                  widget.resource != 'cartas' &&
                  widget.resource != 'notas') ...[
                _ResourceMetrics(
                  resource: widget.resource,
                  total: total,
                  visible: items.length,
                  albums: 0,
                ),
                const SizedBox(height: 14),
              ],
              if (items.isEmpty)
                _EmptyResourceState(
                  title: '${widget.title} ainda está vazio.',
                  actionLabel: _actionLabelFor(widget.resource),
                  onPressed: () => _openCreate(context),
                )
              else
                _ResourceGrid(
                  resource: widget.resource,
                  items: items,
                  onEdit: _openEdit,
                  onDelete: _deleteItem,
                  onView: _openPhotoViewer,
                ),
              if (hasMore)
                AppInfiniteLoader(
                  page: page,
                  hasMore: hasMore,
                  loading: loadingMore,
                  onLoadMore: () => _load(reset: false),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFilesPage(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    _syncHeader(context);
    final album = _currentAlbum;
    final query = _filesQuery.trim().toLowerCase();
    final visibleAlbums = query.isEmpty
        ? albums
        : albums
            .where(
              (item) =>
                  item.label.toLowerCase().contains(query) ||
                  item.album.toLowerCase().contains(query),
            )
            .toList();
    final albumCovers = <String, String>{};
    for (final item in items) {
      if (albumCovers.containsKey(item.album)) continue;
      if (item.tipo == 'imagem' && item.url.trim().isNotEmpty) {
        albumCovers[item.album] = _photoUrl(item);
      }
    }
    final hasActiveSearch = _filesQuery.trim().isNotEmpty;
    final photoItems = items.where((item) => item.tipo == 'imagem').toList();
    final videoItems = items.where((item) => item.tipo == 'video').toList();
    final fileItems = items.where((item) => item.tipo == 'arquivo').toList();
    final initialLoading = loading && items.isEmpty && albums.isEmpty;
    final initialError =
        !loading && items.isEmpty && albums.isEmpty && error != null;
    final content = <Widget>[
      Row(
        children: [
          Expanded(
            child: FamilyTextField(
              controller: _filesSearch,
              hint: album == null
                  ? 'Buscar em fotos e arquivos'
                  : 'Buscar em $album',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _filesQuery.isEmpty
                  ? null
                  : IconButton(
                      onPressed: _clearFilesSearch,
                      tooltip: 'Limpar busca',
                      icon: const Icon(Icons.close_rounded),
                    ),
              onChanged: _onFilesQueryChanged,
              textInputAction: TextInputAction.search,
            ),
          ),
          const SizedBox(width: 10),
          AppGridToggle(
            twoColumns: _filesTwoColumns,
            onChanged: (value) {
              setState(() => _filesTwoColumns = value);
            },
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (loading && !initialLoading && album == null)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: LinearProgressIndicator(
            minHeight: 2,
            color: palette.primary,
            backgroundColor: palette.primary.withValues(alpha: .12),
          ),
        ),
      if (initialLoading)
        const _ResourceLoadingSkeleton(showMetrics: false, showAlbums: false)
      else if (initialError)
        _ResourceErrorState(
          error: error!,
          onRetry: _reload,
        )
      else ...[
        if (album == null && visibleAlbums.isNotEmpty) ...[
          Text(
            'Álbuns',
            style: TextStyle(
              color: palette.primary,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          _FamilyAlbumsGrid(
            albums: visibleAlbums,
            covers: albumCovers,
            onTap: (value) => _selectAlbum(value),
          ),
          const SizedBox(height: 20),
        ],
        if (album != null && items.isEmpty && !loading)
          _EmptyResourceState(
            title: 'Nenhum item neste álbum ainda.',
            actionLabel: 'Adicionar item',
            onPressed: () => _openCreate(context),
          )
        else if (album == null && items.isEmpty && visibleAlbums.isEmpty)
          hasActiveSearch
              ? FamilyCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.search_off_rounded,
                        color: palette.primary,
                        size: 36,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Nenhum resultado encontrado.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      FamilyOutlinedButton(
                        onPressed: _clearFilesSearch,
                        child: const Text('Limpar busca'),
                      ),
                    ],
                  ),
                )
              : _EmptyResourceState(
                  title: 'Nenhuma memória por aqui ainda.',
                  actionLabel: _actionLabelFor(widget.resource),
                  onPressed: () => _openCreate(context),
                )
        else if (items.isNotEmpty) ...[
          if (photoItems.isNotEmpty) ...[
            Text(
              query.isEmpty ? 'Fotos' : 'Resultados em fotos',
              style: TextStyle(
                color: palette.primary,
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            _UnifiedFilesGrid(
              twoColumns: _filesTwoColumns,
              cards: [
                for (final item in photoItems)
                  _PhotoCard(
                    item: item,
                    onEdit: _openEdit,
                    onDelete: _deleteItem,
                    onView: _openPhotoViewer,
                  ),
              ],
            ),
            if (videoItems.isNotEmpty || fileItems.isNotEmpty)
              const SizedBox(height: 20),
          ],
          if (videoItems.isNotEmpty) ...[
            Text(
              query.isEmpty ? 'Vídeos' : 'Resultados em vídeos',
              style: TextStyle(
                color: palette.primary,
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            _UnifiedFilesGrid(
              twoColumns: _filesTwoColumns,
              cards: [
                for (final item in videoItems)
                  _PhotoCard(
                    item: item,
                    onEdit: _openEdit,
                    onDelete: _deleteItem,
                    onView: _openPhotoViewer,
                  ),
              ],
            ),
            if (fileItems.isNotEmpty) const SizedBox(height: 20),
          ],
          if (fileItems.isNotEmpty) ...[
            Text(
              query.isEmpty ? 'Arquivos' : 'Resultados em arquivos',
              style: TextStyle(
                color: palette.primary,
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            _UnifiedFilesGrid(
              twoColumns: _filesTwoColumns,
              cards: [
                for (final item in fileItems)
                  _PhotoCard(
                    item: item,
                    onEdit: _openEdit,
                    onDelete: _deleteItem,
                    onView: _openPhotoViewer,
                  ),
              ],
            ),
          ],
        ],
        if (hasMore)
          AppInfiniteLoader(
            page: page,
            hasMore: hasMore,
            loading: loadingMore || loading,
            onLoadMore: _loadMoreFiles,
          ),
      ],
    ];

    if (widget.embedded) {
      return AppFixedHeaderScrollView(
        header: const SizedBox.shrink(),
        headerGap: 0,
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 40),
        onEndReached: hasMore ? _loadMoreFiles : null,
        children: content,
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LoveBackground(
        child: AppFixedHeaderScrollView(
          header: _ResourceHero(
            resource: widget.resource,
            title: album ?? _titleFor(widget.resource, widget.title),
            subtitle: album != null
                ? '${items.length} ${items.length == 1 ? 'item' : 'itens'} • Álbum'
                : _subtitleFor(widget.resource),
            actionLabel: _actionLabelFor(widget.resource),
            onPressed: () => _openCreate(context),
            onBack: album != null ? () => _selectAlbum(null) : null,
          ),
          onEndReached: hasMore ? _loadMoreFiles : null,
          children: content,
        ),
      ),
    );
  }

  void _openCreate(BuildContext context) {
    showAppSheet<void>(
      context: context,
      builder: (_) => widget.resource == 'fotos'
          ? PhotoMemorySheet(
              repository: widget.repository,
              toast: widget.toast,
              albums: [
                for (final album in albums) album.album,
              ],
              initialAlbum: _selectedAlbum,
              onSave: (data) async {
                await widget.repository.create(widget.resource, data);
                widget.toast.backendSuccess(widget.repository.takeMessage());
                _reload();
              },
            )
          : ResourceDialog(
              title: widget.title,
              resource: widget.resource,
              onSave: (data) async {
                await widget.repository.create(widget.resource, data);
                widget.toast.backendSuccess(widget.repository.takeMessage());
                _reload();
              },
            ),
    );
  }

  void _openEdit(FamilyItem item) {
    showAppSheet<void>(
      context: context,
      builder: (_) => widget.resource == 'fotos'
          ? PhotoMemorySheet(
              repository: widget.repository,
              toast: widget.toast,
              item: item,
              albums: [
                for (final album in albums) album.album,
              ],
              onSave: (data) async {
                await widget.repository.update(widget.resource, item.id, data);
                widget.toast.backendSuccess(widget.repository.takeMessage());
                _reload();
              },
            )
          : ResourceDialog(
              title: widget.title,
              resource: widget.resource,
              initial: item,
              onSave: (data) async {
                await widget.repository.update(widget.resource, item.id, data);
                widget.toast.backendSuccess(widget.repository.takeMessage());
                _reload();
              },
            ),
    );
  }

  Future<void> _deleteItem(FamilyItem item) async {
    await widget.repository.delete(widget.resource, item.id);
    widget.toast.success(
      item.tipo == 'arquivo' ? 'Arquivo removido.' : 'Item removido.',
    );
    if (_selectedAlbum != null) {
      final remaining = items.where((entry) => entry.id != item.id).toList();
      final stillExists =
          remaining.any((entry) => entry.album == _selectedAlbum);
      if (!stillExists) _selectedAlbum = null;
    }
    _reload();
  }

  void _openPhotoViewer(FamilyItem item) {
    if (widget.resource == 'cartas') {
      showDialog<void>(
        context: context,
        barrierColor: Colors.black.withValues(alpha: .58),
        builder: (_) => _LetterReader(item: item),
      );
      return;
    }
    if (widget.resource == 'notas') {
      showDialog<void>(
        context: context,
        barrierColor: Colors.black.withValues(alpha: .42),
        builder: (_) => _NoteReader(item: item),
      );
      return;
    }
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .86),
      builder: (dialogContext) => _PhotoViewer(
        item: item,
        onEdit: () {
          Navigator.of(dialogContext).pop();
          _openEdit(item);
        },
        onDelete: () {
          Navigator.of(dialogContext).pop();
          unawaited(_deleteItem(item));
        },
      ),
    );
  }
}

class _ResourceLoadingSkeleton extends StatelessWidget {
  const _ResourceLoadingSkeleton({
    required this.showMetrics,
    required this.showAlbums,
  });

  final bool showMetrics;
  final bool showAlbums;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1024 ? 3 : 2;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showMetrics) ...[
              const Row(
                children: [
                  Expanded(child: SkeletonBox(height: 72, borderRadius: 16)),
                  SizedBox(width: 12),
                  Expanded(child: SkeletonBox(height: 72, borderRadius: 16)),
                ],
              ),
              const SizedBox(height: 14),
            ],
            if (showAlbums) ...[
              const SkeletonBox(width: 180, height: 42, borderRadius: 14),
              const SizedBox(height: 16),
            ],
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: columns,
              childAspectRatio: 1.2,
              crossAxisSpacing: 18,
              mainAxisSpacing: 18,
              children: List.generate(
                columns * 2,
                (_) => const SkeletonCard(),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ResourceErrorState extends StatelessWidget {
  const _ResourceErrorState({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return FamilyCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(FamilyIcons.errorOutline, size: 34),
          const SizedBox(height: 10),
          const Text(
            'Não foi possível carregar agora.',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text(
            error.toString(),
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 14),
          FamilyFilledButton(
            onPressed: onRetry,
            child: const Text('Tentar de novo'),
          ),
        ],
      ),
    );
  }
}

class _ResourceHero extends StatelessWidget {
  const _ResourceHero({
    required this.resource,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onPressed,
    this.onBack,
  });

  final String resource;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onPressed;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return AppPageHeader(
      title: title,
      subtitle: subtitle,
      icon: _resourceIcon(resource),
      actionLabel: actionLabel,
      actionIcon: actionLabel == null ? null : FamilyIcons.add,
      inlineAction: resource == 'fotos',
      onAction: onPressed,
      onBack: onBack,
    );
  }
}

class _ResourceMetrics extends StatelessWidget {
  const _ResourceMetrics({
    required this.resource,
    required this.total,
    required this.visible,
    required this.albums,
  });

  final String resource;
  final int total;
  final int visible;
  final int albums;

  @override
  Widget build(BuildContext context) {
    final values = [
      _MetricValue(
        _resourceCountLabel(resource),
        total,
        _resourceIcon(resource),
      ),
      if (resource == 'fotos')
        _MetricValue('Álbuns', albums, FamilyIcons.collectionsBookmarkOutlined),
      if (resource == 'fotos')
        _MetricValue('Na visão atual', visible, FamilyIcons.filterAltOutlined),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760 ? values.length : 1;
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: columns,
          childAspectRatio: constraints.maxWidth >= 760 ? 3.6 : 4.8,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: values.map((value) => _ResourceMetricCard(value)).toList(),
        );
      },
    );
  }
}

class _MetricValue {
  const _MetricValue(this.label, this.value, this.icon);
  final String label;
  final int value;
  final IconData icon;
}

class _ResourceMetricCard extends StatelessWidget {
  const _ResourceMetricCard(this.value);

  final _MetricValue value;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return FamilyCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: palette.primary.withValues(alpha: .12),
            foregroundColor: palette.primary,
            child: Icon(value.icon),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${value.value}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  value.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyResourceState extends StatelessWidget {
  const _EmptyResourceState({
    required this.title,
    required this.actionLabel,
    required this.onPressed,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return FamilyCard(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Icon(FamilyIcons.favoriteBorder, color: palette.primary, size: 42),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 14),
          FamilyButton(
              onPressed: onPressed, label: actionLabel, icon: FamilyIcons.add),
        ],
      ),
    );
  }
}

class _FamilyAlbumsGrid extends StatelessWidget {
  const _FamilyAlbumsGrid({
    required this.albums,
    required this.covers,
    required this.onTap,
  });

  final List<PhotoAlbumSummary> albums;
  final Map<String, String> covers;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1024
            ? 4
            : constraints.maxWidth >= 560
                ? 3
                : 2;
        const spacing = 12.0;
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final album in albums)
              SizedBox(
                width: width,
                height: 128,
                child: _FamilyAlbumCard(
                  album: album,
                  coverUrl: covers[album.album],
                  onTap: () => onTap(album.album),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _FamilyAlbumCard extends StatelessWidget {
  const _FamilyAlbumCard({
    required this.album,
    required this.coverUrl,
    required this.onTap,
  });

  final PhotoAlbumSummary album;
  final String? coverUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final hasCover = coverUrl != null && coverUrl!.isNotEmpty;
    return Material(
      color: palette.card,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasCover)
              Image.network(
                coverUrl!,
                headers: authenticatedMediaHeaders(),
                cacheWidth: 600,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _fallback(palette),
              )
            else
              _fallback(palette),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: hasCover ? .62 : .08),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    album.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: hasCover ? Colors.white : palette.foreground,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${album.count} ${album.count == 1 ? 'item' : 'itens'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: hasCover
                          ? Colors.white.withValues(alpha: .86)
                          : palette.muted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallback(AppPalette palette) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.primary.withValues(alpha: .22),
            palette.primary.withValues(alpha: .08),
          ],
        ),
      ),
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Icon(
            FamilyIcons.photoAlbumOutlined,
            color: palette.primary,
            size: 30,
          ),
        ),
      ),
    );
  }
}

class _UnifiedFilesGrid extends StatelessWidget {
  const _UnifiedFilesGrid({
    required this.cards,
    this.twoColumns = true,
  });

  final List<Widget> cards;
  final bool twoColumns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = !twoColumns
            ? 1
            : constraints.maxWidth >= 1280
                ? 4
                : constraints.maxWidth >= 1024
                    ? 3
                    : 2;
        final narrow = constraints.maxWidth < 640;
        final compactGrid = narrow && columns == 2;
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: columns,
          childAspectRatio: columns == 1 ? 1.15 : 0.75,
          crossAxisSpacing: compactGrid ? 12 : 18,
          mainAxisSpacing: compactGrid ? 12 : 18,
          children: cards,
        );
      },
    );
  }
}

class _ResourceGrid extends StatelessWidget {
  const _ResourceGrid({
    required this.resource,
    required this.items,
    required this.onEdit,
    required this.onDelete,
    required this.onView,
  });

  final String resource;
  final List<FamilyItem> items;
  final ValueChanged<FamilyItem> onEdit;
  final ValueChanged<FamilyItem> onDelete;
  final ValueChanged<FamilyItem> onView;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final visualCards = resource == 'fotos' ||
            resource == 'musicas' ||
            resource == 'cartas' ||
            resource == 'notas';
        final noteCards = resource == 'notas';
        final columns = visualCards
            ? (constraints.maxWidth >= 1280
                ? 4
                : constraints.maxWidth >= 1024
                    ? 3
                    : constraints.maxWidth >= 640
                        ? 2
                        : 1)
            : (constraints.maxWidth >= 900
                ? 3
                : constraints.maxWidth >= 620
                    ? 2
                    : 1);
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: columns,
          childAspectRatio: noteCards ? 2.35 : (visualCards ? 1.05 : 1.08),
          crossAxisSpacing: noteCards ? 14 : 32,
          mainAxisSpacing: noteCards ? 14 : 32,
          children: items.map((item) {
            if (resource == 'fotos') {
              return _PhotoCard(
                item: item,
                onEdit: onEdit,
                onDelete: onDelete,
                onView: onView,
              );
            }
            if (resource == 'musicas') {
              return _MusicCard(item: item, onEdit: onEdit, onDelete: onDelete);
            }
            if (resource == 'cartas') {
              return _LetterCard(
                item: item,
                onEdit: onEdit,
                onDelete: onDelete,
                onView: onView,
              );
            }
            if (resource == 'notas') {
              return _NoteCard(
                item: item,
                onEdit: onEdit,
                onDelete: onDelete,
                onView: onView,
              );
            }
            return _TextResourceCard(
              resource: resource,
              item: item,
              onEdit: onEdit,
              onDelete: onDelete,
            );
          }).toList(),
        );
      },
    );
  }
}

class _TextResourceCard extends StatelessWidget {
  const _TextResourceCard({
    required this.resource,
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  final String resource;
  final FamilyItem item;
  final ValueChanged<FamilyItem> onEdit;
  final ValueChanged<FamilyItem> onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            child: FamilyActionCard(
              title: item.title,
              description:
                  item.subtitle.isEmpty ? 'Sem descrição.' : item.subtitle,
              icon: _resourceIcon(resource),
              onTap: () => onEdit(item),
              trailing: Icon(FamilyIcons.chevronRight, color: palette.primary),
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 54),
            ),
          ),
          Positioned(
            left: 18,
            right: 10,
            bottom: 8,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _footerFor(resource, item) ?? _resourceCountLabel(resource),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => onEdit(item),
                  icon: const Icon(FamilyIcons.editOutlined),
                  tooltip: 'Editar',
                ),
                IconButton(
                  onPressed: () => onDelete(item),
                  icon: const Icon(FamilyIcons.deleteOutline),
                  tooltip: 'Excluir',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MusicCard extends StatelessWidget {
  const _MusicCard({
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  final FamilyItem item;
  final ValueChanged<FamilyItem> onEdit;
  final ValueChanged<FamilyItem> onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final moment = item.data['momento']?.toString().trim();
    final link = item.data['linkSpotify']?.toString().trim();
    final hasLink = link != null && link.isNotEmpty;
    return FamilyCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: InkWell(
                onTap: () => onEdit(item),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: dark
                              ? [
                                  palette.primaryDark,
                                  Color.lerp(
                                    palette.primaryDark,
                                    Colors.black,
                                    .35,
                                  )!,
                                ]
                              : [
                                  palette.primary.withValues(alpha: .88),
                                  palette.primaryDark.withValues(alpha: .88),
                                ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 18,
                      right: 18,
                      bottom: 18,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .22),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: .26),
                              ),
                            ),
                            child: const Icon(
                              FamilyIcons.musicNote,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              height: 1.08,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.subtitle.isEmpty
                                ? 'Artista não informado'
                                : item.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: .86),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (moment != null && moment.isNotEmpty)
                      Positioned(
                        top: 10,
                        left: 10,
                        right: 10,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: .32),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              child: Text(
                                moment,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      hasLink ? 'Link do Spotify salvo' : 'Sem link do Spotify',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: hasLink ? palette.primary : palette.muted,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => onEdit(item),
                    icon: const Icon(FamilyIcons.editOutlined),
                    tooltip: 'Editar',
                  ),
                  IconButton(
                    onPressed: () => onDelete(item),
                    icon: const Icon(FamilyIcons.deleteOutline),
                    tooltip: 'Excluir',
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

class _LetterCard extends StatelessWidget {
  const _LetterCard({
    required this.item,
    required this.onEdit,
    required this.onDelete,
    required this.onView,
  });

  final FamilyItem item;
  final ValueChanged<FamilyItem> onEdit;
  final ValueChanged<FamilyItem> onDelete;
  final ValueChanged<FamilyItem> onView;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final preview = item.subtitle.trim();
    return Material(
      color: Colors.transparent,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(color: palette.primary.withValues(alpha: .06)),
            ),
            Positioned(
              left: 18,
              right: 18,
              top: 18,
              bottom: 58,
              child: Material(
                color: palette.card,
                elevation: 3,
                shadowColor: Colors.black.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(4),
                child: InkWell(
                  onTap: () => onView(item),
                  borderRadius: BorderRadius.circular(4),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 52),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PARA MEU AMOR',
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .extension<AppTextThemes>()!
                              .display
                              .copyWith(
                                color: palette.foreground,
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                height: 1.08,
                              ),
                        ),
                        const SizedBox(height: 9),
                        Expanded(
                          child: Text(
                            preview.isEmpty
                                ? 'Uma carta esperando palavras de amor.'
                                : preview,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.muted,
                              height: 1.42,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 112,
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _EnvelopePainter(
                    color: dark
                        ? palette.primaryDark
                        : palette.primary.withValues(alpha: .30),
                    lineColor: dark
                        ? palette.primary.withValues(alpha: .42)
                        : palette.primary.withValues(alpha: .42),
                    paperColor: dark ? const Color(0xff2b1518) : Colors.white,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 8,
              bottom: 5,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Abrir carta',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => onEdit(item),
                    icon: const Icon(FamilyIcons.editOutlined),
                    tooltip: 'Editar',
                  ),
                  IconButton(
                    onPressed: () => onDelete(item),
                    icon: const Icon(FamilyIcons.deleteOutline),
                    tooltip: 'Excluir',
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

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.item,
    required this.onEdit,
    required this.onDelete,
    required this.onView,
  });

  final FamilyItem item;
  final ValueChanged<FamilyItem> onEdit;
  final ValueChanged<FamilyItem> onDelete;
  final ValueChanged<FamilyItem> onView;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final preview = item.subtitle.trim();
    return FamilyCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Material(
          color: palette.card,
          child: InkWell(
            onTap: () => onView(item),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 34,
                        decoration: BoxDecoration(
                          color: palette.primary.withValues(alpha: .10),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          FamilyIcons.stickyNote2Outlined,
                          color: palette.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.foreground,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            height: 1.08,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Text(
                      preview.isEmpty ? 'Nota sem conteúdo.' : preview,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 13,
                        height: 1.32,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Abrir nota',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => onEdit(item),
                        icon: const Icon(FamilyIcons.editOutlined),
                        tooltip: 'Editar',
                      ),
                      IconButton(
                        onPressed: () => onDelete(item),
                        icon: const Icon(FamilyIcons.deleteOutline),
                        tooltip: 'Excluir',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoCard extends StatelessWidget {
  const _PhotoCard({
    required this.item,
    required this.onEdit,
    required this.onDelete,
    required this.onView,
  });

  final FamilyItem item;
  final ValueChanged<FamilyItem> onEdit;
  final ValueChanged<FamilyItem> onDelete;
  final ValueChanged<FamilyItem> onView;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final isDocument = item.tipo == 'arquivo';
    final fileName = _fileNameFor(item);
    final description = item.subtitle.trim();
    final preview = InkWell(
      onTap: () => onView(item),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (isDocument)
            _DocumentPreview(
              fileName: fileName,
              palette: palette,
            )
          else
            ColoredBox(
              color: palette.primary.withValues(alpha: .08),
              child: item.tipo == 'video'
                  ? Icon(
                      FamilyIcons.playCircleFill,
                      color: palette.primary,
                      size: 64,
                    )
                  : Image.network(
                      _photoUrl(item),
                      headers: authenticatedMediaHeaders(),
                      cacheWidth: 640,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return const Center(
                          child: SkeletonBox(
                            width: 120,
                            height: 120,
                            borderRadius: 18,
                          ),
                        );
                      },
                      errorBuilder: (_, __, ___) => Icon(
                        FamilyIcons.photo,
                        color: palette.primary,
                        size: 48,
                      ),
                    ),
            ),
        ],
      ),
    );
    if (!isDocument) {
      return FamilyCard(
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: preview,
        ),
      );
    }
    return FamilyCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            Expanded(child: preview),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fileName.isNotEmpty ? fileName : 'Arquivo',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.foreground,
                      fontWeight: FontWeight.w800,
                      height: 1.35,
                    ),
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _fileTypeLabel(item),
                          style: TextStyle(
                            color: palette.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => onEdit(item),
                        icon: const Icon(FamilyIcons.editOutlined),
                        tooltip: 'Editar',
                      ),
                      IconButton(
                        onPressed: () => onDelete(item),
                        icon: const Icon(FamilyIcons.deleteOutline),
                        tooltip: 'Excluir',
                      ),
                    ],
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

class _DocumentPreview extends StatelessWidget {
  const _DocumentPreview({required this.fileName, required this.palette});

  final String fileName;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final extension = _fileExtension(fileName);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.primary.withValues(alpha: .16),
            palette.primary.withValues(alpha: .05),
          ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 74,
              height: 88,
              decoration: BoxDecoration(
                color: palette.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: palette.primary.withValues(alpha: .28),
                ),
                boxShadow: [
                  BoxShadow(
                    color: palette.primary.withValues(alpha: .12),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Icon(
                _iconForExtension(extension),
                color: palette.primary,
                size: 40,
              ),
            ),
            if (extension.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: palette.primary.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  extension.toUpperCase(),
                  style: TextStyle(
                    color: palette.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ResourceDialog extends StatefulWidget {
  const ResourceDialog({
    super.key,
    required this.title,
    required this.resource,
    required this.onSave,
    this.initial,
  });

  final String title;
  final String resource;
  final Future<void> Function(Map<String, dynamic> data) onSave;
  final FamilyItem? initial;

  @override
  State<ResourceDialog> createState() => _ResourceDialogState();
}

class _ResourceDialogState extends State<ResourceDialog> {
  final title = TextEditingController();
  final subtitle = TextEditingController();
  final extra = TextEditingController();
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final item = widget.initial;
    if (item != null) {
      title.text = item.title;
      subtitle.text = item.subtitle;
      extra.text = item.data['linkSpotify']?.toString() ??
          item.data['momento']?.toString() ??
          '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSheetHeader(
            title: widget.initial == null
                ? 'Novo item em ${widget.title}'
                : 'Editar ${widget.title}',
            subtitle: widget.resource == 'notas'
                ? 'Preencha as informações e salve a nota.'
                : 'Preencha as informações e salve a lembrança.',
            icon: _resourceIcon(widget.resource),
          ),
          const SizedBox(height: 16),
          FamilyTextField(
            controller: title,
            decoration: InputDecoration(
              labelText:
                  widget.resource == 'fotos' ? 'Título ou URL' : 'Título',
            ),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 10),
          FamilyTextField(
            controller: subtitle,
            decoration: InputDecoration(
              labelText:
                  widget.resource == 'cartas' || widget.resource == 'notas'
                      ? 'Conteúdo'
                      : 'Texto / artista',
            ),
            minLines: widget.resource == 'cartas' || widget.resource == 'notas'
                ? 7
                : 1,
            maxLines: widget.resource == 'cartas' || widget.resource == 'notas'
                ? 12
                : 1,
            textInputAction:
                widget.resource == 'cartas' || widget.resource == 'notas'
                    ? TextInputAction.newline
                    : TextInputAction.done,
            onSubmitted:
                widget.resource == 'cartas' || widget.resource == 'notas'
                    ? null
                    : (_) => _save(),
          ),
          if (widget.resource != 'cartas' && widget.resource != 'notas') ...[
            const SizedBox(height: 10),
            FamilyTextField(
              controller: extra,
              decoration: const InputDecoration(labelText: 'Extra'),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
            ),
          ],
          const SizedBox(height: 18),
          AppSheetActions(
            onCancel: saving ? null : () => Navigator.pop(context),
            onSave: saving ? null : _save,
            loading: saving,
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    setState(() => saving = true);
    try {
      final data = switch (widget.resource) {
        'musicas' => {
            'titulo': title.text,
            'artista': subtitle.text,
            'linkSpotify': extra.text,
            'momento': 'Especial',
          },
        'cartas' => {'titulo': title.text, 'conteudo': subtitle.text},
        'notas' => {'titulo': title.text, 'conteudo': subtitle.text},
        'fotos' => {
            'url': title.text,
            'texto': subtitle.text,
            'tipo': extra.text == 'video' ? 'video' : 'imagem',
          },
        _ => <String, dynamic>{},
      };
      await widget.onSave(data);
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }
}

class PhotoMemorySheet extends StatefulWidget {
  const PhotoMemorySheet({
    super.key,
    required this.repository,
    required this.toast,
    required this.onSave,
    this.item,
    this.albums = const [],
    this.initialAlbum,
  });

  final FamilyRepository repository;
  final ToastController toast;
  final FamilyItem? item;
  final List<String> albums;
  final String? initialAlbum;
  final Future<void> Function(Map<String, dynamic> data) onSave;

  @override
  State<PhotoMemorySheet> createState() => _PhotoMemorySheetState();
}

enum _PickedMediaType { image, video, document }

class _PhotoMemorySheetState extends State<PhotoMemorySheet> {
  static const _newAlbum = '__new__';
  final texto = TextEditingController();
  final album = TextEditingController(text: 'Geral');
  String _albumChoice = _newAlbum;
  DateTime? date;
  XFile? file;
  _PickedMediaType? pickedType;
  bool saving = false;

  List<String> get _albumOptions {
    final options = <String>[];
    for (final value in widget.albums) {
      final trimmed = value.trim();
      if (trimmed.isNotEmpty && !options.contains(trimmed))
        options.add(trimmed);
    }
    final current = widget.item?.album.trim() ?? '';
    if (current.isNotEmpty && !options.contains(current)) options.add(current);
    return options;
  }

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    final initial = item != null
        ? item.album
        : (widget.initialAlbum?.trim().isNotEmpty == true
            ? widget.initialAlbum!.trim()
            : 'Geral');
    album.text = initial;
    final options = _albumOptions;
    if (options.contains(initial)) {
      _albumChoice = initial;
    } else {
      _albumChoice = _newAlbum;
    }
    if (item != null) {
      texto.text = item.subtitle;
      date = DateTime.tryParse(item.data['data']?.toString() ?? '');
    }
  }

  @override
  void dispose() {
    texto.dispose();
    album.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<_PickedMediaType>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(FamilyIcons.photoLibraryOutlined),
              title: const Text('Foto da galeria'),
              onTap: () => Navigator.pop(context, _PickedMediaType.image),
            ),
            ListTile(
              leading: const Icon(FamilyIcons.videoLibraryOutlined),
              title: const Text('Vídeo da galeria'),
              onTap: () => Navigator.pop(context, _PickedMediaType.video),
            ),
            ListTile(
              leading: const Icon(FamilyIcons.uploadFile),
              title: const Text('Documento ou arquivo'),
              subtitle:
                  const Text('PDF, Word, Excel, apresentação, texto ou ZIP'),
              onTap: () => Navigator.pop(context, _PickedMediaType.document),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    XFile? picked;
    if (source == _PickedMediaType.document) {
      picked = await file_selector.openFile(
        acceptedTypeGroups: const [
          file_selector.XTypeGroup(
            label: 'Documentos',
            extensions: [
              'pdf',
              'doc',
              'docx',
              'xls',
              'xlsx',
              'ppt',
              'pptx',
              'txt',
              'csv',
              'zip',
            ],
          ),
        ],
      );
    } else if (source == _PickedMediaType.image) {
      picked = await picker.pickImage(source: ImageSource.gallery);
    } else {
      picked = await picker.pickVideo(source: ImageSource.gallery);
    }
    if (picked != null && mounted) {
      setState(() {
        file = picked;
        pickedType = source;
        if (source == _PickedMediaType.document && album.text.trim().isEmpty) {
          album.text = 'Documentos';
        } else if (source == _PickedMediaType.document &&
            album.text.trim() == 'Geral') {
          album.text = 'Documentos';
        }
      });
    }
  }

  Future<void> _save() async {
    if (widget.item == null && file == null) {
      return;
    }
    setState(() => saving = true);
    try {
      var url = widget.item?.url ?? '';
      var tipo = widget.item?.tipo ?? 'imagem';
      if (file != null) {
        url = await widget.repository.uploadPhotoFile(file!);
        final ext = file!.name.split('.').last.toLowerCase();
        if (pickedType == _PickedMediaType.document) {
          tipo = 'arquivo';
        } else if (pickedType == _PickedMediaType.video ||
            ['mp4', 'webm'].contains(ext)) {
          tipo = 'video';
        } else if (_documentExtensions.contains(ext)) {
          tipo = 'arquivo';
        } else {
          tipo = 'imagem';
        }
      }
      final fileName = file?.name ?? widget.item?.data['fileName']?.toString();
      final albumValue = widget.albums.isNotEmpty && _albumChoice != _newAlbum
          ? _albumChoice
          : album.text.trim();
      await widget.onSave({
        'url': url,
        'tipo': tipo,
        'texto': texto.text.trim(),
        'album': albumValue.isEmpty ? 'Geral' : albumValue,
        if (fileName != null && fileName.trim().isNotEmpty)
          'fileName': fileName.trim(),
        if (date != null) 'data': _datePayload(date!),
      });
      if (mounted) Navigator.pop(context);
    } catch (error) {
      widget.toast.error(error.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.item == null ? 'Adicionar item' : 'Editar item',
              style: TextStyle(
                color: palette.primary,
                fontWeight: FontWeight.w900,
                fontSize: 22,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Escolha uma foto, vídeo ou documento, organize por álbum ou pasta e marque a data.',
              style: TextStyle(color: palette.muted, height: 1.35),
            ),
            const SizedBox(height: 16),
            FamilyOutlinedButton.icon(
              onPressed: saving ? null : _pickFile,
              icon: const Icon(FamilyIcons.uploadFile),
              label: Text(
                file == null ? 'Escolher foto, vídeo ou arquivo' : file!.name,
              ),
            ),
            const SizedBox(height: 12),
            if (_albumOptions.isNotEmpty) ...[
              FamilySelect<String>(
                key: ValueKey('album-$_albumChoice'),
                value: _albumChoice,
                label: 'Álbum',
                options: [
                  for (final name in _albumOptions)
                    FamilySelectOption(value: name, label: name),
                  const FamilySelectOption(
                    value: _newAlbum,
                    label: 'Novo álbum',
                  ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _albumChoice = value;
                    if (value != _newAlbum) {
                      album.text = value;
                    } else if (_albumOptions.contains(album.text.trim())) {
                      album.text = '';
                    }
                  });
                },
              ),
              if (_albumChoice == _newAlbum) ...[
                const SizedBox(height: 10),
                FamilyTextField(
                  controller: album,
                  decoration: const InputDecoration(
                    labelText: 'Nome do novo álbum',
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                ),
              ],
            ] else
              FamilyTextField(
                controller: album,
                decoration: const InputDecoration(labelText: 'Álbum ou pasta'),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
              ),
            const SizedBox(height: 10),
            FamilyTextField(
              controller: texto,
              decoration: const InputDecoration(labelText: 'Descrição'),
              minLines: 2,
              maxLines: 4,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 10),
            FamilyDateField(
              label: 'Data da memória',
              value: date,
              onChanged: (value) => setState(() => date = value),
              lastDate: DateTime.now().add(const Duration(days: 365)),
            ),
            const SizedBox(height: 18),
            AppSheetActions(
              onCancel: saving ? null : () => Navigator.pop(context),
              onSave: saving ? null : _save,
              loading: saving,
            ),
          ],
        ),
      ),
    );
  }
}

String _datePayload(DateTime value) {
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return '${value.year}-$month-$day';
}

class _LetterReader extends StatelessWidget {
  const _LetterReader({required this.item});

  final FamilyItem item;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final date = item.data['data']?.toString().split('T').first ?? '';
    final screenHeight = MediaQuery.sizeOf(context).height;
    return Dialog(
      insetPadding: const EdgeInsets.all(18),
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 900,
          maxHeight: screenHeight * .90,
        ),
        child: SingleChildScrollView(
          child: Material(
            color: palette.card,
            elevation: 8,
            shadowColor: Colors.black.withValues(alpha: .18),
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(30, 30, 30, 34),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'PARA MEU AMOR',
                          style: TextStyle(
                            color: palette.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (date.isNotEmpty)
                        Text(
                          date,
                          style: TextStyle(
                            color: palette.muted,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    item.title,
                    style: Theme.of(context)
                        .extension<AppTextThemes>()!
                        .display
                        .copyWith(
                          color: palette.foreground,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          height: 1.12,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: 52,
                    height: 2,
                    color: palette.primary.withValues(alpha: .48),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    item.subtitle,
                    style: TextStyle(
                      color: palette.foreground,
                      fontSize: 17,
                      height: 1.72,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Com todo o meu amor,',
                          style: TextStyle(
                            color: palette.muted,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Icon(FamilyIcons.favorite,
                            color: palette.primary, size: 22),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteReader extends StatelessWidget {
  const _NoteReader({required this.item});

  final FamilyItem item;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final date = item.data['data']?.toString().split('T').first ?? '';
    final screenHeight = MediaQuery.sizeOf(context).height;
    return Dialog(
      insetPadding: const EdgeInsets.all(18),
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 900,
          maxHeight: screenHeight * .90,
        ),
        child: SingleChildScrollView(
          child: FamilyCard(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(FamilyIcons.stickyNote2Outlined,
                        color: palette.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Nota',
                        style: TextStyle(
                          color: palette.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (date.isNotEmpty)
                      Text(
                        date,
                        style: TextStyle(
                          color: palette.muted,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  item.title,
                  style: TextStyle(
                    color: palette.foreground,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    height: 1.12,
                  ),
                ),
                const SizedBox(height: 14),
                Divider(color: palette.border),
                const SizedBox(height: 14),
                Text(
                  item.subtitle.isEmpty ? 'Nota sem conteúdo.' : item.subtitle,
                  style: TextStyle(
                    color: palette.foreground,
                    fontSize: 16,
                    height: 1.62,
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

class _EnvelopePainter extends CustomPainter {
  const _EnvelopePainter({
    required this.color,
    required this.lineColor,
    this.paperColor = Colors.white,
  });

  final Color color;
  final Color lineColor;
  final Color paperColor;

  @override
  void paint(Canvas canvas, Size size) {
    final back = Paint()..color = Color.alphaBlend(color, paperColor);
    final flap = Paint()
      ..color = Color.alphaBlend(
        color.withValues(alpha: .78),
        paperColor,
      );
    final front = Paint()
      ..color = Color.alphaBlend(
        color.withValues(alpha: .92),
        paperColor,
      );
    final line = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(8),
    );
    canvas.drawRRect(rect, back);

    final openFlap = Path()
      ..moveTo(5, size.height * .22)
      ..lineTo(size.width / 2, size.height * .68)
      ..lineTo(size.width - 5, size.height * .22)
      ..lineTo(size.width / 2, 0)
      ..close();
    canvas.drawPath(openFlap, flap);
    canvas.drawPath(openFlap, line);

    final leftFold = Path()
      ..moveTo(0, size.height * .28)
      ..lineTo(size.width / 2, size.height * .66)
      ..lineTo(0, size.height)
      ..close();
    final rightFold = Path()
      ..moveTo(size.width, size.height * .28)
      ..lineTo(size.width / 2, size.height * .66)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(leftFold, front);
    canvas.drawPath(rightFold, front);

    final frontFold = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width / 2, size.height * .57)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(frontFold, front);
    canvas.drawPath(leftFold, line);
    canvas.drawPath(rightFold, line);
    canvas.drawPath(frontFold, line);

    final sealCenter = Offset(size.width / 2, size.height * .60);
    canvas.drawCircle(sealCenter, 14, Paint()..color = const Color(0xffc93f78));
    final heart = Path()
      ..moveTo(sealCenter.dx, sealCenter.dy + 5)
      ..cubicTo(
        sealCenter.dx - 12,
        sealCenter.dy - 2,
        sealCenter.dx - 7,
        sealCenter.dy - 10,
        sealCenter.dx,
        sealCenter.dy - 4,
      )
      ..cubicTo(
        sealCenter.dx + 7,
        sealCenter.dy - 10,
        sealCenter.dx + 12,
        sealCenter.dy - 2,
        sealCenter.dx,
        sealCenter.dy + 5,
      );
    canvas.drawPath(heart, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_EnvelopePainter oldDelegate) {
    return color != oldDelegate.color ||
        lineColor != oldDelegate.lineColor ||
        paperColor != oldDelegate.paperColor;
  }
}

class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({required this.item, this.onEdit, this.onDelete});

  final FamilyItem item;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  Future<void> _openFile() async {
    final uri = Uri.tryParse(_photoUrl(item));
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  String get _dateLabel {
    final raw = item.data['data']?.toString().split('T').first ?? '';
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return '';
    return '${parsed.day.toString().padLeft(2, '0')}/'
        '${parsed.month.toString().padLeft(2, '0')}/${parsed.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isDocument = item.tipo == 'arquivo';
    final fileName = _fileNameFor(item);
    final description = item.subtitle.trim();
    final date = _dateLabel;
    final isVideo = item.tipo == 'video';
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 960,
          maxHeight: MediaQuery.sizeOf(context).height * .92,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: ColoredBox(
            color: const Color(0xFF121212),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: 'Fechar',
                        icon:
                            const Icon(FamilyIcons.close, color: Colors.white),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          isDocument && fileName.isNotEmpty
                              ? fileName
                              : item.album,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      if (onEdit != null)
                        IconButton(
                          onPressed: onEdit,
                          tooltip: 'Editar',
                          icon: const Icon(
                            FamilyIcons.editOutlined,
                            color: Colors.white,
                          ),
                        ),
                      if (onDelete != null)
                        IconButton(
                          onPressed: onDelete,
                          tooltip: 'Excluir',
                          icon: const Icon(
                            FamilyIcons.deleteOutline,
                            color: Colors.white,
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: isDocument
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _iconForExtension(
                                    _fileExtension(fileName),
                                  ),
                                  color: Colors.white70,
                                  size: 72,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  fileName,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _fileTypeLabel(item),
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                FamilyFilledButton.icon(
                                  onPressed: _openFile,
                                  icon: const Icon(
                                    FamilyIcons.openInNew,
                                    size: 18,
                                  ),
                                  label: const Text('Abrir arquivo'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : isVideo
                          ? InkWell(
                              onTap: _openFile,
                              child: const Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      FamilyIcons.playCircleFill,
                                      color: Colors.white,
                                      size: 84,
                                    ),
                                    SizedBox(height: 10),
                                    Text(
                                      'Abrir vídeo',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : InteractiveViewer(
                              minScale: 1,
                              maxScale: 5,
                              child: SizedBox.expand(
                                child: Image.network(
                                  _photoUrl(item),
                                  headers: authenticatedMediaHeaders(),
                                  cacheWidth: 1600,
                                  fit: BoxFit.contain,
                                  loadingBuilder:
                                      (context, child, loadingProgress) {
                                    if (loadingProgress == null) return child;
                                    return const Center(
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                      ),
                                    );
                                  },
                                  errorBuilder: (_, __, ___) => const Center(
                                    child: Icon(
                                      FamilyIcons.brokenImageOutlined,
                                      color: Colors.white54,
                                      size: 56,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                ),
                if (description.isNotEmpty || date.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (description.isNotEmpty)
                          Text(
                            description,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              height: 1.35,
                            ),
                          ),
                        if (description.isNotEmpty && date.isNotEmpty)
                          const SizedBox(height: 4),
                        if (date.isNotEmpty)
                          Text(
                            date,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 12,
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

String _fileNameFor(FamilyItem item) {
  final stored = item.data['fileName']?.toString().trim() ?? '';
  if (stored.isNotEmpty) return stored;
  final url = item.url.split('/').last.trim();
  return url.isEmpty ? 'Arquivo' : url;
}

String _fileExtension(String fileName) {
  final value = fileName.trim();
  final dot = value.lastIndexOf('.');
  if (dot < 0 || dot == value.length - 1) return '';
  return value.substring(dot + 1).toLowerCase();
}

String _fileTypeLabel(FamilyItem item) {
  final extension = _fileExtension(_fileNameFor(item));
  if (item.tipo == 'video') return 'Vídeo';
  if (item.tipo != 'arquivo') return 'Foto';
  return extension.isEmpty ? 'Arquivo' : 'Arquivo ${extension.toUpperCase()}';
}

IconData _iconForExtension(String extension) {
  return switch (extension.toLowerCase()) {
    'pdf' || 'doc' || 'docx' || 'txt' || 'odt' => FamilyIcons.menuBookOutlined,
    'xls' || 'xlsx' || 'csv' => FamilyIcons.gridOnOutlined,
    'ppt' || 'pptx' => FamilyIcons.collectionsBookmarkOutlined,
    'zip' || 'rar' || '7z' => FamilyIcons.uploadFile,
    _ => FamilyIcons.uploadFile,
  };
}

const _documentExtensions = {
  'pdf',
  'doc',
  'docx',
  'xls',
  'xlsx',
  'ppt',
  'pptx',
  'txt',
  'csv',
  'zip',
};

String _titleFor(String resource, String fallback) {
  return switch (resource) {
    'musicas' => 'Playlist do Nosso Amor',
    'cartas' => 'Cartas de Amor',
    'notas' => 'Notas',
    'fotos' => 'Memórias',
    _ => fallback,
  };
}

String _photoUrl(FamilyItem item) {
  if (item.url.startsWith('http')) return item.url;
  return AppConfig.apiUri(
    '/fotos/file?path=${Uri.encodeQueryComponent(item.url)}',
  ).toString();
}

String _subtitleFor(String resource) {
  return switch (resource) {
    'musicas' => 'Nossa trilha de memórias.',
    'cartas' => 'Cartas para quem você ama.',
    'notas' => 'Ideias e lembretes da família.',
    'fotos' => 'Fotos, arquivos e álbuns da família.',
    _ => '',
  };
}

String _actionLabelFor(String resource) {
  return switch (resource) {
    'musicas' => 'Adicionar Nova Música',
    'cartas' => 'Escrever Nova Carta',
    'notas' => 'Nova Nota',
    'fotos' => 'Adicionar item',
    _ => 'Adicionar',
  };
}

String? _footerFor(String resource, FamilyItem item) {
  return switch (resource) {
    'musicas' => item.data['momento']?.toString(),
    _ => null,
  };
}

IconData _resourceIcon(String resource) {
  return switch (resource) {
    'musicas' => FamilyIcons.musicNoteOutlined,
    'cartas' => FamilyIcons.cardGiftcardOutlined,
    'notas' => FamilyIcons.stickyNote2Outlined,
    'fotos' => FamilyIcons.photoLibraryOutlined,
    _ => FamilyIcons.favoriteOutline,
  };
}

String _resourceCountLabel(String resource) {
  return switch (resource) {
    'musicas' => 'Músicas',
    'cartas' => 'Cartas',
    'notas' => 'Notas',
    'fotos' => 'Itens',
    _ => 'Itens',
  };
}
