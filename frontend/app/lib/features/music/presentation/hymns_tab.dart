import 'dart:async';

import 'package:family_ui/family_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/church/church_models.dart';
import '../../../core/church/hymn_audio_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../data/family_repository.dart';

class _HymnCollectionTab {
  const _HymnCollectionTab(this.id, this.label, this.icon);

  final String id;
  final String label;
  final IconData icon;
}

const _collectionTabs = [
  _HymnCollectionTab(
    'hymns',
    'Hinário',
    Icons.menu_book_rounded,
  ),
  _HymnCollectionTab(
    'hymns-for-home-and-church',
    'Casa e Igreja',
    Icons.home_rounded,
  ),
  _HymnCollectionTab(
    'childrens-songbook',
    'Crianças',
    Icons.child_care_rounded,
  ),
];

class HymnsTab extends StatefulWidget {
  const HymnsTab({
    super.key,
    required this.repository,
    required this.controller,
    required this.toast,
  });

  final FamilyRepository repository;
  final HymnAudioController controller;
  final ToastController toast;

  @override
  State<HymnsTab> createState() => _HymnsTabState();
}

class _HymnsTabState extends State<HymnsTab> {
  static const _pageSize = 40;

  final _searchController = TextEditingController();
  String _collection = 'hymns';
  List<HymnSummary> _items = const [];
  bool _loading = true;
  Object? _error;
  String _query = '';
  String _section = 'Todos';
  int _visibleLimit = _pageSize;
  int _requestId = 0;
  VoidCallback? _endedHandler;

  @override
  void initState() {
    super.initState();
    _endedHandler = _handleEnded;
    widget.controller.onEnded = _endedHandler;
    unawaited(_load(resetState: false));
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
  }

