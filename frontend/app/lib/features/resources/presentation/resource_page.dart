import 'dart:async';

import 'package:file_selector/file_selector.dart' as file_selector;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/auth/authenticated_media.dart';
import '../../../core/church/church_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import 'package:family_ui/family_ui.dart';
import '../../../core/widgets/app_fixed_header_scroll_view.dart';
import '../../../core/widgets/app_infinite_loader.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/love_background.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/family_repository.dart';
import '../../../data/models.dart';
import 'church_file_viewer_page.dart';

class ResourcePage extends StatefulWidget {
  const ResourcePage({
    super.key,
    required this.title,
    required this.resource,
    required this.repository,
    required this.toast,
  });

  final String title;
  final String resource;
  final FamilyRepository repository;
  final ToastController toast;

  @override
  State<ResourcePage> createState() => _ResourcePageState();
}

class _ResourcePageState extends State<ResourcePage> {
  static const _pageLimit = 24;

  List<PhotoAlbumSummary> albums = const [];
  List<FamilyItem> items = const [];
  int page = 0;
  int pages = 0;
  int total = 0;
  bool loading = true;
  bool loadingMore = false;
  String? selectedAlbum;
  Object? error;
  int requestId = 0;

  String _filesFilter = 'todos';
  String _filesQuery = '';
  int _churchRequestId = 0;
  Timer? _filesSearchDebounce;
  final _filesSearch = TextEditingController();

  List<ChurchFileItem> _churchItems = const [];
  List<ChurchFileCategory> _churchCategories = const [];
  int _churchPage = 0;
  int _churchPages = 1;
  int _churchTotal = 0;
  bool _churchLoading = false;
  bool _churchLoadingMore = false;
  Object? _churchError;

  bool get hasMore => page < pages;
  bool get _hasMoreChurch => _churchPage < _churchPages;

  bool _isChurchFilterValue(String value) {
    return value == 'escrituras' ||
        value == 'estudo' ||
        value == 'familia' ||
        value == 'revistas';
  }

  bool get _usesPersonal {
    if (widget.resource != 'fotos') return true;
    if (selectedAlbum != null) return true;
    return _filesFilter == 'todos' ||
        _filesFilter == 'imagem' ||
        _filesFilter == 'video' ||
        _filesFilter == 'arquivo';
  }

  bool get _usesChurch {
    if (widget.resource != 'fotos') return false;
    if (selectedAlbum != null) return false;
    return _filesFilter == 'todos' || _isChurchFilterValue(_filesFilter);
  }

  String? get _personalTipo {
    if (widget.resource != 'fotos') return null;
    if (_filesFilter == 'imagem' ||
        _filesFilter == 'video' ||
        _filesFilter == 'arquivo') {
      return _filesFilter;
    }
    return null;
  }

  String? get _churchCategoryFilter =>
      _isChurchFilterValue(_filesFilter) ? _filesFilter : null;

  bool get _filesHasMore =>
      (_usesPersonal && hasMore) || (_usesChurch && _hasMoreChurch);

  bool get _filesLoading =>
      (_usesPersonal && loading) || (_usesChurch && _churchLoading);

  bool get _filesLoadingMore =>
      (_usesPersonal && loadingMore) || (_usesChurch && _churchLoadingMore);

  int get _filesTotal =>
      (_usesPersonal ? total : 0) + (_usesChurch ? _churchTotal : 0);

  @override
  void initState() {
    super.initState();
    _load(reset: true);
    if (widget.resource == 'fotos') {
      unawaited(_loadChurch(reset: true));
    }
  }

  @override
  void dispose() {
    _filesSearchDebounce?.cancel();
    _filesSearch.dispose();
    super.dispose();
  }

  Future<void> _loadChurch({required bool reset}) async {
    if (widget.resource != 'fotos' || !_usesChurch) {
      if (reset && mounted) {
        _churchRequestId++;
        setState(() {
          _churchItems = const [];
          _churchPage = 0;
          _churchPages = 1;
          _churchTotal = 0;
          _churchLoading = false;
          _churchLoadingMore = false;
          _churchError = null;
        });
      }
      return;
    }
    if (!reset && (_churchLoading || _churchLoadingMore || !_hasMoreChurch)) {
      return;
    }
    final request = reset ? ++_churchRequestId : _churchRequestId;
    setState(() {
      if (reset) {
        _churchLoading = true;
        _churchLoadingMore = false;
        _churchError = null;
      } else {
        _churchLoadingMore = true;
      }
    });
    try {
      final catalog = await widget.repository.listChurchFiles(
        page: reset ? 1 : _churchPage + 1,
        limit: 8,
        category: _churchCategoryFilter,
        query: _filesQuery,
      );
      if (!mounted || request != _churchRequestId) return;
      setState(() {
        _churchItems = reset
            ? List.of(catalog.items)
            : [..._churchItems, ...catalog.items];
        _churchCategories = catalog.categories;
        _churchPage = catalog.page;
        _churchPages = catalog.pages;
        _churchTotal = catalog.total;
        _churchLoading = false;
        _churchLoadingMore = false;
        _churchError = null;
      });
    } catch (caught) {
      if (!mounted || request != _churchRequestId) return;
      setState(() {
        _churchLoading = false;
        _churchLoadingMore = false;
        _churchError = caught;
        if (reset) _churchItems = const [];
      });
      if (!reset) widget.toast.error(caught.toString());
    }
  }

