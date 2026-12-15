import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import 'church_models.dart';
import 'hymn_audio_engine.dart';

class HymnAudioController extends ChangeNotifier {
  HymnAudioController({HymnAudioEngine? engine})
      : _engine = engine ?? createHymnAudioEngine() {
    _engine.onPlayingChanged = _handlePlayingChanged;
    _engine.onProgress = _handleProgress;
    _engine.onEnded = _handleEnded;
    _engine.onError = _handleError;
  }

  final HymnAudioEngine _engine;
  final position = ValueNotifier<Duration>(Duration.zero);
  final duration = ValueNotifier<Duration>(Duration.zero);

  HymnSummary? current;
  HymnAudioOption? currentAudio;
  bool loading = false;
  bool playing = false;
  String? error;
  VoidCallback? onEnded;

  bool _disposed = false;

  bool isCurrent(HymnSummary hymn) => current?.slug == hymn.slug;

  bool isPlaying(HymnSummary hymn) => isCurrent(hymn) && playing;

  Future<void> toggleHymn(HymnSummary hymn, {HymnAudioOption? audio}) async {
    if (_disposed || hymn.audio.isEmpty) return;
    final option = audio ??
        (current?.slug == hymn.slug ? currentAudio : null) ??
        hymn.audio.first;
    final sameTrack =
        current?.slug == hymn.slug && currentAudio?.url == option.url;
    if (sameTrack) {
      if (playing) {
        await pause();
      } else {
        await resume();
      }
      return;
    }
    await playHymn(hymn, audio: option);
  }

  Future<void> playHymn(HymnSummary hymn, {HymnAudioOption? audio}) async {
    if (_disposed) return;
    if (hymn.audio.isEmpty) {
      error = 'Este hino ainda não tem áudio disponível.';
      notifyListeners();
      return;
    }
    final option = audio ?? hymn.audio.first;
    current = hymn;
    currentAudio = option;
    loading = true;
    playing = false;
    error = null;
    position.value = Duration.zero;
    duration.value = option.durationMs > 0
        ? Duration(milliseconds: option.durationMs)
        : Duration.zero;
    notifyListeners();

    if (!kIsWeb) {
      final opened = await _tryOpenExternal(option.url);
      if (_disposed) return;
      loading = false;
      error = opened ? null : 'Não foi possível abrir o áudio agora.';
      notifyListeners();
      return;
    }

    try {
      await _engine.loadAndPlay(option.url);
      if (_disposed) return;
      loading = false;
      playing = true;
      error = null;
      notifyListeners();
    } catch (_) {
      if (_disposed) return;
      loading = false;
      playing = false;
      error = 'Não foi possível tocar este hino agora.';
      notifyListeners();
    }
  }

  Future<void> selectAudio(HymnAudioOption option) async {
    final hymn = current;
    if (hymn == null || _disposed) return;
    if (currentAudio?.url == option.url) return;
    await playHymn(hymn, audio: option);
  }

  Future<void> pause() async {
    if (_disposed || !playing) return;
    await _engine.pause();
    if (_disposed) return;
    playing = false;
    notifyListeners();
  }

  Future<void> resume() async {
    if (_disposed || currentAudio == null) return;
    if (!kIsWeb) {
      await playHymn(current!, audio: currentAudio);
      return;
    }
    try {
      if (duration.value > Duration.zero && position.value >= duration.value) {
        _engine.seek(Duration.zero);
        position.value = Duration.zero;
      }
      await _engine.resume();
      if (_disposed) return;
      playing = true;
      loading = false;
      error = null;
      notifyListeners();
    } catch (_) {
      if (_disposed) return;
      playing = false;
      error = 'Não foi possível tocar este hino agora.';
      notifyListeners();
    }
  }

  void seek(Duration target) {
    if (_disposed) return;
    _engine.seek(target);
    position.value = target;
  }

  void _handlePlayingChanged(bool value) {
    if (_disposed) return;
    if (playing == value && loading == false) return;
    playing = value;
    if (value) loading = false;
    notifyListeners();
  }

  void _handleProgress(Duration currentPosition, Duration totalDuration) {
    if (_disposed) return;
    if (position.value != currentPosition) {
      position.value = currentPosition;
    }
    if (totalDuration > Duration.zero && duration.value != totalDuration) {
      duration.value = totalDuration;
    }
  }

  void _handleEnded() {
    if (_disposed) return;
    playing = false;
    loading = false;
    notifyListeners();
    onEnded?.call();
  }

  void _handleError(String message) {
    if (_disposed) return;
    loading = false;
    playing = false;
    error = message;
    notifyListeners();
  }

  Future<bool> _tryOpenExternal(String url) async {
    try {
      return await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _engine.dispose();
    position.dispose();
    duration.dispose();
    onEnded = null;
    super.dispose();
  }
}
