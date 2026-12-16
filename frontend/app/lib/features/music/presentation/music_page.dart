import 'dart:async';

import 'package:family_ui/family_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/chat/chat_controller.dart';
import '../../../core/church/church_covers.dart';
import '../../../core/church/hymn_audio_controller.dart';
import '../../../core/music/music_playback_controller.dart';
import '../../../core/music/music_room.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_brand.dart';
import '../../../core/widgets/app_fixed_header_scroll_view.dart';
import '../../../core/widgets/app_grid_toggle.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/love_background.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/family_repository.dart';
import '../../../data/models.dart';
import 'hymns_tab.dart';

class _HymnCollectionChoice {
  const _HymnCollectionChoice(this.id, this.label, this.icon);

  final String id;
  final String label;
  final IconData icon;
}

const _hymnCollections = [
  _HymnCollectionChoice('hymns', 'Hinário', Icons.menu_book_rounded),
  _HymnCollectionChoice(
    'hymns-for-home-and-church',
    'Casa e Igreja',
    Icons.home_rounded,
  ),
  _HymnCollectionChoice(
    'childrens-songbook',
    'Crianças',
    Icons.child_care_rounded,
  ),
];

class MusicPage extends StatefulWidget {
  const MusicPage({
    super.key,
    required this.auth,
    required this.repository,
    required this.chat,
    required this.toast,
    this.initialTrackId,
  });

  final AuthController auth;
  final FamilyRepository repository;
  final ChatController chat;
  final ToastController toast;
  final String? initialTrackId;

  @override
  State<MusicPage> createState() => _MusicPageState();
}

class _MusicPageState extends State<MusicPage> {
  final HymnAudioController _hymnAudio = HymnAudioController();
  MusicPlaybackController? _music;
  String? _hymnCollection;
  bool _musicTwoColumns = true;
  final _librarySearch = TextEditingController();
  String _libraryQuery = '';
  List<MusicTrack> _tracks = const [];
  List<MusicPlaylist> _playlists = const [];
  String? _selectedPlaylistId;
  bool _loading = true;
  Object? _error;
  bool _needsResync = false;
  bool _didHandleInitialTrack = false;
  bool _requestedRoom = false;
  int _loadRequest = 0;

