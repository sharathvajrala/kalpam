/// What the Kalpam audio service plays: a chant (stotra, archana names,
/// Sankalpam phrases) or a playlist of them (bhajans).
///
/// Programs are driven by a wall-clock [Timer], never by a Flutter frame
/// ticker, so line sync, the japa counter, queue auto-advance and repeat
/// modes keep running while the phone is locked or the app is in the
/// background. Screens only listen and render; on return they show
/// whatever line and count the program is on.
///
/// A chant plays its bundled recording when there is one (line sync from
/// the audio position), else the TTS placeholder voice reads each line,
/// waits for it to finish, breathes ([Delivery]) and moves on.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../chant/chant_engine.dart';
import '../content/localized.dart';
import '../content/models.dart';
import '../voice/voice_guide.dart';
import 'voice_select.dart';

enum Repeat { none, one, all }

/// The founder's repetition guard (29 Nov 2026), enforced in code: an audio
/// file enters a session's queue AT MOST ONCE. Every refused attempt is
/// logged (`KALPAM_REPEAT_BLOCKED`), so a repeat shows up in the playback
/// proof before a build ships.
class QueueGuard {
  QueueGuard(this.session);
  final String session;
  final Map<String, Object?> _seen = {};
  final Set<String> _second = {};

  /// Files the founder placed at two positions of one flow (29 Nov 2026;
  /// Venkateswara's Edu Kondala call added 4 Dec 2026). A file is matched
  /// by the last segment of the string that names it, so a recording known
  /// by two names — its asset file and its manifest id — carries both;
  /// both names below are the ONE Edu Kondala recording, nothing else.
  static const founderRepeats = {
    'ayyappa-saranam-x3-guruswamy.mp3',
    'ganapathy-moola-mantram-guruswamy.mp3',
    'venkateswara-edu-kondala-guruswamy.mp3',
    'audio.gs.venkateswara.edu_kondala',
    // Satyanarayana (7 Dec 2026, SATYANARAYANA-INSTR-GAPS.md): the one
    // dhyanam instruction serves both dhyanam points of the vratam —
    // before the opening Dhyanam sloka and again at Shodashopachara 1.
    // Exactly two plays, like the founder repeats above.
    'satyanarayana-instr-dhyanam-guruswamy.mp3',
    'audio.gs.satyanarayana.instr_dhyanam',
  };

  /// A recording the vidhi itself prescribes at several positions of one
  /// flow: the Satyanarayana chapter naivedyam is offered after EACH of
  /// the five katha chapters — the same Guruswamy offering five times is
  /// the rite itself, not a repeat (founder wiring rule, 5 Dec 2026: it
  /// is the sole repeated recording in that flow, every other clip plays
  /// exactly once). Matched by manifest id or file name, like
  /// [founderRepeats]; unlike them it is not capped at two plays.
  static const vidhiRepeats = {
    'audio.gs.satyanarayana.chapter_naivedya',
    'satyanarayana-chapter-naivedya-guruswamy.mp3',
  };

  /// Every refusal in this app run (playback proof).
  static final List<String> log = [];

  /// True the first time [file] is queued in this session. [slot] lets the
  /// same queue entry restart (a resumed or re-entered step) without
  /// counting as a second entry; any other second attempt is refused.
  bool admit(String file, {Object? slot}) {
    if (!_seen.containsKey(file)) {
      _seen[file] = slot;
      return true;
    }
    if (slot != null && _seen[file] == slot) return true;
    // The founder's own repeats (29 Nov 2026), each at most twice: Ayyappa's
    // saranam x3 opens his Sankalpam AND his Archana, and Ganesha's moola
    // mantram opens his Archana AND is Wednesday's after-Archana song.
    // Venkateswara's Edu Kondala call (founder, 4 Dec 2026) sounds
    // immediately before AND immediately after his Archana. A third play
    // of any of them is refused below like any other repeat.
    final name = file.split('/').last;
    if (vidhiRepeats.contains(name)) {
      final s = 'KALPAM_REPEAT_VIDHI $session $file (prescribed by the vidhi at this position)';
      log.add(s);
      debugPrint(s);
      return true;
    }
    if (founderRepeats.contains(name) && !_second.contains(file)) {
      _second.add(file);
      final s = 'KALPAM_REPEAT_FOUNDER $session $file (second position, founder decision)';
      log.add(s);
      debugPrint(s);
      return true;
    }
    final s = 'KALPAM_REPEAT_BLOCKED $session $file (already queued${_seen[file] == null ? '' : ' at ${_seen[file]}'})';
    log.add(s);
    debugPrint(s);
    return false;
  }

