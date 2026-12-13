import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';

import 'audio_program.dart';
import 'sequence_program.dart';

export 'sequence_program.dart' show SequencePlayer, debugSequencePlayer;

/// The one audio service for all app audio (bhajans, chant-along, spoken
/// chanting, ritual audio). Built on audio_service + just_audio:
///
/// * iOS: `audio` background mode + a playback audio session (spoken-audio
///   mode, no mixWithOthers) so Kalpam is the Now Playing app; lock-screen
///   play/pause, next/previous, seek bar, title, god/pack and the app icon.
/// * Android: audio_service's foreground media service + media session; the
///   same controls on the lock screen and in the notification.
/// * Calls / Siri / other apps: pause on interruption, resume after.
/// * Unplugged headphones: pause.
///
/// The media notification belongs to audio_service, not to the reminder
/// notifications, so the NotificationGate (no pushes during a pooja) never
/// touches it: the gate only cancels *pending* scheduled reminders.
class KalpamAudio extends BaseAudioHandler with SeekHandler {
  KalpamAudio._();

  static KalpamAudio instance = KalpamAudio._();

  /// True once the platform service is running (false in tests / web).
  static bool systemControls = false;

  AudioProgram? _program;
  AudioProgram? get program => _program;
  Uri? _art;
  int _lastLine = -1;
  bool _lastPlaying = false;
  bool _interrupted = false;
  final List<StreamSubscription<Object?>> _subs = [];

