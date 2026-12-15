import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'hymn_audio_engine_base.dart';

class _WebHymnAudioEngine implements HymnAudioEngine {
  web.HTMLAudioElement? _audio;
  Timer? _timer;
  bool _wasEnded = false;

  @override
  void Function(bool playing)? onPlayingChanged;

  @override
  void Function(Duration position, Duration duration)? onProgress;

  @override
  void Function()? onEnded;

  @override
  void Function(String message)? onError;

  web.HTMLAudioElement _ensureAudio() {
    final existing = _audio;
    if (existing != null) return existing;
    final audio = web.HTMLAudioElement()
      ..preload = 'metadata'
      ..setAttribute('playsinline', 'true');
    audio.style.display = 'none';
    web.document.body?.append(audio);
    _audio = audio;
    _timer ??= Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _tick(),
    );
    return audio;
  }

  void _tick() {
    final audio = _audio;
    if (audio == null) return;
    final rawDuration = audio.duration;
    final duration = rawDuration.isFinite && rawDuration > 0
        ? Duration(milliseconds: (rawDuration * 1000).round())
        : Duration.zero;
    final rawPosition = audio.currentTime;
    final position = rawPosition.isFinite && rawPosition >= 0
        ? Duration(milliseconds: (rawPosition * 1000).round())
        : Duration.zero;
    onProgress?.call(position, duration);
    if (audio.ended) {
      if (!_wasEnded) {
        _wasEnded = true;
        onPlayingChanged?.call(false);
        onEnded?.call();
      }
    } else {
      _wasEnded = false;
    }
  }

  Future<void> _play(web.HTMLAudioElement audio) async {
    try {
      await audio.play().toDart;
      onPlayingChanged?.call(true);
    } catch (_) {
      onPlayingChanged?.call(false);
      onError?.call('Não foi possível tocar este hino.');
      rethrow;
    }
  }

  @override
  Future<void> loadAndPlay(String url) async {
    final audio = _ensureAudio();
    _wasEnded = false;
    audio.src = url;
    audio.load();
    await _play(audio);
  }

  @override
  Future<void> resume() async {
    final audio = _audio;
    if (audio == null) return;
    await _play(audio);
  }

  @override
  Future<void> pause() async {
    final audio = _audio;
    if (audio == null) return;
    audio.pause();
    onPlayingChanged?.call(false);
  }

  @override
  void seek(Duration position) {
    final audio = _audio;
    if (audio == null) return;
    _wasEnded = false;
    audio.currentTime = position.inMilliseconds / 1000;
  }

  @override
  void stop() {
    final audio = _audio;
    if (audio == null) return;
    audio.pause();
    audio.currentTime = 0;
    onPlayingChanged?.call(false);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    final audio = _audio;
    if (audio != null) {
      audio.pause();
      audio.src = '';
      audio.remove();
    }
    _audio = null;
  }
}

HymnAudioEngine createHymnAudioEngine() => _WebHymnAudioEngine();
