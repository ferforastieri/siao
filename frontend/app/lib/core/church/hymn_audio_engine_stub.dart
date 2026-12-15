import 'hymn_audio_engine_base.dart';

class _StubHymnAudioEngine implements HymnAudioEngine {
  @override
  void Function(bool playing)? onPlayingChanged;

  @override
  void Function(Duration position, Duration duration)? onProgress;

  @override
  void Function()? onEnded;

  @override
  void Function(String message)? onError;

  @override
  Future<void> loadAndPlay(String url) async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> pause() async {
    onPlayingChanged?.call(false);
  }

  @override
  void seek(Duration position) {}

  @override
  void stop() {}

  @override
  void dispose() {}
}

HymnAudioEngine createHymnAudioEngine() => _StubHymnAudioEngine();
