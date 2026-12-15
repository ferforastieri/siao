import 'hymn_audio_engine_base.dart';
import 'hymn_audio_engine_stub.dart'
    if (dart.library.js_interop) 'hymn_audio_engine_web.dart' as implementation;

export 'hymn_audio_engine_base.dart';

HymnAudioEngine createHymnAudioEngine() =>
    implementation.createHymnAudioEngine();
