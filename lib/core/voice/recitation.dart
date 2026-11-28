/// Pooja and chanting audio: the free-licensed / licensed recording for an
/// item when its file is bundled (assets/audio/manifest.json), otherwise
/// the device TTS voice as a clearly labelled PLACEHOLDER (the founder
/// rejected TTS voices as final, 28 Nov 2026).
///
/// Every item carries its own recording slot ([MediaRef]: stotra
/// `audio.sung`, bhajan `audio`, pooja step `voice`). Point a slot at
/// `manifest://<track id>` and bundle the MP3: the recording plays, and the
/// TTS fallback and the placeholder label disappear for that item with no
/// screen changes. Playback (background, lock screen, music bed) runs
/// through lib/core/audio.
library;

import '../audio/audio_manifest.dart';
import '../content/models.dart';
import 'voice_guide.dart';

class Recitation {
  const Recitation._();

  /// The bundled recording for [ref], or null (TTS placeholder).
  static String? recordingFor(MediaRef ref) => AudioManifest.instance.assetFor(ref);

  /// True when [recording] has no bundled audio yet, so the screen must
  /// show the placeholder-voice label.
  static bool usesPlaceholder(MediaRef recording) => recordingFor(recording) == null;

  /// A bhajan can be offered when it has lyrics (TTS placeholder reads
  /// them) or its recording is bundled; recording-only songs whose MP3 is
  /// not in this build stay hidden.
  static bool playable(BhajanItem b) => b.lyrics.isNotEmpty || recordingFor(b.audio) != null;

  static Future<void> stop() => VoiceGuide.instance.stop();
}
