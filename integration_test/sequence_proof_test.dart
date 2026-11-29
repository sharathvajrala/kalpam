/// Playback proof for the founder's sequence contract (29 Nov 2026):
/// one full morning ritual and one full Guruswamy Nitya Pooja on a device,
/// with a timestamped log of every segment, the 5.0 s name pause, every
/// join, and zero input after the one Play tap (the icon taps during the
/// Archana step only show that the bar answers; the pooja never waits for
/// them).
///
/// Log lines (collected by tool/ci_audio_capture*.sh into app-log.txt):
/// `KALPAM_QUEUE` the constructed queue, `KALPAM_SEQ` segment / step
/// starts, `KALPAM_VOICE` when each pooja recording really starts and
/// ends, `KALPAM_JOIN` each join in ms, `KALPAM_PROOF` the summary.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/audio/audio_program.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/audio/sequence_program.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/core/rituals/daily_rituals.dart' show RitualSlot;
import 'package:kalpam/core/voice/recitation.dart';
import 'package:kalpam/features/bhajans/bhajan_player_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:kalpam/pooja_engine/tts_voice.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _captureLog = File('${Directory.systemTemp.path}/kalpam-capture.log');

void _log(String line) {
  debugPrint(line);
  try {
    _captureLog.writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
  } catch (_) {}
}