  /// [items] with every later duplicate (same [fileOf]) dropped and logged.
  static List<T> once<T>(String session, List<T> items, String Function(T) fileOf) {
    final g = QueueGuard(session);
    return [
      for (final x in items)
        if (g.admit(fileOf(x))) x,
    ];
  }
}

/// Spoken placeholder voice (VoiceGuide in the app, a fake in tests).
abstract class Speaker {
  Future<void> line(TextLine line, {required String lang});
  Future<void> stop();
}

class GuideSpeaker implements Speaker {
  const GuideSpeaker();
  @override
  Future<void> line(TextLine line, {required String lang}) => VoiceGuide.instance.speakLine(line, lang: lang);
  @override
  Future<void> stop() => VoiceGuide.instance.stop();
}

/// One recording (just_audio in the app, a fake in tests).
abstract class TrackPlayer {
  Future<Duration?> load(String assetPath);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration d);

  /// 1.0 normal; a notification ping dips it for a moment.
  Future<void> setVolume(double v);
  Duration get position;

  /// The recording's length once loaded (null before or when unknown).
  Duration? get duration;
  bool get completed;
  Future<void> dispose();
}

abstract class AudioProgram extends ChangeNotifier {
  String get id;
  String get title;

  /// God / pack name (lock screen subtitle).
  String get artist;

  /// Small line under the title (the current line or name).
  String get detail;

  List<String> get queueTitles;
  int get queueIndex;
  bool get playing;
  bool get finished;
  Duration get position;
  Duration get duration;

  Repeat get repeat;
  set repeat(Repeat r);

  /// A notification ping dips the volume (never pauses): 1.0 is normal.
  Future<void> setVolume(double v) async {}

  /// Called once when the program ends (not on loop).
  VoidCallback? onFinished;

  Future<void> play();
  Future<void> pause();
  Future<void> next();
  Future<void> previous();
  Future<void> skipTo(int index);
  Future<void> seek(Duration d);

  /// Stops for good (screen closed).
  Future<void> stop();
}

/// A chant: [engine] lines spoken by the placeholder voice, or synced to a
/// bundled recording ([recordingAsset]).
class ChantProgram extends AudioProgram {
  ChantProgram({
    required this.id,
    required this.engine,
    required this.title,
    required this.artist,
    required this.lang,
    this.recordingAsset,
    this.lineCues,
    this.pauseAfterLine = Delivery.linePause,
    Speaker? speaker,
    TrackPlayer Function()? player,
    this.tick = const Duration(milliseconds: 60),
  }) : speaker = speaker ?? const GuideSpeaker(),
       _playerFactory = player {
    engine.voiceDriven = recordingAsset == null;
    engine.onLineStart = recordingAsset == null ? (l, i) => _speak(l) : null;
    engine.addListener(_onEngine);
  }

  @override
  Future<void> setVolume(double v) async => _player?.setVolume(v);

  @override
  final String id;
  final ChantEngine engine;
  @override
  final String title;
  @override
  final String artist;
  final String lang;
  final String? recordingAsset;

  /// This rendition's own measured line cues, (startMs, endMs) per line,
  /// when the recording is an alternate rendition whose timing differs
  /// from the pack lines' `tSung` (measured for the primary). Null for the
  /// primary rendition: the lines' own cues rule.
  final List<(int, int)>? lineCues;
  final Duration pauseAfterLine;
  final Speaker speaker;
  final TrackPlayer Function()? _playerFactory;
  final Duration tick;

  TrackPlayer? _player;
  Duration? _trackDuration;
  Timer? _clock;
  final _watch = Stopwatch();
  int _token = 0;
  Repeat _repeat = Repeat.none;
  bool _finishedReported = false;
  bool _disposed = false;

  bool get usesRecording => recordingAsset != null;

  @override
  String get detail => engine.lines.isEmpty ? '' : (engine.line.translit.isNotEmpty ? engine.line.translit : engine.line.script);

  @override
  List<String> get queueTitles => [for (final l in engine.lines) l.translit.isNotEmpty ? l.translit : l.script];

  @override
  int get queueIndex => engine.lineIndex;
  @override
  bool get playing => engine.playing;
  @override
  bool get finished => engine.finished;

  @override
  Repeat get repeat => _repeat;
  @override
  set repeat(Repeat r) {
    _repeat = r;
    notifyListeners();
  }

  // ------------------------------------------------------------ timeline

