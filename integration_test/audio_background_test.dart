/// Background-audio proof (founder requirement, 28 Nov 2026): one full
/// Archana with the Indian placeholder voice, the phone
/// locked midway, audio continuing, lock-screen controls used, then back
/// in the app on the right name.
///
/// The CI script (tool/ci_audio_capture.sh, .github/workflows/audio-captures.yml)
/// watches this test's log for `KALPAM_CAPTURE` markers and locks / unlocks
/// the device, presses the lock-screen buttons and (Android) places a call.
/// While locked this test only waits and logs what the lock screen shows
/// (`KALPAM_NOW_PLAYING`), so everything heard in the recording is the app
/// running in the background.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/core/rituals/daily_rituals.dart';
import 'package:kalpam/core/voice/voice_guide.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Markers go to the log AND to a file in the app's tmp dir: on iOS
/// `flutter drive` does not forward app logs, so the CI script reads the
/// file from the Simulator's app container.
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
  final lang = const String.fromEnvironment('KALPAM_LANG', defaultValue: 'te');

  bool foreground() => WidgetsBinding.instance.lifecycleState == null || WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  /// Real-time wait. While the app is in the background no frames are
  /// pumped (there are none); audio keeps running on its own clock.
  Future<void> wait(WidgetTester t, int ms) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      if (foreground()) {
        await t.pump(const Duration(milliseconds: 100));
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    // A screenshot needs the app on screen (never while locked).
    for (var i = 0; i < 600 && !foreground(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (!foreground()) return;
    if (Platform.isAndroid && !converted) {
      await binding.convertFlutterSurfaceToImage();
      converted = true;
    }
    await wait(t, 500);
    n++;
    await binding.takeScreenshot('a${n.toString().padLeft(2, '0')}-$name');
  }

  Future<void> tapKey(WidgetTester t, Key k) async {
    await t.ensureVisible(find.byKey(k));
    await wait(t, 300);
    await t.tap(find.byKey(k));
    await wait(t, 600);
  }

  void mark(String what) => _log('KALPAM_CAPTURE $what t=${DateTime.now().toIso8601String()}');

  testWidgets('background audio: archana locked mid-way with lock-screen controls', (t) async {
    // Wednesday 2 Dec 2026, 6:35 AM IST: Day God = Ayyappa, whose Sankalpam
    // Guruswamy has recorded (05a, prompt, 05b).
    final fixed = DateTime.parse('2026-12-02T06:35:00+05:30');
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'lang': lang,
      'city': 'hyderabad',
      'archanaFormLast': 'full',
      'remindMorning': '06:30',
      'remindEvening': '18:30',
    });
    try {
      _captureLog.writeAsStringSync('');
    } catch (_) {}
    final repo = await PackRepository.load(rootBundle.loadString);
    await AudioManifest.load(rootBundle);
    final state = AppState(repo: repo, prefs: await SharedPreferences.getInstance(), clock: () => fixed);
    // A name and gotram so the pause shows the filled line (and Android says it).
    await state.saveFamilyProfile(name: 'Rama', gotra: 'Bharadwaja');
    await KalpamAudio.init();
    PoojaScreen.debugUseSensors = false;
    await t.pumpWidget(KalpamApp(state: state));
    await wait(t, 1500);

    final te = await VoiceGuide.instance.choiceFor('te');
    final en = await VoiceGuide.instance.choiceFor('en');
    _log('KALPAM_REPORT platform=${Platform.operatingSystem} ui=$lang systemControls=${KalpamAudio.systemControls}');
    _log('KALPAM_REPORT voice te: $te');
    _log('KALPAM_REPORT voice en: $en');
    _log('KALPAM_REPORT bundled recordings: ${AudioManifest.instance.bundledTracks.map((x) => x.id).join(', ')}');

    // Settings: the new audio card (toggle, volume, voice, credits).
    try {
      await t.scrollUntilVisible(find.byIcon(Icons.settings_outlined), -400, scrollable: find.byType(Scrollable).first);
      await wait(t, 400);
      await t.tap(find.byIcon(Icons.settings_outlined).first);
      await wait(t, 1500);
      await t.scrollUntilVisible(find.byKey(const ValueKey('audio-card')), 300, scrollable: find.byType(Scrollable).first);
      await wait(t, 800);
      await shot(t, 'settings-background-music');
      KalpamApp.navigatorKey.currentState?.maybePop();
      await wait(t, 1000);
    } catch (e) {
      _log('KALPAM_REPORT settings capture skipped: $e');
      while (KalpamApp.navigatorKey.currentState?.canPop() ?? false) {
        KalpamApp.navigatorKey.currentState!.pop();
        await wait(t, 600);
      }
    }

    // Morning ritual: nothing plays until the devotee taps play; then
    // Guruswamy's Sankalpam end to end (05a, prompt, name pause, 05b).
    await t.scrollUntilVisible(find.byKey(const ValueKey('ritual-morning')), 250, scrollable: find.byType(Scrollable).first);
    await tapKey(t, const ValueKey('ritual-morning'));
    mark('ritual-open');
    await wait(t, 3000);
    _log('KALPAM_REPORT on open (before any tap): ${KalpamAudio.instance.debugNowPlaying()}');
    await tapKey(t, const Key('speak-sankalpam'));
    mark('sankalpam-play');
    var lastNow = '';
    var pauseShot = false;
    for (var i = 0; i < 400 && find.byKey(const Key('stop-sankalpam')).evaluate().isNotEmpty; i++) {
      final now = KalpamAudio.instance.debugNowPlaying();
      if (now != lastNow && i % 4 == 0) {
        _log('KALPAM_NOW_PLAYING sankalpam ${now.split(' | ').take(5).join(' | ')}');
        lastNow = now;
      }
      if (!pauseShot && find.byKey(const Key('ritual-sankalpam-name-line')).evaluate().isNotEmpty) {
        pauseShot = true;
        _log('KALPAM_REPORT sankalpam name pause shown');
        await shot(t, 'sankalpam-name-pause');
      }
      await wait(t, 500);
    }
    _log('KALPAM_REPORT sankalpam finished (pause shown=$pauseShot)');
    mark('sankalpam-done');

    for (var guard = 0; guard < 10 && find.byKey(const Key('recite-archana')).evaluate().isEmpty; guard++) {
      await tapKey(t, const Key('ritual-next'));
      await wait(t, 1200);
    }
    final names = state.ritualPlan(RitualSlot.morning).archana!.names;
    _log('KALPAM_REPORT archana: ${names.length} names (${state.archanaFormFor(state.today).name})');
    await shot(t, 'archana-before-start');
    await tapKey(t, const Key('recite-archana'));
    final program = KalpamAudio.instance.program!;
    mark('archana-start');
    await wait(t, 4000);
    await shot(t, 'archana-reciting');
    mark('lock-now');

    // Locked: only wait and log what the lock screen shows.
    var wentBackground = false;
    var lastLog = DateTime(0);
    final deadline = DateTime.now().add(const Duration(minutes: 6));
    while (!program.finished && DateTime.now().isBefore(deadline)) {
      if (!foreground()) wentBackground = true;
      if (DateTime.now().difference(lastLog) > const Duration(seconds: 2)) {
        lastLog = DateTime.now();
        _log('KALPAM_NOW_PLAYING ${foreground() ? 'fg' : 'BACKGROUND'} ${KalpamAudio.instance.debugNowPlaying()}');
      }
      if (wentBackground && foreground() && !_backChecked) {
        _backChecked = true;
        await wait(t, 1200);
        final shown = (t.widget<Text>(find.byKey(const Key('ritual-name')))).data;
        final expected = names[program.queueIndex].script;
        _log('KALPAM_REPORT back in app: program on name ${program.queueIndex + 1}/${names.length}, screen shows "$shown", expected "$expected", match=${shown == expected}');
        await shot(t, 'back-in-app-on-current-name');
        mark('back-in-app');
      }
      await wait(t, 200);
    }
    _log('KALPAM_REPORT archana finished=${program.finished} wentBackground=$wentBackground repeat=${program.repeat}');
    expect(program.finished, isTrue, reason: 'the archana ran to the end');
    mark('archana-done');
    await wait(t, 2500);
    await shot(t, 'after-archana-next-step');
    KalpamApp.navigatorKey.currentState?.maybePop();
    await wait(t, 3000);
    mark('end');
  }, timeout: const Timeout(Duration(minutes: 15)));
}

bool _backChecked = false;