  @override
  void dispose() {
    if (identical(widget.controller.onEnded, _endedHandler)) {
      widget.controller.onEnded = null;
    }
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool resetState = true}) async {
    final request = ++_requestId;
    if (resetState) {
      _loading = true;
      _error = null;
      _items = const [];
      _section = 'Todos';
      _visibleLimit = _pageSize;
      if (mounted) setState(() {});
    }
    try {
      final result = await widget.repository.listHymns(collection: _collection);
      if (!mounted || request != _requestId) return;
      setState(() {
        _items = result.items;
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

  void _selectCollection(String id) {
    if (_collection == id) return;
    _collection = id;
    _query = '';
    _searchController.clear();
    unawaited(_load());
  }

  void _onQueryChanged(String value) {
    setState(() {
      _query = value;
      _visibleLimit = _pageSize;
    });
  }

  void _clearQuery() {
    _searchController.clear();
    setState(() {
      _query = '';
      _visibleLimit = _pageSize;
    });
  }

  void _selectSection(String section) {
    if (_section == section) return;
    setState(() {
      _section = section;
      _visibleLimit = _pageSize;
    });
  }

  List<HymnSummary> get _searchFiltered {
    final query = _normalize(_query);
    if (query.isEmpty) return _items;
    return _items.where((hymn) {
      return _normalize(hymn.number).contains(query) ||
          _normalize(hymn.title).contains(query) ||
          _normalize(hymn.authors.join(' ')).contains(query);
    }).toList();
  }

  List<String> get _sections {
    final seen = <String>{};
    final sections = <String>[];
    for (final hymn in _searchFiltered) {
      if (hymn.section.isNotEmpty && seen.add(hymn.section)) {
        sections.add(hymn.section);
      }
    }
    return sections;
  }

  String get _effectiveSection {
    if (_section == 'Todos') return 'Todos';
    return _sections.contains(_section) ? _section : 'Todos';
  }

  List<HymnSummary> get _filtered {
    final base = _searchFiltered;
    final section = _effectiveSection;
    if (section == 'Todos') return base;
    return base.where((hymn) => hymn.section == section).toList();
  }

  List<HymnSummary> get _queue =>
      _filtered.where((hymn) => hymn.hasAudio).toList();

  void _onHymnTap(HymnSummary hymn) {
    if (!hymn.hasAudio) {
      _openDetailSheet(hymn);
      return;
    }
    unawaited(widget.controller.toggleHymn(hymn));
  }

  void _playHymn(HymnSummary hymn) {
    if (!hymn.hasAudio) {
      _openDetailSheet(hymn);
      return;
    }
    unawaited(widget.controller.playHymn(hymn));
  }

  void _handleEnded() {
    final queue = _queue;
    final current = widget.controller.current;
    if (current == null) return;
    final index = queue.indexWhere((hymn) => hymn.slug == current.slug);
    if (index >= 0 && index + 1 < queue.length) {
      unawaited(widget.controller.playHymn(queue[index + 1]));
    }
  }

  void _openDetailSheet(HymnSummary hymn) {
    showAppSheet<void>(
      context: context,
      builder: (_) => _HymnDetailSheet(
        repository: widget.repository,
        collection: _collection,
        hymn: hymn,
        controller: widget.controller,
        toast: widget.toast,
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
        final filtered = _filtered;
        final sections = _sections;
        final activeSection = _effectiveSection;
        final queue = _queue;
        final currentIndex = current == null
            ? -1
            : queue.indexWhere((hymn) => hymn.slug == current.slug);
        final canPrevious = currentIndex > 0;
        final canNext = currentIndex >= 0 && currentIndex + 1 < queue.length;
        final visible = filtered.take(_visibleLimit).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (current != null) ...[
              _HymnPlayerCard(
                controller: controller,
                onOpenDetail: () => _openDetailSheet(current),
                onPrevious: canPrevious
                    ? () => _playHymn(queue[currentIndex - 1])
                    : null,
                onNext:
                    canNext ? () => _playHymn(queue[currentIndex + 1]) : null,
              ),
              const SizedBox(height: 14),
            ],
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final tab in _collectionTabs)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FamilyChip(
                        label: tab.label,
                        icon: tab.icon,
                        selected: _collection == tab.id,
                        onTap: () => _selectCollection(tab.id),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FamilyTextField(
              controller: _searchController,
              hint: 'Buscar por número ou título',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      onPressed: _clearQuery,
                      tooltip: 'Limpar busca',
                      icon: const Icon(Icons.close_rounded),
                    ),
              onChanged: _onQueryChanged,
              textInputAction: TextInputAction.search,
            ),
            if (_loading) ...[
              const SizedBox(height: 28),
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 28),
            ] else if (_error != null) ...[
              const SizedBox(height: 16),
              _HymnErrorState(
                error: _error!,
                onRetry: () => unawaited(_load()),
              ),
            ] else ...[
              const SizedBox(height: 12),
              if (sections.isNotEmpty) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FamilyChip(
                          label: 'Todos',
                          icon: Icons.apps_rounded,
                          selected: activeSection == 'Todos',
                          onTap: () => _selectSection('Todos'),
                        ),
                      ),
                      for (final section in sections)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FamilyChip(
                            label: section,
                            selected: activeSection == section,
                            onTap: () => _selectSection(section),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Text(
                '${filtered.length} ${filtered.length == 1 ? 'hino' : 'hinos'}',
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              if (filtered.isEmpty)
                _HymnEmptyState(
                  hasQuery: _normalize(_query).isNotEmpty,
                  onClear: _clearQuery,
                )
              else
                FamilyCard(
                  padding: EdgeInsets.zero,
                  radius: 18,
                  child: Column(
                    children: [
                      for (var index = 0; index < visible.length; index++) ...[
                        if (index > 0)
                          Divider(
                            height: 1,
                            color: palette.border.withValues(alpha: .45),
                          ),
                        _HymnTile(
                          hymn: visible[index],
                          controller: controller,
                          onTap: () => _onHymnTap(visible[index]),
                          onOpenDetail: () => _openDetailSheet(visible[index]),
                        ),
                      ],
                    ],
                  ),
                ),
              if (filtered.length > visible.length) ...[
                const SizedBox(height: 12),
                Center(
                  child: FamilyOutlinedButton.icon(
                    onPressed: () => setState(() => _visibleLimit += _pageSize),
                    icon: const Icon(Icons.expand_more_rounded),
                    label: Text(
                      'Mostrar mais (${filtered.length - visible.length})',
                    ),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 18),
            Text(
              'Áudio, letras e partituras do catálogo oficial de música da Igreja. '
              'O Sião não é afiliado à Igreja.',
              style: TextStyle(
                color: palette.muted,
                fontSize: 11.5,
                height: 1.4,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HymnPlayerCard extends StatelessWidget {
  const _HymnPlayerCard({
    required this.controller,
    required this.onOpenDetail,
    required this.onPrevious,
    required this.onNext,
  });

  final HymnAudioController controller;
  final VoidCallback onOpenDetail;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final hymn = controller.current;
    final option = controller.currentAudio;
    if (hymn == null || option == null) return const SizedBox.shrink();
    final thumbnail = hymn.thumbnailUrl;
    return FamilyCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      color: Color.lerp(palette.card, palette.primary, .04),
      borderColor: palette.primary.withValues(alpha: .24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: thumbnail != null && thumbnail.isNotEmpty
                      ? Image.network(
                          thumbnail,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              _HymnCoverFallback(palette: palette),
                        )
                      : _HymnCoverFallback(palette: palette),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hymn.number.isEmpty
                          ? hymn.title
                          : 'Hino ${hymn.number} • ${hymn.title}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.foreground,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onPrevious,
                tooltip: 'Hino anterior',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              SizedBox(
                width: 42,
                height: 42,
                child: IconButton.filled(
                  onPressed: controller.loading
                      ? null
                      : () => controller.toggleHymn(hymn),
                  tooltip: controller.playing ? 'Pausar' : 'Tocar',
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    backgroundColor: palette.primary,
                    foregroundColor: Colors.white,
                  ),
                  icon: controller.loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          controller.playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 26,
                        ),
                ),
              ),
              IconButton(
                onPressed: onNext,
                tooltip: 'Próximo hino',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.skip_next_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _HymnProgressBar(
            position: controller.position,
            duration: controller.duration,
            onSeek: controller.seek,
          ),
          if (hymn.audio.length > 1) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final audio in hymn.audio)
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
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: FamilyOutlinedButton.icon(
              onPressed: onOpenDetail,
              icon: const Icon(Icons.article_outlined),
              label: const Text('Letra e partitura'),
            ),
          ),
        ],
      ),
    );
  }
}

class _HymnCoverFallback extends StatelessWidget {
  const _HymnCoverFallback({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.primaryDark.withValues(alpha: .92),
            palette.primary.withValues(alpha: .82),
          ],
        ),
      ),
      child: const Icon(
        Icons.music_note_rounded,
        color: Colors.white,
        size: 26,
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

class _HymnTile extends StatelessWidget {
  const _HymnTile({
    required this.hymn,
    required this.controller,
    required this.onTap,
    required this.onOpenDetail,
  });

  final HymnSummary hymn;
  final HymnAudioController controller;
  final VoidCallback onTap;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final isCurrent = controller.isCurrent(hymn);
    final isPlaying = controller.isPlaying(hymn);
    final isLoading = isCurrent && controller.loading;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color:
                      palette.primary.withValues(alpha: isCurrent ? .18 : .09),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  hymn.number.isEmpty ? '♪' : hymn.number,
                  style: TextStyle(
                    color: palette.primary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hymn.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isCurrent ? palette.primary : palette.foreground,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (hymn.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        hymn.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: onOpenDetail,
                tooltip: 'Letra e partitura',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: const EdgeInsets.all(6),
                icon: Icon(
                  Icons.article_outlined,
                  size: 19,
                  color: palette.muted,
                ),
              ),
              if (hymn.hasAudio)
                SizedBox(
                  width: 38,
                  height: 38,
                  child: IconButton.filled(
                    onPressed: isLoading
                        ? null
                        : () => unawaited(controller.toggleHymn(hymn)),
                    tooltip: isPlaying ? 'Pausar' : 'Tocar',
                    padding: EdgeInsets.zero,
                    style: IconButton.styleFrom(
                      backgroundColor: isCurrent
                          ? palette.primary
                          : palette.primary.withValues(alpha: .11),
                      foregroundColor:
                          isCurrent ? Colors.white : palette.primary,
                    ),
                    icon: isLoading
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: isCurrent ? Colors.white : palette.primary,
                            ),
                          )
                        : Icon(
                            isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 22,
                          ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  child: Icon(
                    Icons.picture_as_pdf_outlined,
                    size: 20,
                    color: palette.muted,
                  ),
                ),
            ],
          ),
        ),
      ),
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
              child: const Text('Limpar busca'),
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
    required this.toast,
  });

  final FamilyRepository repository;
  final String collection;
  final HymnSummary hymn;
  final HymnAudioController controller;
  final ToastController toast;

  @override
  State<_HymnDetailSheet> createState() => _HymnDetailSheetState();
}

class _HymnDetailSheetState extends State<_HymnDetailSheet> {
  HymnDetail? _detail;
  bool _loading = true;
  Object? _error;
  int _requestId = 0;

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
    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        widget.toast.error('Não foi possível abrir a partitura.');
      }
    } catch (_) {
      if (mounted) {
        widget.toast.error('Não foi possível abrir a partitura.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final hymn = widget.hymn;
    final detail = _detail;
    final subtitleParts = <String>[
      if (hymn.number.isNotEmpty) 'Hino ${hymn.number}',
      if (hymn.section.isNotEmpty) hymn.section,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppSheetHeader(
          title: hymn.title,
          subtitle: subtitleParts.isEmpty ? null : subtitleParts.join(' • '),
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
        const SizedBox(height: 16),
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
                  'Não foi possível carregar a letra agora.',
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
        else if (detail != null) ...[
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
          if (detail.pdfUrl != null) ...[
            FamilyFilledButton.icon(
              onPressed: () => unawaited(_openPdf(detail.pdfUrl!)),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Abrir partitura em PDF'),
            ),
            const SizedBox(height: 16),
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
          const SizedBox(height: 6),
          Divider(color: palette.border.withValues(alpha: .5)),
          const SizedBox(height: 6),
          Text(
            'Conteúdo oficial do catálogo de música da Igreja. '
            'O Sião não é afiliado à Igreja.',
            style: TextStyle(
              color: palette.muted,
              fontSize: 11,
              height: 1.4,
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

String _normalize(String value) {
  final lower = value.toLowerCase();
  const replacements = {
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'í': 'i',
    'ì': 'i',
    'î': 'i',
    'ï': 'i',
    'ó': 'o',
    'ò': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ú': 'u',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ç': 'c',
  };
  final buffer = StringBuffer();
  for (final char in lower.split('')) {
    buffer.write(replacements[char] ?? char);
  }
  return buffer.toString();
}

String _verseTypeLabel(String type) {
  final normalized = type.trim().toLowerCase();
  if (normalized.isEmpty || normalized == 'verse') return '';
  if (normalized == 'refrain' || normalized == 'chorus') return 'Refrão';
  return type;
}