  /// Real line starts (seconds) in the recording, or null (estimate):
  /// 0. this rendition carries its own measured cues ([lineCues], an
  ///    alternate rendition timed from itself);
  /// 1. every line carries a measured cue (`tSung`, e.g. the Chalisa);
  /// 2. a verified verse-form text (every line knows its verse, e.g.
  ///    Harivarasanam): the verses share the recording evenly and the lines
  ///    of a verse share its span evenly (Puppy's rule: pace by verse,
  ///    never guess per line).
  /// Build-21 R1: real cues win over the syllable estimate.
  List<double>? get cueStarts {
    if (!usesRecording || engine.lines.isEmpty) return null;
    if (_cueStarts != null) return _cueStarts;
    final own = lineCues;
    if (own != null && own.length == engine.lines.length) return _cueStarts = [for (final c in own) c.$1 / 1000];
    final ls = engine.lines;
    if (ls.every((l) => l.tSung != null)) return _cueStarts = [for (final l in ls) l.tSung!.$1 / 1000];
    final total = _trackDuration;
    if (total == null || !ls.every((l) => l.verse != null)) return null;
    final verses = ls.map((l) => l.verse!).toSet().toList()..sort();
    final span = total.inMilliseconds / 1000 / verses.length;
    final out = <double>[];
    for (final (vi, v) in verses.indexed) {
      final inVerse = ls.where((l) => l.verse == v).length;
      for (var k = 0; k < inVerse; k++) {
        out.add(vi * span + k * span / inVerse);
      }
    }
    return _cueStarts = out;
  }

  List<double>? _cueStarts;

  double _cueEnd(int i) {
    final c = _cueStarts!;
    if (i + 1 < c.length) return c[i + 1];
    final total = _trackDuration;
    final cueEnd = lineCues?[i].$2 ?? engine.lines[i].tSung?.$2;
    // A measured end wins: a recording can go on past the text on screen
    // (the Sai Ashtottaram's 16 shown names inside its 108-name cycle).
    if (cueEnd != null) return cueEnd / 1000;
    return total != null ? total.inMilliseconds / 1000 : c[i] + engine.lineDuration(i);
  }

  void _applyCueTiming() {
    final c = cueStarts;
    engine.timing = c == null ? null : [for (var i = 0; i < c.length; i++) (_cueEnd(i) - c[i]).clamp(0.2, 600.0)];
  }

  double _lineSeconds(int i) {
    if (cueStarts != null) return _cueEnd(i) - _cueStarts![i];
    final d = engine.lineDuration(i);
    if (!usesRecording || _trackDuration == null) return d;
    final total = [for (var k = 0; k < engine.lines.length; k++) engine.lineDuration(k)].fold<double>(0, (a, b) => a + b);
    return d / total * _trackDuration!.inMilliseconds / 1000;
  }

  double _startOf(int line) {
    final c = cueStarts;
    if (c != null) return line < c.length ? c[line] : _cueEnd(c.length - 1);
    var s = 0.0;
    for (var k = 0; k < line; k++) {
      s += _lineSeconds(k) * (usesRecording ? 1 : engine.repeat);
    }
    return s;
  }

  @override
  Duration get duration {
    if (usesRecording && _trackDuration != null) return _trackDuration!;
    return Duration(milliseconds: (_startOf(engine.lines.length) * 1000).round());
  }

  @override
  Duration get position {
    if (usesRecording && _player != null) return _player!.position;
    if (engine.finished) return duration;
    final s = _startOf(engine.lineIndex) + engine.repeatIndex * _lineSeconds(engine.lineIndex) + engine.elapsedInLine;
    return Duration(milliseconds: (s * 1000).round());
  }

  int _lineAt(double seconds) {
    for (var i = 0; i < engine.lines.length; i++) {
      if (seconds < _startOf(i + 1)) return i;
    }
    return engine.lines.length - 1;
  }

  // ------------------------------------------------------------ voice

  Timer? _breath;

  /// The breath after a line (a cancellable timer, so nothing is left
  /// pending when the chant stops).
  Future<void> _breathe() {
    final c = Completer<void>();
    _breath?.cancel();
    _breath = Timer(pauseAfterLine, c.complete);
    return c.future;
  }

  Future<void> _speak(TextLine l) async {
    final token = ++_token;
    await speaker.line(l, lang: lang);
    if (token != _token || !engine.playing) return;
    await _breathe();
    if (token != _token || !engine.playing) return;
    if (_repeat == Repeat.one) {
      // Repeat this line / name until the devotee moves on.
      if (engine.countRepeatsOnMala) engine.japa.tap();
      engine.restartRepetition();
      unawaited(_speak(engine.line));
      return;
    }
    engine.completeRepetition();
  }

