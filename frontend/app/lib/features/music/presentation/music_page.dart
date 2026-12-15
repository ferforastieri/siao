import 'dart:async';
import 'dart:math' as math;

import 'package:family_ui/family_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/chat/chat_controller.dart';
import '../../../core/music/music_room.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/toast/toast_controller.dart';
import '../../../core/widgets/app_fixed_header_scroll_view.dart';
import '../../../core/widgets/app_page_header.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/love_background.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/family_repository.dart';
import '../../../data/models.dart';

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
  late final YoutubePlayerController _player;
  StreamSubscription<YoutubePlayerValue>? _playerSub;
  StreamSubscription<YoutubeVideoState>? _videoSub;
  final _position = ValueNotifier<Duration>(Duration.zero);
  final _duration = ValueNotifier<Duration>(Duration.zero);
  final _playerState = ValueNotifier<PlayerState>(PlayerState.unknown);

  List<MusicTrack> _tracks = const [];
  MusicRoomState _room = const MusicRoomState();
  DateTime _roomAnchor = DateTime.now();
  bool _loading = true;
  Object? _error;
  bool _realtimeOffline = false;
  bool _needsResync = false;
  bool _busy = false;
  bool _didHandleInitialTrack = false;
  String? _initialTrackId;
  String? _loadedItemId;
  String? _loadedYoutubeId;
  String? _endedGuardItemId;
  String? _errorVideoId;
  bool _showJoinPrompt = false;
  Timer? _driftTimer;
  Timer? _joinPromptTimer;
  int _syncToken = 0;
  int _loadRequest = 0;
  bool _requestingDuration = false;

  @override
  void initState() {
    super.initState();
    _player = YoutubePlayerController(
      params: const YoutubePlayerParams(
        showControls: false,
        showFullscreenButton: false,
        enableKeyboard: false,
        enableCaption: false,
        interfaceLanguage: 'pt',
        strictRelatedVideos: true,
        playsInline: true,
        privacyEnhancedMode: true,
        videoStateUpdateInterval: 500,
      ),
    );
    _playerSub = _player.stream.listen(_onPlayerValue);
    _videoSub = _player.videoStateStream.listen(_onVideoState);
    final socket = widget.repository.socket;
    socket.on('music.room.updated', _handleRoomEvent);
    socket.on('musicas.changed', _handlePlaylistEvent);
    socket.on('connect', _handleSocketConnect);
    socket.on('disconnect', _handleSocketDisconnect);
    _driftTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _correctDrift(),
    );
    _initialTrackId = widget.initialTrackId?.trim();
    unawaited(_loadAll());
  }

  @override
  void dispose() {
    final socket = widget.repository.socket;
    socket.off('music.room.updated', _handleRoomEvent);
    socket.off('musicas.changed', _handlePlaylistEvent);
    socket.off('connect', _handleSocketConnect);
    socket.off('disconnect', _handleSocketDisconnect);
    _driftTimer?.cancel();
    _joinPromptTimer?.cancel();
    _playerSub?.cancel();
    _videoSub?.cancel();
    unawaited(_player.close());
    _position.dispose();
    _duration.dispose();
    _playerState.dispose();
    super.dispose();
  }

  MusicTrack? _trackById(String? id) {
    if (id == null) return null;
    for (final track in _tracks) {
      if (track.id == id) return track;
    }
    return null;
  }

  bool get _hasPlayableTracks => _tracks.any((track) => track.playable);

  Future<List<MusicTrack>> _fetchTracks() async {
    final result = await widget.repository.listPage('musicas', 1, 100);
    final tracks = result.items
        .map((item) => MusicTrack.fromJson(item.data))
        .toList()
      ..sort(MusicTrack.compareForPlaylist);
    return tracks;
  }

  Future<void> _loadAll({bool silent = false}) async {
    final request = ++_loadRequest;
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final tracks = await _fetchTracks();
      if (!mounted || request != _loadRequest) return;
      setState(() {
        _tracks = tracks;
        _loading = false;
        _error = null;
      });
      await _fetchRoom();
      if (!mounted || request != _loadRequest) return;
      await _maybePlayInitialTrack();
    } catch (error) {
      if (!mounted || request != _loadRequest) return;
      if (!silent) {
        setState(() {
          _loading = false;
          _error = error;
        });
      }
    }
  }

  Future<void> _fetchRoom() async {
    try {
      final raw = await widget.repository.socket.emitAck<Map<String, dynamic>>(
        'music.room.get',
      );
      if (!mounted) return;
      _realtimeOffline = false;
      _applyRoom(MusicRoomState.fromJson(raw));
    } catch (_) {
      if (!mounted) return;
      setState(() => _realtimeOffline = true);
    }
  }

  Future<void> _maybePlayInitialTrack() async {
    if (_didHandleInitialTrack) return;
    final id = _initialTrackId;
    if (id == null || id.isEmpty) return;
    _didHandleInitialTrack = true;
    final track = _trackById(id);
    if (track == null || !track.playable) return;
    if (_room.itemId == track.id && _room.playing) return;
    await _sendRoomAction('playItem', extra: {'itemId': track.id});
  }

  void _handleSocketDisconnect(dynamic _) {
    _needsResync = true;
  }

  void _handleSocketConnect(dynamic _) {
    if (!_needsResync) return;
    _needsResync = false;
    unawaited(_resyncAll());
  }

  Future<void> _resyncAll() async {
    try {
      final tracks = await _fetchTracks();
      if (!mounted) return;
      setState(() => _tracks = tracks);
      await _fetchRoom();
    } catch (_) {
      // mantém o estado atual; o próximo evento ou reconexão tenta de novo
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

  void _handleRoomEvent(dynamic data) {
    if (!mounted || data is! Map) return;
    _applyRoom(MusicRoomState.fromJson(Map<String, dynamic>.from(data)));
  }

  bool _sameRoom(MusicRoomState a, MusicRoomState b) {
    return a.itemId == b.itemId &&
        a.youtubeId == b.youtubeId &&
        a.title == b.title &&
        a.artist == b.artist &&
        a.thumbnailUrl == b.thumbnailUrl &&
        a.playing == b.playing &&
        a.positionSeconds == b.positionSeconds &&
        a.updatedAt == b.updatedAt &&
        a.updatedBy == b.updatedBy &&
        a.updatedByName == b.updatedByName &&
        a.ended == b.ended;
  }

  void _applyRoom(MusicRoomState room) {
    if (_sameRoom(_room, room)) return;
    final previous = _room;
    _room = room;
    final anchor = DateTime.now();
    _roomAnchor = anchor;
    if (room.hasTrack) {
      final expected = room.positionAt(anchor);
      final sameTrack =
          _loadedItemId == room.itemId && _loadedYoutubeId == room.youtubeId;
      final samePlayback = previous.itemId == room.itemId &&
          previous.youtubeId == room.youtubeId &&
          previous.playing == room.playing &&
          previous.updatedAt == room.updatedAt &&
          (previous.positionSeconds - room.positionSeconds).abs() < 0.01;
      if (!sameTrack) {
        _loadedItemId = room.itemId;
        _loadedYoutubeId = room.youtubeId;
        _endedGuardItemId = null;
        _errorVideoId = null;
        _showJoinPrompt = false;
        _position.value = Duration(milliseconds: (expected * 1000).round());
        _duration.value = Duration.zero;
        setState(() {});
        unawaited(_loadAndSync(room, expected));
      } else {
        setState(() {});
        if (!samePlayback) {
          unawaited(_syncExistingTrack(room, expected));
        } else {
          _scheduleJoinPromptCheck();
        }
      }
    } else {
      final hadTrack = _loadedItemId != null;
      _loadedItemId = null;
      _loadedYoutubeId = null;
      _endedGuardItemId = null;
      _errorVideoId = null;
      _showJoinPrompt = false;
      _joinPromptTimer?.cancel();
      _position.value = Duration.zero;
      _duration.value = Duration.zero;
      setState(() {});
      if (hadTrack) {
        unawaited(_player.stopVideo().catchError((_) {}));
      }
    }
  }

  Future<void> _loadAndSync(MusicRoomState room, double expected) async {
    final token = ++_syncToken;
    final youtubeId = room.youtubeId;
    if (youtubeId == null || youtubeId.isEmpty) return;
    try {
      if (room.playing) {
        await _player.loadVideoById(
          videoId: youtubeId,
          startSeconds: expected,
        );
        if (token != _syncToken) return;
        await _player.seekTo(seconds: expected, allowSeekAhead: true);
        await _player.playVideo();
      } else {
        await _player.cueVideoById(
          videoId: youtubeId,
          startSeconds: expected,
        );
        if (token != _syncToken) return;
        await _player.seekTo(seconds: expected, allowSeekAhead: true);
        await _player.pauseVideo();
      }
      if (token != _syncToken) return;
      _position.value = Duration(milliseconds: (expected * 1000).round());
    } catch (_) {
      // O player pode ainda estar inicializando.
    } finally {
      if (token == _syncToken) _scheduleJoinPromptCheck();
    }
  }

  Future<void> _syncExistingTrack(
    MusicRoomState room,
    double expected,
  ) async {
    try {
      final state = _playerState.value;
      final current = _position.value.inMilliseconds / 1000;
      if (room.playing) {
        if (state != PlayerState.playing && state != PlayerState.buffering) {
          await _player.seekTo(seconds: expected, allowSeekAhead: true);
          await _player.playVideo();
        } else if ((current - expected).abs() > 1.5) {
          await _player.seekTo(seconds: expected, allowSeekAhead: true);
        }
      } else {
        if (state == PlayerState.playing || state == PlayerState.buffering) {
          await _player.pauseVideo();
        }
        if ((current - expected).abs() > 1.0) {
          await _player.seekTo(seconds: expected, allowSeekAhead: true);
          await _player.pauseVideo();
        }
      }
      _position.value = Duration(milliseconds: (expected * 1000).round());
    } catch (_) {
      //
    }
    _scheduleJoinPromptCheck();
  }

  void _scheduleJoinPromptCheck() {
    _joinPromptTimer?.cancel();
    if (!_room.playing || !_room.hasTrack) {
      if (_showJoinPrompt && mounted) {
        setState(() => _showJoinPrompt = false);
      }
      return;
    }
    _joinPromptTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      final state = _playerState.value;
      final blocked =
          state != PlayerState.playing && state != PlayerState.buffering;
      if (blocked != _showJoinPrompt) {
        setState(() => _showJoinPrompt = blocked);
      }
    });
  }

  void _onPlayerValue(YoutubePlayerValue value) {
    _playerState.value = value.playerState;
    final duration = value.metaData.duration;
    if (duration > Duration.zero && duration != _duration.value) {
      _duration.value = duration;
    }
    if (value.hasError) {
      final key = _room.youtubeId ?? '';
      if (key.isNotEmpty && _errorVideoId != key) {
        _errorVideoId = key;
        if (mounted) {
          widget.toast.error('Não foi possível tocar este vídeo.');
        }
      }
    }
    if (value.playerState == PlayerState.playing) {
      _errorVideoId = null;
      if (_duration.value == Duration.zero) {
        unawaited(_refreshDuration());
      }
      if (_showJoinPrompt && mounted) {
        setState(() => _showJoinPrompt = false);
      }
    }
    if (value.playerState == PlayerState.ended) {
      _handleTrackEnded();
    }
  }

  void _onVideoState(YoutubeVideoState state) {
    _position.value = state.position;
  }

  Future<void> _refreshDuration() async {
    if (_requestingDuration) return;
    _requestingDuration = true;
    try {
      final seconds = await _player.duration;
      if (seconds > 0 && mounted) {
        _duration.value = Duration(milliseconds: (seconds * 1000).round());
      }
    } catch (_) {
      //
    } finally {
      _requestingDuration = false;
    }
  }

  void _handleTrackEnded() {
    final room = _room;
    if (!room.playing || room.itemId == null) return;
    if (_endedGuardItemId == room.itemId) return;
    _endedGuardItemId = room.itemId;
    if (_busy) {
      Timer(const Duration(milliseconds: 700), () {
        if (!mounted) return;
        final current = _room;
        if (current.itemId == room.itemId && current.playing) {
          _endedGuardItemId = null;
          _handleTrackEnded();
        }
      });
      return;
    }
    unawaited(
      _sendRoomAction('autoNext', extra: {'fromItemId': room.itemId}),
    );
  }

  void _correctDrift() {
    if (!_room.playing || !_room.hasTrack) return;
    if (_loadedItemId != _room.itemId) return;
    if (_playerState.value != PlayerState.playing) return;
    if (_duration.value == Duration.zero) unawaited(_refreshDuration());
    final expected = _room.positionAt(_roomAnchor);
    final current = _position.value.inMilliseconds / 1000;
    if ((current - expected).abs() > 2.5) {
      unawaited(
        _player
            .seekTo(seconds: expected, allowSeekAhead: true)
            .catchError((_) {}),
      );
    }
  }

  Future<MusicRoomState?> _sendRoomAction(
    String action, {
    Map<String, dynamic> extra = const {},
  }) async {
    if (_busy) return null;
    setState(() => _busy = true);
    try {
      final raw = await widget.repository.socket
          .emitAck<Map<String, dynamic>>('music.room.action', {
        'action': action,
        ...extra,
      });
      if (!mounted) return null;
      _realtimeOffline = false;
      final room = MusicRoomState.fromJson(raw);
      _applyRoom(room);
      return room;
    } catch (error) {
      _endedGuardItemId = null;
      if (mounted) {
        final message = error
            .toString()
            .replaceFirst('Exception: ', '')
            .replaceFirst('Bad state: ', '');
        widget.toast.error(message);
      }
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _togglePlayback() {
    if (_busy) return;
    final room = _room;
    if (room.hasTrack) {
      final position = _position.value.inMilliseconds / 1000;
      if (room.playing) {
        unawaited(
          _sendRoomAction('pause', extra: {'positionSeconds': position}),
        );
      } else {
        unawaited(
          _sendRoomAction('resume', extra: {'positionSeconds': position}),
        );
      }
      return;
    }
    final first = _tracks.where((track) => track.playable).firstOrNull;
    if (first == null) {
      widget.toast.error('Adicione uma música do YouTube à playlist.');
      return;
    }
    unawaited(_sendRoomAction('playItem', extra: {'itemId': first.id}));
  }

  void _playOrToggle(MusicTrack track) {
    if (!track.playable) {
      widget.toast
          .error('Edite esta música e salve um link válido do YouTube.');
      return;
    }
    if (_room.itemId == track.id && _room.hasTrack) {
      _togglePlayback();
      return;
    }
    unawaited(_sendRoomAction('playItem', extra: {'itemId': track.id}));
  }

  void _previous() {
    if (_busy || !_room.hasTrack) return;
    final position = _position.value.inMilliseconds / 1000;
    unawaited(
      _sendRoomAction('prev', extra: {'positionSeconds': position}),
    );
  }

  void _next() {
    if (_busy || !_room.hasTrack) return;
    unawaited(_sendRoomAction('next'));
  }

  void _seekTo(double seconds) {
    if (!_room.hasTrack) return;
    _position.value = Duration(milliseconds: (seconds * 1000).round());
    unawaited(
      _player.seekTo(seconds: seconds, allowSeekAhead: true).catchError((_) {}),
    );
    unawaited(
      _sendRoomAction('seek', extra: {'positionSeconds': seconds}),
    );
  }

  Future<void> _joinFamilyPlayback() async {
    final room = _room;
    if (!room.hasTrack) return;
    final expected = room.positionAt(_roomAnchor);
    try {
      await _player.seekTo(seconds: expected, allowSeekAhead: true);
      if (room.playing) {
        await _player.playVideo();
      } else {
        await _player.pauseVideo();
      }
      if (mounted) setState(() => _showJoinPrompt = false);
    } catch (_) {
      //
    }
  }

  MusicSharePayload? _currentSharePayload() {
    final current = _trackById(_room.itemId);
    if (current != null && current.playable) {
      return MusicSharePayload.fromTrack(current);
    }
    if (_room.hasTrack) {
      return MusicSharePayload(
        itemId: _room.itemId!,
        youtubeId: _room.youtubeId!,
        title: _room.title ?? 'Música',
        artist: _room.artist ?? 'YouTube',
        thumbnailUrl: _room.thumbnailUrl,
      );
    }
    return null;
  }

  Future<void> _shareCurrent() async {
    final payload = _currentSharePayload();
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
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LoveBackground(
        child: AppFixedHeaderScrollView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 112),
          header: AppPageHeader(
            title: 'Nossa Playlist',
            subtitle: 'Ouçam juntos, de qualquer lugar.',
            icon: FamilyIcons.musicNoteOutlined,
            actionLabel: 'Adicionar música',
            actionIcon: FamilyIcons.add,
            onAction: () => _openTrackSheet(),
          ),
          children: [
            if (_loading && _tracks.isEmpty)
              const _MusicLoadingSkeleton()
            else if (_error != null && _tracks.isEmpty)
              _MusicErrorState(error: _error!, onRetry: _loadAll)
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 940;
                  final player = _buildPlayerCard(context);
                  final playlist = _buildPlaylistCard(context);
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

  Widget _buildPlayerCard(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    final room = _room;
    final hasTrack = room.hasTrack;
    final current = _trackById(room.itemId);
    final title = hasTrack
        ? (room.title ?? current?.title ?? 'Música')
        : (room.ended ? 'Playlist concluída' : 'Nenhuma música tocando');
    final artist = hasTrack
        ? (room.artist ?? current?.artist ?? 'YouTube')
        : (room.ended
            ? 'Toque em play para ouvir a playlist de novo.'
            : (_tracks.isEmpty
                ? 'Adicione uma música do YouTube para começar.'
                : 'Toque em play para iniciar a playlist da família.'));
    final canToggle = hasTrack || _hasPlayableTracks;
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
                child: Icon(
                  Icons.headphones_rounded,
                  color: palette.primary,
                ),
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
                      _realtimeOffline
                          ? 'Sem conexão em tempo real. Tentando reconectar...'
                          : room.updatedByName?.trim().isNotEmpty == true
                              ? 'Sincronizado por ${room.updatedByName}'
                              : 'A playlist toca junta, em tempo real.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _realtimeOffline
                            ? Theme.of(context).colorScheme.error
                            : palette.muted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (_realtimeOffline)
                IconButton(
                  onPressed: _fetchRoom,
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
                        Icons.wifi_tethering_rounded,
                        size: 13,
                        color: palette.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        room.playing ? 'Ao vivo' : 'Sincronizado',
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
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: Color(0xff211216)),
                  IgnorePointer(
                    child: YoutubePlayer(
                      controller: _player,
                      aspectRatio: 16 / 9,
                      backgroundColor: const Color(0xff211216),
                      enableFullScreenOnVerticalDrag: false,
                      autoFullScreen: false,
                    ),
                  ),
                  if (!hasTrack)
                    _PlayerPlaceholder(
                      ended: room.ended,
                      hasTracks: _hasPlayableTracks,
                    )
                  else if (_showJoinPrompt)
                    _JoinPrompt(onJoin: _joinFamilyPlayback),
                ],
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
                  onPressed: _shareCurrent,
                  tooltip: 'Compartilhar no chat',
                  style: IconButton.styleFrom(
                    backgroundColor: palette.primary.withValues(alpha: .10),
                    foregroundColor: palette.primary,
                  ),
                  icon: const Icon(Icons.share_outlined),
                ),
            ],
          ),
          const SizedBox(height: 6),
          _PlayerProgress(
            position: _position,
            duration: _duration,
            enabled: hasTrack,
            onSeek: _seekTo,
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: hasTrack && !_busy ? _previous : null,
                tooltip: 'Anterior',
                iconSize: 30,
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 62,
                height: 62,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    shape: const CircleBorder(),
                    padding: EdgeInsets.zero,
                    backgroundColor: palette.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _busy || !canToggle ? null : _togglePlayback,
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          room.playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 36,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                onPressed: hasTrack && !_busy ? _next : null,
                tooltip: 'Próxima',
                iconSize: 30,
                icon: const Icon(Icons.skip_next_rounded),
              ),
            ],
          ),
          if (hasTrack && current != null)
            Align(
              alignment: Alignment.center,
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'Música ${_tracks.indexOf(current) + 1} de ${_tracks.length}',
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPlaylistCard(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    final text = Theme.of(context).extension<AppTextThemes>()!;
    final playableCount = _tracks.where((track) => track.playable).length;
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
                      'Playlist da família',
                      style: text.display.copyWith(
                        color: palette.foreground,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _tracks.isEmpty
                          ? 'Nenhuma música adicionada.'
                          : '$playableCount ${playableCount == 1 ? 'música' : 'músicas'} para ouvir juntos',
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
          if (_tracks.isEmpty)
            _EmptyPlaylist(onAdd: () => _openTrackSheet())
          else
            for (var i = 0; i < _tracks.length; i++)
              _TrackTile(
                index: i,
                track: _tracks[i],
                active: _tracks[i].id == _room.itemId,
                playing: _room.playing,
                onTap: () => _playOrToggle(_tracks[i]),
                onShare: () => _shareTrack(_tracks[i]),
                onEdit: () => _openTrackSheet(track: _tracks[i]),
                onDelete: () => _deleteTrack(_tracks[i]),
              ),
        ],
      ),
    );
  }
}

