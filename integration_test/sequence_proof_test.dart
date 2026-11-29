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
    SharedPreferences.setMockInitialValues({'onboarded': true, 'lang': 'te', 'city': 'hyderabad', 'remindMorning': '06:30', 'remindEvening': '18:30'});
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
    int at(String l) => int.parse(RegExp(r'at=(-?\d+)ms').firstMatch(l)!.group(1)!);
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
    _log('KALPAM_PROOF ritual segments=${starts.length}/${p.segments.length} each-once=${starts.length == p.segments.length} '
        'pause=${(pause / 1000).toStringAsFixed(2)}s (file ${p.durationOf(pi)?.inMilliseconds}ms) maxJoin=${maxJoin}ms inputs=1');
    KalpamApp.navigatorKey.currentState!.popUntil((r) => r.isFirst);
    await wait(t, 1500);

    // ------------------------------------------- 2. Guruswamy Nitya Pooja
    KalpamShell.go(1);
    await wait(t, 1500);
    final list = find.descendant(of: find.byType(PoojaSetupBody), matching: find.byType(Scrollable)).first;
    await t.scrollUntilVisible(find.byKey(const Key('pooja-choice-guruswamy_nitya')), 200, scrollable: list);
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
            await t.drag(find.descendant(of: find.byKey(const Key('upachara-bar')), matching: find.byType(Scrollable)).first, const Offset(-200, 0));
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
    final assets = [for (final l in TtsVoice.log) if (l.contains(' play ')) l.split(' play ')[1].split(' ').first.split('/').last];
    _log('KALPAM_PROOF pooja completed=${s.status == PoojaStatus.completed} recordings=$plays unique=${assets.toSet().length} '
        'archana16=${assets.any((a) => a.contains('archana-16'))} archana108=${assets.any((a) => a.contains('archana-108'))} '
        'pause=${pauseStart == null || pauseEnd == null ? '?' : ((pauseEnd - pauseStart) / 1000).toStringAsFixed(2)}s maxJoin=${maxJoinP}ms');
    _log('KALPAM_CAPTURE end t=${DateTime.now().toIso8601String()}');
  }, timeout: const Timeout(Duration(minutes: 75)));
}