  Future<void> _openChurchFile(ChurchFileItem file) async {
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => ChurchFileViewerPage.forFile(file),
      ),
    );
  }

  Future<void> _load({required bool reset}) async {
    if (widget.resource == 'fotos' && !_usesPersonal) {
      if (reset && mounted) {
        requestId++;
        setState(() {
          loading = false;
          loadingMore = false;
          error = null;
          items = const [];
          page = 0;
          pages = 0;
          total = 0;
        });
      }
      return;
    }
    if (!reset && (loadingMore || !hasMore)) return;
    final request = reset ? ++requestId : requestId;
    setState(() {
      if (reset) {
        loading = true;
        loadingMore = false;
        error = null;
        items = const [];
        if (widget.resource != 'fotos' || _filesFilter == 'todos') {
          albums = const [];
        }
        page = 0;
        pages = 0;
        total = 0;
      } else {
        loadingMore = true;
      }
    });
    try {
      final nextAlbums = reset && widget.resource == 'fotos'
          ? widget.repository.listPhotoAlbums()
          : Future.value(albums);
      final resultFuture = widget.repository.listPage(
        widget.resource,
        reset ? 1 : page + 1,
        _pageLimit,
        album: selectedAlbum,
        tipo: _personalTipo,
        query: widget.resource == 'fotos' ? _filesQuery : null,
      );
      final loadedAlbums = await nextAlbums;
      final result = await resultFuture;
      if (!mounted || request != requestId) return;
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
    if (selectedAlbum == album) return;
    _filesSearchDebounce?.cancel();
    setState(() {
      selectedAlbum = album;
      if (album != null && _isChurchFilterValue(_filesFilter)) {
        _filesFilter = 'todos';
      }
    });
    unawaited(_load(reset: true));
    if (widget.resource == 'fotos') {
      unawaited(_loadChurch(reset: true));
    }
  }

  void _selectFilesFilter(String value) {
    if (_filesFilter == value) return;
    _filesSearchDebounce?.cancel();
    setState(() {
      _filesFilter = value;
      if (_isChurchFilterValue(value)) selectedAlbum = null;
    });
    unawaited(_load(reset: true));
    unawaited(_loadChurch(reset: true));
  }

  void _onFilesQueryChanged(String value) {
    setState(() => _filesQuery = value);
    _filesSearchDebounce?.cancel();
    _filesSearchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      unawaited(_load(reset: true));
      if (widget.resource == 'fotos') {
        unawaited(_loadChurch(reset: true));
      }
    });
  }

  void _clearFilesSearch() {
    _filesSearchDebounce?.cancel();
    _filesSearch.clear();
    setState(() => _filesQuery = '');
    unawaited(_load(reset: true));
    if (widget.resource == 'fotos') {
      unawaited(_loadChurch(reset: true));
    }
  }

  void _clearFilesFilters() {
    _filesSearchDebounce?.cancel();
    _filesSearch.clear();
    setState(() {
      _filesQuery = '';
      _filesFilter = 'todos';
      selectedAlbum = null;
    });
    unawaited(_load(reset: true));
    if (widget.resource == 'fotos') {
      unawaited(_loadChurch(reset: true));
    }
  }

  void _loadMoreFiles() {
    if (_usesPersonal && hasMore) {
      unawaited(_load(reset: false));
    }
    if (_usesChurch && _hasMoreChurch) {
      unawaited(_loadChurch(reset: false));
    }
  }

  void _reload() {
    unawaited(_load(reset: true));
    if (widget.resource == 'fotos') {
      unawaited(_loadChurch(reset: true));
    }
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
                  albums: albums.length,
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

  List<Widget> _buildFileCards(BuildContext context) {
    final personal = _usesPersonal ? items : const <FamilyItem>[];
    final church = _usesChurch ? _churchItems : const <ChurchFileItem>[];
    final labels = {
      for (final category in _churchCategories) category.id: category.label,
    };
    final cards = <Widget>[];
    var personalIndex = 0;
    var churchIndex = 0;
    var personalBlock = 0;
    while (personalIndex < personal.length || churchIndex < church.length) {
      final addPersonal = personalIndex < personal.length &&
          (churchIndex >= church.length || personalBlock < 2);
      if (addPersonal) {
        final item = personal[personalIndex++];
        cards.add(
          _PhotoCard(
            item: item,
            onEdit: _openEdit,
            onDelete: _deleteItem,
            onView: _openPhotoViewer,
          ),
        );
        personalBlock++;
      } else {
        final file = church[churchIndex++];
        cards.add(
          _ChurchFileCard(
            file: file,
            categoryLabel: labels[file.category] ??
                _churchCategoryFallbackLabel(file.category),
            onOpen: () => unawaited(_openChurchFile(file)),
          ),
        );
        personalBlock = 0;
      }
    }
    return cards;
  }

  Widget _buildFilesPage(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final cards = _buildFileCards(context);
    final initialLoading =
        _filesLoading && items.isEmpty && _churchItems.isEmpty;
    final initialError = !_filesLoading &&
        items.isEmpty &&
        _churchItems.isEmpty &&
        (error != null || _churchError != null);
    final hasActiveFilters = _filesQuery.trim().isNotEmpty ||
        _filesFilter != 'todos' ||
        selectedAlbum != null;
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
          onEndReached: _filesHasMore ? _loadMoreFiles : null,
          children: [
            FamilyTextField(
              controller: _filesSearch,
              hint: 'Buscar em fotos, arquivos e materiais da Igreja',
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
            const SizedBox(height: 12),
            _FilesFilterBar(
              selected: _filesFilter,
              categories: _churchCategories,
              onSelected: _selectFilesFilter,
            ),
            if (_usesPersonal && albums.isNotEmpty) ...[
              const SizedBox(height: 10),
              _AlbumChipBar(
                albums: albums,
                selectedAlbum: selectedAlbum,
                onSelected: _selectAlbum,
              ),
            ],
            const SizedBox(height: 12),
            if (_filesLoading && !initialLoading)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: palette.primary,
                  backgroundColor: palette.primary.withValues(alpha: .12),
                ),
              ),
            if (initialLoading)
              const _ResourceLoadingSkeleton(
                showMetrics: false,
                showAlbums: false,
              )
            else if (initialError)
              _ResourceErrorState(
                error: error ?? _churchError!,
                onRetry: _reload,
              )
            else ...[
              Text(
                '$_filesTotal ${_filesTotal == 1 ? 'item' : 'itens'}',
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              if (cards.isEmpty)
                hasActiveFilters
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
                              'Nenhum arquivo encontrado.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 10),
                            FamilyOutlinedButton(
                              onPressed: _clearFilesFilters,
                              child: const Text('Limpar filtros'),
                            ),
                          ],
                        ),
                      )
                    : _EmptyResourceState(
                        title: 'Arquivos ainda está vazio.',
                        actionLabel: _actionLabelFor(widget.resource),
                        onPressed: () => _openCreate(context),
                      )
              else
                _UnifiedFilesGrid(cards: cards),
              if (_filesHasMore)
                AppInfiniteLoader(
                  page: page + _churchPage,
                  hasMore: _filesHasMore,
                  loading: _filesLoadingMore || _filesLoading,
                  onLoadMore: _loadMoreFiles,
                ),
              const SizedBox(height: 14),
              Text(
                'Materiais oficiais publicados pela Igreja em '
                'churchofjesuschrist.org são exibidos dentro do app, '
                'e o Sião não é afiliado à Igreja.',
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 11.5,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _openCreate(BuildContext context) {
    showAppSheet<void>(
      context: context,
      builder: (context) => widget.resource == 'fotos'
          ? PhotoMemorySheet(
              repository: widget.repository,
              toast: widget.toast,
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
      builder: (context) => widget.resource == 'fotos'
          ? PhotoMemorySheet(
              repository: widget.repository,
              toast: widget.toast,
              item: item,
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
    showAppSheet<void>(
      context: context,
      builder: (_) => _PhotoViewer(item: item),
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
        final columns = constraints.maxWidth >= 1024
            ? 3
            : constraints.maxWidth >= 640
                ? 2
                : 1;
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
  });

  final String resource;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return AppPageHeader(
      title: title,
      subtitle: subtitle,
      icon: _resourceIcon(resource),
      actionLabel: actionLabel,
      actionIcon: actionLabel == null ? null : FamilyIcons.add,
      onAction: onPressed,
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

class _FilesFilterDef {
  const _FilesFilterDef(this.value, this.label, this.icon);

  final String value;
  final String label;
  final IconData icon;
}

class _FilesFilterBar extends StatelessWidget {
  const _FilesFilterBar({
    required this.selected,
    required this.categories,
    required this.onSelected,
  });

  final String selected;
  final List<ChurchFileCategory> categories;
  final ValueChanged<String> onSelected;

  static const _options = [
    _FilesFilterDef('todos', 'Tudo', Icons.apps_rounded),
    _FilesFilterDef('imagem', 'Fotos', Icons.photo_library_outlined),
    _FilesFilterDef('video', 'Vídeos', Icons.video_library_outlined),
    _FilesFilterDef('arquivo', 'Arquivos', Icons.folder_outlined),
  ];

  static const _fallbackCategories = [
    _FilesFilterDef('escrituras', 'Escrituras', Icons.menu_book_rounded),
    _FilesFilterDef('estudo', 'Estudo', Icons.school_rounded),
    _FilesFilterDef('familia', 'Família', Icons.family_restroom_rounded),
    _FilesFilterDef('revistas', 'Revistas', Icons.newspaper_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final churchOptions = categories.isEmpty
        ? _fallbackCategories
        : [
            for (final category in categories)
              _FilesFilterDef(
                category.id,
                category.label,
                _churchCategoryIcon(category.id),
              ),
          ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final option in [..._options, ...churchOptions])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FamilyChip(
                label: option.label,
                icon: option.icon,
                selected: selected == option.value,
                onTap: () => onSelected(option.value),
              ),
            ),
        ],
      ),
    );
  }
}

class _AlbumChipBar extends StatelessWidget {
  const _AlbumChipBar({
    required this.albums,
    required this.selectedAlbum,
    required this.onSelected,
  });

  final List<PhotoAlbumSummary> albums;
  final String? selectedAlbum;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FamilyChip(
              label: 'Todos os álbuns',
              icon: FamilyIcons.collectionsBookmarkOutlined,
              selected: selectedAlbum == null,
              onTap: () => onSelected(null),
            ),
          ),
          for (final album in albums)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FamilyChip(
                label: '${album.album} (${album.count})',
                icon: Icons.folder_outlined,
                selected: selectedAlbum == album.album,
                onTap: () => onSelected(album.album),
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

class _UnifiedFilesGrid extends StatelessWidget {
  const _UnifiedFilesGrid({required this.cards});

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1280
            ? 4
            : constraints.maxWidth >= 1024
                ? 3
                : constraints.maxWidth >= 640
                    ? 2
                    : 1;
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: columns,
          childAspectRatio: 1.05,
          crossAxisSpacing: 18,
          mainAxisSpacing: 18,
          children: cards,
        );
      },
    );
  }
}