class _PlayerPlaceholder extends StatelessWidget {
  const _PlayerPlaceholder({required this.ended, required this.hasTracks});

  final bool ended;
  final bool hasTracks;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<AppPalette>()!;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.primaryDark.withValues(alpha: .94),
            palette.primary.withValues(alpha: .88),
          ],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            ended
                ? Icons.celebration_rounded
                : (hasTracks
                    ? Icons.playlist_play_rounded
                    : Icons.music_note_rounded),
            color: Colors.white.withValues(alpha: .94),
            size: 48,
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(
              ended
                  ? 'Fim da playlist!'
                  : (hasTracks
                      ? 'Pronto para ouvir com a família'
                      : 'Sua playlist está esperando músicas'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            ended ? 'Toque em play para começar de novo.' : 'Player da família',
            style: TextStyle(
              color: Colors.white.withValues(alpha: .78),
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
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
      color: Colors.black.withValues(alpha: .58),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'A família está ouvindo agora',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 15,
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
            final maxSeconds = math.max(
              math.max(durationSeconds, current),
              1.0,
            );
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
            'A playlist da família ainda está vazia.',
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
                            errorBuilder: (_, __, ___) => ColoredBox(
                              color: palette.primary.withValues(alpha: .12),
                              child: Icon(
                                FamilyIcons.musicNoteOutlined,
                                color: palette.primary,
                              ),
                            ),
                          )
                        else
                          ColoredBox(
                            color: palette.primary.withValues(alpha: .12),
                            child: Icon(
                              FamilyIcons.musicNoteOutlined,
                              color: palette.primary,
                            ),
                          ),
                        if (active)
                          ColoredBox(
                            color: Colors.black.withValues(alpha: .38),
                            child: Icon(
                              playing
                                  ? Icons.graphic_eq_rounded
                                  : Icons.pause_rounded,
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
}

class _MusicFormSheet extends StatefulWidget {
  const _MusicFormSheet({this.initial, required this.onSave});

  final MusicTrack? initial;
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
              decoration: const InputDecoration(
                labelText: 'Título',
              ),
            ),
            const SizedBox(height: 12),
            FamilyTextField(
              controller: artist,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              decoration: const InputDecoration(
                labelText: 'Artista',
              ),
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
