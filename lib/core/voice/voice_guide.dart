import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../audio/voice_select.dart';
import '../content/models.dart';

/// Spoken guidance (Sankalpam, archana names, chant lines, step prompts,
/// Elder Mode readouts) through the device TTS engine.
///
/// PLACEHOLDER VOICE: the founder rejected device TTS as final pooja audio
/// (28 Nov 2026). It is used only for items still awaiting a licensed
/// recording (ASSETS_TODO.md audio.voiceguide.*, audio.stotra.*).
///
/// Voice: te-IN for the Telugu UI, en-IN for the English UI, the warmest
/// female voice available ([selectVoice]); rate 0.43, pitch 0.9.
/// iOS shares the app's playback audio session (background + lock screen)
/// and never deactivates it after an utterance, so the music bed and the
/// lock-screen controls survive between lines.
///
/// [speak] completes when the utterance ends (or is stopped). Never throws:
/// if TTS is unavailable the UI still shows the text.
class VoiceGuide {
  VoiceGuide._();
  static final VoiceGuide instance = VoiceGuide._();

  FlutterTts? _tts;
  Future<FlutterTts?>? _init;
  final ValueNotifier<bool> speaking = ValueNotifier(false);
  bool enabled = true;

  /// Device TTS is OFF: every male voice in Kalpam is a pre-rendered
  /// Guruswamy recording (founder decision, 28 Nov 2026). Lines without a
  /// recording are shown, not spoken. [spokenLog] still records the request
  /// in tests so the missing recordings can be listed.
  static bool deviceTts = false;

  /// Test hook: how many times the TTS engine was asked to speak.
  @visibleForTesting
  static int debugEngineCalls = 0;
  Completer<void>? _utterance;
  List<Map<String, String>> _voices = const [];
  final Map<String, VoiceChoice> _choice = {};
  String? _activeLang;

  /// The voice picked for each UI language ('te', 'en'), once resolved.
  final ValueNotifier<Map<String, VoiceChoice>> choices = ValueNotifier(const {});

  /// Test hook: record instead of speaking.
  @visibleForTesting
  static List<String>? spokenLog;

  /// Test hook: the voice choice used while [spokenLog] is set.
  @visibleForTesting
  static VoiceChoice? debugChoice;

  Future<FlutterTts?> _engine() => _init ??= _create();