class _ChurchFileCard extends StatelessWidget {
  const _ChurchFileCard({
    required this.file,
    required this.categoryLabel,
    required this.onOpen,
  });

  final ChurchFileItem file;
  final String categoryLabel;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final isPdf = file.isPdf;
    final metaParts = <String>[
      if (categoryLabel.isNotEmpty) categoryLabel,
      if (file.sizeLabel != null && file.sizeLabel!.isNotEmpty) file.sizeLabel!,
    ];
    return FamilyCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            Expanded(
              child: InkWell(
                onTap: onOpen,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/church-files/${file.id}.jpg',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _ChurchThumbFallback(
                        isPdf: isPdf,
                        palette: palette,
                      ),
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .52),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Text(
                            categoryLabel.isEmpty ? 'Igreja' : categoryLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .62),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Text(
                            isPdf ? 'PDF' : 'Site',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          file.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.foreground,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            height: 1.25,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: palette.muted,
                        size: 22,
                      ),
                    ],
                  ),
                  if (file.description.isNotEmpty) ...[
                    const SizedBox(height: 3),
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
                  const SizedBox(height: 6),
                  Text(
                    metaParts.join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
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
}

class _ChurchThumbFallback extends StatelessWidget {
  const _ChurchThumbFallback({
    required this.isPdf,
    required this.palette,
  });

  final bool isPdf;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.primary.withValues(alpha: .85),
            palette.primaryDark.withValues(alpha: .92),
          ],
        ),
      ),
      child: Icon(
        isPdf ? Icons.picture_as_pdf_outlined : Icons.auto_stories_rounded,
        color: Colors.white,
        size: 28,
      ),
    );
  }
}