  Future<void> _silence() async {
    _token++;
    _breath?.cancel();
    await speaker.stop();
  }

  // ------------------------------------------------------------ clock

  void _startClock() {
    _clock?.cancel();
    _watch
      ..reset()
      ..start();
    _clock = Timer.periodic(tick, (_) => _onTick());
  }

  void _stopClock() {
    _clock?.cancel();
    _clock = null;
    _watch.stop();
  }

  void _onTick() {
    final dt = _watch.elapsedMicroseconds / 1e6;
    _watch
      ..reset()
      ..start();
    if (!usesRecording) {
      engine.advance(dt.clamp(0, 0.5));
      return;
    }
    final p = _player;
    if (p == null) return;
    if (p.completed) {
      _recordingEnded();
      return;
    }
    final s = p.position.inMilliseconds / 1000;
    final i = _lineAt(s);
    engine.syncTo(i, (s - _startOf(i)).clamp(0, double.infinity));
  }

  /// Plays of the recording asked for (the ×11 / ×21 / ×108 selector, in
  /// Bhajans and in the Grantham chant player alike); null plays once or
  /// loops per [repeat]. [pass] is the one sounding now.
  int? maxPasses;
  int pass = 1;
  bool _looping = false;

  Future<void> _recordingEnded() async {
    if (_looping) return;
    final again = maxPasses != null ? pass < maxPasses! : _repeat != Repeat.none;
    if (again) {
      // Seamless: the same loaded track goes back to its start at once.
      _looping = true;
      try {
        await _player!.seek(Duration.zero);
        pass++;
        if (engine.countRepeatsOnMala) engine.japa.tap();
        engine.syncTo(0, 0);
        await _player!.play();
        notifyListeners();
      } finally {
        _looping = false;
      }
      return;
    }
    _stopClock();
    engine.finish();
  }

  void _onEngine() {
    if (_disposed) return;
    if (engine.finished && !engine.playing) {
      _stopClock();
      if (_repeat == Repeat.all && !usesRecording) {
        scheduleMicrotask(() => play());
      } else if (!_finishedReported) {
        _finishedReported = true;
        onFinished?.call();
      }
    }
    notifyListeners();
  }

  Future<TrackPlayer?> _ensurePlayer() async {
    if (!usesRecording) return null;
    if (_player != null) return _player;
    final f = _playerFactory;
    if (f == null) return null;
    final p = f();
    _trackDuration = await p.load(recordingAsset!);
    _cueStarts = null;
    _applyCueTiming();
    return _player = p;
  }

  // ------------------------------------------------------------ controls

  @override
  Future<void> play() async {
    if (engine.lines.isEmpty || engine.playing) return;
    _finishedReported = false;
    if (usesRecording) {
      final p = await _ensurePlayer();
      if (engine.finished) {
        engine.restart();
        pass = 1; // a new run of the ×N count starts from 1
        await p?.seek(Duration.zero);
      }
      engine.play();
      await p?.play();
    } else {
      engine.play(); // speaks the current line from its start
    }
    _startClock();
  }

  @override
  Future<void> pause() async {
    if (!engine.playing) return;
    _stopClock();
    engine.pause();
    if (usesRecording) {
      await _player?.pause();
    } else {
      await _silence();
      engine.restartRepetition();
    }
  }

  Future<void> _goToLine(int i) async {
    if (engine.lines.isEmpty) return;
    final target = i.clamp(0, engine.lines.length - 1);
    if (usesRecording) {
      final p = await _ensurePlayer();
      await p?.seek(Duration(milliseconds: (_startOf(target) * 1000).round()));
      engine.syncTo(target, 0);
      return;
    }
    await _silence();
    engine.seekLine(target); // re-speaks when playing
  }

  @override
  Future<void> next() => _goToLine(engine.lineIndex + 1);
  @override
  Future<void> previous() => _goToLine(engine.lineIndex - 1);
  @override
  Future<void> skipTo(int index) => _goToLine(index);

  @override
  Future<void> seek(Duration d) async {
    if (usesRecording) {
      final p = await _ensurePlayer();
      await p?.seek(d);
      final s = d.inMilliseconds / 1000;
      final i = _lineAt(s);
      engine.syncTo(i, s - _startOf(i));
      return;
    }
    await _goToLine(_lineAt(d.inMilliseconds / 1000));
  }

  @override
  Future<void> stop() async {
    await pause();
    _stopClock();
  }

  @override
  void dispose() {
    _disposed = true;
    _stopClock();
    _token++;
    _breath?.cancel();
    engine.removeListener(_onEngine);
    unawaited(_player?.dispose());
    super.dispose();
  }
}

