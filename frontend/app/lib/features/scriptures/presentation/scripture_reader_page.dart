import 'dart:async';

import 'package:family_ui/family_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/church/scripture_models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/love_background.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/family_repository.dart';

T? _firstOrNull<T>(Iterable<T> items, bool Function(T item) test) {
  for (final item in items) {
    if (test(item)) return item;
  }
  return null;
}

IconData _volumeIcon(String volumeId) {
  return switch (volumeId) {
    'bofm' => FamilyIcons.autoStoriesOutlined,
    'pgp' => FamilyIcons.autoStoriesOutlined,
    _ => FamilyIcons.menuBookOutlined,
  };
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
    return _ReaderScaffold(
      title: 'Escrituras',
      subtitle: 'Escolha um volume para ler.',
      onBack: () => Navigator.of(context).maybePop(),
      child: FutureBuilder<ScriptureCatalog>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const _ReaderSkeleton();
          }
          if (snapshot.hasError) {
            return _ReaderError(onRetry: _load);
          }
          final catalog = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
            children: [
              for (final volume in catalog.volumes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FamilyActionCard(
                    title: volume.label,
                    description:
                        '${volume.books.length} ${volume.books.length == 1 ? 'livro' : 'livros'}',
                    icon: _volumeIcon(volume.id),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ScriptureVolumePage(
                            repository: widget.repository,
                            catalog: catalog,
                            volume: volume,
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class ScriptureVolumePage extends StatelessWidget {
  const ScriptureVolumePage({
    super.key,
    required this.repository,
    required this.catalog,
    required this.volume,
  });

  final FamilyRepository repository;
  final ScriptureCatalog catalog;
  final ScriptureVolume volume;

  @override
  Widget build(BuildContext context) {
    return _ReaderScaffold(
      title: volume.label,
      subtitle: 'Escolha um livro para ler.',
      onBack: () => Navigator.of(context).maybePop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
        children: [
          for (final book in volume.books)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FamilyActionCard(
                title: book.name,
                description:
                    '${book.chapters} ${book.chapters == 1 ? 'capítulo' : 'capítulos'}',
                icon: FamilyIcons.menuBookOutlined,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ScriptureReaderPage(
                        repository: repository,
                        catalog: catalog,
                        volumeId: volume.id,
                        bookSlug: book.slug,
                        chapter: 1,
                        initialTitle: book.name,
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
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
    return _ReaderScaffold(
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
    if (_loading) return const _ReaderSkeleton();
    if (_error != null || _chapter == null) {
      return _ReaderError(onRetry: _bootstrap);
    }
    return _buildChapter(context, _chapter!);
  }

  Widget _buildChapter(BuildContext context, ScriptureChapter chapter) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final previous = _adjacent(-1);
    final next = _adjacent(1);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return SelectionArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 22, 20, 32 + bottomInset),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chapter.bookTitle,
                    style: TextStyle(
                      color: palette.foreground,
                      fontSize: 27,
                      fontWeight: FontWeight.w900,
                      height: 1.15,
                      letterSpacing: -.4,
                    ),
                  ),
                  if (chapter.bookSubtitle != null) ...[
                    const SizedBox(height: 5),
                    Text(
                      chapter.bookSubtitle!,
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 15,
                        fontStyle: FontStyle.italic,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    chapter.chapterLabel,
                    style: TextStyle(
                      color: palette.primary,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: .2,
                    ),
                  ),
                  if (chapter.studySummary != null) ...[
                    const SizedBox(height: 10),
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
                        chapter.studySummary!,
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 14,
                          fontStyle: FontStyle.italic,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Divider(
                    height: 1,
                    color: palette.border.withValues(alpha: .55),
                  ),
                  const SizedBox(height: 20),
                  for (final verse in chapter.verses)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 11),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 28,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                '${verse.number}',
                                style: TextStyle(
                                  color: palette.primary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w900,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              verse.text,
                              style: TextStyle(
                                color: palette.foreground,
                                fontSize: 17,
                                fontWeight: FontWeight.w400,
                                height: 1.58,
                              ),
                            ),
                          ),
                        ],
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
                          color: selected ? Colors.white : palette.foreground,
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

class _ReaderScaffold extends StatelessWidget {
  const _ReaderScaffold({
    required this.title,
    required this.subtitle,
    required this.onBack,
    required this.child,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final VoidCallback onBack;
  final Widget child;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LoveBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              AppPageHeader(
                title: title,
                subtitle: subtitle,
                icon: FamilyIcons.menuBookOutlined,
                onBack: onBack,
                actionLabel: actionLabel,
                actionIcon: actionIcon,
                inlineAction: true,
                onAction: onAction,
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReaderSkeleton extends StatelessWidget {
  const _ReaderSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 240, height: 28, borderRadius: 10),
                SizedBox(height: 10),
                SkeletonBox(width: 170, height: 16, borderRadius: 8),
                SizedBox(height: 24),
                SkeletonBox(width: 110, height: 15, borderRadius: 8),
                SizedBox(height: 12),
                SkeletonBox(
                    width: double.infinity, height: 14, borderRadius: 8),
                SizedBox(height: 8),
                SkeletonBox(width: 280, height: 14, borderRadius: 8),
                SizedBox(height: 28),
                SkeletonBox(
                    width: double.infinity, height: 18, borderRadius: 8),
                SizedBox(height: 12),
                SkeletonBox(
                    width: double.infinity, height: 18, borderRadius: 8),
                SizedBox(height: 12),
                SkeletonBox(
                    width: double.infinity, height: 18, borderRadius: 8),
                SizedBox(height: 12),
                SkeletonBox(width: 220, height: 18, borderRadius: 8),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ReaderError extends StatelessWidget {
  const _ReaderError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              FamilyIcons.errorOutline,
              color: palette.primary,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              'Não foi possível carregar o conteúdo agora.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.foreground,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 14),
            FamilyButton(
              label: 'Tentar de novo',
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}
