/// Build-21 audit brief, on-device proof (1 Dec 2026). One run on the iOS
/// Simulator and an Android emulator, screen + the device's own sound
/// recorded by tool/ci_audio_capture*.sh, with a timestamped log:
///  8. Durga's Sannidhanam greeting is her own.
///  5. Today hero Join opens the real tracker.
///  3. 108 Saranams: text + chip, no dead play; its short recording plays.
///  2. Moola mantram ×11 plays 11 times; the counter reaches 11 / 11.
///  4. Hanuman Chalisa: highlighted line vs the singer at 60, 180, 300 s.
///  7. The deity plate sits at the top of the chant player.
///  6. Vishnu Sahasranamam: no rendition switcher (alternates removed).
///  1. Hands-on Nitya waits 60 s at the first action step; Watch plays it.
/// Log lines: `KALPAM_PROOF item=N ...`; screenshots `a01-...`.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kalpam/app/app.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/audio/audio_manifest.dart';
import 'package:kalpam/core/audio/audio_program.dart';
import 'package:kalpam/core/audio/kalpam_audio.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/core/voice/voice_guide.dart';
import 'package:kalpam/features/sannidhanam/pooja_screen.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:kalpam/features/vratam/vratam_screen.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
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
  final fails = <String>[];

  void check(String item, bool ok, String what) {
    _log('KALPAM_PROOF item=$item ${ok ? 'PASS' : 'FAIL'} $what');
    if (!ok) fails.add('$item: $what');
  }

  Future<void> wait(WidgetTester t, int ms) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await t.pump(const Duration(milliseconds: 100));
    n++;
    final id = 'a${n.toString().padLeft(2, '0')}-$name';
    _log('KALPAM_SHOT $id');
    // Android: the device recording (screen + sound) is the capture; the
    // driver screenshot path lost the app in run 2 right after a02.
    if (Platform.isAndroid) return;
    await binding.takeScreenshot(id);
  }

  Future<void> home(WidgetTester t) async {
    KalpamApp.navigatorKey.currentState!.popUntil((r) => r.isFirst);
    await wait(t, 800);
  }

  /// Opens a Grantham tile (drags the library until it is built, then the
  /// tile's own tap: the row may sit under the bottom bar).
  Future<bool> openStotra(WidgetTester t, String id) async {
    KalpamShell.go(2);
    await wait(t, 1000);
    final f = find.byKey(ValueKey('stotra-$id'));
    for (var i = 0; i < 60 && f.evaluate().isEmpty; i++) {
      await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await wait(t, 100);
    }
    if (f.evaluate().isEmpty) return false;
    t.widget<InkWell>(f.first).onTap!();
    await wait(t, 1500);
    return true;
  }

  testWidgets('build-21 audit: per-item proof on a device', (t) async {
    try {
      _captureLog.writeAsStringSync('');
    } catch (_) {}
    final fixed = DateTime.parse('2026-11-27T07:30:00+05:30');
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'lang': 'te',
      'deity': 'durga',
      'godPinned': true,
      'city': 'hyderabad',
      'notifPrefs': '{"permissionAsked":true}',
    });
    final repo = await PackRepository.load(rootBundle.loadString);
    await AudioManifest.load(rootBundle);
    final state = AppState(repo: repo, prefs: await SharedPreferences.getInstance(), clock: () => fixed);
    await state.saveFamilyProfile(name: 'Rama', gotra: 'Bharadwaja');
    await KalpamAudio.init();
    PoojaScreen.debugUseSensors = false;
    VoiceGuide.spokenLog = [];
    KalpamShell.tabIndex.value = 1;
    await t.pumpWidget(KalpamApp(state: state));
    await wait(t, 2500);
    _log('KALPAM_PROOF platform=${Platform.operatingSystem} deviceTts=${VoiceGuide.deviceTts}');

    // ---------------------------------------------------- 8. Durga greeting
    final durga = find.byKey(const ValueKey('sannidhanam-greeting-durga'));
    final ayyappaLine = repo.deities['ayyappa']!.greeting.of('te');
    check(
      '8',
      durga.evaluate().isNotEmpty && find.text(ayyappaLine).evaluate().isEmpty,
      "Durga's greeting shown: '${repo.deities['durga']!.greeting.of('te')}'; Ayyappa's absent",
    );
    await shot(t, 'item8-durga-greeting');

    await state.setProfile(deity: 'ayyappa');
    KalpamShell.go(0);
    await wait(t, 1500);

    // ------------------------------------------------ 3. 108 Saranams
    await openStotra(t, 'ayyappa_saranam_108');
    final chip = find.byKey(const ValueKey('voice-coming-chip')).evaluate().isNotEmpty;
    final deadPlay = find.byKey(const ValueKey('chant-play')).evaluate().isNotEmpty;
    check('3', chip && !deadPlay, '108 Saranams: text + voice-coming chip, chant-play present=$deadPlay');
    await shot(t, 'item3-saranams-text-chip');
    final shortPlay = find.byKey(const ValueKey('short-recording-play'));
    await t.ensureVisible(shortPlay);
    await wait(t, 300);
    _log('KALPAM_INPUT tap short recording (Guruswamy Archana, 16 names)');
    await t.tap(shortPlay);
    await wait(t, 12000);
    final p3 = KalpamAudio.instance.program;
    check('3', p3?.playing ?? false, 'short recording playing: ${KalpamAudio.instance.debugNowPlaying()}');
    await shot(t, 'item3-short-recording-playing');
    await wait(t, 8000);
    await t.tap(shortPlay);
    await wait(t, 500);
    await home(t);

    // ------------------------------------------------ 2. Moola mantram ×11
    await openStotra(t, 'moola_mantram_ayyappa');
    await t.tap(find.byKey(const ValueKey('repeat-11')));
    await wait(t, 300);
    final pm = KalpamAudio.instance.program;
    _log('KALPAM_PROOF item=2 program=${pm.runtimeType} maxPasses=${pm is ChantProgram ? pm.maxPasses : '?'}');
    if (pm != null && !pm.playing) {
      await t.tap(find.byKey(const ValueKey('chant-play')));
    }
    await wait(t, 500);
    await shot(t, 'item2-moola-1-of-11');
    var lastPass = 0;
    for (var i = 0; i < 240; i++) {
      await wait(t, 1000);
      final c = pm is ChantProgram ? pm.pass : 0;
      if (c != lastPass) {
        lastPass = c;
        _log('KALPAM_PROOF item=2 pass $c / 11 at +${i}s');
        if (c == 6) await shot(t, 'item2-moola-6-of-11');
      }
      if (pm != null && !pm.playing && i > 5) break;
    }
    final counter = find.text('11 / 11').evaluate().isNotEmpty;
    check('2', lastPass == 11 && counter, 'moola x11: passes=$lastPass, counter shows 11 / 11 = $counter');
    await shot(t, 'item2-moola-11-of-11');
    await home(t);

    // ------------------------------------- 4 + 7. Hanuman Chalisa (plate top)
    await openStotra(t, 'hanuman_chalisa');
    final plate = find.byKey(const ValueKey('chant-plate-hanuman'));
    check('7', plate.evaluate().isNotEmpty && t.getTopLeft(plate).dy < 400, 'Hanuman plate at the top of the chant player');
    await shot(t, 'item7-plate-top');
    final pc = KalpamAudio.instance.program;
    if (pc != null && !pc.playing) await t.tap(find.byKey(const ValueKey('chant-play')));
    final t0 = DateTime.now();
    for (final mark in [60, 180, 300]) {
      while (DateTime.now().difference(t0).inSeconds < mark) {
        await wait(t, 500);
      }
      if (pc is ChantProgram) {
        final pos = pc.position.inMilliseconds / 1000;
        final starts = pc.cueStarts ?? const <double>[];
        var singer = 0;
        for (var k = 0; k < starts.length; k++) {
          if (starts[k] <= pos) singer = k;
        }
        final hl = pc.engine.lineIndex;
        check(
          '4',
          (hl - singer).abs() <= 1,
          'Chalisa at ${mark}s: audio=${pos.toStringAsFixed(1)}s singer L${singer + 1} highlight L${hl + 1} "${pc.engine.line.translit}"',
        );
      } else {
        check('4', false, 'no Chalisa program');
      }
      await shot(t, 'item4-chalisa-${mark}s');
    }
    if (pc != null && pc.playing) await t.tap(find.byKey(const ValueKey('chant-play')));
    await home(t);

    // ------------------------------------------------ 6. Vishnu renditions
    await openStotra(t, 'vishnu_sahasranamam');
    final switcher = find.byKey(const ValueKey('rendition-0')).evaluate().isNotEmpty;
    check(
      '6',
      !switcher && find.byKey(const ValueKey('chant-mode')).evaluate().isEmpty,
      'Vishnu Sahasranamam: rendition switcher shown=$switcher (alternates removed), Learn toggle hidden',
    );
    await shot(t, 'item6-vishnu-no-switcher');
    final pv = KalpamAudio.instance.program;
    if (pv != null && pv.playing) await t.tap(find.byKey(const ValueKey('chant-play')));
    await home(t);

    // ----------------------------- 1. Hands-on waits; Watch plays the step
    KalpamShell.go(1);
    await wait(t, 1500);
    await t.tap(find.byKey(const Key('mode-handsOn')));
    await wait(t, 300);
    final list = find.descendant(of: find.byType(PoojaSetupBody), matching: find.byType(Scrollable)).first;
    final choice = find.byKey(const Key('pooja-choice-guruswamy_nitya'));
    await t.scrollUntilVisible(choice, 200, scrollable: list, maxScrolls: 30);
    await t.ensureVisible(choice);
    await wait(t, 300);
    await t.tap(choice);
    await wait(t, 500);
    await t.scrollUntilVisible(find.byKey(const Key('begin-pooja')), 200, scrollable: list);
    await t.ensureVisible(find.byKey(const Key('begin-pooja')));
    await wait(t, 300);
    _log('KALPAM_INPUT tap Begin (Hands-on)');
    await t.tap(find.byKey(const Key('begin-pooja')));
    for (var i = 0; i < 60 && PoojaScreen.debugSession.value == null; i++) {
      await wait(t, 500);
    }
    final s = PoojaScreen.debugSession.value!;
    _log('KALPAM_PROOF item=1 mode=${s.mode.name} guided=${s.guided}');
    // The recited opening steps play in Guruswamy's voice; then the first
    // action step waits for the devotee's icon.
    for (var i = 0; i < 300 && s.expectedIcon == null && s.status != PoojaStatus.completed; i++) {
      await wait(t, 1000);
    }
    final at = s.stepIndex;
    _log('KALPAM_PROOF item=1 first action step ${at + 1} ${s.step.upachara} waits for icon ${s.expectedIcon}');
    await shot(t, 'item1-handson-waiting-start');
    await wait(t, 60000);
    check(
      '1',
      s.stepIndex == at && s.expectedIcon != null,
      'Hands-on: after 60 s still on step ${s.stepIndex + 1} (${s.step.upachara}), waiting for ${s.expectedIcon}',
    );
    await shot(t, 'item1-handson-after-60s');
    _log('KALPAM_INPUT tap switch-mode (to Watch)');
    await t.tap(find.byKey(const Key('switch-mode')));
    final sw = DateTime.now();
    await wait(t, 3000);
    await shot(t, 'item1-watch-playing-step');
    for (var i = 0; i < 120 && s.stepIndex == at; i++) {
      await wait(t, 1000);
    }
    check(
      '1',
      s.mode == PoojaMode.watch && s.stepIndex > at,
      'Watch: step ${at + 1} played by itself, moved to step ${s.stepIndex + 1} after ${DateTime.now().difference(sw).inSeconds}s with no tap',
    );
    await wait(t, 10000);
    await shot(t, 'item1-watch-next-step');
    final close = find.byKey(const Key('pooja-close'));
    if (close.evaluate().isNotEmpty) await t.tap(close);
    await wait(t, 1000);
    _log('KALPAM_PROOF trace pooja closed');

    // ------------------------------------------------ 5. hero Join → tracker
    // Run last. On the Android emulator, opening the tracker took the whole
    // emulator down in runs 2-5 (its SwiftShader GPU, "device not found"),
    // which also lost the device recording; there item 5 is proven by the
    // iOS run and the widget test (KALPAM_ANDROID_JOIN=true runs it here).
    if (Platform.isAndroid && !const bool.fromEnvironment('KALPAM_ANDROID_JOIN')) {
      _log('KALPAM_PROOF item=5 SKIP on the Android emulator (see the iOS capture and test/app/vratam_screens_test.dart)');
    } else {
      await home(t);
      KalpamShell.go(0);
      await wait(t, 1500);
      _log('KALPAM_PROOF trace item 5 start (Today tab)');
      final join = find.byKey(const ValueKey('hero-join'));
      if (join.evaluate().isEmpty) {
        await t.scrollUntilVisible(join, 200, scrollable: find.byType(Scrollable).first, maxScrolls: 20);
      }
      await t.ensureVisible(join);
      await wait(t, 300);
      _log('KALPAM_PROOF trace tap hero Join');
      await t.tap(join);
      await wait(t, 1500);
      final begin = find.byKey(const Key('join-begin'));
      await t.ensureVisible(begin);
      await wait(t, 300);
      await shot(t, 'item5-join-sheet');
      _log('KALPAM_PROOF trace tap Begin the Sankalpam');
      await t.tap(begin);
      await wait(t, 2000);
      check(
        '5',
        find.byType(VratamScreen).evaluate().isNotEmpty && find.byKey(const ValueKey('vratam-tracker')).evaluate().isNotEmpty,
        'hero Join -> VratamScreen tracker (deekshas: ${state.deekshas.keys.join(',')})',
      );
      await shot(t, 'item5-tracker');
      await t.tap(find.byKey(const ValueKey('vratam-tab-katha')));
      await wait(t, 1000);
      await shot(t, 'item5-katha');
      await t.tap(find.byKey(const ValueKey('vratam-tab-samagri')));
      await wait(t, 1000);
      await shot(t, 'item5-samagri');
      await t.tap(find.byKey(const ValueKey('vratam-tab-udyapanam')));
      await wait(t, 1000);
      await shot(t, 'item5-udyapanam');
      await home(t);
    }
    check('3', (VoiceGuide.spokenLog ?? const []).isEmpty, 'D-A: nothing sent to a device voice in the whole run');
    _log('KALPAM_PROOF summary fails=${fails.length} ${fails.join(' | ')}');
    _log('KALPAM_REPORT done');
    expect(fails, isEmpty);
  });
}