/// A recording with no lyrics bundled yet (a song whose words are still
/// being verified): one "line", the title, spans the whole recording.
ChantProgram recordingProgram({
  required String id,
  required String title,
  required String artist,
  required String lang,
  required String asset,
  List<TextLine> lines = const [],
  TrackPlayer Function()? player,
}) => ChantProgram(
  id: id,
  engine: ChantEngine(
    lines: lines.isNotEmpty ? lines : [TextLine(id: 'rec', script: title, translit: '', meaning: const LocalizedText({}))],
  ),
  title: title,
  artist: artist,
  lang: lang,
  recordingAsset: asset,
  player: player,
);

/// A queue of chants (bhajan playlist) with auto-advance, loop (all) and
/// repeat-one, all running in the background.
class PlaylistProgram extends AudioProgram {
  PlaylistProgram({required this.id, required this.titles, required this.artists, required this.build, int start = 0})
    : _index = start.clamp(0, titles.length - 1) {
    _load(_index);
  }

  @override
  final String id;
  final List<String> titles;
  final List<String> artists;

  /// Builds the program for item i (fresh engine each time).
  final ChantProgram Function(int i) build;

  int _index;
  late ChantProgram current;
  Repeat _repeat = Repeat.none;
  bool _finished = false;

  /// ×N selector: the current song plays N times, then everything stops
  /// (no advance). Null: loop per [repeat] until the devotee stops it.
  int? _passes;
  int? get passes => _passes;
  set passes(int? n) {
    _passes = n;
    current
      ..maxPasses = n
      ..pass = 1;
    _applyRepeat();
    notifyListeners();
  }

  /// The pass of the current song sounding now (1-based).
  int get pass => current.pass;

  /// A single song loops itself (no reload, so the join is seamless).
  /// (Recordings only; a read-aloud chant's own repeat means "this line".)
  void _applyRepeat() => current.repeat =
      current.usesRecording && _passes == null && (_repeat == Repeat.one || (_repeat == Repeat.all && titles.length == 1))
      ? Repeat.one
      : Repeat.none;

  void _load(int i) {
    _index = i;
    current = build(i)
      ..maxPasses = _passes
      ..onFinished = _itemFinished
      ..addListener(notifyListeners);
    _applyRepeat();
  }

  Future<void> _goTo(int i, {required bool autoplay}) async {
    final old = current;
    old.removeListener(notifyListeners);
    old.onFinished = null;
    await old.stop();
    old.dispose();
    _finished = false;
    _load(i);
    notifyListeners();
    if (autoplay) await current.play();
  }

  void _itemFinished() {
    // Outside the engine's own notification, so the old engine can go.
    scheduleMicrotask(() async {
      if (_passes != null) {
        // ×N done: stop here, ready to start again from this song.
        _finished = true;
        notifyListeners();
        onFinished?.call();
        return;
      }
      if (_repeat == Repeat.one) return _goTo(_index, autoplay: true);
      if (_index + 1 < titles.length) return _goTo(_index + 1, autoplay: true);
      if (_repeat == Repeat.all) return _goTo(0, autoplay: true);
      _finished = true;
      notifyListeners();
      onFinished?.call();
    });
  }

  @override
  String get title => titles[_index];
  @override
  String get artist => artists[_index];
  @override
  String get detail => current.detail;
  @override
  List<String> get queueTitles => titles;
  @override
  int get queueIndex => _index;
  @override
  bool get playing => current.playing;
  @override
  bool get finished => _finished;
  @override
  Duration get position => current.position;
  @override
  Duration get duration => current.duration;

  @override
  Repeat get repeat => _repeat;
  @override
  set repeat(Repeat r) {
    _repeat = r;
    _applyRepeat();
    notifyListeners();
  }

  @override
  Future<void> play() async {
    if (_finished) return _goTo(_passes != null ? _index : 0, autoplay: true);
    await current.play();
  }

  @override
  Future<void> pause() => current.pause();
  @override
  Future<void> setVolume(double v) => current.setVolume(v);
  @override
  Future<void> next() => _goTo((_index + 1) % titles.length, autoplay: current.playing);
  @override
  Future<void> previous() => _goTo((_index - 1 + titles.length) % titles.length, autoplay: current.playing);
  @override
  Future<void> skipTo(int index) => _goTo(index, autoplay: true);
  @override
  Future<void> seek(Duration d) => current.seek(d);
  @override
  Future<void> stop() => current.stop();

  @override
  void dispose() {
    current.removeListener(notifyListeners);
    current.dispose();
    super.dispose();
  }
}