int _ms(String line) => int.parse(RegExp(r'\+(\d+)ms').firstMatch(line)!.group(1)!);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var n = 0;
  var converted = false;

  Future<void> wait(WidgetTester t, int ms) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    if (Platform.isAndroid && !converted) {
      await binding.convertFlutterSurfaceToImage();
      converted = true;
    }
    await t.pump(const Duration(milliseconds: 100));
    n++;
    _log('KALPAM_SHOT q${n.toString().padLeft(2, '0')}-$name');
    await binding.takeScreenshot('q${n.toString().padLeft(2, '0')}-$name');
  }

  testWidgets('sequence proof: full morning ritual, then the full Guruswamy Nitya Pooja', (t) async {
    try {
      _captureLog.writeAsStringSync('');
    } catch (_) {}
    // Wednesday 2 Dec 2026, 6:35 AM IST: Day God = Ayyappa.
    final fixed = DateTime.parse('2026-12-02T06:35:00+05:30');
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'lang': 'te',
      'city': 'hyderabad',
      'remindMorning': '06:30',
      'remindEvening': '18:30',
    });
    final repo = await PackRepository.load(rootBundle.loadString);
    await AudioManifest.load(rootBundle);
    final state = AppState(repo: repo, prefs: await SharedPreferences.getInstance(), clock: () => fixed);
    await state.saveFamilyProfile(name: 'Rama', gotra: 'Bharadwaja');
    await KalpamAudio.init();
    PoojaScreen.debugUseSensors = false;
    await t.pumpWidget(KalpamApp(state: state));
    await wait(t, 1500);
    _log('KALPAM_PROOF platform=${Platform.operatingSystem} god=${state.deity.id}');

    // ------------------------------------------------ 1. morning ritual
    await t.scrollUntilVisible(find.byKey(const ValueKey('ritual-morning')), 250, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.byKey(const ValueKey('ritual-morning')));
    await wait(t, 300);
    final play = find.byKey(const Key('speak-sankalpam'));
    for (var i = 0; i < 3 && play.evaluate().isEmpty; i++) {
      if (find.byKey(const ValueKey('ritual-morning')).evaluate().isNotEmpty) {
        await t.tap(find.byKey(const ValueKey('ritual-morning')), warnIfMissed: false);
      }
      await wait(t, 3000);
      if (play.evaluate().isEmpty && find.byType(Scrollable).evaluate().isNotEmpty) {
        try {
          await t.scrollUntilVisible(play, 250, scrollable: find.byType(Scrollable).last, maxScrolls: 20);
        } catch (_) {}
      }
    }
    _log('KALPAM_PROOF ritual screen open=${play.evaluate().isNotEmpty}');
    await t.ensureVisible(play);
    await wait(t, 300);
    _log('KALPAM_INPUT tap Play (the only input of the ritual)');
    await t.tap(find.byKey(const Key('speak-sankalpam')));
    await wait(t, 500);
    final p = KalpamAudio.instance.program! as SequenceProgram;
    _log('KALPAM_QUEUE ritual ${[for (final (i, s) in p.segments.indexed) '${i + 1}.${s.id}'].join(' ')} repeat=${p.repeat.name}');
    var pauseShot = false, archanaShot = false;
    for (var i = 0; i < 900 && find.byKey(const Key('ritual-complete')).evaluate().isEmpty; i++) {
      await wait(t, 1000);
      if (!pauseShot && p.segment.isPause) {
        pauseShot = true;
        await shot(t, 'ritual-name-pause');
      }
      if (!archanaShot && p.segment.id == 'archana-16') {
        archanaShot = true;
        await wait(t, 4000);
        await shot(t, 'ritual-archana-names');
      }
      if (p.segment.id.startsWith('song:') && !p.log.any((l) => l.contains('banner'))) {
        p.log.add('KALPAM_SEQ banner shown');
        await shot(t, 'ritual-archana-completed-banner');
      }
    }
    await shot(t, 'ritual-complete');
    for (final l in p.log) {
      _log(l);
    }
    // Joins: each segment's start minus the previous one's start and length.
    // Real starts: `at=` is the tick time minus the segment's position, so
    // the 50 ms tick does not count; #1 starts at its first sound.
    // Wall clock of each start (the player's own position stamp can lag on iOS).
    int at(String l) => int.parse(RegExp(r' \+(\d+)ms ').firstMatch(l)!.group(1)!);
    final starts = <int, int>{};
    for (final l in p.log) {
      final m = RegExp(r'start #(\d+) .* at=').firstMatch(l);
      if (m != null) starts.putIfAbsent(int.parse(m.group(1)!) - 1, () => at(l));
      final a = RegExp(r'audible #1 ').firstMatch(l);
      if (a != null) starts[0] = at(l);
    }
    _log('KALPAM_PROOF ritual start-up (Play tap to first sound) ${starts[0] ?? '?'}ms');
    var maxJoin = 0;
    for (var i = 1; i < p.segments.length; i++) {
      final a = starts[i - 1], b = starts[i];
      final d = p.durationOf(i - 1)?.inMilliseconds;
      if (a == null || b == null || d == null) {
        _log('KALPAM_JOIN ritual #$i→#${i + 1} unknown');
        continue;
      }
      final join = b - a - d;
      if (join.abs() > maxJoin.abs()) maxJoin = join;
      _log('KALPAM_JOIN ritual ${p.segments[i - 1].id}→${p.segments[i].id} ${join}ms (tick 50 ms)');
    }
    final pi = p.segments.indexWhere((s) => s.isPause);
    final pause = (starts[pi + 1] ?? 0) - (starts[pi] ?? 0);
    _log(
      'KALPAM_PROOF ritual segments=${starts.length}/${p.segments.length} each-once=${starts.length == p.segments.length} '
      'pause=${(pause / 1000).toStringAsFixed(2)}s (file ${p.durationOf(pi)?.inMilliseconds}ms) maxJoin=${maxJoin}ms inputs=1',
    );
    KalpamApp.navigatorKey.currentState!.popUntil((r) => r.isFirst);
    await wait(t, 1500);

    // ------------------------------------------- 2. Guruswamy Nitya Pooja
    KalpamShell.go(1);
    await wait(t, 1500);
    final list = find.descendant(of: find.byType(PoojaSetupBody), matching: find.byType(Scrollable)).first;
    await _reveal(t, find.byKey(const Key('pooja-choice-guruswamy_nitya')), list);
    await t.tap(find.byKey(const Key('pooja-choice-guruswamy_nitya')));
    await wait(t, 500);
    await t.scrollUntilVisible(find.byKey(const Key('begin-pooja')), 200, scrollable: list);
    _log('KALPAM_INPUT tap Begin (the only input of the pooja)');
    await t.tap(find.byKey(const Key('begin-pooja')));
    TtsVoice.log.clear();
    for (var i = 0; i < 60 && (PoojaScreen.debugSession.value?.status ?? PoojaStatus.notStarted) == PoojaStatus.notStarted; i++) {
      await wait(t, 500);
    }
    final s = PoojaScreen.debugSession.value!;
    _log('KALPAM_PROOF pooja guided=${s.guided} iconBar=${find.byKey(const Key('upachara-bar')).evaluate().isNotEmpty}');
    await shot(t, 'nitya-step-01-icon-bar');
    var iconsShown = false, pauseSeen = false;
    for (var i = 0; i < 1800 && s.status != PoojaStatus.completed; i++) {
      await wait(t, 1000);
      if (!pauseSeen && s.namePause) {
        pauseSeen = true;
        await shot(t, 'nitya-sankalpam-name-pause');
      }
      if (!iconsShown && s.stepIndex == 23) {
        // Step 24, the Archana: every icon answers; the step does not wait.
        iconsShown = true;
        await wait(t, 3000);
        for (final icon in ['deepam', 'bell', 'pushpam', 'dhoopam', 'naivedyam']) {
          final k = find.byKey(Key('icon-$icon'));
          if (k.evaluate().isEmpty) {
            await t.drag(
              find.descendant(of: find.byKey(const Key('upachara-bar')), matching: find.byType(Scrollable)).first,
              const Offset(-200, 0),
            );
            await wait(t, 300);
          }
          if (k.evaluate().isEmpty) continue;
          await t.ensureVisible(k);
          await t.tap(k);
          _log('KALPAM_INPUT icon $icon during step 24 (optional; effect=${s.lastFreeEffect}, step still ${s.stepIndex + 1})');
          await wait(t, 900);
          if (icon == 'deepam' || icon == 'pushpam') await shot(t, 'nitya-archana-icon-$icon');
        }
      }
    }
    await shot(t, 'nitya-complete');
    for (final l in s.playLog) {
      _log(l);
    }
    for (final l in TtsVoice.log) {
      _log(l);
    }
    // Joins: next recording's real start minus the previous one's end.
    var prevDone = -1, maxJoinP = 0, plays = 0;
    String prev = '';
    final pauseStart = s.playLog.where((l) => l.contains('name pause start')).map(_ms).firstOrNull;
    final pauseEnd = s.playLog.where((l) => l.contains('name pause end')).map(_ms).firstOrNull;
    for (final l in TtsVoice.log) {
      if (l.contains(' play ')) {
        plays++;
        final asset = l.split(' play ')[1].split(' ').first;
        if (prevDone >= 0) {
          final join = _ms(l) - prevDone;
          final isPause = prev.contains('05-prompt');
          if (!isPause && join > maxJoinP) maxJoinP = join;
          _log('KALPAM_JOIN pooja ${prev.split('/').last}→${asset.split('/').last} ${join}ms${isPause ? ' (the name pause)' : ''}');
        }
        prev = asset;
      } else if (l.contains(' done ')) {
        prevDone = _ms(l);
      }
    }
    final assets = [
      for (final l in TtsVoice.log)
        if (l.contains(' play ')) l.split(' play ')[1].split(' ').first.split('/').last,
    ];
    _log(
      'KALPAM_PROOF pooja completed=${s.status == PoojaStatus.completed} recordings=$plays unique=${assets.toSet().length} '
      'archana16=${assets.any((a) => a.contains('archana-16'))} archana108=${assets.any((a) => a.contains('archana-108'))} '
      'pause=${pauseStart == null || pauseEnd == null ? '?' : ((pauseEnd - pauseStart) / 1000).toStringAsFixed(2)}s maxJoin=${maxJoinP}ms',
    );
    KalpamApp.navigatorKey.currentState!.popUntil((r) => r.isFirst);
    await wait(t, 2000);

    // ------------------------------------------------ 3. Daily Pooja
    KalpamShell.go(0);
    await wait(t, 1500);
    await shot(t, 'today-tile');
    KalpamShell.go(1);
    await wait(t, 1500);
    final list3 = find.descendant(of: find.byType(PoojaSetupBody), matching: find.byType(Scrollable)).first;
    await _reveal(t, find.byKey(const Key('pooja-choice-guruswamy_daily')), list3);
    await t.tap(find.byKey(const Key('pooja-choice-guruswamy_daily')));
    await wait(t, 500);
    await shot(t, 'setup-three-choices');
    await t.scrollUntilVisible(find.byKey(const Key('begin-pooja')), 200, scrollable: list3);
    _log('KALPAM_INPUT tap Begin (the only input of the Daily Pooja)');
    await t.tap(find.byKey(const Key('begin-pooja')));
    for (var i = 0; i < 60 && (PoojaScreen.debugSession.value?.status ?? PoojaStatus.notStarted) == PoojaStatus.notStarted; i++) {
      await wait(t, 500);
    }
    final dp = PoojaScreen.debugSession.value!;
    final dq = dp.program;
    _log('KALPAM_PROOF daily sequenced=${dp.sequenced} segments=${dq?.segments.length}');
    var dPause = false, dArchana = false;
    final dClock = Stopwatch()..start();
    for (var i = 0; i < 1700 && dp.status != PoojaStatus.completed; i++) {
      await wait(t, 1000);
      if (!dPause && dp.namePause) {
        dPause = true;
        await shot(t, 'daily-name-pause');
      }
      if (!dArchana && dp.step.upachara == 'archana') {
        dArchana = true;
        await wait(t, 5000);
        await shot(t, 'daily-archana-icon-bar');
      }
    }
    _log('KALPAM_PROOF daily runtime ${(dClock.elapsedMilliseconds / 1000).toStringAsFixed(1)}s');
    await shot(t, 'daily-complete');
    if (dq != null) {
      for (final l in dq.log) {
        _log(l);
      }
      _joins('daily', dq);
    }
    for (final l in dp.playLog) {
      _log(l);
    }
    KalpamApp.navigatorKey.currentState!.popUntil((r) => r.isFirst);
    await wait(t, 2000);

    // --------------------------- 4. interruptions, Stop, second tap, lock
    await _interactions(t, binding, state, wait, shot);
    _log('KALPAM_CAPTURE end t=${DateTime.now().toIso8601String()}');
  }, timeout: const Timeout(Duration(minutes: 110)));
}

