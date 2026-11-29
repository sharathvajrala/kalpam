import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
      await session.configure(const AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playback,
        avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.allowBluetooth,
        avAudioSessionMode: AVAudioSessionMode.spokenAudio,
        avAudioSessionRouteSharingPolicy: AVAudioSessionRouteSharingPolicy.defaultPolicy,
        avAudioSessionSetActiveOptions: AVAudioSessionSetActiveOptions.none,
        androidAudioAttributes: AndroidAudioAttributes(
          contentType: AndroidAudioContentType.speech,
          usage: AndroidAudioUsage.media,
        ),
        androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
        androidWillPauseWhenDucked: true,
      ));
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

  void _listenSession(AudioSession session) {
    _subs.add(session.interruptionEventStream.listen((e) {
      if (e.begin) {
        if (e.type == AudioInterruptionType.duck) return; // brief duck: keep going
        if (_program?.playing ?? false) {
          _interrupted = true;
          unawaited(pause());
        }
      } else {
        if (_interrupted && e.type != AudioInterruptionType.unknown) unawaited(play());
        _interrupted = false;
      }
    }));
    _subs.add(session.becomingNoisyEventStream.listen((_) => unawaited(pause())));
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
    queue.add([
      for (final (i, t) in p.queueTitles.indexed) MediaItem(id: '${p.id}#$i', title: t, artist: p.artist, album: p.title),
    ]);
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
    mediaItem.add(MediaItem(
      id: '${p.id}#${p.queueIndex}',
      title: p.title,
      artist: p.artist,
      album: p.detail,
      displayTitle: p.title,
      displaySubtitle: p.artist,
      displayDescription: p.detail,
      duration: p.duration,
      artUri: _art,
    ));
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        if (p.playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {MediaAction.seek, MediaAction.skipToQueueItem, MediaAction.setRepeatMode},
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
    ));
  }

  // ------------------------------------------------ system / UI controls

  @override
  Future<void> play() async {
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
  Duration get position => _p.position;
  @override
  bool get completed => _p.processingState == ProcessingState.completed;
  @override
  Future<void> dispose() => _p.dispose();
}

/// Test seam: replaces the recording player (widget / integration tests).
TrackPlayer Function()? debugRecordingPlayer;

/// Recording players for programs (null on web previews).
TrackPlayer Function()? get recordingPlayer => debugRecordingPlayer ?? (kIsWeb ? null : JustAudioTrack.new);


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