  /// Starts the platform service. Never throws: without it the app still
  /// plays in the foreground.
  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      final session = await AudioSession.instance;
      await session.configure(
        const AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.playback,
          avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.allowBluetooth,
          avAudioSessionMode: AVAudioSessionMode.spokenAudio,
          avAudioSessionRouteSharingPolicy: AVAudioSessionRouteSharingPolicy.defaultPolicy,
          avAudioSessionSetActiveOptions: AVAudioSessionSetActiveOptions.none,
          androidAudioAttributes: AndroidAudioAttributes(contentType: AndroidAudioContentType.speech, usage: AndroidAudioUsage.media),
          androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
          androidWillPauseWhenDucked: false,
        ),
      );
      instance._listenSession(session);
      instance = await AudioService.init(
        builder: () => instance,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.kalpamapp.kalpam.playback',
          androidNotificationChannelName: 'Pooja audio',
          androidNotificationChannelDescription: 'Lock-screen controls for chanting, bhajans and pooja audio',
          androidNotificationIcon: 'drawable/ic_stat_kalpam',
          androidNotificationOngoing: false,
          androidStopForegroundOnPause: false,
          notificationColor: Color(0xFF5E1224),
          fastForwardInterval: Duration(seconds: 10),
          rewindInterval: Duration(seconds: 10),
        ),
      );
      systemControls = true;
      await instance._prepareArt();
    } catch (e) {
      debugPrint('KALPAM_AUDIO service unavailable: $e');
    }
  }

  // ------------------------------------------------------ interruptions
  //
  // Founder's interruption fix (29 Nov 2026): a call pauses whatever plays
  // (ritual, pooja, bhajans) and it comes back BY ITSELF when the call ends,
  // on any end type, when Kalpam paused it; a notification ping only dips
  // the volume for a moment and never pauses. Playback never stays silent
  // after an interruption: with no resume hint it resumes anyway, because
  // the devotee started this audio.

  /// Players outside [program] that must pause and resume with it (the
  /// pooja's Guruswamy voice).
  static final Set<Interruptible> interruptibles = {};

  /// Timestamped interruption log (`KALPAM_INTERRUPT`, playback proof).
  static final List<String> interruptLog = [];
  static final _iclock = Stopwatch()..start();
  static void _ilog(String line) {
    final s = 'KALPAM_INTERRUPT +${_iclock.elapsedMilliseconds}ms t=${DateTime.now().toIso8601String()} $line';
    interruptLog.add(s);
    debugPrint(s);
  }

  bool _resumeProgram = false;
  List<Interruptible> _resumeVoices = const [];
  Timer? _watchdog;
  Timer? _retry;

  /// True while Kalpam is paused by a call or a ping (not by the devotee).
  bool get interrupted => _interrupted;

  void _listenSession(AudioSession session) {
    _subs.add(session.interruptionEventStream.listen((e) => onInterruption(begin: e.begin, type: e.type.name, source: 'system')));
    _subs.add(session.becomingNoisyEventStream.listen((_) => unawaited(pause())));
    WidgetsBinding.instance.addObserver(_LifecycleResume(this));
  }

  /// One interruption event. [type] is `pause` (a call or another app),
  /// `duck` (a notification ping) or `unknown` (no hint from the system).
  /// Public so the playback proof can simulate a call and a ping.
  void onInterruption({required bool begin, required String type, String source = 'simulated'}) {
    if (type == 'duck') {
      _duck(begin, source);
      return;
    }
    if (begin) {
      final program = _program?.playing ?? false;
      final voices = [
        for (final v in interruptibles)
          if (v.playingNow) v,
      ];
      if (_interrupted) {
        _ilog('begin $type ($source): already paused');
        return;
      }
      if (!program && voices.isEmpty) {
        _ilog('begin $type ($source): nothing playing');
        return;
      }
      _interrupted = true;
      _resumeProgram = program;
      _resumeVoices = voices;
      _ilog(
        'begin $type ($source): PAUSED ${program ? _program!.id : ''}${voices.isEmpty ? '' : ' +pooja voice'} '
        'at ${(_program?.position ?? Duration.zero).inMilliseconds}ms',
      );
      if (program) unawaited(_program!.pause());
      for (final v in voices) {
        unawaited(v.pauseForInterruption());
      }
      _watchdog?.cancel();
    } else {
      if (_ducked) _duck(false, source);
      _resumeAfter('end $type ($source)');
    }
  }

  /// Volume while a ping sounds.
  static const duckVolume = 0.3;
  bool _ducked = false;
  Timer? _duckWatchdog;

  /// True while a ping has the volume dipped.
  bool get ducked => _ducked;

  void _duck(bool on, String source) {
    if (on == _ducked) {
      _ilog('${on ? 'begin' : 'end'} duck ($source): ${on ? 'already dipped' : 'not dipped'}');
      return;
    }
    _ducked = on;
    _duckWatchdog?.cancel();
    final v = on ? duckVolume : 1.0;
    unawaited(_program?.setVolume(v));
    for (final x in interruptibles) {
      unawaited(x.setVolume(v));
    }
    _ilog(
      on
          ? 'begin duck ($source): DIPPED to $duckVolume, still playing at ${(_program?.position ?? Duration.zero).inMilliseconds}ms'
          : 'end duck ($source): volume back to 1.0, playing=${_program?.playing ?? false}',
    );
    // A ping never holds the volume down for more than a few seconds,
    // even if the system forgets to say it is over.
    if (on) _duckWatchdog = Timer(const Duration(seconds: 4), () => _duck(false, 'no end signal'));
  }

  void _resumeAfter(String why) {
    if (!_interrupted) return;
    _watchdog?.cancel();
    _retry?.cancel();
    // A breath before the voice comes back.
    _retry = Timer(const Duration(milliseconds: 600), () => unawaited(_resume(why, 0)));
  }

  Future<void> _resume(String why, int attempt) async {
    if (!_interrupted) return;
    var active = true;
    try {
      if (!kIsWeb && systemControls) active = await (await AudioSession.instance).setActive(true);
    } catch (_) {
      active = false;
    }
    if (!active) {
      // Still in the call (the system refuses the audio): try again shortly.
      if (attempt < 600) _retry = Timer(const Duration(seconds: 1), () => unawaited(_resume(why, attempt + 1)));
      if (attempt == 0) _ilog('resume waiting: audio still held by the system ($why)');
      return;
    }
    _interrupted = false;
    if (_resumeProgram) await _program?.play();
    for (final v in _resumeVoices) {
      await v.resumeAfterInterruption();
    }
    _ilog('RESUMED automatically ($why) at ${(_program?.position ?? Duration.zero).inMilliseconds}ms');
    _resumeProgram = false;
    _resumeVoices = const [];
  }

  /// Back in the app after an interruption with no end signal: resume.
  void _onAppResumed() {
    if (_interrupted) _resumeAfter('app back in front (no end signal)');
  }

  /// The app icon for the lock screen / notification art.
  Future<void> _prepareArt() async {
    try {
      final data = await rootBundle.load('assets/brand/now-playing.png');
      final f = File('${Directory.systemTemp.path}/kalpam-now-playing.png');
      await f.writeAsBytes(data.buffer.asUint8List(), flush: true);
      _art = f.uri;
    } catch (_) {}
  }

  /// Makes [p] the program the system controls drive. The previous one is
  /// stopped.
  Future<void> attach(AudioProgram p) async {
    if (identical(_program, p)) return;
    final old = _program;
    if (old != null) await detach(old);
    _program = p;
    _lastLine = -1;
    p.addListener(_changed);
    queue.add([for (final (i, t) in p.queueTitles.indexed) MediaItem(id: '${p.id}#$i', title: t, artist: p.artist, album: p.title)]);
    _broadcast(force: true);
  }

  /// Stops [p] (screen closed).
  Future<void> detach(AudioProgram p) async {
    if (!identical(_program, p)) return;
    p.removeListener(_changed);
    await p.stop();
    _program = null;
    playbackState.add(playbackState.value.copyWith(playing: false, processingState: AudioProcessingState.idle));
  }

  void _changed() {
    final p = _program;
    if (p == null) return;
    _broadcast();
  }

  void _broadcast({bool force = false}) {
    final p = _program;
    if (p == null) return;
    final lineChanged = p.queueIndex != _lastLine;
    final playChanged = p.playing != _lastPlaying;
    if (!force && !lineChanged && !playChanged) return;
    _lastLine = p.queueIndex;
    _lastPlaying = p.playing;
    mediaItem.add(
      MediaItem(
        id: '${p.id}#${p.queueIndex}',
        title: p.title,
        artist: p.artist,
        album: p.detail,
        displayTitle: p.title,
        displaySubtitle: p.artist,
        displayDescription: p.detail,
        duration: p.duration,
        artUri: _art,
      ),
    );
    playbackState.add(
      PlaybackState(
        controls: [
          if (p is SequenceProgram) MediaControl.rewind else MediaControl.skipToPrevious,
          if (p.playing) MediaControl.pause else MediaControl.play,
          if (p is SequenceProgram) MediaControl.fastForward else MediaControl.skipToNext,
        ],
        systemActions: {
          MediaAction.seek,
          MediaAction.skipToQueueItem,
          MediaAction.setRepeatMode,
          if (p is SequenceProgram) ...{MediaAction.rewind, MediaAction.fastForward},
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: p.finished ? AudioProcessingState.completed : AudioProcessingState.ready,
        playing: p.playing,
        updatePosition: p.position,
        bufferedPosition: p.duration,
        speed: 1,
        queueIndex: p.queueIndex,
        repeatMode: switch (p.repeat) {
          Repeat.none => AudioServiceRepeatMode.none,
          Repeat.one => AudioServiceRepeatMode.one,
          Repeat.all => AudioServiceRepeatMode.all,
        },
      ),
    );
  }

  // ------------------------------------------------ system / UI controls

  @override
  Future<void> play() async {
    _interrupted = false;
    _watchdog?.cancel();
    _retry?.cancel();
    await _program?.play();
  }

  @override
  Future<void> pause() async {
    await _program?.pause();
  }

  @override
  Future<void> stop() async {
    await _program?.pause();
    await super.stop();
  }

  @override
  Future<void> skipToNext() async => _program?.next();
  @override
  Future<void> skipToPrevious() async => _program?.previous();
  @override
  Future<void> skipToQueueItem(int index) async => _program?.skipTo(index);

  @override
  Future<void> seek(Duration position) async {
    await _program?.seek(position);
    _broadcast(force: true);
  }

  /// Lock-screen ±10 s on a ritual / Daily Pooja step (within the step).
  @override
  Future<void> fastForward() async {
    final p = _program;
    if (p is SequenceProgram) await p.seekBy(const Duration(seconds: 10));
    _broadcast(force: true);
  }

  @override
  Future<void> rewind() async {
    final p = _program;
    if (p is SequenceProgram) await p.seekBy(const Duration(seconds: -10));
    _broadcast(force: true);
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    final p = _program;
    if (p == null) return;
    p.repeat = switch (repeatMode) {
      AudioServiceRepeatMode.none => Repeat.none,
      AudioServiceRepeatMode.one => Repeat.one,
      AudioServiceRepeatMode.all || AudioServiceRepeatMode.group => Repeat.all,
    };
    _broadcast(force: true);
  }

  /// Test / capture hook: what the lock screen shows now.
  String debugNowPlaying() {
    final p = _program;
    if (p == null) return 'idle';
    return '${p.title} | ${p.artist} | ${p.detail} | ${p.queueIndex + 1}/${p.queueTitles.length} | '
        '${p.playing ? 'playing' : 'paused'} | ${p.position.inSeconds}s/${p.duration.inSeconds}s';
  }
}

