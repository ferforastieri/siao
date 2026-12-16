import 'dart:async';
import 'dart:math' as math;

import 'package:family_ui/family_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/church/church_covers.dart';
import '../../../core/church/church_models.dart';
import '../../../core/church/hymn_audio_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_infinite_loader.dart';
import '../../../core/widgets/app_segmented_toggle.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../data/family_repository.dart';
import '../../resources/presentation/church_file_viewer_page.dart';

class HymnsTab extends StatefulWidget {
  const HymnsTab({
    super.key,
    required this.collection,
    required this.repository,
    required this.controller,
    required this.toast,
  });

  final String collection;
  final FamilyRepository repository;
  final HymnAudioController controller;
  final ToastController toast;

  @override
  State<HymnsTab> createState() => _HymnsTabState();
}

class _HymnsTabState extends State<HymnsTab> {
  static const _pageSize = 24;

  final _searchController = TextEditingController();
  List<HymnSummary> _items = const [];
  List<String> _sections = const [];
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  String _query = '';
  String _section = 'Todos';
  int _mode = 0;
  int _page = 0;
  int _pages = 1;
  int _requestId = 0;
  Timer? _searchDebounce;
  VoidCallback? _endedHandler;

  bool get _hasMore => _page < _pages;

  @override
  void initState() {
    super.initState();
    _endedHandler = _handleEnded;
    widget.controller.onEnded = _endedHandler;
    unawaited(_load(reset: true, initial: true));
  }

  @override
  void didUpdateWidget(covariant HymnsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (identical(oldWidget.controller.onEnded, _endedHandler)) {
        oldWidget.controller.onEnded = null;
      }
      widget.controller.onEnded = _endedHandler;
    }
    if (oldWidget.collection != widget.collection) {
      _searchDebounce?.cancel();
      _searchController.clear();
      _query = '';
      _section = 'Todos';
      _items = const [];
      _sections = const [];
      _page = 0;
      _pages = 1;
      _error = null;
      unawaited(_load(reset: true));
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    if (identical(widget.controller.onEnded, _endedHandler)) {
      widget.controller.onEnded = null;
    }
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({required bool reset, bool initial = false}) async {
    if (!reset && (_loading || _loadingMore || !_hasMore)) return;
    final request = reset ? ++_requestId : _requestId;
    if (!initial) {
      setState(() {
        if (reset) {
          _loading = true;
          _loadingMore = false;
          _error = null;
        } else {
          _loadingMore = true;
        }
      });
    }
    try {
      final result = await widget.repository.listHymns(
        collection: widget.collection,
        page: reset ? 1 : _page + 1,
        limit: _pageSize,
        query: _query,
        section: _section,
      );
      if (!mounted || request != _requestId) return;
      setState(() {
        _items = reset ? List.of(result.items) : [..._items, ...result.items];
        _sections = result.sections;
        _page = result.page;
        _pages = result.pages;
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted || request != _requestId) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (reset && _items.isEmpty) _error = error;
      });
      if (!reset || _items.isNotEmpty) {
        widget.toast.error(error.toString());
      }
    }
  }

