/// Chooses the device TTS voice for the placeholder chanting voice:
/// Telugu (te-IN) for the Telugu UI, Indian English (en-IN) for the English
/// UI, the warmest available female voice on each platform, with a graceful
/// fallback when the device has none (founder requirement, 28 Nov 2026).
///
/// Pure Dart so the ranking is unit-tested; the voice maps are exactly what
/// flutter_tts `getVoices` returns (iOS: name, locale, quality, gender,
/// identifier; Android: name, locale, quality, latency, network_required,
/// features).
library;

/// Spoken delivery: slower than conversational speech, slightly lower
/// pitch, and a breath between lines, like a person leading a pooja.
class Delivery {
  const Delivery._();

  /// flutter_tts rate. iOS: AVSpeechUtterance scale (0.5 = normal);
  /// Android: the plugin doubles it (0.43 → 0.86× normal).
  static const rate = 0.43;
  static const pitch = 0.9;

  /// Silence after each chant line / stotra line.
  static const linePause = Duration(milliseconds: 750);

  /// Silence after each archana name ("... namaha").
  static const namePause = Duration(milliseconds: 900);

  /// Silence between the phrases of the Sankalpam.
  static const phrasePause = Duration(milliseconds: 500);
}

class VoiceChoice {
  const VoiceChoice({required this.voice, required this.locale, required this.reason, required this.speaksTelugu});

  /// The flutter_tts voice map to pass to `setVoice` (null: language only).
  final Map<String, String>? voice;

  /// The language tag to set (te-IN / en-IN, or a fallback).
  final String locale;

  /// Why this voice won, for Settings and the report.
  final String reason;

  /// True when the voice reads Telugu script; otherwise the caller speaks
  /// the transliteration so an English voice never mangles Telugu letters.
  final bool speaksTelugu;

  String get name => voice?['name'] ?? 'system default ($locale)';

  @override
  String toString() => '$name [$locale] - $reason';
}

/// Known warm female voices, best first (names as the platforms report
/// them). Android does not expose gender, so Google's female voice codes
/// are listed explicitly.
const _iosFemale = ['Isha', 'Veena', 'Lekha', 'Kiyara', 'Geeta'];
const _androidPreferred = {
  'te': ['te-in-x-tem', 'te-in-x-tef', 'te-IN-language', 'te-in'],
  'en': ['en-in-x-ena', 'en-in-x-ahp', 'en-in-x-cxx', 'en-IN-language', 'en-in-x-end'],
};

String _norm(String? s) => (s ?? '').replaceAll('_', '-').toLowerCase();

bool _installed(Map<String, String> v) => !(v['features'] ?? '').contains('notInstalled');

int _quality(Map<String, String> v) => switch ((v['quality'] ?? '').toLowerCase()) {
      'premium' || 'very_high' || 'veryhigh' => 3,
      'enhanced' || 'high' => 2,
      'normal' || 'default' => 1,
      _ => 0,
    };

