import 'dart:async';

import 'package:family_ui/family_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/chat/chat_controller.dart';
import '../../../core/church/hymn_audio_controller.dart';
import '../../../core/music/music_playback_controller.dart';
import '../../../core/music/music_room.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_fixed_header_scroll_view.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../core/widgets/app_segmented_toggle.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/love_background.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/family_repository.dart';
import '../../../data/models.dart';
import 'hymns_tab.dart';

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
  int _view = 0;
  List<MusicTrack> _tracks = const [];
  List<MusicPlaylist> _playlists = const [];
  String? _selectedPlaylistId;
  bool _loading = true;
  Object? _error;
  bool _needsResync = false;
  bool _didHandleInitialTrack = false;
  bool _requestedRoom = false;
  String? _lastRoomPlaylistId;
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
    final music = MusicScope.maybeOf(context);
    if (!identical(_music, music)) {
      _music = music;
      if (music != null && !_requestedRoom) {
        _requestedRoom = true;
        unawaited(music.refreshRoom());
      }
    }
    final roomPlaylistId = music?.room.playlistId;
    if (roomPlaylistId != null && roomPlaylistId != _lastRoomPlaylistId) {
      _lastRoomPlaylistId = roomPlaylistId;
      if (_playlists.any((item) => item.id == roomPlaylistId) &&
          _selectedPlaylistId != roomPlaylistId) {
        _selectedPlaylistId = roomPlaylistId;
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
      final roomPlaylistId = _music?.room.playlistId;
      final selected = playlists.any((item) => item.id == currentSelected)
          ? currentSelected
          : playlists.any((item) => item.id == roomPlaylistId)
              ? roomPlaylistId
              : playlists.isNotEmpty
                  ? playlists.first.id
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
          _selectedPlaylistId =
              playlists.isNotEmpty ? playlists.first.id : null;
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
          _selectedPlaylistId =
              playlists.isNotEmpty ? playlists.first.id : null;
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

  MusicPlaylist? get _selectedPlaylist {
    final id = _selectedPlaylistId;
    if (id == null) return null;
    for (final playlist in _playlists) {
      if (playlist.id == id) return playlist;
    }
    return null;
  }

  String? _effectivePlaylistId(MusicTrack track) {
    if (track.playlistId != null && track.playlistId!.isNotEmpty) {
      return track.playlistId;
    }
    return _playlists.isNotEmpty ? _playlists.first.id : null;
  }

  List<MusicTrack> get _selectedTracks {
    final selectedId = _selectedPlaylistId;
    if (selectedId == null) return const [];
    return _tracks
        .where((track) => _effectivePlaylistId(track) == selectedId)
        .toList();
  }

  List<MusicTrack> _tracksForPlaylistId(String? playlistId) {
    if (playlistId == null) return const [];
    return _tracks
        .where((track) => _effectivePlaylistId(track) == playlistId)
        .toList();
  }

  bool _roomBelongsToSelectedPlaylist(MusicPlaybackController music) {
    final selectedId = _selectedPlaylistId;
    if (selectedId == null || !music.room.hasTrack) return false;
    if (music.room.playlistId != null) {
      return music.room.playlistId == selectedId;
    }
    final current = _trackById(music.room.itemId);
    if (current != null) return _effectivePlaylistId(current) == selectedId;
    return false;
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

  bool get _hasPlayableTracks => _selectedTracks.any((track) => track.playable);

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

  void _playOrToggle(MusicPlaybackController music, MusicTrack track) {
    if (!track.playable) {
      widget.toast
          .error('Edite esta música e salve um link válido do YouTube.');
      return;
    }
    if (music.room.itemId == track.id && music.room.hasTrack) {
      music.togglePlayback();
      return;
    }
    music.playItem(track.id, playlistId: _effectivePlaylistId(track));
  }

  void _togglePlayback(MusicPlaybackController music) {
    if (_roomBelongsToSelectedPlaylist(music)) {
      music.togglePlayback();
      return;
    }
    final first = _selectedTracks.where((track) => track.playable).firstOrNull;
    if (first == null) {
      widget.toast.error('Adicione uma música do YouTube à playlist.');
      return;
    }
    music.playItem(first.id, playlistId: _selectedPlaylistId);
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

  Future<void> _openTrackSheet({MusicTrack? track}) async {
    final saved = await showAppSheet<MusicTrack>(
      context: context,
      builder: (_) => _MusicFormSheet(
        initial: track,
        playlistId: _selectedPlaylistId,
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

  Future<void> _selectPlaylist(String id) async {
    if (id == _selectedPlaylistId) return;
    setState(() => _selectedPlaylistId = id);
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
          _selectedPlaylistId =
              remaining.isNotEmpty ? remaining.first.id : null;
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

  @override
  Widget build(BuildContext context) {
    final music = MusicScope.maybeOf(context);
    final showingHymns = _view == 1;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LoveBackground(
        child: AppFixedHeaderScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 112),
          header: AppPageHeader(
            title: showingHymns ? 'Hinos' : 'Nossa Playlist',
            subtitle: showingHymns
                ? 'Hinos e músicas da Igreja para a família.'
                : 'Ouçam juntos, de qualquer lugar.',
            icon: FamilyIcons.musicNoteOutlined,
            actionLabel: showingHymns ? null : 'Adicionar música',
            actionIcon: FamilyIcons.add,
            inlineAction: true,
            onAction: showingHymns ? null : () => _openTrackSheet(),
          ),
          children: [
            AppSegmentedToggle<int>(
              selected: _view,
              onChanged: (value) {
                if (value == _view) return;
                setState(() => _view = value);
              },
              options: const [
                AppSegmentOption(
                  value: 0,
                  label: 'Nossa Playlist',
                  icon: Icons.queue_music_rounded,
                ),
                AppSegmentOption(
                  value: 1,
                  label: 'Hinos',
                  icon: Icons.menu_book_rounded,
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (showingHymns)
              HymnsTab(
                repository: widget.repository,
                controller: _hymnAudio,
                toast: widget.toast,
              )
            else if (_loading && _tracks.isEmpty)
              const _MusicLoadingSkeleton()
            else if (_error != null && _tracks.isEmpty)
              _MusicErrorState(error: _error!, onRetry: _loadInitial)
            else if (music == null)
              const _MusicLoadingSkeleton()
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 940;
                  final player = _buildPlayerCard(context, music);
                  final playlist = _buildPlaylistCard(context, music);
                  if (!wide) {
                    return Column(
                      children: [
                        player,
                        const SizedBox(height: 16),
                        playlist,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: player),
                      const SizedBox(width: 20),
                      Expanded(flex: 5, child: playlist),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlayerCard(
    BuildContext context,
    MusicPlaybackController music,
  ) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    final room = music.room;
    final hasTrack = room.hasTrack;
    final current = _trackById(room.itemId);
    final selectedPlaylist = _selectedPlaylist;
    final title = hasTrack
        ? (room.title ?? current?.title ?? 'Música')
        : (room.ended ? 'Playlist concluída' : 'Escolha uma música');
    final artist = hasTrack
        ? (room.artist ?? current?.artist ?? 'YouTube')
        : (room.ended
            ? 'Toque em play para ouvir a playlist de novo.'
            : (_selectedTracks.isEmpty
                ? 'Adicione uma música do YouTube para começar.'
                : 'Toque em play para iniciar ${selectedPlaylist?.name ?? 'a playlist'}.'));
    final thumbnail =
        hasTrack ? (room.thumbnailUrl ?? current?.displayThumbnail ?? '') : '';
    final canToggle =
        _roomBelongsToSelectedPlaylist(music) || _hasPlayableTracks;
    final playing = room.playing;
    return FamilyCard(
      padding: const EdgeInsets.all(18),
      color: Color.lerp(palette.card, palette.primary, .04),
      borderColor: palette.primary.withValues(alpha: .22),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: palette.primary.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Icons.headphones_rounded, color: palette.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ouvindo com a família',
                      style: text.display.copyWith(
                        color: palette.foreground,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      music.realtimeOffline
                          ? 'Sem conexão em tempo real. Tentando reconectar...'
                          : room.updatedByName?.trim().isNotEmpty == true
                              ? 'Sincronizado por ${room.updatedByName}'
                              : 'A playlist toca junta, em tempo real.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: music.realtimeOffline
                            ? Theme.of(context).colorScheme.error
                            : palette.muted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (music.realtimeOffline)
                IconButton(
                  onPressed: music.refreshRoom,
                  tooltip: 'Tentar conectar',
                  icon: const Icon(Icons.cloud_off_rounded),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: palette.primary.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: palette.primary.withValues(alpha: .20),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        playing
                            ? Icons.graphic_eq_rounded
                            : Icons.wifi_tethering_rounded,
                        size: 13,
                        color: palette.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        playing ? 'Ao vivo' : 'Sincronizado',
                        style: TextStyle(
                          color: palette.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 250),
              child: AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              palette.primaryDark.withValues(alpha: .92),
                              palette.primary.withValues(alpha: .86),
                            ],
                          ),
                        ),
                      ),
                      if (thumbnail.isNotEmpty)
                        Image.network(
                          thumbnail,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _coverFallback(
                            palette,
                            hasTrack,
                            room.ended,
                          ),
                        )
                      else
                        _coverFallback(palette, hasTrack, room.ended),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: .06),
                              Colors.black.withValues(alpha: .48),
                            ],
                          ),
                        ),
                      ),
                      if (!hasTrack)
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                room.ended
                                    ? Icons.celebration_rounded
                                    : Icons.music_note_rounded,
                                color: Colors.white,
                                size: 46,
                              ),
                              const SizedBox(height: 8),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: Text(
                                  room.ended
                                      ? 'Fim da playlist!'
                                      : (_hasPlayableTracks
                                          ? 'Pronto para ouvir com a família'
                                          : 'Sua playlist está esperando músicas'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (hasTrack)
                        Positioned(
                          right: 10,
                          top: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: .46),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  playing
                                      ? Icons.graphic_eq_rounded
                                      : Icons.music_note_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  playing ? 'Tocando' : 'Pausado',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (hasTrack && music.showJoinPrompt)
                        _JoinPrompt(onJoin: music.joinFamilyPlayback),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.display.copyWith(
                        color: palette.foreground,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      artist,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasTrack)
                IconButton(
                  onPressed: () => _shareCurrent(music),
                  tooltip: 'Compartilhar no chat',
                  style: IconButton.styleFrom(
                    backgroundColor: palette.primary.withValues(alpha: .10),
                    foregroundColor: palette.primary,
                  ),
                  icon: const Icon(Icons.share_outlined),
                ),
            ],
          ),
          const SizedBox(height: 4),
          _PlayerProgress(
            position: music.position,
            duration: music.duration,
            enabled: hasTrack,
            onSeek: music.seekTo,
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: hasTrack && !music.busy ? music.previous : null,
                tooltip: 'Anterior',
                iconSize: 30,
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 64,
                height: 64,
                child: Tooltip(
                  message: playing ? 'Pausar' : 'Tocar',
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      shape: const CircleBorder(),
                      padding: EdgeInsets.zero,
                      backgroundColor: palette.primary,
                      foregroundColor: Colors.white,
                      elevation: 2,
                    ),
                    onPressed: music.busy || !canToggle
                        ? null
                        : () => _togglePlayback(music),
                    child: music.busy
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 38,
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                onPressed: hasTrack && !music.busy ? music.next : null,
                tooltip: 'Próxima',
                iconSize: 30,
                icon: const Icon(Icons.skip_next_rounded),
              ),
            ],
          ),
          if (hasTrack && current != null)
            Builder(
              builder: (context) {
                final playlistTracks = _tracksForPlaylistId(
                  room.playlistId ?? _effectivePlaylistId(current),
                );
                final index = playlistTracks
                    .indexWhere((track) => track.id == current.id);
                if (index < 0 || playlistTracks.isEmpty) {
                  return const SizedBox.shrink();
                }
                return Align(
                  alignment: Alignment.center,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Música ${index + 1} de ${playlistTracks.length}',
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _coverFallback(AppPalette palette, bool hasTrack, bool ended) {
    return Center(
      child: Icon(
        ended
            ? Icons.celebration_rounded
            : (hasTrack ? Icons.music_note_rounded : Icons.queue_music_rounded),
        color: Colors.white.withValues(alpha: .88),
        size: 64,
      ),
    );
  }

  Widget _buildPlaylistCard(
    BuildContext context,
    MusicPlaybackController music,
  ) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    final selectedPlaylist = _selectedPlaylist;
    final selectedTracks = _selectedTracks;
    final playableCount =
        selectedTracks.where((track) => track.playable).length;
    final totalPlayable = _tracks.where((track) => track.playable).length;
    return FamilyCard(
      padding: const EdgeInsets.all(16),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Playlists da família',
                      style: text.display.copyWith(
                        color: palette.foreground,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _playlists.isEmpty
                          ? 'Crie uma playlist para começar.'
                          : '${_playlists.length} ${_playlists.length == 1 ? 'playlist' : 'playlists'} · $totalPlayable ${totalPlayable == 1 ? 'música' : 'músicas'}',
                      style: TextStyle(
                        color: palette.muted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                onPressed: () => _openTrackSheet(),
                tooltip: 'Adicionar música do YouTube',
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final playlist in _playlists)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FamilyChip(
                      label: playlist.name,
                      icon: playlist.isDefault
                          ? FamilyIcons.musicNoteOutlined
                          : FamilyIcons.playlistAddOutlined,
                      selected: playlist.id == _selectedPlaylistId,
                      onTap: () => _selectPlaylist(playlist.id),
                    ),
                  ),
                FamilyChip(
                  label: 'Nova playlist',
                  icon: FamilyIcons.add,
                  onTap: _openCreatePlaylist,
                ),
              ],
            ),
          ),
          if (selectedPlaylist != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selectedPlaylist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.foreground,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        selectedTracks.isEmpty
                            ? 'Nenhuma música adicionada.'
                            : '$playableCount ${playableCount == 1 ? 'música' : 'músicas'} nesta playlist',
                        style: TextStyle(
                          color: palette.muted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Opções da playlist',
                  icon: const Icon(Icons.more_vert_rounded),
                  onSelected: (value) {
                    switch (value) {
                      case 'rename':
                        _openRenamePlaylist(selectedPlaylist);
                      case 'delete':
                        _deletePlaylist(selectedPlaylist);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'rename',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(FamilyIcons.editOutlined),
                        title: Text('Renomear playlist'),
                      ),
                    ),
                    if (!selectedPlaylist.isDefault)
                      const PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(FamilyIcons.deleteOutline),
                          title: Text('Remover playlist'),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          if (selectedTracks.isEmpty)
            _EmptyPlaylist(onAdd: () => _openTrackSheet())
          else
            for (var i = 0; i < selectedTracks.length; i++)
              _TrackTile(
                index: i,
                track: selectedTracks[i],
                active: selectedTracks[i].id == music.room.itemId,
                playing: music.room.playing,
                onTap: () => _playOrToggle(music, selectedTracks[i]),
                onShare: () => _shareTrack(selectedTracks[i]),
                onEdit: () => _openTrackSheet(track: selectedTracks[i]),
                onDelete: () => _deleteTrack(selectedTracks[i]),
              ),
        ],
      ),
    );
  }
}

class _JoinPrompt extends StatelessWidget {
  const _JoinPrompt({required this.onJoin});

  final Future<void> Function() onJoin;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black.withValues(alpha: .62),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'A família está ouvindo agora',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () => unawaited(onJoin()),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xff7c3939),
            ),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Entrar na escuta'),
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
                      value: 'share',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.share_outlined),
                        title: Text('Compartilhar no chat'),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'edit',
                      child: ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Editar música'),
                      ),
                    ),
                    PopupMenuItem(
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
