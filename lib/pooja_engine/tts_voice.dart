import 'dart:async';

import '../core/audio/audio_program.dart';
import '../core/audio/kalpam_audio.dart';
import '../core/content/models.dart';
import '../core/voice/recitation.dart';
import '../core/voice/voice_guide.dart';
import 'pooja_session.dart';

/// The Sannidhanam's voice: each step plays its Guruswamy recording. Lines
/// without a recording go to [VoiceGuide], which stays silent while the
/// device TTS is off (decision of 28 Nov 2026); the text is on screen.
class TtsVoice implements VoicePort {
  TtsVoice(this.lang);
  final String lang;
  TrackPlayer? _track;

  @override
  void speak(String text) => VoiceGuide.instance.speak(text, lang: lang);

  @override
  Future<void>? play(MediaRef ref) {
    final asset = Recitation.recordingFor(ref);
    final make = recordingPlayer;
    if (asset == null || make == null) return null;
    _release();
    final t = _track = make();
    return () async {
      try {
        await t.load(asset);
        if (!identical(_track, t)) return;
        await t.play();
        while (identical(_track, t) && !t.completed) {
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
      } catch (_) {}
    }();
  }

  @override
  Future<void> sayName(String te, String translit) => VoiceGuide.instance.speakSankalpamName(te, translit);

  void _release() {
    final t = _track;
    _track = null;
    if (t != null) unawaited(t.dispose());
  }

  @override
  void stop() {
    _release();
    VoiceGuide.instance.stop();
  }
}