/// Something that plays outside the current program and must pause for a
/// call and resume after it (the pooja's Guruswamy voice).
abstract class Interruptible {
  bool get playingNow;

  /// A ping: 1.0 normal, [KalpamAudio.duckVolume] while it sounds.
  Future<void> setVolume(double v);
  Future<void> pauseForInterruption();
  Future<void> resumeAfterInterruption();
}

class _LifecycleResume with WidgetsBindingObserver {
  _LifecycleResume(this.audio);
  final KalpamAudio audio;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) audio._onAppResumed();
  }
}

/// just_audio for a recording. Interruptions are handled centrally above.
class JustAudioTrack implements TrackPlayer {
  final _p = AudioPlayer(handleInterruptions: false);
  @override
  Future<Duration?> load(String assetPath) => _p.setAudioSource(AudioSource.asset(assetPath));
  @override
  Future<void> play() async => unawaited(_p.play());
  @override
  Future<void> pause() => _p.pause();
  @override
  Future<void> seek(Duration d) => _p.seek(d);
  @override
  Future<void> setVolume(double v) => _p.setVolume(v);
  @override
  Duration get position => _p.position;
  @override
  Duration? get duration => _p.duration;
  @override
  bool get completed => _p.processingState == ProcessingState.completed;
  @override
  Future<void> dispose() => _p.dispose();
}

