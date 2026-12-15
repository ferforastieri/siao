abstract class HymnAudioEngine {
  void Function(bool playing)? onPlayingChanged;
  void Function(Duration position, Duration duration)? onProgress;
  void Function()? onEnded;
  void Function(String message)? onError;

  Future<void> loadAndPlay(String url);
  Future<void> resume();
  Future<void> pause();
  void seek(Duration position);
  void stop();
  void dispose();
}