String _churchCategoryFallbackLabel(String id) {
  return switch (id) {
    'escrituras' => 'Escrituras',
    'estudo' => 'Estudo',
    'familia' => 'Família e juventude',
    'revistas' => 'Revistas e conferências',
    _ => 'Igreja',
  };
}

IconData _churchCategoryIcon(String id) {
  return switch (id) {
    'escrituras' => Icons.menu_book_rounded,
    'estudo' => Icons.school_rounded,
    'familia' => Icons.family_restroom_rounded,
    'revistas' => Icons.newspaper_rounded,
    _ => Icons.auto_stories_rounded,
  };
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
                          colors: [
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
                    color: palette.primary.withValues(alpha: .30),
                    lineColor: palette.primary.withValues(alpha: .42),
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
    return FamilyCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            Expanded(
              child: InkWell(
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
                                fit: BoxFit.cover,
                                loadingBuilder:
                                    (context, child, loadingProgress) {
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
                    Positioned(
                      top: 10,
                      left: 10,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .45),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Text(
                            item.album,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isDocument
                        ? (fileName.isNotEmpty ? fileName : 'Arquivo')
                        : (description.isEmpty
                            ? 'Adicione uma descrição...'
                            : description),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDocument ? palette.foreground : palette.muted,
                      fontWeight:
                          isDocument ? FontWeight.w800 : FontWeight.normal,
                      height: 1.35,
                    ),
                  ),
                  if (isDocument && description.isNotEmpty) ...[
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
  });

  final FamilyRepository repository;
  final ToastController toast;
  final FamilyItem? item;
  final Future<void> Function(Map<String, dynamic> data) onSave;

  @override
  State<PhotoMemorySheet> createState() => _PhotoMemorySheetState();
}

enum _PickedMediaType { image, video, document }

class _PhotoMemorySheetState extends State<PhotoMemorySheet> {
  final texto = TextEditingController();
  final album = TextEditingController(text: 'Geral');
  DateTime? date;
  XFile? file;
  _PickedMediaType? pickedType;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    if (item != null) {
      texto.text = item.subtitle;
      album.text = item.album;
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
      await widget.onSave({
        'url': url,
        'tipo': tipo,
        'texto': texto.text.trim(),
        'album': album.text.trim().isEmpty ? 'Geral' : album.text.trim(),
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
  const _EnvelopePainter({required this.color, required this.lineColor});

  final Color color;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final back = Paint()..color = Color.alphaBlend(color, Colors.white);
    final flap = Paint()
      ..color = Color.alphaBlend(color.withValues(alpha: .78), Colors.white);
    final front = Paint()
      ..color = Color.alphaBlend(color.withValues(alpha: .92), Colors.white);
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
    return color != oldDelegate.color || lineColor != oldDelegate.lineColor;
  }
}

class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({required this.item});

  final FamilyItem item;

  Future<void> _openFile() async {
    final uri = Uri.tryParse(_photoUrl(item));
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final isDocument = item.tipo == 'arquivo';
    final fileName = _fileNameFor(item);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            item.album,
            style: TextStyle(
              color: palette.primary,
              fontWeight: FontWeight.w900,
              fontSize: 22,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: isDocument
                ? Container(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    color: palette.primary.withValues(alpha: .08),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _iconForExtension(_fileExtension(fileName)),
                          color: palette.primary,
                          size: 72,
                        ),
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            fileName,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _fileTypeLabel(item),
                          style: TextStyle(
                            color: palette.muted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 14),
                        FamilyFilledButton.icon(
                          onPressed: _openFile,
                          icon: const Icon(FamilyIcons.openInNew, size: 18),
                          label: const Text('Abrir arquivo'),
                        ),
                      ],
                    ),
                  )
                : item.tipo == 'video'
                    ? Container(
                        height: 260,
                        color: palette.primary.withValues(alpha: .08),
                        alignment: Alignment.center,
                        child: Icon(
                          FamilyIcons.playCircleFill,
                          color: palette.primary,
                          size: 72,
                        ),
                      )
                    : Image.network(
                        _photoUrl(item),
                        headers: authenticatedMediaHeaders(),
                        fit: BoxFit.contain,
                      ),
          ),
          if (item.subtitle.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              item.subtitle,
              style: TextStyle(color: palette.muted, height: 1.4),
            ),
          ],
        ],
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
    'fotos' => 'Arquivos',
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
    'fotos' => 'Fotos, vídeos, arquivos e materiais da Igreja.',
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