  void _onQueryChanged(String value) {
    setState(() => _query = value);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      unawaited(_load(reset: true));
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() => _query = '');
    unawaited(_load(reset: true));
  }

  void _resetFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _query = '';
      _section = 'Todos';
    });
    unawaited(_load(reset: true));
  }

  void _selectSection(String section) {
    if (_section == section) return;
    _searchDebounce?.cancel();
    setState(() => _section = section);
    unawaited(_load(reset: true));
  }

  List<HymnSummary> get _queue =>
      _items.where((hymn) => hymn.hasAudio).toList();

  void _changeMode(int mode) {
    if (_mode == mode) return;
    _searchDebounce?.cancel();
    final reload = _section != 'Todos';
    setState(() {
      _mode = mode;
      if (mode != 2) _section = 'Todos';
    });
    if (reload) unawaited(_load(reset: true));
  }

  List<HymnSummary> get _sortedItems {
    final items = [..._items];
    if (_mode == 1) {
      items.sort(
        (left, right) =>
            left.title.toLowerCase().compareTo(right.title.toLowerCase()),
      );
    } else {
      items.sort(
        (left, right) => (int.tryParse(left.number) ?? 999999).compareTo(
          int.tryParse(right.number) ?? 999999,
        ),
      );
    }
    return items;
  }

  bool _isInCollection(HymnSummary? hymn) {
    if (hymn == null) return false;
    return _items.any((item) => item.slug == hymn.slug);
  }

  Future<void> _togglePlayAll() async {
    final controller = widget.controller;
    final current = controller.current;
    if (current != null && _items.any((item) => item.slug == current.slug)) {
      unawaited(controller.toggleHymn(current));
      return;
    }
    final queue = _sortedItems.where((hymn) => hymn.hasAudio).toList();
    if (queue.isEmpty) return;
    unawaited(controller.playHymn(queue.first));
  }

  void _playRandom() {
    final queue = _sortedItems.where((hymn) => hymn.hasAudio).toList();
    if (queue.isEmpty) return;
    queue.shuffle(math.Random());
    unawaited(widget.controller.playHymn(queue.first));
  }

  void _openCollectionInfo() {
    final palette = Theme.of(context).extension<AppPalette>()!;
    showAppSheet<void>(
      context: context,
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AppSheetHeader(
            title: hymnCollectionLabel(widget.collection),
            subtitle: 'Coleção de hinos da Igreja',
            icon: Icons.music_note_rounded,
          ),
          const SizedBox(height: 14),
          Text(
            'Hinos oficiais de A Igreja de Jesus Cristo dos Santos dos Últimos Dias. O áudio, a letra e a partitura são carregados do catálogo oficial.',
            style: TextStyle(color: palette.muted, height: 1.5),
          ),
        ],
      ),
    );
  }

  void _handleEnded() {
    unawaited(_playAdjacent(1));
  }

  Future<void> _playAdjacent(int delta) async {
    final current = widget.controller.current;
    if (current == null) return;
    var queue = _queue;
    var index = queue.indexWhere((hymn) => hymn.slug == current.slug);
    if (delta > 0 &&
        index >= 0 &&
        index == queue.length - 1 &&
        _hasMore &&
        !_loadingMore) {
      await _load(reset: false);
      queue = _queue;
      index = queue.indexWhere((hymn) => hymn.slug == current.slug);
    }
    if (index < 0) return;
    final target = index + delta;
    if (target < 0 || target >= queue.length) return;
    unawaited(widget.controller.playHymn(queue[target]));
  }

  void _openDetailSheet(HymnSummary hymn) {
    showAppSheet<void>(
      context: context,
      builder: (_) => _HymnDetailSheet(
        repository: widget.repository,
        collection: widget.collection,
        hymn: hymn,
        controller: widget.controller,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final current = controller.current;
        final currentInCollection = _isInCollection(current);
        final items = _sortedItems;
        final playingCollection = currentInCollection && controller.playing;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSegmentedToggle<int>(
              selected: _mode,
              onChanged: _changeMode,
              options: const [
                AppSegmentOption(value: 0, label: '123'),
                AppSegmentOption(value: 1, label: 'ABC'),
                AppSegmentOption(value: 2, label: 'Tópicos'),
              ],
            ),
            const SizedBox(height: 12),
            FamilyTextField(
              controller: _searchController,
              hint: 'Encontrar por título ou número',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      onPressed: _clearSearch,
                      tooltip: 'Limpar busca',
                      icon: const Icon(Icons.close_rounded),
                    ),
              onChanged: _onQueryChanged,
              textInputAction: TextInputAction.search,
            ),
            if (_mode == 2 && _sections.isNotEmpty) ...[
              const SizedBox(height: 10),
              FamilySelect<String>(
                key: ValueKey('section-${_section}-${_sections.length}'),
                value: _section,
                label: 'Tópico',
                options: [
                  const FamilySelectOption(
                    value: 'Todos',
                    label: 'Todos os tópicos',
                  ),
                  for (final section in _sections)
                    FamilySelectOption(value: section, label: section),
                ],
                onChanged: (value) {
                  if (value != null) _selectSection(value);
                },
              ),
            ],
            const SizedBox(height: 12),
            _CollectionCoverCard(
              collection: widget.collection,
              controller: controller,
              currentInCollection: currentInCollection,
              playing: playingCollection,
              current: currentInCollection ? current : null,
              onPlay: () => unawaited(_togglePlayAll()),
              onShuffle: _playRandom,
              onMore: _openCollectionInfo,
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 2,
              child: _loading
                  ? LinearProgressIndicator(
                      minHeight: 2,
                      color: palette.primary,
                      backgroundColor: palette.primary.withValues(alpha: .12),
                    )
                  : null,
            ),
            const SizedBox(height: 8),
            if (_error != null && items.isEmpty && !_loading) ...[
              _HymnErrorState(
                error: _error!,
                onRetry: () => unawaited(_load(reset: true)),
              ),
            ] else if (_loading && items.isEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              ),
            ] else ...[
              Text(
                _mode == 2 && _section != 'Todos' ? _section : 'Hinos',
                style: TextStyle(
                  color: palette.primary,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              if (items.isEmpty)
                _HymnEmptyState(
                  hasQuery: _query.trim().isNotEmpty || _section != 'Todos',
                  onClear: _resetFilters,
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 760
                        ? 5
                        : constraints.maxWidth >= 520
                            ? 4
                            : 3;
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: items.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 0.92,
                      ),
                      itemBuilder: (context, index) {
                        final hymn = items[index];
                        return _HymnCard(
                          hymn: hymn,
                          active: controller.isCurrent(hymn),
                          playing: controller.isPlaying(hymn),
                          onTap: () => _openDetailSheet(hymn),
                        );
                      },
                    );
                  },
                ),
              if (_hasMore)
                AppInfiniteLoader(
                  page: _page,
                  hasMore: _hasMore,
                  loading: _loadingMore || _loading,
                  onLoadMore: () => unawaited(_load(reset: false)),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _CollectionCoverCard extends StatelessWidget {
  const _CollectionCoverCard({
    required this.collection,
    required this.controller,
    required this.currentInCollection,
    required this.playing,
    required this.current,
    required this.onPlay,
    required this.onShuffle,
    required this.onMore,
  });

  final String collection;
  final HymnAudioController controller;
  final bool currentInCollection;
  final bool playing;
  final HymnSummary? current;
  final VoidCallback onPlay;
  final VoidCallback onShuffle;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(palette.card, palette.primary, .14)!,
            Color.lerp(palette.card, palette.primary, .02)!,
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.primary.withValues(alpha: .18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 210),
              child: AspectRatio(
                aspectRatio: 0.75,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: .20),
                        blurRadius: 14,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.asset(
                      hymnCollectionCoverAsset(collection),
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: familyFieldHeight,
                height: familyFieldHeight,
                child: IconButton.filledTonal(
                  onPressed: onShuffle,
                  tooltip: 'Tocar aleatório',
                  icon: const Icon(Icons.shuffle_rounded),
                ),
              ),
              const SizedBox(width: 14),
              FilledButton.icon(
                onPressed: onPlay,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, familyFieldHeight),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                ),
                icon: Icon(
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
                label: Text(playing ? 'Pausar' : 'Reproduzir'),
              ),
              const SizedBox(width: 14),
              SizedBox(
                width: familyFieldHeight,
                height: familyFieldHeight,
                child: IconButton.filledTonal(
                  onPressed: onMore,
                  tooltip: 'Sobre a coleção',
                  icon: const Icon(Icons.more_horiz_rounded),
                ),
              ),
            ],
          ),
          if (currentInCollection && current != null) ...[
            const SizedBox(height: 10),
            Text(
              current!.number.isEmpty
                  ? current!.title
                  : 'Hino ${current!.number} • ${current!.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.foreground,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            _HymnProgressBar(
              position: controller.position,
              duration: controller.duration,
              onSeek: controller.seek,
            ),
            if (current!.audio.length > 1) ...[
              const SizedBox(height: 4),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final audio in current!.audio)
                    FamilyChip(
                      label: audio.label,
                      selected: controller.currentAudio?.url == audio.url,
                      onTap: () => unawaited(controller.selectAudio(audio)),
                    ),
                ],
              ),
            ],
            if (controller.error != null) ...[
              const SizedBox(height: 8),
              Text(
                controller.error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _HymnCard extends StatelessWidget {
  const _HymnCard({
    required this.hymn,
    required this.active,
    required this.playing,
    required this.onTap,
  });

  final HymnSummary hymn;
  final bool active;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Material(
      color: active ? palette.primary.withValues(alpha: .10) : palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color:
              active ? palette.primary : palette.border.withValues(alpha: .55),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Align(
            alignment: Alignment.topLeft,
            child: Text.rich(
              TextSpan(
                style: TextStyle(
                  color: palette.foreground,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
                children: [
                  if (hymn.number.isNotEmpty)
                    TextSpan(
                      text: '${hymn.number}. ',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  TextSpan(text: hymn.title),
                ],
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}

class _HymnProgressBar extends StatefulWidget {
  const _HymnProgressBar({
    required this.position,
    required this.duration,
    required this.onSeek,
  });

  final ValueListenable<Duration> position;
  final ValueListenable<Duration> duration;
  final ValueChanged<Duration> onSeek;

  @override
  State<_HymnProgressBar> createState() => _HymnProgressBarState();
}

class _HymnProgressBarState extends State<_HymnProgressBar> {
  double? _dragSeconds;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return ValueListenableBuilder<Duration>(
      valueListenable: widget.position,
      builder: (context, position, _) {
        return ValueListenableBuilder<Duration>(
          valueListenable: widget.duration,
          builder: (context, duration, _) {
            final positionSeconds = position.inMilliseconds / 1000;
            final durationSeconds = duration.inMilliseconds / 1000;
            final current = _dragSeconds ?? positionSeconds;
            final maxSeconds =
                (durationSeconds > current ? durationSeconds : current) < 1
                    ? 1.0
                    : (durationSeconds > current ? durationSeconds : current);
            final safeValue = current.clamp(0.0, maxSeconds).toDouble();
            return Column(
              children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 14,
                    ),
                    activeTrackColor: palette.primary,
                    inactiveTrackColor: palette.primary.withValues(alpha: .18),
                    thumbColor: palette.primary,
                  ),
                  child: Slider(
                    value: safeValue,
                    max: maxSeconds,
                    onChanged: (value) => setState(() => _dragSeconds = value),
                    onChangeEnd: (value) {
                      setState(() => _dragSeconds = null);
                      widget.onSeek(
                        Duration(milliseconds: (value * 1000).round()),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatHymnClock(current),
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        durationSeconds > 0
                            ? _formatHymnClock(durationSeconds)
                            : '--:--',
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _HymnErrorState extends StatelessWidget {
  const _HymnErrorState({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return FamilyCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, color: palette.primary, size: 34),
          const SizedBox(height: 10),
          const Text(
            'Não foi possível carregar os hinos agora.',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text(
            error.toString(),
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.muted, fontSize: 12.5),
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

class _HymnEmptyState extends StatelessWidget {
  const _HymnEmptyState({required this.hasQuery, required this.onClear});

  final bool hasQuery;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return FamilyCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(Icons.search_off_rounded, color: palette.primary, size: 38),
          const SizedBox(height: 10),
          Text(
            hasQuery
                ? 'Nenhum hino encontrado para essa busca.'
                : 'Nenhum hino disponível nesta coleção.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          if (hasQuery) ...[
            const SizedBox(height: 10),
            FamilyOutlinedButton(
              onPressed: onClear,
              child: const Text('Limpar filtros'),
            ),
          ],
        ],
      ),
    );
  }
}

class _HymnDetailSheet extends StatefulWidget {
  const _HymnDetailSheet({
    required this.repository,
    required this.collection,
    required this.hymn,
    required this.controller,
  });

  final FamilyRepository repository;
  final String collection;
  final HymnSummary hymn;
  final HymnAudioController controller;

  @override
  State<_HymnDetailSheet> createState() => _HymnDetailSheetState();
}

class _HymnDetailSheetState extends State<_HymnDetailSheet> {
  HymnDetail? _detail;
  bool _loading = true;
  Object? _error;
  int _requestId = 0;
  int _tab = 1;

  @override
  void initState() {
    super.initState();
    unawaited(_load(initial: true));
  }

  Future<void> _load({bool initial = false}) async {
    final request = ++_requestId;
    if (!initial) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final detail = await widget.repository.getHymn(
        widget.hymn.slug,
        collection: widget.collection,
      );
      if (!mounted || request != _requestId) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _requestId) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  Future<void> _openPdf(String url) async {
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => ChurchFileViewerPage.forPdf(
          title: widget.hymn.title,
          pdfUrl: url,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final hymn = widget.hymn;
    final detail = _detail;
    final subtitleParts = <String>[
      if (hymn.number.isNotEmpty) 'Hino ${hymn.number}',
      hymnCollectionLabel(widget.collection),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppSheetHeader(
          title: hymn.title,
          subtitle: subtitleParts.join(' • '),
          icon: Icons.music_note_rounded,
        ),
        if (hymn.hasAudio) ...[
          const SizedBox(height: 14),
          ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) {
              final controller = widget.controller;
              final isCurrent = controller.isCurrent(hymn);
              final playing = isCurrent && controller.playing;
              final loading = isCurrent && controller.loading;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FamilyFilledButton.icon(
                      onPressed: loading
                          ? null
                          : () => unawaited(controller.toggleHymn(hymn)),
                      icon: loading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                      label: Text(playing ? 'Pausar hino' : 'Ouvir hino'),
                    ),
                  ),
                  if (isCurrent && controller.currentAudio != null) ...[
                    const SizedBox(height: 8),
                    _HymnProgressBar(
                      position: controller.position,
                      duration: controller.duration,
                      onSeek: controller.seek,
                    ),
                  ],
                  if (hymn.audio.length > 1) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final audio in hymn.audio)
                          FamilyChip(
                            label: audio.label,
                            selected: controller.currentAudio?.url == audio.url,
                            onTap: () =>
                                unawaited(controller.selectAudio(audio)),
                          ),
                      ],
                    ),
                  ],
                  if (isCurrent && controller.error != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      controller.error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
        const SizedBox(height: 14),
        AppSegmentedToggle<int>(
          selected: _tab,
          onChanged: (value) => setState(() => _tab = value),
          options: const [
            AppSegmentOption(value: 0, label: 'Partituras'),
            AppSegmentOption(value: 1, label: 'Letra'),
          ],
        ),
        const SizedBox(height: 14),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          FamilyCard(
            child: Column(
              children: [
                Text(
                  'Não foi possível carregar o hino agora.',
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
                  style: TextStyle(color: palette.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                FamilyOutlinedButton(
                  onPressed: () => unawaited(_load()),
                  child: const Text('Tentar de novo'),
                ),
              ],
            ),
          )
        else if (detail != null && _tab == 0) ...[
          if (detail.pdfUrl != null) ...[
            FamilyFilledButton.icon(
              onPressed: () => unawaited(_openPdf(detail.pdfUrl!)),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Abrir partitura em PDF'),
            ),
            const SizedBox(height: 12),
            Text(
              'A partitura oficial está disponível em PDF.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.muted, height: 1.45),
            ),
          ] else
            Text(
              'Partitura indisponível no momento.',
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.muted, fontSize: 13),
            ),
        ] else if (detail != null) ...[
          if (detail.credits.isNotEmpty) ...[
            Text(
              detail.credits,
              style: TextStyle(
                color: palette.muted,
                fontSize: 12.5,
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (detail.verses.isEmpty)
            Text(
              'Letra indisponível no momento.',
              style: TextStyle(color: palette.muted, fontSize: 13),
            )
          else
            for (final verse in detail.verses)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 24,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          verse.number > 0 ? '${verse.number}.' : '',
                          style: TextStyle(
                            color: palette.primary,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_verseTypeLabel(verse.type).isNotEmpty) ...[
                            Text(
                              _verseTypeLabel(verse.type),
                              style: TextStyle(
                                color: palette.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: .2,
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          Text(
                            verse.text,
                            style: TextStyle(
                              color: palette.foreground,
                              fontSize: 15,
                              height: 1.55,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ],
    );
  }
}

String _formatHymnClock(num seconds) {
  final total = seconds.isFinite && seconds > 0 ? seconds.floor() : 0;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final secs = total % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = secs.toString().padLeft(2, '0');
  return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
}

String _verseTypeLabel(String type) {
  final normalized = type.trim().toLowerCase();
  if (normalized.isEmpty || normalized == 'verse') return '';
  if (normalized == 'refrain' || normalized == 'chorus') return 'Refrão';
  return type;
}
