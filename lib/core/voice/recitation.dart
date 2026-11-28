/// Pooja and chanting audio: the licensed recording for an item when one
/// has landed, otherwise the device TTS voice as a clearly labelled
/// PLACEHOLDER (the founder rejected TTS voices as final, 28 Nov 2026).
///
/// Every item already carries its own recording slot ([MediaRef]: stotra
/// `audio.sung`, bhajan `audio`, pooja step `voice`). When a recording is
/// dropped into a pack, [recordings] plays it and the TTS fallback and the
/// placeholder label disappear for that item with no screen changes.
/// The real [RecordingPort] (with lock-screen / background playback and
/// downloads) is wired with the first licensed recording (Phase A exit item).
library;

import '../content/models.dart';
import 'voice_guide.dart';

abstract class RecordingPort {
  /// Plays [ref]; false when it cannot (no recording, file missing).
  Future<bool> play(MediaRef ref);
  Future<void> stop();
}

/// No licensed recordings have landed yet.
class NoRecordings implements RecordingPort {
  const NoRecordings();
  @override
  Future<bool> play(MediaRef ref) async => false;
  @override
  Future<void> stop() async {}
}

class Recitation {
  const Recitation._();

  static RecordingPort recordings = const NoRecordings();

  /// True when [recording] has no licensed audio yet, so the screen must
  /// show the placeholder-voice label.
  static bool usesPlaceholder(MediaRef recording) => recording.isPlaceholder;

  /// The recording if present, else the TTS placeholder reading [text].
  static Future<void> say({required MediaRef recording, required String text, required String lang}) async {
    if (!recording.isPlaceholder && await recordings.play(recording)) return;
    await VoiceGuide.instance.speak(text, lang: lang);
  }

  static Future<void> stop() async {
    await recordings.stop();
    await VoiceGuide.instance.stop();
  }
}
