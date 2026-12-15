import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../auth/auth_controller.dart';
import '../socket/socket_client.dart';
import '../toast/toast_controller.dart';
import 'music_room.dart';

/// Persistent family music playback.
///
/// Owns the hidden YouTube player and the synchronized room state so playback
/// survives route changes and keeps running while the user navigates through
/// the app or minimizes it.
class MusicPlaybackController extends ChangeNotifier
    with WidgetsBindingObserver {
  static const _leftRoomKey = 'music.leftRoom';

  MusicPlaybackController(this.socket, this.auth, this.toast) {
    socket.on('music.room.updated', _handleRoomEvent);
    socket.on('connect', _handleSocketConnect);
    socket.on('disconnect', _handleSocketDisconnect);
    auth.addListener(_handleAuthChanged);
    WidgetsBinding.instance.addObserver(this);
    _leftReady = _restoreLeftState();
  }

  final SocketClient socket;
  final AuthController auth;
  final ToastController toast;

  final position = ValueNotifier<Duration>(Duration.zero);
  final duration = ValueNotifier<Duration>(Duration.zero);
  final playerState = ValueNotifier<PlayerState>(PlayerState.unknown);

  MusicRoomState room = const MusicRoomState();
  DateTime _roomAnchor = DateTime.now();
  bool _busy = false;
  bool _realtimeOffline = false;
  bool _showJoinPrompt = false;
  bool _requestingDuration = false;
  bool _needsResync = false;
  bool _leftRoom = false;
  bool _leftLoaded = false;
  Future<void>? _leftReady;
  MusicRoomState? _pendingRoom;
  String? _loadedItemId;
  String? _loadedYoutubeId;
  String? _endedGuardItemId;
  String? _errorVideoId;
  Timer? _driftTimer;
  Timer? _joinPromptTimer;
  int _syncToken = 0;

  YoutubePlayerController? _player;
  StreamSubscription<YoutubePlayerValue>? _playerSub;
  StreamSubscription<YoutubeVideoState>? _videoSub;

  bool get busy => _busy;
  bool get realtimeOffline => _realtimeOffline;
  bool get showJoinPrompt => _showJoinPrompt;
  bool get isPlaying => room.playing && room.hasTrack;
  bool get hasTrack => room.hasTrack;
  bool get hasPlayer => _player != null;
  bool get miniPlayerDismissed => _leftRoom;
  bool get isTunedOut => _leftRoom;

  Future<void> _restoreLeftState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _leftRoom = prefs.getBool(_leftRoomKey) ?? false;
    } catch (_) {
      //
    }
    _leftLoaded = true;
    final pending = _pendingRoom;
    _pendingRoom = null;
    if (pending != null) _applyRoom(pending);
  }

  Future<void> _ensureLeftStateLoaded() async {
    if (_leftLoaded) return;
    await (_leftReady ??= _restoreLeftState());
  }

  Future<void> _persistLeftRoom(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_leftRoomKey, value);
    } catch (_) {
      //
    }
  }

  void _markJoined() {
    if (!_leftRoom) return;
    _leftRoom = false;
    unawaited(_persistLeftRoom(false));
    notifyListeners();
  }

  Future<void> leaveListening() async {
    if (_leftRoom) return;
    _leftRoom = true;
    _syncToken++;
    _showJoinPrompt = false;
    _loadedItemId = null;
    _loadedYoutubeId = null;
    _endedGuardItemId = null;
    _errorVideoId = null;
    _driftTimer?.cancel();
    _driftTimer = null;
    _joinPromptTimer?.cancel();
    _joinPromptTimer = null;
    position.value = Duration.zero;
    duration.value = Duration.zero;
    playerState.value = PlayerState.unknown;
    if (_player != null) {
      unawaited(_player!.stopVideo().catchError((_) {}));
    }
    notifyListeners();
    await _persistLeftRoom(true);
    try {
      final raw = await socket.emitAck<Map<String, dynamic>>(
        'music.room.action',
        {'action': 'leave'},
      );
      if (!_leftRoom) return;
      _applyRoom(MusicRoomState.fromJson(raw));
    } catch (_) {
      // A saída local continua valendo; o servidor será avisado no próximo sync.
    }
  }

  void dismissMiniPlayer() {
    unawaited(leaveListening());
  }

  bool get canAccessPlaylist {
    final user = auth.user;
    if (user == null) return false;
    return user.isAdmin || user.canAccess('playlist');
  }

  YoutubePlayerController get player {
    ensurePlayer();
    return _player!;
  }

  void ensurePlayer() {
    if (_player != null) return;
    final controller = YoutubePlayerController(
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
    _player = controller;
    _playerSub = controller.stream.listen(_onPlayerValue);
    _videoSub = controller.videoStateStream.listen(_onVideoState);
  }

  Future<void> refreshRoom() async {
    if (!canAccessPlaylist) return;
    await _ensureLeftStateLoaded();
    try {
      final raw = await socket.emitAck<Map<String, dynamic>>(
        'music.room.get',
        {'listening': !_leftRoom},
      );
      _realtimeOffline = false;
      _applyRoom(MusicRoomState.fromJson(raw));
    } catch (_) {
      if (_realtimeOffline) return;
      _realtimeOffline = true;
      notifyListeners();
    }
  }

  void _handleSocketConnect(dynamic _) {
    if (!canAccessPlaylist) return;
    _needsResync = false;
    unawaited(refreshRoom());
  }

  void _handleSocketDisconnect(dynamic _) {
    _needsResync = true;
  }

  void _handleAuthChanged() {
    if (auth.user == null) {
      _stopForLogout();
    } else if (_needsResync && canAccessPlaylist) {
      _needsResync = false;
      unawaited(refreshRoom());
    }
  }

  void _stopForLogout() {
    room = const MusicRoomState();
    _loadedItemId = null;
    _loadedYoutubeId = null;
    _endedGuardItemId = null;
    _showJoinPrompt = false;
    _leftRoom = false;
    _pendingRoom = null;
    unawaited(_persistLeftRoom(false));
    _joinPromptTimer?.cancel();
    _driftTimer?.cancel();
    _driftTimer = null;
    position.value = Duration.zero;
    duration.value = Duration.zero;
    playerState.value = PlayerState.unknown;
    if (_player != null) {
      unawaited(_player!.stopVideo().catchError((_) {}));
    }
    notifyListeners();
  }

  void _handleRoomEvent(dynamic data) {
    if (data is! Map || auth.user == null) return;
    _realtimeOffline = false;
    final next = MusicRoomState.fromJson(Map<String, dynamic>.from(data));
    if (!_leftLoaded) {
      _pendingRoom = next;
      return;
    }
    _applyRoom(next);
  }

  bool _sameRoom(MusicRoomState a, MusicRoomState b) {
    return a.itemId == b.itemId &&
        a.youtubeId == b.youtubeId &&
        a.title == b.title &&
        a.artist == b.artist &&
        a.thumbnailUrl == b.thumbnailUrl &&
        a.playlistId == b.playlistId &&
        a.playing == b.playing &&
        a.positionSeconds == b.positionSeconds &&
        a.updatedAt == b.updatedAt &&
        a.updatedBy == b.updatedBy &&
        a.updatedByName == b.updatedByName &&
        a.ended == b.ended;
  }

  void _applyRoom(MusicRoomState next) {
    if (_sameRoom(room, next)) return;
    final previous = room;
    room = next;
    final anchor = DateTime.now();
    _roomAnchor = anchor;
    if (next.hasTrack && _leftRoom) {
      final hadLocalTrack = _loadedItemId != null;
      _syncToken++;
      _loadedItemId = null;
      _loadedYoutubeId = null;
      _endedGuardItemId = null;
      _errorVideoId = null;
      _showJoinPrompt = false;
      _joinPromptTimer?.cancel();
      _joinPromptTimer = null;
      _driftTimer?.cancel();
      _driftTimer = null;
      if (hadLocalTrack) {
        position.value = Duration.zero;
        duration.value = Duration.zero;
        playerState.value = PlayerState.unknown;
        if (_player != null) {
          unawaited(_player!.stopVideo().catchError((_) {}));
        }
      }
      notifyListeners();
      return;
    }
    if (next.hasTrack) {
      final expected = next.positionAt(anchor);
      final sameTrack =
          _loadedItemId == next.itemId && _loadedYoutubeId == next.youtubeId;
      final samePlayback = previous.itemId == next.itemId &&
          previous.youtubeId == next.youtubeId &&
          previous.playing == next.playing &&
          previous.updatedAt == next.updatedAt &&
          (previous.positionSeconds - next.positionSeconds).abs() < 0.01;
      _driftTimer ??= Timer.periodic(
        const Duration(seconds: 4),
        (_) => _correctDrift(),
      );
      if (!sameTrack) {
        _loadedItemId = next.itemId;
        _loadedYoutubeId = next.youtubeId;
        _endedGuardItemId = null;
        _errorVideoId = null;
        _showJoinPrompt = false;
        position.value = Duration(milliseconds: (expected * 1000).round());
        duration.value = Duration.zero;
        notifyListeners();
        unawaited(_loadAndSync(next, expected));
      } else {
        notifyListeners();
        if (!samePlayback) {
          unawaited(_syncExistingTrack(next, expected));
        } else {
          _scheduleJoinPromptCheck();
        }
      }
    } else {
      final hadTrack = _loadedItemId != null;
      if (_leftRoom) {
        _leftRoom = false;
        unawaited(_persistLeftRoom(false));
      }
      _loadedItemId = null;
      _loadedYoutubeId = null;
      _endedGuardItemId = null;
      _errorVideoId = null;
      _showJoinPrompt = false;
      _joinPromptTimer?.cancel();
      _driftTimer?.cancel();
      _driftTimer = null;
      position.value = Duration.zero;
      duration.value = Duration.zero;
      notifyListeners();
      if (hadTrack && _player != null) {
        unawaited(_player!.stopVideo().catchError((_) {}));
      }
    }
  }

  Future<void> _loadAndSync(MusicRoomState next, double expected) async {
    if (_player == null) return;
    final token = ++_syncToken;
    final youtubeId = next.youtubeId;
    if (youtubeId == null || youtubeId.isEmpty) return;
    try {
      if (next.playing) {
        await _player!.loadVideoById(
          videoId: youtubeId,
          startSeconds: expected,
        );
        if (token != _syncToken) return;
        await _player!.seekTo(seconds: expected, allowSeekAhead: true);
        await _player!.playVideo();
      } else {
        await _player!.cueVideoById(
          videoId: youtubeId,
          startSeconds: expected,
        );
        if (token != _syncToken) return;
        await _player!.seekTo(seconds: expected, allowSeekAhead: true);
        await _player!.pauseVideo();
      }
      if (token != _syncToken) return;
      position.value = Duration(milliseconds: (expected * 1000).round());
    } catch (_) {
      // O player pode ainda estar inicializando.
    } finally {
      if (token == _syncToken) _scheduleJoinPromptCheck();
    }
  }

  Future<void> _syncExistingTrack(MusicRoomState next, double expected) async {
    if (_player == null) return;
    try {
      final state = playerState.value;
      final current = position.value.inMilliseconds / 1000;
      if (next.playing) {
        if (state != PlayerState.playing && state != PlayerState.buffering) {
          await _player!.seekTo(seconds: expected, allowSeekAhead: true);
          await _player!.playVideo();
        } else if ((current - expected).abs() > 1.5) {
          await _player!.seekTo(seconds: expected, allowSeekAhead: true);
        }
      } else {
        if (state == PlayerState.playing || state == PlayerState.buffering) {
          await _player!.pauseVideo();
        }
        if ((current - expected).abs() > 1.0) {
          await _player!.seekTo(seconds: expected, allowSeekAhead: true);
          await _player!.pauseVideo();
        }
      }
      position.value = Duration(milliseconds: (expected * 1000).round());
    } catch (_) {
      //
    }
    _scheduleJoinPromptCheck();
  }

  void _scheduleJoinPromptCheck() {
    _joinPromptTimer?.cancel();
    if (_leftRoom || !room.playing || !room.hasTrack) {
      if (_showJoinPrompt) {
        _showJoinPrompt = false;
        notifyListeners();
      }
      return;
    }
    _joinPromptTimer = Timer(const Duration(seconds: 3), () {
      final state = playerState.value;
      final blocked =
          state != PlayerState.playing && state != PlayerState.buffering;
      if (blocked != _showJoinPrompt) {
        _showJoinPrompt = blocked;
        notifyListeners();
      }
    });
  }

  void _onPlayerValue(YoutubePlayerValue value) {
    playerState.value = value.playerState;
    final metaDuration = value.metaData.duration;
    if (metaDuration > Duration.zero && metaDuration != duration.value) {
      duration.value = metaDuration;
    }
    if (value.hasError) {
      final key = room.youtubeId ?? '';
      if (key.isNotEmpty && _errorVideoId != key) {
        _errorVideoId = key;
        toast.error('Não foi possível tocar este vídeo.');
      }
    }
    if (value.playerState == PlayerState.playing) {
      _errorVideoId = null;
      if (duration.value == Duration.zero) unawaited(_refreshDuration());
      if (_showJoinPrompt) {
        _showJoinPrompt = false;
        notifyListeners();
      }
    }
    if (value.playerState == PlayerState.ended) {
      _handleTrackEnded();
    }
  }

  void _onVideoState(YoutubeVideoState state) {
    position.value = state.position;
  }

  Future<void> _refreshDuration() async {
    if (_requestingDuration || _player == null) return;
    _requestingDuration = true;
    try {
      final seconds = await _player!.duration;
      if (seconds > 0) {
        duration.value = Duration(milliseconds: (seconds * 1000).round());
      }
    } catch (_) {
      //
    } finally {
      _requestingDuration = false;
    }
  }

  void _handleTrackEnded() {
    final current = room;
    if (!current.playing || current.itemId == null) return;
    if (_endedGuardItemId == current.itemId) return;
    _endedGuardItemId = current.itemId;
    if (_busy) {
      Timer(const Duration(milliseconds: 700), () {
        if (room.itemId == current.itemId && room.playing) {
          _endedGuardItemId = null;
          _handleTrackEnded();
        }
      });
      return;
    }
    unawaited(
      _sendRoomAction('autoNext', extra: {'fromItemId': current.itemId}),
    );
  }

  void _correctDrift() {
    if (!room.playing || !room.hasTrack) return;
    if (_loadedItemId != room.itemId || _player == null) return;
    if (playerState.value != PlayerState.playing) return;
    if (duration.value == Duration.zero) unawaited(_refreshDuration());
    final expected = room.positionAt(_roomAnchor);
    final current = position.value.inMilliseconds / 1000;
    if ((current - expected).abs() > 2.5) {
      unawaited(
        _player!
            .seekTo(seconds: expected, allowSeekAhead: true)
            .catchError((_) {}),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!room.hasTrack || _player == null) return;
    if (room.playing) {
      unawaited(_syncExistingTrack(room, room.positionAt(_roomAnchor)));
    } else {
      unawaited(_syncExistingTrack(room, room.positionSeconds));
    }
  }

  Future<MusicRoomState?> _sendRoomAction(
    String action, {
    Map<String, dynamic> extra = const {},
  }) async {
    if (_busy) return null;
    _busy = true;
    notifyListeners();
    try {
      ensurePlayer();
      final raw = await socket.emitAck<Map<String, dynamic>>(
        'music.room.action',
        {'action': action, ...extra},
      );
      _realtimeOffline = false;
      final next = MusicRoomState.fromJson(raw);
      _applyRoom(next);
      return next;
    } catch (error) {
      _endedGuardItemId = null;
      final message = error
          .toString()
          .replaceFirst('Exception: ', '')
          .replaceFirst('Bad state: ', '');
      toast.error(message);
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void togglePlayback({String? fallbackItemId}) {
    if (_busy) return;
    if (room.hasTrack) {
      _markJoined();
      final seconds = position.value.inMilliseconds / 1000;
      if (room.playing) {
        unawaited(
            _sendRoomAction('pause', extra: {'positionSeconds': seconds}));
      } else {
        unawaited(
          _sendRoomAction('resume', extra: {'positionSeconds': seconds}),
        );
      }
      return;
    }
    if (fallbackItemId != null) {
      playItem(fallbackItemId);
    }
  }

  void playItem(String itemId, {String? playlistId}) {
    if (_busy) return;
    _markJoined();
    unawaited(
      _sendRoomAction('playItem', extra: {
        'itemId': itemId,
        if (playlistId != null && playlistId.isNotEmpty)
          'playlistId': playlistId,
      }),
    );
  }

  void previous() {
    if (_busy || !room.hasTrack) return;
    _markJoined();
    final seconds = position.value.inMilliseconds / 1000;
    unawaited(
      _sendRoomAction('prev', extra: {'positionSeconds': seconds}),
    );
  }

  void next() {
    if (_busy || !room.hasTrack) return;
    _markJoined();
    unawaited(_sendRoomAction('next'));
  }

  void seekTo(double seconds) {
    if (!room.hasTrack) return;
    _markJoined();
    position.value = Duration(milliseconds: (seconds * 1000).round());
    if (_player != null) {
      unawaited(
        _player!
            .seekTo(seconds: seconds, allowSeekAhead: true)
            .catchError((_) {}),
      );
    }
    unawaited(_sendRoomAction('seek', extra: {'positionSeconds': seconds}));
  }

  Future<void> joinFamilyPlayback() async {
    if (!room.hasTrack) return;
    final current = room;
    final expected = current.positionAt(_roomAnchor);
    _markJoined();
    ensurePlayer();
    _loadedItemId = current.itemId;
    _loadedYoutubeId = current.youtubeId;
    _endedGuardItemId = null;
    _errorVideoId = null;
    _showJoinPrompt = false;
    _joinPromptTimer?.cancel();
    _driftTimer ??= Timer.periodic(
      const Duration(seconds: 4),
      (_) => _correctDrift(),
    );
    position.value = Duration(milliseconds: (expected * 1000).round());
    duration.value = Duration.zero;
    notifyListeners();
    try {
      await socket.emitAck<Map<String, dynamic>>(
        'music.room.get',
        {'listening': true},
      );
    } catch (_) {
      //
    }
    await _loadAndSync(current, expected);
  }

  void clearError() {
    _errorVideoId = null;
  }

  @override
  void dispose() {
    socket.off('music.room.updated', _handleRoomEvent);
    socket.off('connect', _handleSocketConnect);
    socket.off('disconnect', _handleSocketDisconnect);
    auth.removeListener(_handleAuthChanged);
    WidgetsBinding.instance.removeObserver(this);
    _driftTimer?.cancel();
    _driftTimer = null;
    _joinPromptTimer?.cancel();
    _playerSub?.cancel();
    _videoSub?.cancel();
    if (_player != null) unawaited(_player!.close());
    position.dispose();
    duration.dispose();
    playerState.dispose();
    super.dispose();
  }
}

class MusicScope extends InheritedNotifier<MusicPlaybackController> {
  const MusicScope({
    super.key,
    required MusicPlaybackController controller,
    required super.child,
  }) : super(notifier: controller);

  static MusicPlaybackController? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<MusicScope>()?.notifier;
  }
}