  Future<FlutterTts?> _create() async {
    try {
      final t = FlutterTts();
      t.setStartHandler(() => speaking.value = true);
      t.setCompletionHandler(_done);
      t.setCancelHandler(_done);
      t.setErrorHandler((_) => _done());
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await t.setSharedInstance(true);
        await t.autoStopSharedSession(false);
        await t.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
            IosTextToSpeechAudioCategoryOptions.allowAirPlay,
          ],
          IosTextToSpeechAudioMode.spokenAudio,
        );
      }
      await t.setSpeechRate(Delivery.rate);
      await t.setPitch(Delivery.pitch);
      // Android binds the engine asynchronously: the voice list can be
      // empty for the first moments, so ask again before giving up.
      Object? raw;
      for (var i = 0; i < 20; i++) {
        raw = await t.getVoices;
        if (raw is List && raw.isNotEmpty) break;
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      _voices = [
        if (raw is List)
          for (final v in raw)
            if (v is Map) {for (final e in v.entries) e.key.toString(): e.value.toString()},
      ];
      _tts = t;
    } catch (_) {
      _tts = null;
    }
    return _tts;
  }

  void _done() {
    speaking.value = false;
    final c = _utterance;
    _utterance = null;
    if (c != null && !c.isCompleted) c.complete();
  }

  /// The voice for [lang], chosen once per language.
  Future<VoiceChoice> choiceFor(String lang) async {
    if (spokenLog != null) return debugChoice ?? const VoiceChoice(voice: null, locale: 'te-IN', reason: 'test', speaksTelugu: true);
    final cached = _choice[lang];
    if (cached != null) return cached;
    await _engine();
    final c = selectVoice(_voices, uiLang: lang, ios: defaultTargetPlatform == TargetPlatform.iOS);
    if (_voices.isNotEmpty) _choice[lang] = c; // an empty list may be a slow engine: ask again next time
    choices.value = Map.unmodifiable(_choice);
    debugPrint('KALPAM_VOICE lang=$lang platform=${defaultTargetPlatform.name} voices=${_voices.length} chosen=$c');
    if (kDebugMode || kProfileMode) {
      final indian = _voices.where((v) => (v['locale'] ?? '').toLowerCase().replaceAll('_', '-').contains('-in')).toList();
      debugPrint('KALPAM_VOICES_IN ${indian.map((v) => '${v['name']}|${v['locale']}|${v['gender'] ?? '-'}|${v['quality'] ?? '-'}|${v['features'] ?? '-'}').join('; ')}');
    }
    return c;
  }

  Future<void> _use(FlutterTts t, String lang) async {
    if (_activeLang == lang) return;
    final c = await choiceFor(lang);
    await t.setLanguage(c.locale);
    if (c.voice != null) await t.setVoice(c.voice!);
    await t.setSpeechRate(Delivery.rate);
    await t.setPitch(Delivery.pitch);
    _activeLang = lang;
  }

  /// Speaks [text] and completes when it has been spoken (or stopped).
  Future<void> speak(String text, {required String lang}) async {
    if (!enabled || text.trim().isEmpty) return;
    if (spokenLog != null) {
      spokenLog!.add(text);
      return;
    }
    if (!deviceTts) return;
    try {
      debugEngineCalls++;
      final t = await _engine();
      if (t == null) return;
      await stop();
      await _use(t, lang);
      await _say(t, text);
    } catch (_) {
      _done();
    }
  }

  Future<void> _say(FlutterTts t, String text) async {
    final c = _utterance = Completer<void>();
    speaking.value = true;
    await t.speak(text);
    // Completion arrives through the handlers; a generous timeout keeps a
    // lost callback from stalling a chant.
    final words = text.split(RegExp(r'\s+')).length;
    await c.future.timeout(Duration(seconds: 6 + words * 2), onTimeout: _done);
  }

  /// The ONE device-voice line allowed while [deviceTts] is off (founder
  /// decision, 28 Nov 2026): the devotee's filled gotram-and-name phrase in
  /// the Sankalpam pause, in a MALE TELUGU device voice on Android
  /// ([selectMaleTeluguVoice]). Never spoken on iOS (no male Telugu voice;
  /// the founder ruled out an English voice reading it): the screen shows it
  /// and the devotee says it. Never imitates Guruswamy.
  Future<void> speakSankalpamName(String te) async {
    if (!enabled || te.trim().isEmpty) return;
    if (spokenLog != null) {
      spokenLog!.add(te);
      return;
    }
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      debugEngineCalls++;
      final t = await _engine();
      if (t == null) return;
      final c = selectMaleTeluguVoice(_voices);
      debugPrint('KALPAM_VOICE sankalpam name line: ${c ?? 'no male te-IN voice: shown, not spoken'}');
      if (c == null) return;
      await stop();
      await t.setLanguage(c.locale);
      if (c.voice != null) await t.setVoice(c.voice!);
      await t.setSpeechRate(Delivery.rate);
      await t.setPitch(Delivery.pitch);
      _activeLang = null;
      await _say(t, te);
    } catch (_) {
      _done();
    }
  }

  /// The text to speak for [line]: the Telugu script when the voice reads
  /// Telugu, else the transliteration.
  Future<String> textFor(TextLine line, {required String lang}) async {
    final c = await choiceFor(lang);
    if (c.speaksTelugu || line.translit.trim().isEmpty) return line.script;
    return line.translit;
  }

  /// Speaks one chant line / archana name in the right script.
  Future<void> speakLine(TextLine line, {required String lang}) async =>
      speak(await textFor(line, lang: lang), lang: lang);

  Future<void> stop() async {
    if (spokenLog != null) {
      speaking.value = false;
      return;
    }
    try {
      await _tts?.stop();
    } catch (_) {}
    _done();
  }
}