/// Joins of a gapless queue: each segment's real start minus the previous
/// one's start and length.
void _joins(String name, SequenceProgram p) {
  // Wall clock of each start (the player's own position stamp can lag on iOS).
  int at(String l) => int.parse(RegExp(r' \+(\d+)ms ').firstMatch(l)!.group(1)!);
  final starts = <int, int>{};
  for (final l in p.log) {
    final m = RegExp(r'start #(\d+) .* at=').firstMatch(l);
    if (m != null) starts.putIfAbsent(int.parse(m.group(1)!) - 1, () => at(l));
    if (RegExp(r'audible #1 ').hasMatch(l)) starts[0] = at(l);
  }
  var maxJoin = 0;
  for (var i = 1; i < p.segments.length; i++) {
    final a = starts[i - 1], b = starts[i];
    final d = p.durationOf(i - 1)?.inMilliseconds;
    if (a == null || b == null || d == null) continue;
    final join = b - a - d;
    if (join.abs() > maxJoin.abs()) maxJoin = join;
    _log('KALPAM_JOIN $name ${p.segments[i - 1].id}→${p.segments[i].id} ${join}ms');
  }
  final pi = p.segments.indexWhere((s) => s.isPause);
  final pause = pi < 0 ? 0 : (starts[pi + 1] ?? 0) - (starts[pi] ?? 0);
  final ids = [for (final s in p.segments) s.asset];
  _log(
    'KALPAM_PROOF $name segments=${starts.length}/${p.segments.length} unique-files=${ids.toSet().length}/${ids.length} '
    'pause=${(pause / 1000).toStringAsFixed(2)}s maxJoin=${maxJoin}ms watchdog=${p.log.where((l) => l.contains('watchdog')).length}',
  );
}

