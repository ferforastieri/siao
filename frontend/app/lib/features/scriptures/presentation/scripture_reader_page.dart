import 'dart:async';

import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/church/church_covers.dart';
import '../../../core/church/scripture_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../data/family_repository.dart';
import 'reader_chrome.dart';

T? _firstOrNull<T>(Iterable<T> items, bool Function(T item) test) {
  for (final item in items) {
    if (test(item)) return item;
  }
  return null;
}

class ScriptureLibraryPage extends StatefulWidget {
  const ScriptureLibraryPage({super.key, required this.repository});

  final FamilyRepository repository;

  @override
  State<ScriptureLibraryPage> createState() => _ScriptureLibraryPageState();
}

class _ScriptureLibraryPageState extends State<ScriptureLibraryPage> {
  Future<ScriptureCatalog>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = widget.repository.getScriptureCatalog();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ReaderScaffold(
      title: 'Escrituras',
      subtitle: 'Escolha um volume para ler.',
      onBack: () => Navigator.of(context).maybePop(),
      child: FutureBuilder<ScriptureCatalog>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const ReaderSkeleton();
          }
          if (snapshot.hasError) {
            return ReaderError(onRetry: _load);
          }
          final catalog = snapshot.data!;
          final palette = Theme.of(context).extension<AppPalette>()!;
          final desktop = MediaQuery.sizeOf(context).width >= 860;
          return LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final columns = wide
                  ? 6
                  : constraints.maxWidth >= 720
                      ? 5
                      : constraints.maxWidth >= 520
                          ? 4
                          : 3;
              return GridView.builder(
                padding: EdgeInsets.fromLTRB(
                  desktop ? 0 : 18,
                  14,
                  desktop ? 0 : 18,
                  32,
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 16,
                  childAspectRatio: wide ? 0.64 : 0.56,
                ),
                itemCount: catalog.volumes.length,
                itemBuilder: (context, index) {
                  final volume = catalog.volumes[index];
                  return _ScriptureVolumeTile(
                    volume: volume,
                    palette: palette,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ScriptureVolumePage(
                            repository: widget.repository,
                            volumeId: volume.id,
                            catalog: catalog,
                            volume: volume,
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _ScriptureVolumeTile extends StatelessWidget {
  const _ScriptureVolumeTile({
    required this.volume,
    required this.palette,
    required this.onTap,
  });

  final ScriptureVolume volume;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .16),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  scriptureCoverAsset(volume.id),
                  fit: BoxFit.cover,
                  width: double.infinity,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              volume.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.foreground,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ScriptureVolumePage extends StatefulWidget {
  const ScriptureVolumePage({
    super.key,
    required this.repository,
    required this.volumeId,
    this.catalog,
    this.volume,
  });

  final FamilyRepository repository;
  final String volumeId;
  final ScriptureCatalog? catalog;
  final ScriptureVolume? volume;

  @override
  State<ScriptureVolumePage> createState() => _ScriptureVolumePageState();
}

class _ScriptureVolumePageState extends State<ScriptureVolumePage> {
  ScriptureCatalog? _catalog;
  ScriptureVolume? _volume;
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _catalog = widget.catalog;
    _volume = widget.volume;
    if (_catalog != null && _volume != null) {
      _loading = false;
    } else {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final catalog = _catalog ?? await widget.repository.getScriptureCatalog();
      final volume = _firstOrNull(
        catalog.volumes,
        (item) => item.id == widget.volumeId,
      );
      if (volume == null) throw StateError('Volume não encontrado.');
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _volume = volume;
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

  void _openBook(ScriptureVolume volume, ScriptureBook book) {
    final catalog = _catalog;
    if (catalog == null) return;
    if (book.chapters <= 1) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ScriptureReaderPage(
            repository: widget.repository,
            catalog: catalog,
            volumeId: volume.id,
            bookSlug: book.slug,
            chapter: 1,
            initialTitle: book.name,
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ScriptureChaptersPage(
          repository: widget.repository,
          catalog: catalog,
          volume: volume,
          book: book,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final volume = _volume;
    final desktop = MediaQuery.sizeOf(context).width >= 860;
    return ReaderScaffold(
      title: volume?.label ?? '',
      subtitle: 'Escrituras',
      onBack: () => Navigator.of(context).maybePop(),
      child: _loading
          ? const ReaderSkeleton()
          : _error != null || volume == null
              ? ReaderError(onRetry: _load)
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth >= 760;
                    final columns = compact
                        ? 5
                        : constraints.maxWidth >= 520
                            ? 4
                            : 3;
                    return GridView.builder(
                      padding: EdgeInsets.fromLTRB(
                        desktop ? 0 : 18,
                        14,
                        desktop ? 0 : 18,
                        32,
                      ),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: compact ? 14 : 12,
                        mainAxisSpacing: compact ? 14 : 12,
                        childAspectRatio: compact ? 1.55 : 0.6,
                      ),
                      itemCount: volume.books.length,
                      itemBuilder: (context, index) {
                        final book = volume.books[index];
                        return Material(
                          color: palette.card,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              compact ? 14 : 12,
                            ),
                            side: BorderSide(
                              color: palette.border.withValues(alpha: .55),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _openBook(volume, book),
                            child: Padding(
                              padding: EdgeInsets.all(compact ? 14 : 10),
                              child: Align(
                                alignment: compact
                                    ? Alignment.centerLeft
                                    : Alignment.topLeft,
                                child: Text(
                                  book.name,
                                  maxLines: compact ? 2 : 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.foreground,
                                    fontSize: compact ? 15.5 : 15,
                                    fontWeight: FontWeight.w800,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
    );
  }
}

class ScriptureChaptersPage extends StatelessWidget {
  const ScriptureChaptersPage({
    super.key,
    required this.repository,
    required this.catalog,
    required this.volume,
    required this.book,
  });

  final FamilyRepository repository;
  final ScriptureCatalog catalog;
  final ScriptureVolume volume;
  final ScriptureBook book;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final desktop = MediaQuery.sizeOf(context).width >= 860;
    return ReaderScaffold(
      title: book.name,
      subtitle: volume.label,
      onBack: () => Navigator.of(context).maybePop(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth >= 640;
          final columns = compact ? (constraints.maxWidth >= 1000 ? 12 : 8) : 5;
          return GridView.builder(
            padding: EdgeInsets.fromLTRB(
              desktop ? 0 : 18,
              14,
              desktop ? 0 : 18,
              32,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: compact ? 1.55 : 1,
            ),
            itemCount: book.chapters,
            itemBuilder: (context, index) {
              final number = index + 1;
              return Material(
                color: palette.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(compact ? 12 : 14),
                  side: BorderSide(
                    color: palette.border.withValues(alpha: .5),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ScriptureReaderPage(
                          repository: repository,
                          catalog: catalog,
                          volumeId: volume.id,
                          bookSlug: book.slug,
                          chapter: number,
                          initialTitle: '${book.name} $number',
                        ),
                      ),
                    );
                  },
                  child: Center(
                    child: Text(
                      '$number',
                      style: TextStyle(
                        color: palette.foreground,
                        fontSize: compact ? 17 : 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class ScriptureReaderPage extends StatefulWidget {
  const ScriptureReaderPage({
    super.key,
    required this.repository,
    required this.volumeId,
    this.bookSlug,
    this.chapter = 1,
    this.catalog,
    this.initialTitle,
  });

  final FamilyRepository repository;
  final String volumeId;
  final String? bookSlug;
  final int chapter;
  final ScriptureCatalog? catalog;
  final String? initialTitle;

  @override
  State<ScriptureReaderPage> createState() => _ScriptureReaderPageState();
}

class _ScriptureReaderPageState extends State<ScriptureReaderPage> {
  ScriptureCatalog? _catalog;
  late String _volumeId;
  late String _bookSlug;
  late int _chapterNumber;
  ScriptureChapter? _chapter;
  bool _loading = true;
  Object? _error;
  int _requestId = 0;

  ScriptureVolume? get _volume {
    final catalog = _catalog;
    if (catalog == null) return null;
    return _firstOrNull(catalog.volumes, (volume) => volume.id == _volumeId);
  }

  ScriptureBook? get _book {
    final volume = _volume;
    if (volume == null) return null;
    return _firstOrNull(volume.books, (book) => book.slug == _bookSlug);
  }

  String get _headerTitle {
    final book = _book;
    if (book == null) return widget.initialTitle ?? 'Escrituras';
    if (_volumeId == 'dc-testament' && book.slug == 'dc') {
      return 'Doutrina e Convênios $_chapterNumber';
    }
    if (_volumeId == 'dc-testament' && book.slug == 'od') {
      return 'Declarações Oficiais $_chapterNumber';
    }
    return '${book.name} $_chapterNumber';
  }

  String get _headerSubtitle => _volume?.label ?? 'Escrituras';

  @override
  void initState() {
    super.initState();
    _catalog = widget.catalog;
    _volumeId = widget.volumeId;
    _bookSlug = widget.bookSlug ?? '';
    _chapterNumber = widget.chapter;
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    final request = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final catalog = _catalog ?? await widget.repository.getScriptureCatalog();
      if (!mounted || request != _requestId) return;
      final volume = _firstOrNull(
        catalog.volumes,
        (item) => item.id == _volumeId,
      );
      if (volume == null || volume.books.isEmpty) {
        throw StateError('Volume não encontrado.');
      }
      var book = _firstOrNull(
        volume.books,
        (item) => item.slug == _bookSlug,
      );
      book ??= volume.books.first;
      final chapterNumber = _chapterNumber.clamp(1, book.chapters);
      final chapter = await widget.repository.getScriptureChapter(
        volume: volume.id,
        book: book.slug,
        chapter: chapterNumber,
      );
      if (!mounted || request != _requestId) return;
      setState(() {
        _catalog = catalog;
        _volumeId = volume.id;
        _bookSlug = book!.slug;
        _chapterNumber = chapterNumber;
        _chapter = chapter;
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

  Future<void> _openChapter(
    String volumeId,
    String bookSlug,
    int chapterNumber,
  ) async {
    final request = ++_requestId;
    setState(() {
      _volumeId = volumeId;
      _bookSlug = bookSlug;
      _chapterNumber = chapterNumber;
      _loading = true;
      _error = null;
    });
    try {
      final chapter = await widget.repository.getScriptureChapter(
        volume: volumeId,
        book: bookSlug,
        chapter: chapterNumber,
      );
      if (!mounted || request != _requestId) return;
      setState(() {
        _chapter = chapter;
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

  Future<void> _openNavigation() async {
    final catalog = _catalog;
    if (catalog == null) return;
    final selection = await showAppSheet<
        ({
          String volume,
          String book,
          int chapter,
        })>(
      context: context,
      builder: (_) => _ScriptureNavigationSheet(
        catalog: catalog,
        volumeId: _volumeId,
        bookSlug: _bookSlug,
        chapter: _chapterNumber,
      ),
    );
    if (selection == null || !mounted) return;
    unawaited(
      _openChapter(selection.volume, selection.book, selection.chapter),
    );
  }

  List<({String book, int chapter})> _chapterQueue() {
    final volume = _volume;
    if (volume == null) return const [];
    final refs = <({String book, int chapter})>[];
    for (final book in volume.books) {
      for (var chapter = 1; chapter <= book.chapters; chapter++) {
        refs.add((book: book.slug, chapter: chapter));
      }
    }
    return refs;
  }

  ({String book, int chapter})? _adjacent(int delta) {
    final queue = _chapterQueue();
    final index = queue.indexWhere(
      (ref) => ref.book == _bookSlug && ref.chapter == _chapterNumber,
    );
    if (index < 0) return null;
    final next = index + delta;
    if (next < 0 || next >= queue.length) return null;
    return queue[next];
  }

  @override
  Widget build(BuildContext context) {
    return ReaderScaffold(
      title: _headerTitle,
      subtitle: _headerSubtitle,
      onBack: () => Navigator.of(context).maybePop(),
      actionLabel: 'Livro e capítulo',
      actionIcon: Icons.menu_book_rounded,
      onAction: _catalog == null ? null : _openNavigation,
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) return const ReaderSkeleton();
    if (_error != null || _chapter == null) {
      return ReaderError(onRetry: _bootstrap);
    }
    return _buildChapter(context, _chapter!);
  }

  Widget _buildChapter(BuildContext context, ScriptureChapter chapter) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final appText = Theme.of(context).extension<AppTextThemes>();
    final display = appText?.display ?? Theme.of(context).textTheme.bodyLarge!;
    final bodyStyle = display.copyWith(
      color: palette.foreground,
      fontSize: 18,
      height: 1.65,
      fontWeight: FontWeight.w400,
    );
    final previous = _adjacent(-1);
    final next = _adjacent(1);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final desktop = MediaQuery.sizeOf(context).width >= 860;
    return SelectionArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          desktop ? 0 : 20,
          desktop ? 16 : 24,
          desktop ? 0 : 20,
          32 + bottomInset,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    chapter.chapterLabel.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: display.copyWith(
                      color: palette.foreground,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.6,
                      height: 1.25,
                    ),
                  ),
                  if (chapter.studySummary != null) ...[
                    const SizedBox(height: 18),
                    Text(
                      chapter.studySummary!,
                      textAlign: TextAlign.center,
                      style: display.copyWith(
                        color: palette.foreground.withValues(alpha: .9),
                        fontSize: 16.5,
                        fontStyle: FontStyle.italic,
                        height: 1.58,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  for (final verse in chapter.verses)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text.rich(
                        TextSpan(
                          style: bodyStyle,
                          children: [
                            TextSpan(
                              text: '${verse.number} ',
                              style: bodyStyle.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextSpan(text: verse.text),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 18),
                  Divider(
                    height: 1,
                    color: palette.border.withValues(alpha: .55),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      if (previous != null)
                        Expanded(
                          child: FamilyButton(
                            label: 'Anterior',
                            icon: FamilyIcons.chevronLeft,
                            variant: FamilyButtonVariant.secondary,
                            onPressed: _loading
                                ? null
                                : () => unawaited(
                                      _openChapter(
                                        _volumeId,
                                        previous.book,
                                        previous.chapter,
                                      ),
                                    ),
                          ),
                        ),
                      if (previous != null && next != null)
                        const SizedBox(width: 10),
                      if (next != null)
                        Expanded(
                          child: FamilyButton(
                            label: 'Próximo',
                            variant: FamilyButtonVariant.primary,
                            onPressed: _loading
                                ? null
                                : () => unawaited(
                                      _openChapter(
                                        _volumeId,
                                        next.book,
                                        next.chapter,
                                      ),
                                    ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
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

class _ScriptureNavigationSheet extends StatefulWidget {
  const _ScriptureNavigationSheet({
    required this.catalog,
    required this.volumeId,
    required this.bookSlug,
    required this.chapter,
  });

  final ScriptureCatalog catalog;
  final String volumeId;
  final String bookSlug;
  final int chapter;

  @override
  State<_ScriptureNavigationSheet> createState() =>
      _ScriptureNavigationSheetState();
}

class _ScriptureNavigationSheetState extends State<_ScriptureNavigationSheet> {
  late String _volumeId;
  late String _bookSlug;

  @override
  void initState() {
    super.initState();
    _volumeId = widget.volumeId;
    _bookSlug = widget.bookSlug;
    _ensureSelection();
  }

  ScriptureVolume? get _volume =>
      _firstOrNull(widget.catalog.volumes, (item) => item.id == _volumeId) ??
      _firstOrNull(widget.catalog.volumes, (_) => true);

  ScriptureBook? get _book {
    final volume = _volume;
    if (volume == null) return null;
    return _firstOrNull(volume.books, (item) => item.slug == _bookSlug) ??
        _firstOrNull(volume.books, (_) => true);
  }

  void _ensureSelection() {
    final volume = _volume;
    if (volume == null) return;
    _volumeId = volume.id;
    final book = _firstOrNull(volume.books, (item) => item.slug == _bookSlug) ??
        _firstOrNull(volume.books, (_) => true);
    _bookSlug = book?.slug ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final volume = _volume;
    final book = _book;
    if (volume == null || book == null) {
      return const Text('Nenhum conteúdo disponível.');
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppSheetHeader(
          title: 'Navegar',
          subtitle: 'Escolha o volume, o livro e o capítulo.',
          icon: FamilyIcons.menuBookOutlined,
        ),
        const SizedBox(height: 14),
        FamilySelect<String>(
          key: ValueKey('volume-${volume.id}'),
          value: volume.id,
          label: 'Volume',
          options: [
            for (final item in widget.catalog.volumes)
              FamilySelectOption(value: item.id, label: item.label),
          ],
          onChanged: (value) {
            if (value == null) return;
            final nextVolume = _firstOrNull(
              widget.catalog.volumes,
              (item) => item.id == value,
            );
            if (nextVolume == null) return;
            setState(() {
              _volumeId = nextVolume.id;
              _bookSlug =
                  nextVolume.books.isEmpty ? '' : nextVolume.books.first.slug;
            });
          },
        ),
        const SizedBox(height: 10),
        FamilySelect<String>(
          key: ValueKey('book-${volume.id}-${book.slug}'),
          value: book.slug,
          label: 'Livro',
          options: [
            for (final item in volume.books)
              FamilySelectOption(value: item.slug, label: item.name),
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() => _bookSlug = value);
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Capítulos',
                style: TextStyle(
                  color: palette.foreground,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Text(
              '${book.chapters}',
              style: TextStyle(
                color: palette.muted,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 520 ? 10 : 6;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: book.chapters,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 1.45,
              ),
              itemBuilder: (context, index) {
                final number = index + 1;
                final selected = _volumeId == widget.volumeId &&
                    book.slug == widget.bookSlug &&
                    number == widget.chapter;
                return Material(
                  color: selected ? palette.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    onTap: () {
                      Navigator.of(context).pop((
                        volume: _volumeId,
                        book: book.slug,
                        chapter: number,
                      ));
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Center(
                      child: Text(
                        '$number',
                        style: TextStyle(
                          color:
                              selected ? palette.onPrimary : palette.foreground,
                          fontSize: 13.5,
                          fontWeight:
                              selected ? FontWeight.w900 : FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}