/// Ranks [voices] for [uiLang] ('te' or 'en') on iOS or Android.
VoiceChoice selectVoice(List<Map<String, String>> voices, {required String uiLang, required bool ios}) {
  final wantTe = uiLang == 'te';
  VoiceChoice? pick(String langPrefix, String locale, {required String why}) {
    final forLang = voices.where((v) {
      final loc = _norm(v['locale']);
      return loc.startsWith(langPrefix) && (langPrefix != 'en' || loc.contains('in'));
    }).toList();
    // Installed voices first; when the engine has not downloaded any yet
    // (fresh Google TTS) its voices still speak (network, or downloaded on
    // first use), so they beat falling back to a non-Indian default.
    final installed = forLang.where(_installed).toList();
    final candidates = installed.isNotEmpty ? installed : forLang;
    if (candidates.isEmpty) return null;
    int score(Map<String, String> v) {
      final name = v['name'] ?? '';
      var s = _quality(v) * 10;
      if (ios) {
        final g = (v['gender'] ?? '').toLowerCase();
        if (g == 'female') s += 100;
        final i = _iosFemale.indexWhere((n) => name.toLowerCase().contains(n.toLowerCase()));
        if (i >= 0) s += 50 - i;
      } else {
        final prefs = _androidPreferred[langPrefix]!;
        final i = prefs.indexWhere((p) => _norm(name).startsWith(p.toLowerCase()));
        if (i >= 0) s += 100 - i * 5;
        // Offline voices first: chanting must work without data.
        if (v['network_required'] != '1' && !_norm(name).contains('network')) s += installed.isNotEmpty ? 8 : -8;
      }
      return s;
    }

    candidates.sort((a, b) => score(b).compareTo(score(a)));
    final best = candidates.first;
    final gender = ios ? (best['gender'] ?? 'unspecified') : 'not reported by Android';
    return VoiceChoice(
      voice: {'name': best['name'] ?? '', 'locale': best['locale'] ?? locale},
      locale: best['locale'] ?? locale,
      reason: '$why; gender: $gender; quality: ${best['quality'] ?? '?'}; ${candidates.length} candidate(s)${installed.isEmpty ? ' (none downloaded yet)' : ''}',
      speaksTelugu: langPrefix == 'te',
    );
  }

  if (wantTe) {
    final te = pick('te', 'te-IN', why: 'Telugu UI: te-IN voice');
    if (te != null) return te;
    final en = pick('en', 'en-IN', why: 'Telugu UI but no te-IN voice on this device: en-IN reads the transliteration');
    if (en != null) return en;
  } else {
    final en = pick('en', 'en-IN', why: 'English UI: en-IN voice');
    if (en != null) return en;
  }
  return VoiceChoice(
    voice: null,
    locale: wantTe ? 'te-IN' : 'en-IN',
    reason: 'no Indian voice installed: system default voice',
    speaksTelugu: false,
  );
}

/// A MALE Indian voice for the one device-voice line the founder allowed
/// (28 Nov 2026): the Sankalpam's "say your gotram and name" prompt between
/// the two Guruswamy halves. Telugu when a male te-IN voice exists (Android:
/// Google's te-in-x-tem; iOS reports gender), otherwise a male en-IN voice
/// reading the transliteration, otherwise the best te-IN voice of any gender
/// (the reason says so).
VoiceChoice selectMaleVoice(List<Map<String, String>> voices, {required bool ios}) {
  bool isMale(Map<String, String> v) => ios
      ? (v['gender'] ?? '').toLowerCase() == 'male'
      : _norm(v['name']).startsWith('te-in-x-tem') || _norm(v['name']).startsWith('en-in-x-end');
  Map<String, String>? best(String prefix) {
    final c = voices.where((v) => _norm(v['locale']).startsWith(prefix) && isMale(v)).toList()
      ..sort((a, b) => (_installed(b) ? 1 : 0).compareTo(_installed(a) ? 1 : 0));
    return c.isEmpty ? null : c.first;
  }

  final te = best('te');
  if (te != null) {
    return VoiceChoice(voice: {'name': te['name'] ?? '', 'locale': te['locale'] ?? 'te-IN'}, locale: te['locale'] ?? 'te-IN',
        reason: 'male te-IN voice', speaksTelugu: true);
  }
  final en = best('en-in');
  if (en != null) {
    return VoiceChoice(voice: {'name': en['name'] ?? '', 'locale': en['locale'] ?? 'en-IN'}, locale: en['locale'] ?? 'en-IN',
        reason: 'no male te-IN voice: male en-IN voice reads the transliteration', speaksTelugu: false);
  }
  final any = selectVoice(voices, uiLang: 'te', ios: ios);
  return VoiceChoice(voice: any.voice, locale: any.locale, reason: 'NO male Indian voice on this device: ${any.reason}', speaksTelugu: any.speaksTelugu);
}
