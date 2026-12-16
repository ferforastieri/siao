import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/api/http_api_client.dart';
import '../../../core/retry/retry_with_backoff.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/auth/authenticated_media.dart';
import 'package:family_ui/family_ui.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/home_scene.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/config/app_config.dart';
import '../../../data/family_repository.dart';
import '../../../data/models.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.repository,
    required this.theme,
    required this.onNavigate,
    this.user,
  });

  final FamilyRepository repository;
  final ThemeController theme;
  final ValueChanged<String> onNavigate;
  final AppUser? user;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Timer timer;
  late List<CounterInfo> counters;
  List<HomeEventConfig> events = [];
  List<String> galleryImages = [];
  int? galleryOrder;
  String galleryTitle = 'Nossas memórias';
  bool galleryTitleVisible = true;
  String galleryTitleLayout = 'arc';
  String? loadError;
  int _loadRequest = 0;
  bool _needsResync = false;

  @override
  void initState() {
    super.initState();
    counters = _buildCounters(events);
    // The counters are expressed in days/months. Rebuilding the whole Home
    // every second only created jank while navigating between pages.
    timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (events.isEmpty || !mounted) return;
      setState(() => counters = _buildCounters(events));
    });
    widget.repository.socket
        .on('home.settings.updated', _handleHomeSettingsUpdated);
    widget.repository.socket.on('disconnect', _handleSocketDisconnect);
    widget.repository.socket.on('connect', _handleSocketConnect);
    unawaited(_loadSettings());
  }

  @override
  void dispose() {
    widget.repository.socket
        .off('home.settings.updated', _handleHomeSettingsUpdated);
    widget.repository.socket.off('disconnect', _handleSocketDisconnect);
    widget.repository.socket.off('connect', _handleSocketConnect);
    timer.cancel();
    super.dispose();
  }

  void _handleHomeSettingsUpdated(dynamic data) {
    if (!mounted || data is! Map) return;
    final loaded = HomeSettingsConfig.fromJson(
      Map<String, dynamic>.from(data),
    );
    _applySettings(loaded, invalidatePendingLoad: true);
  }

  void _handleSocketDisconnect(dynamic _) {
    _needsResync = true;
  }

  void _handleSocketConnect(dynamic _) {
    if (!_needsResync) return;
    _needsResync = false;
    unawaited(_loadSettings());
  }

  void _applySettings(
    HomeSettingsConfig loaded, {
    bool invalidatePendingLoad = false,
  }) {
    if (!mounted) return;
    if (invalidatePendingLoad) _loadRequest++;
    setState(() {
      loadError = null;
      events = loaded.events;
      galleryImages = loaded.galleryImages;
      galleryOrder = loaded.galleryOrder;
      galleryTitle = loaded.galleryTitle;
      galleryTitleVisible = loaded.galleryTitleVisible;
      galleryTitleLayout = loaded.galleryTitleLayout;
      counters = _buildCounters(events);
    });
  }

  Future<void> _loadSettings() async {
    final request = ++_loadRequest;
    if (loadError != null) {
      setState(() => loadError = null);
    }
    try {
      // The boot already waited for cookies and CSRF. If the network still
      // drops, retry a few times before showing the manual error card.
      final loaded = await retryWithBackoff(
        widget.repository.getHomeSettings,
        delays: const [
          Duration(milliseconds: 800),
          Duration(seconds: 2),
          Duration(seconds: 4),
        ],
        shouldRetry: _isRetryableHomeError,
      );
      if (!mounted || request != _loadRequest) return;
      _applySettings(loaded);
    } catch (error) {
      if (!mounted || request != _loadRequest) return;
      setState(() {
        loadError = error.toString();
        events = [];
        galleryImages = [];
        galleryOrder = null;
        galleryTitle = 'Nossas memórias';
        galleryTitleVisible = true;
        galleryTitleLayout = 'arc';
        counters = const [];
      });
    }
  }

  bool _isRetryableHomeError(Object error) {
    if (error is! HttpApiException) return true;
    final status = error.statusCode;
    if (status == null) return true;
    if (status == 408 || status == 429) return true;
    return status >= 500;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.theme,
      builder: (context, _) => HomeSceneBackground(
        scene: widget.theme.scene,
        child: LayoutBuilder(
          builder: (context, viewport) {
            final mobile = viewport.maxWidth < 760;
            final shortDesktop = !mobile && viewport.maxHeight < 620;
            final content = ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                18,
                mobile ? 16 : 14,
                18,
                mobile ? 28 : 40,
              ),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 760;
                        final homeItems = _buildHomeItems(
                          events,
                          galleryImages,
                          galleryOrder,
                          galleryTitle,
                          galleryTitleVisible,
                          galleryTitleLayout,
                        );
                        final shortcuts = _homeShortcuts(
                          widget.user,
                          includeLocation: !mobile,
                        );
                        return Column(
                          children: [
                            if (!mobile && !shortDesktop) ...[
                              const _HomeTitle(),
                              const SizedBox(height: 8),
                            ],
                            if (loadError != null)
                              _HomeLoadError(
                                message: loadError!,
                                onRetry: _loadSettings,
                              )
                            else if (homeItems.isEmpty)
                              const _HomeCountersLoading()
                            else if (wide)
                              _DesktopHomeLayout(items: homeItems)
                            else
                              Column(
                                children: [
                                  for (var i = 0;
                                      i < homeItems.length;
                                      i++) ...[
                                    homeItems[i].build(context),
                                    if (i < homeItems.length - 1)
                                      const SizedBox(height: 14),
                                  ],
                                ],
                              ),
                            if (shortcuts.isNotEmpty) ...[
                              const SizedBox(height: 24),
                              _HomeShortcutBlocks(
                                shortcuts: shortcuts,
                                onNavigate: widget.onNavigate,
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            );

            if (!mobile) return content;
            return Column(
              children: [
                const AppPageHeader(
                  title: 'Sião',
                  subtitle: 'Memórias da nossa família.',
                  icon: FamilyIcons.favoriteOutline,
                  showBackButton: false,
                ),
                Expanded(child: content),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HomeShortcut {
  const _HomeShortcut({
    required this.label,
    required this.description,
    required this.path,
    required this.icon,
  });

  final String label;
  final String description;
  final String path;
  final IconData icon;
}

List<_HomeShortcut> _homeShortcuts(
  AppUser? user, {
  bool includeLocation = false,
}) {
  if (user == null) return const [];
  return [
    if (user.canAccess('cartas'))
      const _HomeShortcut(
        label: 'Carta de Amor',
        description: 'Cartas e declarações especiais.',
        path: '/carta-de-amor',
        icon: FamilyIcons.cardGiftcardOutlined,
      ),
    if (user.canAccess('nossaHistoria'))
      const _HomeShortcut(
        label: 'Nossa Jornada',
        description: 'Capítulos e registros da história da família.',
        path: '/nossa-historia',
        icon: FamilyIcons.menuBookOutlined,
      ),
    if (user.canAccess('jogos'))
      const _HomeShortcut(
        label: 'Jogos do Amor',
        description: 'Jogos simples para se divertir juntos.',
        path: '/jogos',
        icon: FamilyIcons.sportsEsportsOutlined,
      ),
    if (user.canAccess('listas'))
      const _HomeShortcut(
        label: 'Listas',
        description: 'Compras, tarefas e combinados.',
        path: '/listas',
        icon: FamilyIcons.checklistOutlined,
      ),
    if (user.canAccess('notas'))
      const _HomeShortcut(
        label: 'Notas',
        description: 'Ideias, lembretes e registros soltos.',
        path: '/notas',
        icon: FamilyIcons.stickyNote2Outlined,
      ),
    if (includeLocation && user.canAccess('localizacao'))
      const _HomeShortcut(
        label: 'Localização',
        description: 'Mapa da família e bateria de cada pessoa.',
        path: '/localizacao',
        icon: FamilyIcons.locationOnOutlined,
      ),
  ];
}

class _HomeShortcutBlocks extends StatelessWidget {
  const _HomeShortcutBlocks({
    required this.shortcuts,
    required this.onNavigate,
  });

  final List<_HomeShortcut> shortcuts;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final columns = constraints.maxWidth >= 900
            ? 5
            : constraints.maxWidth >= 560
                ? 3
                : 2;
        final count = shortcuts.length < columns ? shortcuts.length : columns;
        final rawWidth = (constraints.maxWidth - gap * (count - 1)) / count;
        final itemWidth = rawWidth > 220 ? 220.0 : rawWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 10),
              child: Text(
                'Mais do Sião',
                style: TextStyle(
                  color: palette.primary,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final shortcut in shortcuts)
                  SizedBox(
                    width: itemWidth,
                    height: 132,
                    child: Material(
                      color: palette.card.withValues(alpha: .92),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(
                          color: palette.border.withValues(alpha: .8),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onNavigate(shortcut.path),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: palette.primary.withValues(alpha: .10),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Icon(
                                  shortcut.icon,
                                  color: palette.primary,
                                  size: 21,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                shortcut.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.foreground,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Expanded(
                                child: Text(
                                  shortcut.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.muted,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    height: 1.25,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _HomeTitle extends StatelessWidget {
  const _HomeTitle();

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Column(
        children: [
          Text(
            'Sião',
            textAlign: TextAlign.center,
            style: text.display.merge(
              TextStyle(
                color: palette.primary,
                fontSize: 34,
                fontWeight: FontWeight.w900,
                height: 1.05,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Amor, memórias e pequenos milagres do nosso caminho.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.muted,
              fontSize: 15,
              height: 1.4,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class CounterInfo {
  const CounterInfo({
    required this.title,
    required this.icon,
    required this.date,
    required this.message,
    required this.elapsed,
    required this.countDirection,
  });

  final String title;
  final String icon;
  final DateTime date;
  final String message;
  final ElapsedTime elapsed;
  final HomeCountDirection countDirection;
}

class ElapsedTime {
  const ElapsedTime({
    required this.years,
    required this.months,
    required this.days,
    required this.totalDays,
    required this.isFuture,
  });

  final int years;
  final int months;
  final int days;
  final int totalDays;
  final bool isFuture;
}

List<CounterInfo> _buildCounters(List<HomeEventConfig> events) {
  return events
      .where((event) => !event.hidden)
      .map(
        (event) => CounterInfo(
          title: event.title,
          icon: event.icon,
          date: event.date,
          message: event.message,
          elapsed: _elapsed(event.date, event.countDirection),
          countDirection: event.countDirection,
        ),
      )
      .toList();
}

List<_HomeLayoutItem> _buildHomeItems(
  List<HomeEventConfig> events,
  List<String> galleryImages,
  int? galleryOrder,
  String galleryTitle,
  bool galleryTitleVisible,
  String galleryTitleLayout,
) {
  final items = <_HomeLayoutItem>[];
  final normalizedGalleryOrder = (galleryOrder ?? events.length).clamp(
    0,
    events.length,
  );
  for (var index = 0; index <= events.length; index++) {
    if (galleryImages.isNotEmpty && index == normalizedGalleryOrder) {
      items.add(
        _HomeGalleryLayoutItem(
          galleryImages,
          title: galleryTitle,
          titleVisible: galleryTitleVisible,
          titleLayout: galleryTitleLayout,
        ),
      );
    }
    if (index == events.length) continue;
    final event = events[index];
    if (event.hidden) continue;
    items.add(
      _HomeCounterLayoutItem(
        CounterInfo(
          title: event.title,
          icon: event.icon,
          date: event.date,
          message: event.message,
          elapsed: _elapsed(event.date, event.countDirection),
          countDirection: event.countDirection,
        ),
      ),
    );
  }
  return items;
}

abstract class _HomeLayoutItem {
  const _HomeLayoutItem();

  Widget build(BuildContext context);
}

class _HomeCounterLayoutItem extends _HomeLayoutItem {
  const _HomeCounterLayoutItem(this.info);

  final CounterInfo info;

  @override
  Widget build(BuildContext context) => CounterCard(info);
}

class _HomeGalleryLayoutItem extends _HomeLayoutItem {
  const _HomeGalleryLayoutItem(
    this.images, {
    required this.title,
    required this.titleVisible,
    required this.titleLayout,
  });

  final List<String> images;
  final String title;
  final bool titleVisible;
  final String titleLayout;

  @override
  Widget build(BuildContext context) => _HomePhotoCarousel(
        images: images,
        title: title,
        titleVisible: titleVisible,
        titleLayout: titleLayout,
      );
}

class _DesktopHomeLayout extends StatelessWidget {
  const _DesktopHomeLayout({required this.items});

  final List<_HomeLayoutItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final galleries = items.whereType<_HomeGalleryLayoutItem>();
        final gallery = galleries.isEmpty ? null : galleries.first;
        final cards = items.whereType<_HomeCounterLayoutItem>().toList();

        if (constraints.maxWidth >= 940) {
          return Column(
            children: [
              if (gallery != null) ...[
                SizedBox(height: 430, child: gallery.build(context)),
                if (cards.isNotEmpty) const SizedBox(height: 20),
              ],
              if (cards.isNotEmpty) _DesktopCounterGrid(cards: cards),
            ],
          );
        }

        final sections = <Widget>[];
        final cardItems = <_HomeCounterLayoutItem>[];
        void addCards() {
          if (cardItems.isEmpty) return;
          sections.add(_DesktopCounterGrid(cards: List.of(cardItems)));
          cardItems.clear();
        }

        for (final item in items) {
          if (item is _HomeGalleryLayoutItem) {
            addCards();
            sections.add(SizedBox(height: 408, child: item.build(context)));
          } else if (item is _HomeCounterLayoutItem) {
            cardItems.add(item);
          }
        }
        addCards();
        return Column(
          children: [
            for (var index = 0; index < sections.length; index++) ...[
              sections[index],
              if (index < sections.length - 1) const SizedBox(height: 18),
            ],
          ],
        );
      },
    );
  }
}

class _DesktopCounterGrid extends StatelessWidget {
  const _DesktopCounterGrid({required this.cards});

  final List<_HomeCounterLayoutItem> cards;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 16.0;
        final maxColumns = constraints.maxWidth >= 1080
            ? 4
            : constraints.maxWidth >= 860
                ? 3
                : 2;
        final columns = cards.length < maxColumns ? cards.length : maxColumns;
        if (columns == 0) return const SizedBox.shrink();
        final rawWidth = (constraints.maxWidth - gap * (columns - 1)) / columns;
        final cardWidth = columns == 1
            ? 430.0
            : columns == 2
                ? (rawWidth > 480 ? 480.0 : rawWidth)
                : rawWidth;
        return Wrap(
          alignment: WrapAlignment.center,
          spacing: gap,
          runSpacing: 16,
          children: [
            for (final card in cards)
              SizedBox(
                width: cardWidth,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 226),
                  child: card.build(context),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _HomePhotoCarousel extends StatefulWidget {
  const _HomePhotoCarousel({
    required this.images,
    required this.title,
    required this.titleVisible,
    required this.titleLayout,
  });

  final List<String> images;
  final String title;
  final bool titleVisible;
  final String titleLayout;

  @override
  State<_HomePhotoCarousel> createState() => _HomePhotoCarouselState();
}

class _HomePhotoCarouselState extends State<_HomePhotoCarousel> {
  late final PageController controller;
  Timer? autoTimer;
  int current = 0;

  @override
  void initState() {
    super.initState();
    controller = PageController(viewportFraction: .78);
    _startAutoPlay();
  }

  void _startAutoPlay() {
    autoTimer?.cancel();
    autoTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || widget.images.length < 2 || !controller.hasClients) {
        return;
      }
      final next = (current + 1) % widget.images.length;
      controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 620),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _goTo(int index) {
    if (!controller.hasClients || widget.images.isEmpty) return;
    final count = widget.images.length;
    controller.animateToPage(
      (index + count) % count,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
    _startAutoPlay();
  }

  void _openPhoto(int index) {
    if (index < 0 || index >= widget.images.length) return;
    showAppSheet<void>(
      context: context,
      builder: (_) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: _HomePhotoViewer(
              url: _homeMediaUrl(widget.images[index]),
              title: widget.title,
              index: index,
              total: widget.images.length,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    autoTimer?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final mobile = MediaQuery.sizeOf(context).width < 760;
    return LayoutBuilder(
      builder: (context, constraints) {
        final bounded = constraints.hasBoundedHeight;
        final showTitle = widget.titleVisible && widget.title.trim().isNotEmpty;
        final titleHeight = showTitle ? (mobile ? 42.0 : 52.0) : 0.0;
        final showDots = widget.images.length > 1;
        final dotsHeight = showDots ? 24.0 : 0.0;
        final photoHeight = bounded
            ? (constraints.maxHeight - 20 - titleHeight - dotsHeight)
                .clamp(150.0, 460.0)
            : (mobile ? 292.0 : 386.0);
        final showArrows = bounded && widget.images.length > 1;
        // On wide screens the carousel used to stretch across the whole Home
        // and cut portrait photos into a thin banner. Keep a pleasant photo
        // ratio and center the carousel instead.
        final pageWidth = bounded
            ? (photoHeight * 1.72).clamp(280.0, constraints.maxWidth)
            : constraints.maxWidth;
        final carouselWidth = bounded
            ? (pageWidth / .78).clamp(0.0, constraints.maxWidth)
            : constraints.maxWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showTitle)
              _HomeGalleryTitle(
                title: widget.title,
                arc: widget.titleLayout == 'arc',
              ),
            SizedBox(
              height: photoHeight,
              child: Center(
                child: SizedBox(
                  width: carouselWidth,
                  height: photoHeight,
                  child: ClipRect(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ScrollConfiguration(
                            behavior: ScrollConfiguration.of(context).copyWith(
                              dragDevices: const {
                                PointerDeviceKind.touch,
                                PointerDeviceKind.mouse,
                                PointerDeviceKind.stylus,
                                PointerDeviceKind.trackpad,
                              },
                            ),
                            child: PageView.builder(
                              controller: controller,
                              itemCount: widget.images.length,
                              onPageChanged: (index) =>
                                  setState(() => current = index),
                              itemBuilder: (context, index) {
                                final image = widget.images[index];
                                return AnimatedBuilder(
                                  animation: controller,
                                  child: _FloatingHomePhoto(
                                    url: _homeMediaUrl(image),
                                    onTap: () => _openPhoto(index),
                                  ),
                                  builder: (context, child) {
                                    var page = current.toDouble();
                                    if (controller.hasClients &&
                                        controller.position.haveDimensions) {
                                      page = controller.page ?? page;
                                    }
                                    final distance =
                                        (page - index).abs().clamp(0.0, 1.0);
                                    return Transform.scale(
                                      scale: 1 - distance * .06,
                                      child: Opacity(
                                        opacity: 1 - distance * .20,
                                        child: child,
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                        ),
                        if (showArrows) ...[
                          Positioned(
                            left: 4,
                            top: 0,
                            bottom: 0,
                            child: Center(
                              child: _CarouselArrow(
                                icon: FamilyIcons.chevronLeft,
                                onPressed: () => _goTo(current - 1),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 4,
                            top: 0,
                            bottom: 0,
                            child: Center(
                              child: _CarouselArrow(
                                icon: FamilyIcons.chevronRight,
                                onPressed: () => _goTo(current + 1),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (showDots)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                child: SizedBox(
                  height: dotsHeight - 2,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < widget.images.length; i++)
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _goTo(i),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 3,
                              vertical: 6,
                            ),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: i == current ? 18 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: i == current
                                    ? palette.primary
                                    : palette.primary.withValues(alpha: .22),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CarouselArrow extends StatelessWidget {
  const _CarouselArrow({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Material(
      color: palette.card.withValues(alpha: .86),
      shape: CircleBorder(
        side: BorderSide(color: palette.primary.withValues(alpha: .20)),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 20, color: palette.primary),
        ),
      ),
    );
  }
}

class _HomeGalleryTitle extends StatelessWidget {
  const _HomeGalleryTitle({required this.title, required this.arc});

  final String title;
  final bool arc;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    final style = text.display.merge(
      TextStyle(
        color: palette.primary,
        fontSize: 19,
        height: 1,
        fontWeight: FontWeight.w900,
      ),
    );
    if (!arc) {
      return SizedBox(
        height: 42,
        child: Center(
          child: Text(title, textAlign: TextAlign.center, style: style),
        ),
      );
    }
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: CustomPaint(
        painter: _ArcGalleryTitlePainter(title: title, style: style),
      ),
    );
  }
}

class _ArcGalleryTitlePainter extends CustomPainter {
  const _ArcGalleryTitlePainter({required this.title, required this.style});

  final String title;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final letters = title.runes.map(String.fromCharCode).toList();
    if (letters.isEmpty) return;
    final painters = letters
        .map(
          (letter) => TextPainter(
            text: TextSpan(text: letter, style: style),
            textDirection: TextDirection.ltr,
          )..layout(),
        )
        .toList();
    final totalWidth = painters.fold<double>(
      0,
      (sum, painter) => sum + painter.width,
    );
    var x = (size.width - totalWidth) / 2;
    for (final painter in painters) {
      final center = x + painter.width / 2;
      final progress = ((center - size.width / 2) / (size.width / 2)).clamp(
        -1.0,
        1.0,
      );
      final y = 25 + 12 * progress * progress;
      canvas.save();
      canvas.translate(center, y);
      canvas.rotate(progress * .22);
      painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
      canvas.restore();
      x += painter.width;
    }
  }

  @override
  bool shouldRepaint(covariant _ArcGalleryTitlePainter oldDelegate) =>
      oldDelegate.title != title || oldDelegate.style != style;
}

class _FloatingHomePhoto extends StatelessWidget {
  const _FloatingHomePhoto({required this.url, required this.onTap});

  final String url;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final mobile = MediaQuery.sizeOf(context).width < 760;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: palette.primary.withValues(alpha: .38),
                width: 1.4,
              ),
              boxShadow: mobile
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: .12),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    url,
                    headers: authenticatedMediaHeaders(),
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return const Center(
                        child: SkeletonBox(
                          width: 160,
                          height: 18,
                          borderRadius: 999,
                        ),
                      );
                    },
                    errorBuilder: (_, __, ___) => const Center(
                      child: Icon(FamilyIcons.brokenImageOutlined, size: 42),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: .42),
                        shape: BoxShape.circle,
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(7),
                        child: Icon(
                          FamilyIcons.search,
                          color: Colors.white,
                          size: 17,
                        ),
                      ),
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

class _HomePhotoViewer extends StatelessWidget {
  const _HomePhotoViewer({
    required this.url,
    required this.title,
    required this.index,
    required this.total,
  });

  final String url;
  final String title;
  final int index;
  final int total;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final maxHeight = MediaQuery.sizeOf(context).height * .68;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 900),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: palette.primary,
                    fontWeight: FontWeight.w900,
                    fontSize: 22,
                  ),
                ),
              ),
              if (total > 1)
                Text(
                  '${index + 1} de $total',
                  style: TextStyle(
                    color: palette.muted,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: Image.network(
                url,
                headers: authenticatedMediaHeaders(),
                fit: BoxFit.contain,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return const SizedBox(
                    height: 260,
                    child: Center(
                      child: SkeletonBox(
                        width: 160,
                        height: 18,
                        borderRadius: 999,
                      ),
                    ),
                  );
                },
                errorBuilder: (_, __, ___) => SizedBox(
                  height: 220,
                  child: Center(
                    child: Icon(
                      FamilyIcons.brokenImageOutlined,
                      color: palette.primary,
                      size: 54,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _homeMediaUrl(String url) {
  if (url.startsWith('http')) return url;
  return AppConfig.apiUri(
    '/fotos/file?path=${Uri.encodeQueryComponent(url)}',
  ).toString();
}

ElapsedTime _elapsed(DateTime date, HomeCountDirection countDirection) {
  final now = DateTime.now();
  final diff = countDirection == HomeCountDirection.backward
      ? date.difference(now)
      : now.difference(date);
  final isFuture = diff.isNegative;
  final days = diff.inDays.abs();
  return ElapsedTime(
    years: days ~/ 365,
    months: ((days % 365) / 30.44).floor(),
    days: (days % 30.44).floor(),
    totalDays: days,
    isFuture: isFuture,
  );
}

class _HomeCountersLoading extends StatelessWidget {
  const _HomeCountersLoading();

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final cards = List.generate(3, (_) => const _HomeCounterSkeleton());
    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: 16),
          ],
        ],
      );
    }
    return Column(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          cards[i],
          if (i < cards.length - 1) const SizedBox(height: 14),
        ],
      ],
    );
  }
}

class _HomeCounterSkeleton extends StatelessWidget {
  const _HomeCounterSkeleton();

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Container(
      height: 242,
      decoration: BoxDecoration(
        color: palette.card.withValues(alpha: .90),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SkeletonBox(height: 7, borderRadius: 0),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    SkeletonBox(width: 44, height: 44, borderRadius: 12),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonBox(width: 150, height: 16),
                          SizedBox(height: 8),
                          SkeletonBox(width: 100, height: 10),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const SkeletonBox(width: 260, height: 11),
                const SizedBox(height: 8),
                const SkeletonBox(width: 210, height: 11),
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      const Expanded(
                        child: SkeletonBox(height: 48, borderRadius: 12),
                      ),
                      if (i < 2) const SizedBox(width: 8),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                const SkeletonBox(height: 32, borderRadius: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeLoadError extends StatelessWidget {
  const _HomeLoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return FamilyCard(
      maxWidth: 720,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(FamilyIcons.errorOutline,
              color: Colors.redAccent, size: 42),
          const SizedBox(height: 12),
          Text(
            'Não foi possível carregar a Home.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.foreground,
              fontWeight: FontWeight.w900,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted, height: 1.35),
          ),
          const SizedBox(height: 16),
          FamilyButton(
            onPressed: onRetry,
            label: 'Tentar novamente',
            icon: FamilyIcons.refresh,
          ),
        ],
      ),
    );
  }
}

class CounterCard extends StatelessWidget {
  const CounterCard(this.info, {super.key});

  final CounterInfo info;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final colors = [palette.primary, palette.primaryDark];
    final compact = MediaQuery.sizeOf(context).width < 760;
    final values = [
      ('${info.elapsed.years}', 'Anos'),
      ('${info.elapsed.months}', 'Meses'),
      ('${info.elapsed.days}', 'Dias'),
    ];
    final content = Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 14 : 16,
        compact ? 10 : 14,
        compact ? 14 : 16,
        compact ? 10 : 14,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: compact ? 38 : 44,
                height: compact ? 38 : 44,
                child: Center(
                  child: Text(
                    info.icon,
                    style: TextStyle(fontSize: compact ? 23 : 26),
                  ),
                ),
              ),
              SizedBox(width: compact ? 10 : 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.foreground,
                        fontWeight: FontWeight.w900,
                        fontSize: compact ? 16 : 17,
                        height: 1.1,
                      ),
                    ),
                    SizedBox(height: compact ? 2 : 4),
                    Text(
                      _formatDate(info.date),
                      style: TextStyle(
                        color: palette.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 6 : 10),
          SizedBox(
            height: compact ? 34 : 36,
            child: Align(
              alignment: Alignment.topCenter,
              child: Text(
                info.message,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 13,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          SizedBox(height: compact ? 7 : 12),
          Row(
            children: values
                .map(
                  (value) => Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: EdgeInsets.symmetric(vertical: compact ? 5 : 8),
                      decoration: BoxDecoration(
                        color: palette.primary.withValues(alpha: .06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: palette.primary.withValues(alpha: .10),
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            value.$1,
                            style: TextStyle(
                              color: palette.foreground,
                              fontWeight: FontWeight.w900,
                              fontSize: compact ? 19 : 22,
                            ),
                          ),
                          Text(
                            value.$2,
                            style: TextStyle(
                              color: palette.muted,
                              fontWeight: FontWeight.w700,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          SizedBox(height: compact ? 6 : 8),
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: compact ? 6 : 8,
            ),
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: .08),
              border: Border.all(color: palette.primary.withValues(alpha: .12)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${_counterPrefix(info)} ${info.elapsed.totalDays} dias',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.foreground,
                fontSize: 13,
                fontWeight: FontWeight.w900,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
    return FamilyCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 7,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: colors),
              ),
            ),
            content,
          ],
        ),
      ),
    );
  }
}

String _counterPrefix(CounterInfo info) {
  return info.countDirection == HomeCountDirection.backward
      ? 'Faltam'
      : 'Já se passaram';
}

String _formatDate(DateTime date) {
  const months = [
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  ];
  return '${date.day.toString().padLeft(2, '0')} de ${months[date.month - 1]} de ${date.year}';
}