/// Test seam: replaces the recording player (widget / integration tests).
TrackPlayer Function()? debugRecordingPlayer;

/// Recording players for programs (null on web previews).
TrackPlayer Function()? get recordingPlayer => debugRecordingPlayer ?? (kIsWeb ? null : JustAudioTrack.new);

/// just_audio for a streamed recording (the weekly Ghanta Naadam brief
/// MP3, hosted with the website). Same contract as [JustAudioTrack];
/// only the source differs. Interruptions are handled centrally above.
class JustAudioUrlTrack implements TrackPlayer {
  final _p = AudioPlayer(handleInterruptions: false);
  @override
  Future<Duration?> load(String url) => _p.setAudioSource(AudioSource.uri(Uri.parse(url)));
  @override
  Future<void> play() async => unawaited(_p.play());
  @override
  Future<void> pause() => _p.pause();
  @override
  Future<void> seek(Duration d) => _p.seek(d);
  @override
  Future<void> setVolume(double v) => _p.setVolume(v);
  @override
  Duration get position => _p.position;
  @override
  Duration? get duration => _p.duration;
  @override
  bool get completed => _p.processingState == ProcessingState.completed;
  @override
  Future<void> dispose() => _p.dispose();
}

/// Test seam: replaces the streamed-recording player.
TrackPlayer Function()? debugUrlTrackPlayer;

/// Streamed-recording players (null on web previews).
TrackPlayer Function()? get urlTrackPlayer => debugUrlTrackPlayer ?? (kIsWeb ? null : JustAudioUrlTrack.new);

/// just_audio's gapless playlist for a [SequenceProgram]: every segment is
/// prepared up front, so each join is preloaded; loop and shuffle are off.
class JustAudioSequence implements SequencePlayer {
  final _p = AudioPlayer(handleInterruptions: false);
  @override
  Future<void> load(List<String> assets) async {
    await _p.setLoopMode(LoopMode.off);
    await _p.setShuffleModeEnabled(false);
    await _p.setAudioSources([for (final a in assets) AudioSource.asset(a)], preload: true);
  }

  @override
  Future<void> play() async => unawaited(_p.play());
  @override
  Future<void> pause() => _p.pause();
  @override
  Future<void> seek(Duration position, {int? index}) => _p.seek(position, index: index);
  @override
  Future<void> setVolume(double v) => _p.setVolume(v);
  @override
  int get index => _p.currentIndex ?? 0;
  @override
  Duration get position => _p.position;
  @override
  Duration? durationOf(int i) {
    final s = _p.sequence;
    if (i < 0 || i >= s.length) return null;
    return s[i].duration ?? (i == index ? _p.duration : null);
  }

  @override
  bool get completed => _p.processingState == ProcessingState.completed;
  @override
  Future<void> dispose() => _p.dispose();
}

/// The gapless player for sequences (null on web previews).
SequencePlayer Function()? get sequencePlayer => debugSequencePlayer ?? (kIsWeb ? null : JustAudioSequence.new);