  @override
  void initState() {
    super.initState();
    final socket = widget.repository.socket;
    socket.on('musicas.changed', _handlePlaylistEvent);
    socket.on('playlists.changed', _handlePlaylistsEvent);
    socket.on('connect', _handleSocketConnect);
    socket.on('disconnect', _handleSocketDisconnect);
    unawaited(_loadInitial());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final hideChurch =
        AppBrandScope.maybeOf(context)?.user?.hideChurchContent ?? false;
    if (hideChurch && _hymnCollection != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _hymnCollection = null);
      });
    }
    final music = MusicScope.maybeOf(context);
    if (!identical(_music, music)) {
      _music = music;
      if (music != null && !_requestedRoom) {
        _requestedRoom = true;
        unawaited(music.refreshRoom());
      }
    }
    unawaited(_maybePlayInitialTrack());
  }

  @override
  void dispose() {
    final socket = widget.repository.socket;
    socket.off('musicas.changed', _handlePlaylistEvent);
    socket.off('playlists.changed', _handlePlaylistsEvent);
    socket.off('connect', _handleSocketConnect);
    socket.off('disconnect', _handleSocketDisconnect);
    _hymnAudio.dispose();
    _librarySearch.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    final request = ++_loadRequest;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final result = await Future.wait([
        _fetchPlaylists(),
        _fetchTracks(),
      ]);
      final playlists = result[0] as List<MusicPlaylist>;
      final tracks = result[1] as List<MusicTrack>;
      if (!mounted || request != _loadRequest) return;
      final currentSelected = _selectedPlaylistId;
      final selected = playlists.any((item) => item.id == currentSelected)
          ? currentSelected
          : null;
      setState(() {
        _playlists = playlists;
        _selectedPlaylistId = selected;
        _tracks = tracks;
        _loading = false;
        _error = null;
      });
      await _maybePlayInitialTrack();
    } catch (error) {
      if (!mounted || request != _loadRequest) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  Future<List<MusicPlaylist>> _fetchPlaylists() async {
    final result = await widget.repository.listPage('playlists', 1, 100);
    return result.items
        .map((item) => MusicPlaylist.fromJson(item.data))
        .toList();
  }

  Future<List<MusicTrack>> _fetchTracks() async {
    final result = await widget.repository.listPage('musicas', 1, 100);
    return result.items.map((item) => MusicTrack.fromJson(item.data)).toList()
      ..sort(MusicTrack.compareForPlaylist);
  }

  void _handleSocketDisconnect(dynamic _) {
    _needsResync = true;
  }

  void _handleSocketConnect(dynamic _) {
    if (!_needsResync) return;
    _needsResync = false;
    unawaited(_resync());
  }

  Future<void> _resync() async {
    try {
      final result = await Future.wait([
        _fetchPlaylists(),
        _fetchTracks(),
      ]);
      if (!mounted) return;
      final playlists = result[0] as List<MusicPlaylist>;
      final tracks = result[1] as List<MusicTrack>;
      setState(() {
        _playlists = playlists;
        _tracks = tracks;
        if (!playlists.any((item) => item.id == _selectedPlaylistId)) {
          _selectedPlaylistId = null;
        }
      });
      await _music?.refreshRoom();
    } catch (_) {
      //
    }
  }

  void _handlePlaylistEvent(dynamic data) {
    if (!mounted || data is! Map) return;
    final payload = Map<String, dynamic>.from(data);
    final action = payload['action']?.toString();
    final tracks = [..._tracks];
    if (action == 'deleted') {
      final id = payload['id']?.toString();
      tracks.removeWhere((track) => track.id == id);
    } else {
      final item = payload['item'];
      if (item is Map) {
        final track = MusicTrack.fromJson(Map<String, dynamic>.from(item));
        final index = tracks.indexWhere((entry) => entry.id == track.id);
        if (index >= 0) {
          tracks[index] = track;
        } else {
          tracks.add(track);
        }
        tracks.sort(MusicTrack.compareForPlaylist);
      }
    }
    setState(() => _tracks = tracks);
  }

  void _handlePlaylistsEvent(dynamic data) {
    if (!mounted || data is! Map) return;
    final payload = Map<String, dynamic>.from(data);
    final action = payload['action']?.toString();
    if (action == 'deleted') {
      final id = payload['id']?.toString();
      final playlists = _playlists.where((item) => item.id != id).toList();
      setState(() {
        _playlists = playlists;
        _tracks = _tracks.where((track) => track.playlistId != id).toList();
        if (_selectedPlaylistId == id) {
          _selectedPlaylistId = null;
        }
      });
      return;
    }
    final item = payload['item'];
    if (item is! Map) return;
    final playlist = MusicPlaylist.fromJson(Map<String, dynamic>.from(item));
    final playlists = [..._playlists];
    final index = playlists.indexWhere((entry) => entry.id == playlist.id);
    if (index >= 0) {
      playlists[index] = playlist;
    } else {
      playlists.add(playlist);
    }
    setState(() => _playlists = playlists);
  }

  MusicPlaylist? get _selectedPlaylist => _playlistById(_selectedPlaylistId);

  MusicPlaylist? _playlistById(String? id) {
    if (id == null) return null;
    for (final playlist in _playlists) {
      if (playlist.id == id) return playlist;
    }
    return null;
  }

  bool _roomBelongsToPlaylist(
      MusicPlaybackController music, String playlistId) {
    if (!music.room.hasTrack) return false;
    if (music.room.playlistId != null) {
      return music.room.playlistId == playlistId;
    }
    final current = _trackById(music.room.itemId);
    if (current != null) {
      return _effectivePlaylistId(current) == playlistId;
    }
    return false;
  }

  String? _effectivePlaylistId(MusicTrack track) {
    if (track.playlistId != null && track.playlistId!.isNotEmpty) {
      return track.playlistId;
    }
    return _playlists.isNotEmpty ? _playlists.first.id : null;
  }

  List<MusicTrack> _tracksForPlaylistId(String? playlistId) {
    if (playlistId == null) return const [];
    return _tracks
        .where((track) => _effectivePlaylistId(track) == playlistId)
        .toList();
  }

  Future<void> _maybePlayInitialTrack() async {
    if (_didHandleInitialTrack) return;
    final id = widget.initialTrackId?.trim();
    if (id == null || id.isEmpty) return;
    final music = _music;
    if (music == null) return;
    final track = _trackById(id);
    if (track == null || !track.playable) return;
    _didHandleInitialTrack = true;
    if (music.room.itemId == track.id && music.room.playing) return;
    music.playItem(track.id, playlistId: _effectivePlaylistId(track));
  }

  MusicTrack? _trackById(String? id) {
    if (id == null) return null;
    for (final track in _tracks) {
      if (track.id == id) return track;
    }
    return null;
  }

  MusicSharePayload? _currentSharePayload(
    MusicPlaybackController music,
  ) {
    final current = _trackById(music.room.itemId);
    if (current != null && current.playable) {
      return MusicSharePayload.fromTrack(current);
    }
    if (music.room.hasTrack) {
      return MusicSharePayload(
        itemId: music.room.itemId!,
        youtubeId: music.room.youtubeId!,
        title: music.room.title ?? 'Música',
        artist: music.room.artist ?? 'YouTube',
        thumbnailUrl: music.room.thumbnailUrl,
      );
    }
    return null;
  }

  Future<void> _shareCurrent(MusicPlaybackController music) async {
    final payload = _currentSharePayload(music);
    if (payload == null) return;
    await _openShareSheet(payload);
  }

  Future<void> _shareTrack(MusicTrack track) async {
    if (!track.playable) {
      widget.toast
          .error('Esta música ainda não tem um link válido do YouTube.');
      return;
    }
    await _openShareSheet(MusicSharePayload.fromTrack(track));
  }

  Future<void> _openShareSheet(MusicSharePayload payload) {
    return showAppSheet<void>(
      context: context,
      builder: (_) => _ShareMusicSheet(
        payload: payload,
        chat: widget.chat,
        auth: widget.auth,
        toast: widget.toast,
      ),
    );
  }

  void _playOrToggle(
    MusicPlaybackController music,
    MusicTrack track, {
    String? playlistId,
  }) {
    if (!track.playable) {
      widget.toast
          .error('Edite esta música e salve um link válido do YouTube.');
      return;
    }
    if (music.room.itemId == track.id && music.room.hasTrack) {
      if (music.isTunedOut) {
        unawaited(music.joinFamilyPlayback());
      } else {
        music.togglePlayback();
      }
      return;
    }
    music.playItem(
      track.id,
      playlistId: playlistId ?? _effectivePlaylistId(track),
    );
  }

  void _togglePlaylist(MusicPlaybackController music, MusicPlaylist playlist) {
    final tracks = _tracksForPlaylistId(playlist.id);
    final first = tracks.where((track) => track.playable).firstOrNull;
    if (first == null) {
      widget.toast.error('Adicione uma música à playlist para tocar.');
      return;
    }
    final sameRoom = _roomBelongsToPlaylist(music, playlist.id);
    if (sameRoom && music.isTunedOut) {
      unawaited(music.joinFamilyPlayback());
      return;
    }
    if (sameRoom) {
      music.togglePlayback();
      return;
    }
    music.playItem(first.id, playlistId: playlist.id);
  }

  void _upsertTrack(MusicTrack track) {
    if (!mounted) return;
    final tracks = [..._tracks];
    final index = tracks.indexWhere((item) => item.id == track.id);
    if (index >= 0) {
      tracks[index] = track;
    } else {
      tracks.add(track);
    }
    tracks.sort(MusicTrack.compareForPlaylist);
    setState(() => _tracks = tracks);
  }

  void _removeTrack(String id) {
    if (!mounted) return;
    setState(() {
      _tracks = _tracks.where((track) => track.id != id).toList();
    });
  }

  Future<void> _openTrackSheet({
    MusicTrack? track,
    String? playlistId,
  }) async {
    final targetPlaylistId = playlistId ?? _selectedPlaylistId;
    final saved = await showAppSheet<MusicTrack>(
      context: context,
      builder: (_) => _MusicFormSheet(
        initial: track,
        playlistId: targetPlaylistId,
        onSave: (data) async {
          final item = track == null
              ? await widget.repository.create('musicas', data)
              : await widget.repository.update('musicas', track.id, data);
          widget.toast.backendSuccess(widget.repository.takeMessage());
          return MusicTrack.fromJson(item.data);
        },
      ),
    );
    if (saved != null) _upsertTrack(saved);
  }

  Future<void> _openCreatePlaylist() async {
    final created = await showAppSheet<MusicPlaylist>(
      context: context,
      builder: (_) => _PlaylistFormSheet(
        title: 'Nova playlist',
        subtitle: 'Dê um nome para a nova playlist da família.',
        saveLabel: 'Criar playlist',
        onSave: (name) async {
          final item = await widget.repository.create(
            'playlists',
            {'name': name},
          );
          widget.toast.backendSuccess(widget.repository.takeMessage());
          return MusicPlaylist.fromJson(item.data);
        },
      ),
    );
    if (created == null || !mounted) return;
    setState(() {
      final exists = _playlists.any((item) => item.id == created.id);
      _playlists = exists
          ? [
              for (final item in _playlists)
                item.id == created.id ? created : item,
            ]
          : [..._playlists, created];
      _selectedPlaylistId = created.id;
    });
  }

  Future<void> _openRenamePlaylist(MusicPlaylist playlist) async {
    final updated = await showAppSheet<MusicPlaylist>(
      context: context,
      builder: (_) => _PlaylistFormSheet(
        title: 'Renomear playlist',
        subtitle: 'Atualize o nome da playlist.',
        saveLabel: 'Salvar',
        initialName: playlist.name,
        onSave: (name) async {
          final item = await widget.repository.update(
            'playlists',
            playlist.id,
            {'name': name},
          );
          widget.toast.backendSuccess(widget.repository.takeMessage());
          return MusicPlaylist.fromJson(item.data);
        },
      ),
    );
    if (updated == null || !mounted) return;
    setState(() {
      _playlists = [
        for (final item in _playlists) item.id == updated.id ? updated : item,
      ];
    });
  }

  Future<void> _deletePlaylist(MusicPlaylist playlist) async {
    final confirmed = await showAppSheet<bool>(
      context: context,
      builder: (sheetContext) => SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppSheetHeader(
              title: 'Remover playlist?',
              subtitle: 'As músicas dessa playlist também serão removidas.',
              icon: FamilyIcons.deleteOutline,
            ),
            const SizedBox(height: 16),
            Text(
              playlist.name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 18),
            AppSheetActions(
              onCancel: () => Navigator.pop(sheetContext, false),
              onSave: () => Navigator.pop(sheetContext, true),
              saveLabel: 'Remover',
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.repository.delete('playlists', playlist.id);
      widget.toast.backendSuccess(widget.repository.takeMessage());
      if (!mounted) return;
      final remaining =
          _playlists.where((item) => item.id != playlist.id).toList();
      setState(() {
        _playlists = remaining;
        _tracks = _tracks
            .where((track) => _effectivePlaylistId(track) != playlist.id)
            .toList();
        if (_selectedPlaylistId == playlist.id) {
          _selectedPlaylistId = null;
        }
      });
    } catch (error) {
      widget.toast.error(error.toString());
    }
  }

  Future<void> _deleteTrack(MusicTrack track) async {
    final confirmed = await showAppSheet<bool>(
      context: context,
      builder: (sheetContext) => SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppSheetHeader(
              title: 'Remover música?',
              subtitle: 'Ela sai da playlist da família.',
              icon: FamilyIcons.deleteOutline,
            ),
            const SizedBox(height: 16),
            Text(
              track.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 18),
            AppSheetActions(
              onCancel: () => Navigator.pop(sheetContext, false),
              onSave: () => Navigator.pop(sheetContext, true),
              saveLabel: 'Remover',
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.repository.delete('musicas', track.id);
      widget.toast.backendSuccess(widget.repository.takeMessage());
      _removeTrack(track.id);
    } catch (error) {
      widget.toast.error(error.toString());
    }
  }

  String _listenerName(MusicRoomState room, {bool tunedOut = false}) {
    final name = room.updatedByName?.trim() ?? '';
    if (tunedOut) {
      if (room.updatedBy != null && room.updatedBy == widget.auth.user?.id) {
        return 'Alguém';
      }
      return name.isNotEmpty ? name : 'Alguém';
    }
    if (room.updatedBy != null && room.updatedBy == widget.auth.user?.id) {
      return 'Você';
    }
    return name.isNotEmpty ? name : 'Alguém';
  }

  _HymnCollectionChoice? _collectionById(String? id) {
    if (id == null) return null;
    for (final collection in _hymnCollections) {
      if (collection.id == id) return collection;
    }
    return null;
  }

  void _clearLibrarySearch() {
    _librarySearch.clear();
    setState(() => _libraryQuery = '');
  }

  @override
  Widget build(BuildContext context) {
    final music = MusicScope.maybeOf(context);
    final hideChurch =
        AppBrandScope.maybeOf(context)?.user?.hideChurchContent ?? false;
    final activeHymnCollection = hideChurch ? null : _hymnCollection;
    final showingHymns = activeHymnCollection != null;
    final collection =
        showingHymns ? _collectionById(activeHymnCollection) : null;
    final openedPlaylist = showingHymns ? null : _selectedPlaylist;
    final openedTracks = openedPlaylist == null
        ? const <MusicTrack>[]
        : _tracksForPlaylistId(openedPlaylist.id);
    final headerTitle = showingHymns
        ? (collection?.label ?? 'Hinos')
        : (openedPlaylist?.name ?? 'Músicas');
    final headerSubtitle = showingHymns
        ? 'Hinos e músicas da Igreja para a família.'
        : openedPlaylist != null
            ? '${openedTracks.length} ${openedTracks.length == 1 ? 'música' : 'músicas'} • Ouçam juntos'
            : 'Playlists e hinos da família.';
    final headerAction = showingHymns
        ? null
        : openedPlaylist != null
            ? () => _openTrackSheet(playlistId: openedPlaylist.id)
            : () => _openCreatePlaylist();
    final headerActionLabel = showingHymns
        ? null
        : openedPlaylist != null
            ? 'Adicionar música'
            : 'Nova playlist';
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LoveBackground(
        child: AppFixedHeaderScrollView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 112),
          header: AppPageHeader(
            title: headerTitle,
            subtitle: headerSubtitle,
            icon: FamilyIcons.musicNoteOutlined,
            actionLabel: headerActionLabel,
            actionIcon: FamilyIcons.add,
            inlineAction: true,
            onAction: headerAction,
            onBack: showingHymns
                ? () => setState(() => _hymnCollection = null)
                : openedPlaylist != null
                    ? () => setState(() => _selectedPlaylistId = null)
                    : null,
          ),
          children: [
            if (showingHymns)
              HymnsTab(
                key: ValueKey('hymns-$activeHymnCollection'),
                collection: activeHymnCollection,
                repository: widget.repository,
                controller: _hymnAudio,
                toast: widget.toast,
              )
            else if (_loading && _tracks.isEmpty && _playlists.isEmpty)
              const _MusicLoadingSkeleton()
            else if (_error != null && _playlists.isEmpty && _tracks.isEmpty)
              _MusicErrorState(error: _error!, onRetry: _loadInitial)
            else if (music == null)
              const _MusicLoadingSkeleton()
            else if (openedPlaylist != null)
              _buildPlaylistDetail(context, music, openedPlaylist)
            else
              _buildPlaylistLibrary(context, music, hideChurch: hideChurch),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaylistLibrary(
    BuildContext context,
    MusicPlaybackController music, {
    required bool hideChurch,
  }) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final query = _libraryQuery.trim().toLowerCase();
    final playlists = _playlists.where((playlist) {
      if (query.isEmpty) return true;
      if (playlist.name.toLowerCase().contains(query)) return true;
      return _tracksForPlaylistId(playlist.id).any(
        (track) =>
            track.title.toLowerCase().contains(query) ||
            track.artist.toLowerCase().contains(query),
      );
    }).toList();
    final collections = hideChurch
        ? const <_HymnCollectionChoice>[]
        : _hymnCollections
            .where(
              (collection) =>
                  query.isEmpty ||
                  collection.label.toLowerCase().contains(query),
            )
            .toList();
    final hasResults = playlists.isNotEmpty || collections.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (music.hasTrack) ...[
          _buildNowPlayingCard(context, music),
          const SizedBox(height: 16),
        ],
        FamilyTextField(
          controller: _librarySearch,
          hint: 'Buscar playlists e coleções',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _libraryQuery.isEmpty
              ? null
              : IconButton(
                  onPressed: _clearLibrarySearch,
                  tooltip: 'Limpar busca',
                  icon: const Icon(Icons.close_rounded),
                ),
          onChanged: (value) => setState(() => _libraryQuery = value),
          textInputAction: TextInputAction.search,
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            AppGridToggle(
              twoColumns: _musicTwoColumns,
              onChanged: (value) => setState(() => _musicTwoColumns = value),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (!hasResults && query.isNotEmpty)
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
                const Text(
                  'Nenhuma playlist ou coleção encontrada.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                FamilyOutlinedButton(
                  onPressed: _clearLibrarySearch,
                  child: const Text('Limpar busca'),
                ),
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = !_musicTwoColumns
                  ? 1
                  : constraints.maxWidth >= 1100
                      ? 4
                      : constraints.maxWidth >= 720
                          ? 3
                          : 2;
              const spacing = 14.0;
              final itemWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: spacing,
                  mainAxisSpacing: spacing,
                  mainAxisExtent: itemWidth + 96,
                ),
                children: [
                  if (query.isEmpty)
                    _CreatePlaylistCard(onTap: _openCreatePlaylist),
                  for (final playlist in playlists)
                    Builder(
                      builder: (_) {
                        final isRoom =
                            _roomBelongsToPlaylist(music, playlist.id);
                        final tunedOut = isRoom && music.isTunedOut;
                        return _PlaylistCard(
                          playlist: playlist,
                          tracks: _tracksForPlaylistId(playlist.id),
                          isListening: isRoom,
                          playing: isRoom && music.room.playing,
                          tunedOut: tunedOut,
                          listenerName: _listenerName(
                            music.room,
                            tunedOut: tunedOut,
                          ),
                          onTap: () => setState(() {
                            _selectedPlaylistId = playlist.id;
                            _hymnCollection = null;
                          }),
                        );
                      },
                    ),
                  for (final collection in collections)
                    _HymnCollectionCard(
                      collection: collection,
                      onTap: () => setState(() {
                        _hymnCollection = collection.id;
                        _selectedPlaylistId = null;
                      }),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _buildNowPlayingCard(
    BuildContext context,
    MusicPlaybackController music,
  ) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final room = music.room;
    final tunedOut = music.isTunedOut;
    final current = _trackById(room.itemId);
    final thumbnail =
        (room.thumbnailUrl ?? current?.displayThumbnail ?? '').trim();
    final title = room.title ?? current?.title ?? 'Música';
    final artist = room.artist ?? current?.artist ?? 'YouTube';
    final listenerName = _listenerName(room, tunedOut: tunedOut);
    final roomPlaylistId = room.playlistId ??
        (current != null ? _effectivePlaylistId(current) : null);
    final canOpenPlaylist = roomPlaylistId != null &&
        _playlists.any((playlist) => playlist.id == roomPlaylistId);
    void openPlaylist() {
      if (!canOpenPlaylist) return;
      setState(() => _selectedPlaylistId = roomPlaylistId);
    }

    return FamilyCard(
      padding: const EdgeInsets.all(12),
      radius: 20,
      color: Color.lerp(palette.card, palette.primary, .04),
      borderColor: palette.primary.withValues(alpha: .24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InkWell(
                onTap: canOpenPlaylist ? openPlaylist : null,
                borderRadius: BorderRadius.circular(12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: thumbnail.isNotEmpty
                        ? Image.network(
                            thumbnail,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _fallbackArt(palette),
                          )
                        : _fallbackArt(palette),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: canOpenPlaylist ? openPlaylist : null,
                  borderRadius: BorderRadius.circular(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tunedOut
                            ? (room.playing
                                ? '$listenerName está ouvindo agora'
                                : '$listenerName pausou a música')
                            : '$artist • ${room.playing ? 'tocando agora' : 'pausada'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tunedOut ? palette.primary : palette.muted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (tunedOut)
                FilledButton.icon(
                  onPressed: () => unawaited(music.joinFamilyPlayback()),
                  icon: const Icon(Icons.headphones_rounded, size: 16),
                  label: const Text('Entrar'),
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, familyFieldHeight),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
                )
              else ...[
                IconButton(
                  onPressed: music.busy ? null : music.previous,
                  tooltip: 'Anterior',
                  icon: const Icon(Icons.skip_previous_rounded),
                ),
                SizedBox(
                  width: 40,
                  height: 40,
                  child: IconButton.filled(
                    onPressed: music.busy ? null : () => music.togglePlayback(),
                    tooltip: room.playing ? 'Pausar' : 'Tocar',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 40,
                      height: 40,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: palette.primary,
                      foregroundColor: Colors.white,
                    ),
                    icon: Icon(
                      room.playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      size: 24,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: music.busy ? null : music.next,
                  tooltip: 'Próxima',
                  icon: const Icon(Icons.skip_next_rounded),
                ),
              ],
            ],
          ),
          if (!tunedOut) ...[
            const SizedBox(height: 2),
            _PlayerProgress(
              position: music.position,
              duration: music.duration,
              enabled: room.hasTrack,
              onSeek: music.seekTo,
            ),
            if (music.showJoinPrompt) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: FamilyOutlinedButton.icon(
                  onPressed: () => unawaited(music.joinFamilyPlayback()),
                  icon: const Icon(Icons.headphones_rounded, size: 18),
                  label: const Text('Entrar na escuta'),
                ),
              ),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    room.updatedByName?.trim().isNotEmpty == true
                        ? 'Sincronizado por ${room.updatedByName!.trim()}'
                        : 'A playlist toca junta, em tempo real.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.muted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => _shareCurrent(music),
                  tooltip: 'Compartilhar no chat',
                  icon: const Icon(Icons.share_outlined, size: 19),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlaylistDetail(
    BuildContext context,
    MusicPlaybackController music,
    MusicPlaylist playlist,
  ) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    final tracks = _tracksForPlaylistId(playlist.id);
    final sameRoom = _roomBelongsToPlaylist(music, playlist.id);
    final tunedOut = sameRoom && music.isTunedOut;
    final playing = sameRoom && music.room.playing;
    final listenerName = _listenerName(music.room, tunedOut: tunedOut);
    final String buttonLabel;
    final IconData buttonIcon;
    final VoidCallback buttonAction;
    if (tunedOut) {
      buttonLabel = 'Entrar na escuta';
      buttonIcon = Icons.headphones_rounded;
      buttonAction = () => unawaited(music.joinFamilyPlayback());
    } else if (sameRoom) {
      buttonLabel = playing ? 'Pausar' : 'Continuar';
      buttonIcon = playing ? Icons.pause_rounded : Icons.play_arrow_rounded;
      buttonAction = music.togglePlayback;
    } else {
      buttonLabel = 'Tocar';
      buttonIcon = Icons.play_arrow_rounded;
      buttonAction = () => _togglePlaylist(music, playlist);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (music.hasTrack) ...[
          _buildNowPlayingCard(context, music),
          const SizedBox(height: 18),
        ],
        Center(
          child: SizedBox(
            width: 164,
            height: 164,
            child: _PlaylistCover(
              playlist: playlist,
              tracks: tracks,
              radius: 22,
              showLiveBadge: sameRoom && playing,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          playlist.name,
          textAlign: TextAlign.center,
          style: text.display.copyWith(
            color: palette.foreground,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${tracks.length} ${tracks.length == 1 ? 'música' : 'músicas'}',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: palette.muted,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (sameRoom) ...[
          const SizedBox(height: 8),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: palette.primary.withValues(alpha: playing ? .12 : .07),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: palette.primary.withValues(alpha: .22),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    playing
                        ? Icons.graphic_eq_rounded
                        : Icons.pause_circle_outline_rounded,
                    size: 14,
                    color: palette.primary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    playing
                        ? (tunedOut
                            ? '$listenerName está ouvindo agora'
                            : 'Você está ouvindo agora')
                        : 'Pausada',
                    style: TextStyle(
                      color: palette.primary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: buttonAction,
              style: FilledButton.styleFrom(
                backgroundColor: palette.primary,
                foregroundColor: Colors.white,
              ),
              icon: Icon(buttonIcon),
              label: Text(buttonLabel),
            ),
            if (!playlist.isDefault)
              IconButton.filledTonal(
                onPressed: () => _openRenamePlaylist(playlist),
                tooltip: 'Renomear playlist',
                icon: const Icon(Icons.edit_outlined),
              ),
            if (!playlist.isDefault)
              IconButton.filledTonal(
                onPressed: () => _deletePlaylist(playlist),
                tooltip: 'Remover playlist',
                icon: const Icon(Icons.delete_outline_rounded),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                'Músicas',
                style: TextStyle(
                  color: palette.foreground,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => _openTrackSheet(playlistId: playlist.id),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Adicionar'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (tracks.isEmpty)
          FamilyCard(
            child: _EmptyPlaylist(
              onAdd: () => _openTrackSheet(playlistId: playlist.id),
            ),
          )
        else
          for (var i = 0; i < tracks.length; i++)
            _TrackTile(
              index: i,
              track: tracks[i],
              active: tracks[i].id == music.room.itemId && music.room.hasTrack,
              playing: music.room.playing && !music.isTunedOut,
              onTap: () => _playOrToggle(
                music,
                tracks[i],
                playlistId: playlist.id,
              ),
              onShare: () => _shareTrack(tracks[i]),
              onEdit: () => _openTrackSheet(track: tracks[i]),
              onDelete: () => _deleteTrack(tracks[i]),
            ),
      ],
    );
  }

  Widget _fallbackArt(AppPalette palette) {
    return ColoredBox(
      color: palette.primary.withValues(alpha: .14),
      child: Icon(
        FamilyIcons.musicNoteOutlined,
        color: palette.primary,
        size: 22,
      ),
    );
  }
}

class _PlaylistCard extends StatelessWidget {
  const _PlaylistCard({
    required this.playlist,
    required this.tracks,
    required this.isListening,
    required this.playing,
    required this.tunedOut,
    required this.listenerName,
    required this.onTap,
  });

  final MusicPlaylist playlist;
  final List<MusicTrack> tracks;
  final bool isListening;
  final bool playing;
  final bool tunedOut;
  final String listenerName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final statusText = isListening
        ? (playing
            ? (tunedOut
                ? '$listenerName está ouvindo agora'
                : 'Você está ouvindo agora')
            : 'Pausada')
        : 'Ninguém ouvindo';
    final statusColor =
        isListening && playing ? palette.primary : palette.muted;
    final statusIcon = isListening
        ? (playing
            ? Icons.graphic_eq_rounded
            : Icons.pause_circle_outline_rounded)
        : Icons.radio_button_unchecked_rounded;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: _PlaylistCover(
              playlist: playlist,
              tracks: tracks,
              showLiveBadge: isListening && playing,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            playlist.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.foreground,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Icon(statusIcon, size: 13, color: statusColor),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 1),
          Text(
            '${tracks.length} ${tracks.length == 1 ? 'música' : 'músicas'}',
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

class _CreatePlaylistCard extends StatelessWidget {
  const _CreatePlaylistCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(
                color: palette.primary.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: palette.primary.withValues(alpha: .28),
                ),
              ),
              child: Icon(
                Icons.playlist_add_rounded,
                color: palette.primary,
                size: 52,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Nova playlist',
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
            'Crie uma playlist da família',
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

class _HymnCollectionCard extends StatelessWidget {
  const _HymnCollectionCard({required this.collection, required this.onTap});

  final _HymnCollectionChoice collection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1,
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
                  hymnCollectionCoverAsset(collection.id),
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            collection.label,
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

class _PlaylistCover extends StatelessWidget {
  const _PlaylistCover({
    required this.playlist,
    required this.tracks,
    this.radius = 18,
    this.showLiveBadge = false,
  });

  final MusicPlaylist playlist;
  final List<MusicTrack> tracks;
  final double radius;
  final bool showLiveBadge;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    String thumbnail = '';
    for (final track in tracks) {
      final candidate = track.displayThumbnail.trim();
      if (candidate.isNotEmpty) {
        thumbnail = candidate;
        break;
      }
    }
    final fallback = DecoratedBox(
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
      child: Center(
        child: Icon(
          playlist.isDefault
              ? Icons.music_note_rounded
              : Icons.queue_music_rounded,
          color: Colors.white,
          size: 44,
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (thumbnail.isNotEmpty)
            Image.network(
              thumbnail,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback,
            )
          else
            fallback,
          if (showLiveBadge)
            Positioned(
              left: 10,
              top: 10,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.graphic_eq_rounded,
                        color: Colors.white,
                        size: 13,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'AO VIVO',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: .2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PlayerProgress extends StatefulWidget {
  const _PlayerProgress({
    required this.position,
    required this.duration,
    required this.enabled,
    required this.onSeek,
  });

  final ValueListenable<Duration> position;
  final ValueListenable<Duration> duration;
  final bool enabled;
  final ValueChanged<double> onSeek;

  @override
  State<_PlayerProgress> createState() => _PlayerProgressState();
}

class _PlayerProgressState extends State<_PlayerProgress> {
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
                    disabledActiveTrackColor:
                        palette.primary.withValues(alpha: .35),
                    disabledInactiveTrackColor:
                        palette.primary.withValues(alpha: .14),
                    disabledThumbColor: palette.primary.withValues(alpha: .5),
                  ),
                  child: Slider(
                    value: safeValue,
                    max: maxSeconds,
                    onChanged: widget.enabled
                        ? (value) => setState(() => _dragSeconds = value)
                        : null,
                    onChangeEnd: widget.enabled
                        ? (value) {
                            setState(() => _dragSeconds = null);
                            widget.onSeek(value);
                          }
                        : null,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatClock(current),
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        durationSeconds > 0
                            ? _formatClock(durationSeconds)
                            : '--:--',
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 11.5,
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

class _EmptyPlaylist extends StatelessWidget {
  const _EmptyPlaylist({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Column(
        children: [
          Icon(
            Icons.queue_music_rounded,
            size: 48,
            color: palette.primary.withValues(alpha: .75),
          ),
          const SizedBox(height: 10),
          const Text(
            'Esta playlist ainda está vazia.',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text(
            'Cole um link do YouTube para guardar a música e ouvir juntos.',
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          FamilyButton(
            onPressed: onAdd,
            label: 'Adicionar música',
            icon: FamilyIcons.add,
          ),
        ],
      ),
    );
  }
}

class _TrackTile extends StatelessWidget {
  const _TrackTile({
    required this.index,
    required this.track,
    required this.active,
    required this.playing,
    required this.onTap,
    required this.onShare,
    required this.onEdit,
    required this.onDelete,
  });

  final int index;
  final MusicTrack track;
  final bool active;
  final bool playing;
  final VoidCallback onTap;
  final VoidCallback onShare;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final thumbnail = track.displayThumbnail;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: active
            ? palette.primary.withValues(alpha: .10)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 2, 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: active
                    ? palette.primary.withValues(alpha: .35)
                    : palette.border.withValues(alpha: .55),
              ),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 54,
                    height: 54,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (thumbnail.isNotEmpty)
                          Image.network(
                            thumbnail,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _fallbackThumb(
                              palette,
                            ),
                          )
                        else
                          _fallbackThumb(palette),
                        if (active)
                          ColoredBox(
                            color: Colors.black.withValues(alpha: .38),
                            child: Icon(
                              playing
                                  ? Icons.graphic_eq_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${index + 1}. ${track.title}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (!track.playable) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Link antigo — edite para usar o YouTube',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Opções da música',
                  icon: const Icon(Icons.more_vert_rounded),
                  onSelected: (value) {
                    switch (value) {
                      case 'share':
                        onShare();
                      case 'edit':
                        onEdit();
                      case 'delete':
                        onDelete();
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      height: familyFieldHeight,
                      value: 'share',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.share_outlined),
                        title: Text('Compartilhar no chat'),
                      ),
                    ),
                    PopupMenuItem(
                      height: familyFieldHeight,
                      value: 'edit',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Editar música'),
                      ),
                    ),
                    PopupMenuItem(
                      height: familyFieldHeight,
                      value: 'delete',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.delete_outline_rounded),
                        title: Text('Remover'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _fallbackThumb(AppPalette palette) {
    return ColoredBox(
      color: palette.primary.withValues(alpha: .12),
      child: Icon(FamilyIcons.musicNoteOutlined, color: palette.primary),
    );
  }
}

class _PlaylistFormSheet extends StatefulWidget {
  const _PlaylistFormSheet({
    required this.title,
    required this.subtitle,
    required this.saveLabel,
    required this.onSave,
    this.initialName,
  });

  final String title;
  final String subtitle;
  final String saveLabel;
  final String? initialName;
  final Future<MusicPlaylist> Function(String name) onSave;

  @override
  State<_PlaylistFormSheet> createState() => _PlaylistFormSheetState();
}

class _PlaylistFormSheetState extends State<_PlaylistFormSheet> {
  late final TextEditingController name;
  bool saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    name = TextEditingController(text: widget.initialName ?? '');
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = name.text.trim();
    if (value.isEmpty) {
      setState(() => error = 'Informe um nome para a playlist.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final playlist = await widget.onSave(value);
      if (!mounted) return;
      Navigator.of(context).pop(playlist);
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        saving = false;
        error = exception
            .toString()
            .replaceFirst('Exception: ', '')
            .replaceFirst('Bad state: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSheetHeader(
            title: widget.title,
            subtitle: widget.subtitle,
            icon: FamilyIcons.playlistAddOutlined,
          ),
          const SizedBox(height: 16),
          FamilyTextField(
            controller: name,
            autofocus: true,
            maxLength: 60,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (error != null) setState(() => error = null);
            },
            onSubmitted: (_) => _save(),
            decoration: const InputDecoration(
              labelText: 'Nome da playlist',
              hintText: 'Ex.: Músicas do nosso casamento',
              counterText: '',
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 18),
          AppSheetActions(
            onCancel: saving ? null : () => Navigator.of(context).pop(),
            onSave: saving ? null : _save,
            saveLabel: widget.saveLabel,
            loading: saving,
          ),
        ],
      ),
    );
  }
}

class _MusicFormSheet extends StatefulWidget {
  const _MusicFormSheet({
    this.initial,
    this.playlistId,
    required this.onSave,
  });

  final MusicTrack? initial;
  final String? playlistId;
  final Future<MusicTrack> Function(Map<String, dynamic> data) onSave;

  @override
  State<_MusicFormSheet> createState() => _MusicFormSheetState();
}

class _MusicFormSheetState extends State<_MusicFormSheet> {
  late final TextEditingController link;
  late final TextEditingController title;
  late final TextEditingController artist;
  bool saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    link = TextEditingController(
      text: initial == null
          ? ''
          : (initial.youtubeUrl.isNotEmpty
              ? initial.youtubeUrl
              : 'https://www.youtube.com/watch?v=${initial.youtubeId ?? ''}'),
    );
    title = TextEditingController(text: initial?.title ?? '');
    artist = TextEditingController(text: initial?.artist ?? '');
  }

  @override
  void dispose() {
    link.dispose();
    title.dispose();
    artist.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final url = link.text.trim();
    if (parseYoutubeVideoId(url) == null) {
      setState(() => error = 'Cole um link válido do YouTube.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final data = <String, dynamic>{'youtubeUrl': url};
      if (widget.initial != null) {
        if (title.text.trim().isNotEmpty) {
          data['titulo'] = title.text.trim();
        }
        if (artist.text.trim().isNotEmpty) {
          data['artista'] = artist.text.trim();
        }
      } else if (widget.playlistId != null) {
        data['playlistId'] = widget.playlistId;
      }
      final saved = await widget.onSave(data);
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        saving = false;
        error = exception
            .toString()
            .replaceFirst('Exception: ', '')
            .replaceFirst('Bad state: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final editing = widget.initial != null;
    return SizedBox(
      width: 540,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSheetHeader(
            title: editing ? 'Editar música' : 'Adicionar música',
            subtitle: editing
                ? 'Atualize o link ou os dados da música.'
                : 'Cole o link do YouTube. O título e o artista são buscados automaticamente.',
            icon: FamilyIcons.musicNoteOutlined,
          ),
          const SizedBox(height: 16),
          FamilyTextField(
            controller: link,
            autofocus: true,
            keyboardType: TextInputType.url,
            textInputAction:
                editing ? TextInputAction.next : TextInputAction.done,
            onChanged: (_) {
              if (error != null) setState(() => error = null);
            },
            onSubmitted: editing ? null : (_) => _save(),
            decoration: const InputDecoration(
              labelText: 'Link do YouTube',
              hintText: 'https://www.youtube.com/watch?v=...',
              prefixIcon: Icon(Icons.link_rounded),
            ),
          ),
          if (editing) ...[
            const SizedBox(height: 12),
            FamilyTextField(
              controller: title,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Título'),
            ),
            const SizedBox(height: 12),
            FamilyTextField(
              controller: artist,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              decoration: const InputDecoration(labelText: 'Artista'),
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (!editing) ...[
            const SizedBox(height: 10),
            Text(
              'Você pode colar links youtube.com, youtu.be, Shorts ou YouTube Music.',
              style: TextStyle(color: palette.muted, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 18),
          AppSheetActions(
            onCancel: saving ? null : () => Navigator.pop(context),
            onSave: saving ? null : _save,
            saveLabel: editing ? 'Salvar' : 'Adicionar',
            loading: saving,
          ),
        ],
      ),
    );
  }
}

class _ShareMusicSheet extends StatefulWidget {
  const _ShareMusicSheet({
    required this.payload,
    required this.chat,
    required this.auth,
    required this.toast,
  });

  final MusicSharePayload payload;
  final ChatController chat;
  final AuthController auth;
  final ToastController toast;

  @override
  State<_ShareMusicSheet> createState() => _ShareMusicSheetState();
}

class _ShareMusicSheetState extends State<_ShareMusicSheet> {
  bool loading = true;
  String? sendingId;
  String? error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      await widget.chat.bootstrap();
      await widget.chat.refreshConversations(silent: true);
      if (mounted) {
        setState(() {
          loading = false;
          error = null;
        });
      }
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = exception
            .toString()
            .replaceFirst('Exception: ', '')
            .replaceFirst('Bad state: ', '');
      });
    }
  }

  String get _senderName {
    final user = widget.auth.user;
    if (user == null) return '';
    final name = user.name?.trim();
    return name?.isNotEmpty == true ? name! : user.email;
  }

  Future<void> _send(ChatConversation conversation) async {
    if (sendingId != null) return;
    setState(() => sendingId = conversation.id);
    try {
      await widget.chat.shareMusic(
        conversationId: conversation.id,
        payload: widget.payload,
        senderName: _senderName,
      );
      widget.toast.success('Música compartilhada no chat.');
      if (mounted) Navigator.of(context).pop();
    } catch (exception) {
      if (!mounted) return;
      setState(() => sendingId = null);
      widget.toast.error(
        exception
            .toString()
            .replaceFirst('Exception: ', '')
            .replaceFirst('Bad state: ', ''),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final conversations = widget.chat.conversations;
    return SizedBox(
      width: 520,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppSheetHeader(
            title: 'Compartilhar no chat',
            subtitle: 'Escolha uma conversa para enviar esta música.',
            icon: Icons.share_outlined,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: .07),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: palette.primary.withValues(alpha: .18),
              ),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 52,
                    height: 52,
                    child: widget.payload.thumbnailUrl?.isNotEmpty == true
                        ? Image.network(
                            widget.payload.thumbnailUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                              FamilyIcons.musicNoteOutlined,
                              color: palette.primary,
                            ),
                          )
                        : Icon(
                            FamilyIcons.musicNoteOutlined,
                            color: palette.primary,
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.payload.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      Text(
                        widget.payload.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: palette.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (loading && conversations.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Column(
                children: [
                  SkeletonBox(height: 58, borderRadius: 14),
                  SizedBox(height: 8),
                  SkeletonBox(height: 58, borderRadius: 14),
                ],
              ),
            )
          else if (error != null && conversations.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Text(
                    error!,
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                  const SizedBox(height: 10),
                  FamilyOutlinedButton(
                    onPressed: () {
                      setState(() => loading = true);
                      unawaited(_load());
                    },
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            )
          else if (conversations.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Nenhuma conversa disponível ainda.',
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.muted),
              ),
            )
          else
            for (final conversation in conversations)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: palette.card,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: sendingId == null ? () => _send(conversation) : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: palette.border),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor:
                                palette.primary.withValues(alpha: .12),
                            foregroundColor: palette.primary,
                            child: Icon(
                              conversation.type == 'global'
                                  ? FamilyIcons.peopleAltOutlined
                                  : FamilyIcons.person,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  conversation.type == 'global'
                                      ? 'Chat da família'
                                      : conversation.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  conversation.type == 'global'
                                      ? 'Todos podem conversar'
                                      : 'Conversa privada',
                                  style: TextStyle(
                                    color: palette.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (sendingId == conversation.id)
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else
                            Icon(
                              Icons.send_rounded,
                              color: palette.primary,
                              size: 20,
                            ),
                        ],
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

class _MusicLoadingSkeleton extends StatelessWidget {
  const _MusicLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return const FamilyCard(
      maxWidth: 1200,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SkeletonBox(width: 220, height: 24),
          SizedBox(height: 14),
          SkeletonBox(height: 210, borderRadius: 16),
          SizedBox(height: 14),
          SkeletonBox(width: 180, height: 20),
          SizedBox(height: 10),
          SkeletonBox(height: 48, borderRadius: 12),
        ],
      ),
    );
  }
}

class _MusicErrorState extends StatelessWidget {
  const _MusicErrorState({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return FamilyCard(
      maxWidth: 1200,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(FamilyIcons.errorOutline, color: palette.primary, size: 40),
          const SizedBox(height: 12),
          const Text(
            'Não foi possível carregar a playlist.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Text(
            error.toString(),
            textAlign: TextAlign.center,
            style: TextStyle(color: palette.muted),
          ),
          const SizedBox(height: 14),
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

String _formatClock(double seconds) {
  final total = seconds.isFinite && seconds > 0 ? seconds.floor() : 0;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final secs = total % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = secs.toString().padLeft(2, '0');
  return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
}
