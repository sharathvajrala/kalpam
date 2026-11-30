/// Everyday-flow sound audit (29 Nov 2026, after build 19's silent Shiva
/// Sankalpam). For two Day Gods, end to end on a real simulator/emulator
/// with the screen and the sound recorded (tool/ci_audio_capture*.sh):
///   1. the morning ritual card (Today → Morning Nitya Archana), one Play
///      tap, then only "Next" on steps that have no recording;
///   2. the Today "Daily Pooja" button → Sannidhanam → 5-minute Archana in
///      Watch Mode.
/// Every step logs what it plays (`KALPAM_AUDIT god flow step = asset or
/// silent`), and every played asset is checked against the BUILT
/// app's asset manifest (`in-bundle=yes/NO`). Green logs are not the proof:
/// the muxed clip with sound is.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/audio/sequence_program.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/core/rituals/daily_rituals.dart' show RitualSlot;
import 'package:kalpam/features/rituals/ritual_screen.dart';
import 'package:kalpam/l10n/gen/app_localizations.dart';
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

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  var n = 0;
  var converted = false;
  late Set<String> bundle;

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
    final id = 'e${n.toString().padLeft(2, '0')}-$name';
    _log('KALPAM_SHOT $id');
    await binding.takeScreenshot(id);
  }

  String inBundle(String asset) => bundle.contains(asset) ? 'in-bundle=yes' : 'in-bundle=NO';

  /// What is audible now: the audio service's program and position.
  String now() => KalpamAudio.instance.debugNowPlaying();

  Future<void> ritual(WidgetTester t, AppState state) async {
    final god = state.deity.id;
    final plan = state.ritualPlan(RitualSlot.morning);
    final l = lookupAppLocalizations(Locale(state.lang));
    for (final (i, x) in RitualScreen.audioPlan(plan, l).indexed) {
      final asset = x.split('=').last;
      _log('KALPAM_AUDIT $god ritual plan ${i + 1}. $x ${asset.startsWith('assets/') ? inBundle(asset) : ''}');
    }
    await t.ensureVisible(find.byKey(const ValueKey('ritual-morning')));
    await wait(t, 300);
    await t.tap(find.byKey(const ValueKey('ritual-morning')), warnIfMissed: false);
    await wait(t, 2500);
    await shot(t, '$god-ritual-open');
    final play = find.byKey(const Key('speak-sankalpam'));
    _log('KALPAM_AUDIT $god ritual sankalpam play-button=${play.evaluate().isNotEmpty} '
        'placeholder-chip=${find.text(l.placeholderVoice).evaluate().isNotEmpty}');
    if (play.evaluate().isNotEmpty) {
      await t.ensureVisible(play);
      await wait(t, 300);
      _log('KALPAM_INPUT $god tap Play');
      await t.tap(play);
    }
    var last = '';
    SequenceProgram? ritualQueue;
    var pauseShot = false, archanaShot = false, songShot = false;
    final clock = Stopwatch()..start();
    for (var i = 0; i < 1500 && find.byKey(const Key('ritual-complete')).evaluate().isEmpty; i++) {
      await wait(t, 1000);
      final p = KalpamAudio.instance.program;
      if (p is SequenceProgram) ritualQueue = p;
      final heard = p != null && p.playing;
      final desc = heard ? '${p.id} ${p.title}' : 'nothing';
      if (desc != last) {
        _log('KALPAM_AUDIT $god ritual t=${clock.elapsed.inSeconds}s now: ${now()}');
        last = desc;
      }
      if (!pauseShot && find.byKey(const Key('ritual-sankalpam-name-line')).evaluate().isNotEmpty) {
        pauseShot = true;
        await shot(t, '$god-ritual-name-pause');
      }
      if (!archanaShot && find.byKey(const Key('ritual-name')).evaluate().isNotEmpty) {
        archanaShot = true;
        await shot(t, '$god-ritual-archana');
      }
      if (!songShot && heard && p.id.startsWith('daysong')) {
        songShot = true;
        await wait(t, 3000);
        await shot(t, '$god-ritual-day-song');
      }
      if (heard) continue;
      // Nothing is playing: a step with no recording. The founder rule is
      // no tap anywhere, so the test only watches; the ritual must move on
      // by itself (KALPAM_INPUT stays at the one Play tap).
      continue;
    }
    await wait(t, 1000);
    await shot(t, '$god-ritual-complete');
    // The queue's own timestamps: prompt end -> 05b start must be ~5.0 s.
    for (final x in ritualQueue?.log ?? const <String>[]) {
      _log('KALPAM_AUDIT $god ritual queue $x');
    }
    final q = ritualQueue;
    if (q != null) {
      int? at(String id) {
        final i = q.segments.indexWhere((x) => x.id == id);
        if (i < 0) return null;
        final m = q.log.map((l) => RegExp('start #${i + 1} $id at=(\\d+)ms').firstMatch(l)).whereType<RegExpMatch>().firstOrNull;
        return m == null ? null : int.parse(m.group(1)!);
      }
      final pi = q.segments.indexWhere((x) => x.id == 'sankalpam-prompt');
      final promptStart = at('sankalpam-prompt'), b = at('sankalpam-05b');
      final promptLen = pi < 0 ? null : q.durationOf(pi)?.inMilliseconds;
      if (promptStart != null && b != null && promptLen != null) {
        _log('KALPAM_AUDIT $god ritual PAUSE prompt end=${promptStart + promptLen}ms 05b start=${b}ms gap=${b - promptStart - promptLen}ms (no tap)');
      } else {
        _log('KALPAM_AUDIT $god ritual PAUSE could not measure (prompt=$promptStart len=$promptLen 05b=$b)');
      }
    }
    _log('KALPAM_AUDIT $god ritual complete=${find.byKey(const Key('ritual-complete')).evaluate().isNotEmpty} in ${clock.elapsed.inSeconds}s');
    KalpamApp.navigatorKey.currentState!.popUntil((r) => r.isFirst);
    await wait(t, 1500);
  }

  /// The god's pooja in the Sannidhanam: the 5-minute Archana, or for
  /// Ayyappa the full Guruswamy Nitya Pooja (build 20 proof: 36 steps,
  /// 36 starts in order).
  Future<void> dailyPooja(WidgetTester t, AppState state) async {
    final god = state.deity.id;
    final choiceId = god == 'ayyappa' ? PoojaChoices.guruswamyId : PoojaChoices.archanaId;
    KalpamShell.go(0);
    await wait(t, 1200);
    final btn = find.byKey(const ValueKey('my-god-pooja'));
    await t.scrollUntilVisible(btn, -250, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(btn);
    await wait(t, 300);
    _log('KALPAM_INPUT $god tap Daily Pooja');
    await t.tap(btn);
    await wait(t, 2500);
    final setup = find.byType(PoojaSetupBody);
    if (setup.evaluate().isEmpty) {
      _log('KALPAM_AUDIT $god daily-pooja opened the guided ritual screen (no sanctum)');
      KalpamApp.navigatorKey.currentState!.popUntil((r) => r.isFirst);
      return;
    }
    final list = find.descendant(of: setup, matching: find.byType(Scrollable)).first;
    // iOS scrolls with momentum: a tap while the list is still moving only
    // stops the scroll (run 6 began the 5-minute Archana in Hands-on). Let
    // the list come to rest before each tap, then check the setup took it.
    Future<void> settleTap(Finder f) async {
      await t.scrollUntilVisible(f, 200, scrollable: list);
      await wait(t, 1200);
      await t.ensureVisible(f);
      await wait(t, 1200);
      await t.tap(f);
      await wait(t, 600);
    }
    final want = PoojaChoices.of(state.repo, state.deity).firstWhere((c) => c.id == choiceId).vidhanam.id;
    for (var attempt = 1; attempt <= 3; attempt++) {
      await settleTap(find.byKey(Key('pooja-choice-$choiceId')));
      final watch = find.byKey(const Key('mode-watch'));
      if (watch.evaluate().isNotEmpty) await settleTap(watch);
      await shot(t, '$god-sannidhanam-setup');
      await settleTap(find.byKey(const Key('begin-pooja')));
      _log('KALPAM_INPUT $god tap Begin ($choiceId, Watch Mode) attempt $attempt');
      TtsVoice.log.clear();
      for (var i = 0; i < 60 && PoojaScreen.debugSession.value == null; i++) {
        await wait(t, 250);
      }
      final got = PoojaScreen.debugSession.value;
      if (got != null && got.vidhanam.id == want && got.mode == PoojaMode.watch) break;
      _log('KALPAM_AUDIT $god setup took ${got?.vidhanam.id}/${got?.mode.name}, not $want/watch: back and again');
      got?.stop();
      KalpamApp.navigatorKey.currentState!.pop();
      await wait(t, 1500);
    }
    for (var i = 0; i < 60 && (PoojaScreen.debugSession.value?.status ?? PoojaStatus.notStarted) == PoojaStatus.notStarted; i++) {
      await wait(t, 500);
    }
    final s = PoojaScreen.debugSession.value;
    if (s == null) {
      _log('KALPAM_AUDIT $god daily-pooja did not start');
      return;
    }
    for (final (i, st) in s.vidhanam.steps.indexed) {
      _log('KALPAM_AUDIT $god pooja plan ${i + 1}. ${st.upachara} voice=${st.voice.uri}'
          '${st.voiceBeforeName.isPlaceholder ? '' : ' split=${st.voiceBeforeName.uri}+${st.voiceNamePrompt.uri}+pause+${st.voiceAfterName.uri}'}');
    }
    var lastStep = -1, pauseShot = false;
    final clock = Stopwatch()..start();
    for (var i = 0; i < 2700 && s.status != PoojaStatus.completed; i++) {
      await wait(t, 1000);
      if (s.stepIndex != lastStep) {
        lastStep = s.stepIndex;
        _log('KALPAM_AUDIT $god pooja t=${clock.elapsed.inSeconds}s step ${s.stepIndex + 1} ${s.step.upachara}');
        await shot(t, '$god-pooja-step-${(s.stepIndex + 1).toString().padLeft(2, '0')}-${s.step.upachara}');
      }
      if (!pauseShot && s.namePause) {
        pauseShot = true;
        await shot(t, '$god-pooja-name-pause');
      }
    }
    await shot(t, '$god-pooja-complete');
    for (final x in TtsVoice.log) {
      final m = RegExp(r' play (\S+)').firstMatch(x);
      _log('KALPAM_AUDIT $god pooja voice $x${m == null ? '' : ' ${inBundle(m.group(1)!)}'}');
    }
    for (final x in s.playLog) {
      _log('KALPAM_AUDIT $god pooja log $x');
    }
    for (final x in s.program?.log ?? const <String>[]) {
      _log('KALPAM_AUDIT $god pooja queue $x');
    }
    final starts = [
      for (final x in s.playLog)
        if (RegExp(r'start step (\d+)/').hasMatch(x)) RegExp(r'start step (\d+)/').firstMatch(x)!.group(1)!,
    ];
    _log('KALPAM_AUDIT $god pooja step starts (${starts.length} of ${s.stepCount}): ${starts.join(',')}');
    _log('KALPAM_AUDIT $god pooja completed=${s.status == PoojaStatus.completed} in ${clock.elapsed.inSeconds}s');
    KalpamApp.navigatorKey.currentState!.popUntil((r) => r.isFirst);
    await wait(t, 2000);
  }

  testWidgets('everyday flow sound audit: Shiva (Monday) and Ayyappa (chosen god)', (t) async {
    try {
      _captureLog.writeAsStringSync('');
    } catch (_) {}
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    bundle = manifest.listAssets().toSet();
    _log('KALPAM_AUDIT bundle: ${bundle.where((a) => a.startsWith('assets/audio/')).length} audio assets in the built app');
    await AudioManifest.load(rootBundle);
    await KalpamAudio.init();
    PoojaScreen.debugUseSensors = false;
    final repo = await PackRepository.load(rootBundle.loadString);
    // Monday 30 Nov 2026 (Shiva, the Day God), then Tuesday 1 Dec 2026 with
    // Ayyappa chosen and pinned (his saranam x3 openings), 6:35 AM IST.
    for (final day in ['2026-11-30', '2026-12-01']) {
      final fixed = DateTime.parse('${day}T06:35:00+05:30');
      SharedPreferences.setMockInitialValues({
        'onboarded': true, 'lang': 'te', 'city': 'hyderabad', 'archanaFormLast': 'short',
        'remindMorning': '06:30', 'remindEvening': '18:30',
        if (day == '2026-12-01') ...{'deity': 'ayyappa', 'godPinned': true},
      });
      final state = AppState(repo: repo, prefs: await SharedPreferences.getInstance(), clock: () => fixed);
      await state.saveFamilyProfile(name: 'Rama', gotra: 'Bharadwaja');
      await t.pumpWidget(KalpamApp(key: ValueKey(day), state: state));
      await wait(t, 2000);
      _log('KALPAM_AUDIT ===== ${state.deity.id} ($day) platform=${Platform.operatingSystem}');
      _log('KALPAM_CAPTURE ${state.deity.id}-start t=${DateTime.now().toIso8601String()}');
      // Back on Today, with its list on screen (the previous god's run
      // leaves the shell on the Sannidhanam tab).
      KalpamShell.go(0);
      for (var i = 0; i < 30 && find.byKey(const ValueKey('ritual-morning')).evaluate().isEmpty; i++) {
        await wait(t, 500);
        if (find.byType(Scrollable).evaluate().isNotEmpty) {
          try {
            await t.scrollUntilVisible(find.byKey(const ValueKey('ritual-morning')), 250,
                scrollable: find.byType(Scrollable).first, maxScrolls: 30);
          } catch (_) {}
        }
      }
      _log('KALPAM_AUDIT ${state.deity.id} today ready=${find.byKey(const ValueKey('ritual-morning')).evaluate().isNotEmpty}');
      // One god's failure must not hide the other's capture.
      try {
        await ritual(t, state);
      } catch (e) {
        _log('KALPAM_AUDIT ${state.deity.id} ritual FAILED: $e');
        KalpamApp.navigatorKey.currentState?.popUntil((r) => r.isFirst);
      }
      try {
        await dailyPooja(t, state);
      } catch (e) {
        _log('KALPAM_AUDIT ${state.deity.id} daily-pooja FAILED: $e');
        KalpamApp.navigatorKey.currentState?.popUntil((r) => r.isFirst);
      }
      await KalpamAudio.instance.pause();
    }
    _log('KALPAM_CAPTURE end t=${DateTime.now().toIso8601String()}');
  }, timeout: const Timeout(Duration(minutes: 100)));
}