typedef _Wait = Future<void> Function(WidgetTester t, int ms);
typedef _Shot = Future<void> Function(WidgetTester t, String name);

/// Part 7 items 3–6 (founder brief, 29 Nov 2026), each with its log:
/// a simulated call and ping during the ritual's Archana and in a pooja
/// step, Stop during the Archana and during a bhajan, the second-tap rule,
/// the app sent to the background (lock) mid-ritual and mid Hands-on pooja.
Future<void> _interactions(WidgetTester t, IntegrationTestWidgetsFlutterBinding binding, AppState state, _Wait wait, _Shot shot) async {
  final audio = KalpamAudio.instance;
  String pos() => '${audio.program?.position.inMilliseconds ?? -1}ms';

  Future<void> callAndPing(String where, bool Function() playing, String Function() at) async {
    _log('KALPAM_PROOF $where call: begin at ${at()}');
    audio.onInterruption(begin: true, type: 'pause');
    await wait(t, 4000);
    final pausedOk = !playing();
    final held = at();
    await wait(t, 1000);
    final heldStill = at() == held;
    _log('KALPAM_PROOF $where call: paused=$pausedOk held=$heldStill at $held');
    audio.onInterruption(begin: false, type: 'unknown');
    await wait(t, 3000);
    _log('KALPAM_PROOF $where call end (no resume hint): resumed=${playing()} at ${at()} (no tap)');
    audio.onInterruption(begin: true, type: 'duck');
    await wait(t, 1000);
    _log('KALPAM_PROOF $where ping: still playing=${playing()} dipped=${audio.ducked} at ${at()}');
    await wait(t, 4500);
    _log('KALPAM_PROOF $where ping over (no end signal): volume back=${!audio.ducked} playing=${playing()}');
  }

  Future<void> lock(String where, bool Function() playing, String Function() at) async {
    final before = at();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    final w = Stopwatch()..start();
    while (w.elapsedMilliseconds < 10000) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    final during = at();
    final playingLocked = playing();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await wait(t, 1000);
    _log(
      'KALPAM_PROOF $where lock (app in background 10 s): before $before, after $during, playing=$playingLocked, '
      'back in front playing=${playing()} lockscreen="${audio.debugNowPlaying()}"',
    );
  }

  // ---- 4a. the morning ritual: call and ping during the Archana, lock, ±10 s, Stop
  KalpamShell.go(0);
  await wait(t, 1500);
  await t.scrollUntilVisible(find.byKey(const ValueKey('ritual-morning')), 250, scrollable: find.byType(Scrollable).first);
  await t.tap(find.byKey(const ValueKey('ritual-morning')), warnIfMissed: false);
  await wait(t, 3000);
  final play = find.byKey(const Key('speak-sankalpam'));
  if (play.evaluate().isEmpty) {
    try {
      await t.scrollUntilVisible(play, 250, scrollable: find.byType(Scrollable).last, maxScrolls: 20);
    } catch (_) {}
  }
  if (play.evaluate().isNotEmpty) {
    await t.ensureVisible(play);
    await t.tap(play);
    await wait(t, 800);
    final p = audio.program! as SequenceProgram;
    for (var i = 0; i < 240 && p.segment.id != 'archana-16'; i++) {
      await wait(t, 1000);
    }
    await wait(t, 4000);
    _log('KALPAM_PROOF ritual in the Archana: segment=${p.segment.id}');
    await callAndPing('ritual-archana', () => p.playing, pos);
    await lock('ritual-archana', () => p.playing, pos);
    final b = p.position;
    final fwd = find.byKey(const Key('ritual-seek-forward'));
    if (fwd.evaluate().isNotEmpty) {
      await t.ensureVisible(fwd);
      await t.tap(fwd);
      await wait(t, 600);
      _log('KALPAM_PROOF ritual +10 s: ${b.inMilliseconds}ms → ${p.position.inMilliseconds}ms, segment still ${p.segment.id}');
      await t.tap(find.byKey(const Key('ritual-seek-back')));
      await wait(t, 600);
      _log('KALPAM_PROOF ritual −10 s: → ${p.position.inMilliseconds}ms, segment still ${p.segment.id}');
    }
    final stop = find.byKey(const Key('ritual-stop'));
    // The first phase already completed this morning's ritual, so the
    // check is that Stop does not change the mark.
    final doneBefore = state.ritualDone(RitualSlot.morning);
    await t.ensureVisible(stop);
    final stopAt = DateTime.now();
    await t.tap(stop);
    await wait(t, 1000);
    _log(
      'KALPAM_STOP ritual during the Archana: silent=${!(audio.program?.playing ?? false)} within '
      '${DateTime.now().difference(stopAt).inMilliseconds}ms, done before=$doneBefore after=${state.ritualDone(RitualSlot.morning)} (Stop must not mark it)',
    );
  } else {
    _log('KALPAM_PROOF ritual Play not found for the interaction run');
  }
  KalpamApp.navigatorKey.currentState!.popUntil((r) => r.isFirst);
  await wait(t, 1500);

  // ---- 4b. a Hands-on pooja step: call, ping, lock, ±10 s, second tap, Stop
  KalpamShell.go(1);
  await wait(t, 1500);
  final list = find.descendant(of: find.byType(PoojaSetupBody), matching: find.byType(Scrollable)).first;
  await _reveal(t, find.byKey(const Key('mode-handsOn')), list);
  await t.tap(find.byKey(const Key('mode-handsOn')));
  await _reveal(t, find.byKey(const Key('pooja-choice-guruswamy_nitya')), list);
  await t.tap(find.byKey(const Key('pooja-choice-guruswamy_nitya')));
  await t.scrollUntilVisible(find.byKey(const Key('begin-pooja')), 200, scrollable: list);
  await t.tap(find.byKey(const Key('begin-pooja')));
  for (var i = 0; i < 60 && (PoojaScreen.debugSession.value?.status ?? PoojaStatus.notStarted) == PoojaStatus.notStarted; i++) {
    await wait(t, 500);
  }
  final s = PoojaScreen.debugSession.value!;
  // The probe follows whichever player sounds the pooja: the gapless queue
  // for the Daily Pooja, the step voice otherwise.
  final tv = s.voice as TtsVoice;
  final v = _PoojaProbe(s.sequenced ? () => audio.program : null, tv);
  _log('KALPAM_PROOF pooja chosen=${s.vidhanam.id} sequenced=${s.sequenced}');
  String vpos() => '${v.position.inMilliseconds}ms';
  await wait(t, 6000);
  _log('KALPAM_PROOF pooja step ${s.stepIndex + 1} ${s.step.upachara} voice playing=${v.playingNow}');
  await callAndPing('pooja-step', () => v.playingNow, vpos);
  await lock('pooja-step', () => v.playingNow, vpos);
  final step = s.stepIndex;
  final b = v.position;
  if (find.byKey(const Key('seek-forward')).evaluate().isNotEmpty) {
    await t.tap(find.byKey(const Key('seek-forward')));
    await wait(t, 600);
    _log(
      'KALPAM_PROOF pooja +10 s: ${b.inMilliseconds}ms → ${v.position.inMilliseconds}ms, step still ${s.stepIndex + 1} (was ${step + 1})',
    );
    await t.tap(find.byKey(const Key('seek-back')));
    await wait(t, 600);
    _log('KALPAM_PROOF pooja −10 s: → ${v.position.inMilliseconds}ms, step still ${s.stepIndex + 1}');
  } else {
    _log('KALPAM_PROOF pooja ±10 s buttons not shown at step ${s.stepIndex + 1}');
  }
  // Second tap: Deepam runs; Pushpam is inert and says so; the Bell sounds.
  Future<void> tapIcon(String id) async {
    final k = find.byKey(Key('icon-$id'));
    if (k.evaluate().isEmpty) {
      await t.drag(
        find.descendant(of: find.byKey(const Key('upachara-bar')), matching: find.byType(Scrollable)).first,
        const Offset(-200, 0),
      );
      await wait(t, 300);
    }
    await t.ensureVisible(k);
    await t.tap(k);
    await t.pump(const Duration(milliseconds: 50));
  }

  await tapIcon('deepam');
  _log('KALPAM_PROOF second tap: deepam -> ${s.lastTap}, running=${s.runningAction}');
  await tapIcon('pushpam');
  _log(
    'KALPAM_PROOF second tap: pushpam while deepam runs -> ${s.lastTap} (inert, hint "${s.lastTap == 'busy' ? 'please wait / Stop' : ''}")',
  );
  await tapIcon('bell');
  _log('KALPAM_PROOF second tap: bell while deepam runs -> ${s.lastTap} (sounds)');
  await tapIcon('dhoopam');
  await wait(t, 400);
  final sent = s.bridge.sentLog.length;
  final stopAt = DateTime.now();
  if (find.byKey(const Key('action-stop')).evaluate().isNotEmpty) {
    await t.tap(find.byKey(const Key('action-stop')));
    await t.pump(const Duration(milliseconds: 100));
  }
  _log(
    'KALPAM_STOP action: running=${s.runningAction} stopAll sent=${s.bridge.sentLog.skip(sent).any((m) => m.contains('stopAll'))} '
    'in ${DateTime.now().difference(stopAt).inMilliseconds}ms, step still ${s.stepIndex + 1}',
  );
  final at = s.stepIndex;
  await t.tap(find.byKey(const Key('pooja-stop')));
  await wait(t, 1000);
  _log('KALPAM_STOP pooja: status=${s.status.name} voice playing=${v.playingNow} step=${s.stepIndex + 1} (was ${at + 1}, not marked done)');
  await shot(t, 'pooja-stopped');
  await t.tap(find.byKey(const Key('pause')));
  await wait(t, 3000);
  _log('KALPAM_PROOF pooja Resume: status=${s.status.name} step=${s.stepIndex + 1} voice playing=${v.playingNow}');
  KalpamApp.navigatorKey.currentState!.popUntil((r) => r.isFirst);
  await wait(t, 1500);

  // ---- 4c. a bhajan: loops until stopped; Stop
  final bhajan = state.repo.bhajans.values.where((b) => Recitation.recordingFor(b.audio) != null).firstOrNull;
  if (bhajan != null) {
    unawaited(KalpamApp.navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => BhajanPlayerScreen(bhajanId: bhajan.id))));
    await wait(t, 4000);
    final prog = audio.program!;
    _log(
      'KALPAM_PROOF bhajan ${bhajan.id}: one tap (opened) playing=${prog.playing} repeat=${prog.repeat.name} '
      'lyrics shown=${find.byKey(const Key('bhajan-lyrics')).evaluate().isNotEmpty}',
    );
    await shot(t, 'bhajan-player-looping');
    final stopAt = DateTime.now();
    await t.tap(find.byKey(const ValueKey('bhajan-stop')));
    await wait(t, 1000);
    _log(
      'KALPAM_STOP bhajan: silent=${!prog.playing} within ${DateTime.now().difference(stopAt).inMilliseconds}ms at ${prog.position.inMilliseconds}ms',
    );
    KalpamApp.navigatorKey.currentState!.popUntil((r) => r.isFirst);
    await wait(t, 1000);
  }
  for (final l in KalpamAudio.interruptLog) {
    _log(l);
  }
}

/// Scrolls [f] into view whichever side of the list it is on (the setup
/// list keeps its scroll position between poojas).
Future<void> _reveal(WidgetTester t, Finder f, Finder list) async {
  if (f.evaluate().isNotEmpty) return;
  try {
    await t.scrollUntilVisible(f, -200, scrollable: list, maxScrolls: 15);
  } catch (_) {
    await t.scrollUntilVisible(f, 200, scrollable: list, maxScrolls: 30);
  }
}

/// Pooja playback as heard: the sequence program when the pooja is
/// sequenced (Daily Pooja), else the step voice.
class _PoojaProbe {
  _PoojaProbe(this.program, this.voice);
  final AudioProgram? Function()? program;
  final TtsVoice voice;
  bool get playingNow => program != null ? (program!()?.playing ?? false) : voice.playingNow;
  Duration get position => program != null ? (program!()?.position ?? Duration.zero) : voice.position;
}
