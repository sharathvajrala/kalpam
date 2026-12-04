import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalpam/features/common/deity_avatar.dart';
import 'package:kalpam/app/app_state.dart';
import 'package:kalpam/core/content/pack_repository.dart';
import 'package:kalpam/core/profile/family_profile.dart';
import 'package:kalpam/core/rituals/daily_rituals.dart';
import 'package:kalpam/features/sannidhanam/pooja_setup_screen.dart';
import 'package:kalpam/pooja_engine/pooja_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late PackRepository repo;
  setUpAll(() async => repo = await PackRepository.load((p) => File(p).readAsString()));

  Future<AppState> state(String isoNow, [Map<String, Object> prefs = const {}]) async {
    SharedPreferences.setMockInitialValues({'onboarded': true, 'lang': 'en', 'city': 'hyderabad', ...prefs});
    var now = DateTime.parse(isoNow);
    final s = AppState(repo: repo, prefs: await SharedPreferences.getInstance(), clock: () => now);
    return s;
  }

  test('Murugan: the subrahmanya god displays as Murugan everywhere (founder, 2 Dec 2026)', () {
    // Internal id stays 'subrahmanya'; every user-facing name reads Murugan.
    final d = repo.deities['subrahmanya']!;
    expect(d.name.of('en'), 'Sri Murugan');
    expect(d.name.of('te'), 'శ్రీ మురుగన్');
    expect(d.idolGlyph, 'ము');
    expect(repo.bhajans['subrahmanya_ahvanam']!.title.of('en'), 'Murugan Ahvanam');
    expect(repo.bhajans['subrahmanya_ahvanam']!.title.of('te'), 'మురుగన్ ఆవాహనం');
    expect(repo.stotras['subrahmanya_ashtottaram']!.title.of('en'), 'Murugan Ashtottaram');
    expect(repo.stotras['subrahmanya_ashtottaram']!.title.of('te'), 'మురుగన్ అష్టోత్తర శతనామావళి');
    // His moola mantram is unchanged.
    expect(repo.stotras['moola_mantram_subrahmanya']!.title.of('en'), 'Moola mantram: Om Saravanabhavaya Namah');
    expect(d.greeting.of('en'), 'Om Saravanabhava');
    // No pack for this god may surface the old display name in a title.
    for (final p in repo.bhajans.values) {
      if (p.deityIds.contains('subrahmanya')) {
        expect(p.title.of('en'), isNot(contains('Subrahmanya')), reason: p.id);
        expect(p.title.of('te'), isNot(contains('సుబ్రహ్మణ్య')), reason: p.id);
      }
    }
    for (final p in repo.stotras.values) {
      if (p.deityIds.contains('subrahmanya')) {
        expect(p.title.of('en'), isNot(contains('Subrahmanya')), reason: p.id);
        expect(p.title.of('te'), isNot(contains('సుబ్రహ్మణ్య')), reason: p.id);
      }
    }
  });

  test('founder weekday map drives Day God mode', () async {
    const expected = {23: 'shiva', 24: 'hanuman', 25: 'ganapathy', 26: 'sai_baba', 27: 'lakshmi', 28: 'venkateswara', 29: 'surya'};
    for (final e in expected.entries) {
      final s = await state('2026-11-${e.key}T07:00:00+05:30', {'deity': 'day'});
      expect(s.dayGodMode, isTrue);
      expect(s.deity.id, e.value, reason: 'Nov ${e.key}');
    }
  });

  test('Wednesday is Ganesha (29 Nov 2026); Ayyappa leads only when chosen', () async {
    final wed = await state('2026-12-02T07:00:00+05:30', {'deity': 'day'});
    expect(wed.deity.id, 'ganapathy');
    expect(wed.sankalpam(deity: wed.deity, vratam: null).full, contains('Ganapathy'));
    final plan = wed.ritualPlan(RitualSlot.morning);
    expect(plan.archana!.names.length, 16);
    // The Ganapathy signature song is wired; its step appears once a
    // recording is bundled (no placeholder song).
    expect(wed.deity.rituals.afterArchana, ['om_gam_ganapataye']);
    final pinned = await state('2026-12-02T07:00:00+05:30', {'deity': 'ayyappa', 'godPinned': true});
    expect(pinned.deity.id, 'ayyappa');
    expect(DailyRitualPlanner(repo).daySongs(pinned.deity).map((x) => x.id), ['harivarasanam']);
  });

  test('every Day God opens its own plate sanctum with the 5-minute Archana and the icon bar', () {
    // Durga and Murugan joined the Day Gods in this check on 2 Dec 2026:
    // same everyday flow (WS2), their own plates, their own Guruswamy files.
    for (final id in ['surya', 'shiva', 'hanuman', 'ganapathy', 'sai_baba', 'lakshmi', 'venkateswara', 'durga', 'subrahmanya']) {
      expect(PoojaSetupBodyGate.plateFor(id), id);
      expect(DeityPlate.assetFor(id), 'assets/plates/$id.jpg');
      expect(File(DeityPlate.assetFor(id)!).existsSync(), isTrue, reason: id);
      expect(File('unity/kalpam-unity/Assets/Kalpam/Resources/Plates/$id/layout.json').existsSync(), isTrue, reason: id);
      final choices = PoojaChoices.of(repo, repo.deities[id]!);
      expect(choices.first.id, PoojaChoices.archanaId, reason: id);
      final steps = choices.first.vidhanam.steps;
      expect(steps.map((s) => s.upachara), contains('archana'), reason: id);
      // the same icons as Ayyappa's Archana pooja, every step voiced only by
      // Guruswamy files (silent until they exist)
      final icons = {for (final s in steps) PoojaSession.iconFor(s)}..remove(null);
      // No 'bell' since the founder's 2 Dec 2026 evening order removed the
      // standalone Ganta step from the everyday Archana (the bell icon
      // itself stays in the session's fixed 8-icon bar).
      expect(icons, containsAll(['deepam', 'pushpam', 'naivedyam', 'aarti']), reason: id);
      for (final s in steps) {
        // The moola mantram is the god's own Guruswamy render (Puppy, 29 Nov).
        if (s.upachara == 'moolamantram') {
          expect(s.voice.uri, 'manifest://audio.gs.$id.moola_mantram', reason: id);
          continue;
        }
        // Founder, 1 Dec 2026: the Sai Ashtottaram cycle plays on every surface.
        if (id == 'sai_baba' && s.upachara == 'archana') {
          expect(s.voice.uri, 'manifest://audio.cc.sai_ashtottaram');
          continue;
        }
        expect(s.voice.isPlaceholder || s.voice.uri.startsWith('manifest://audio.gs.'), isTrue, reason: '$id ${s.upachara}');
      }
      // Founder spec, 2 Dec 2026 (evening, supersedes the morning order):
      // the everyday Archana opens with the moola mantram, the offerings
      // follow, and the Sankalpam stands immediately before the Archana
      // names. There is no standalone Ganta step.
      final at = steps.indexWhere((s) => s.upachara == 'archana');
      expect(steps[0].upachara, 'moolamantram', reason: id);
      expect(steps[at - 1].upachara, 'sankalpam', reason: id);
    }
    // Rituals stay on the guided screen for every god but Ayyappa.
    expect(PoojaSetupBodyGate.ritualSanctums, {'ayyappa'});
  });

  test('the Sankalpam names the day\'s god and that god\'s purpose', () async {
    final s = await state('2026-11-26T07:00:00+05:30', {'deity': 'day'}); // Thursday
    final text = s.sankalpam(deity: s.deity, vratam: null).full;
    expect(text, contains('Shirdi Sai Baba'));
    expect(text, contains('shraddha and saburi'));
    final chosen = await state('2026-11-26T07:00:00+05:30', {'deity': 'hanuman', 'godPinned': true});
    expect(chosen.sankalpam(deity: chosen.deity, vratam: null).full, contains('freedom from fear'));
  });

  test('archana length always comes from the pack', () {
    final planner = DailyRitualPlanner(repo);
    for (final d in repo.deities.values) {
      final names = repo.stotras[d.rituals.archana];
      expect(names, isNotNull, reason: '${d.id} has archana names');
      expect(planner.archanaNames(d, ArchanaForm.full).length, names!.lines.length);
      expect(planner.archanaNames(d, ArchanaForm.short).length,
          d.rituals.shortCount < names.lines.length ? d.rituals.shortCount : names.lines.length);
    }
    expect(planner.archanaNames(repo.deities['surya']!, ArchanaForm.short).length, 12);
    // Founder rule (2 Dec 2026): the short form shows the words its short
    // recording chants — for Ayyappa the Shodasha Namavali pack's names,
    // not the first 16 of his 108 Saranams.
    final ayyappaShort = planner.archanaNames(repo.deities['ayyappa']!, ArchanaForm.short);
    expect(ayyappaShort.map((l) => l.script).toList(),
        repo.stotras['ayyappa_namavali_16']!.lines.map((l) => l.script).toList());
  });

  test('Wednesday Day God is Ganesha in the calendar; Ayyappa pack no longer claims Wednesday', () async {
    final s = await state('2026-12-02T07:00:00+05:30', {'deity': 'day'});
    expect(s.weekdayGodOn(DateTime(2026, 12, 2))!.id, 'ganapathy');
    expect(repo.deities['ayyappa']!.weekdays, isEmpty);
    expect(repo.deities['ganapathy']!.weekdays, [3]);
    // Ganesha's own chanting and evening chant, never another god's.
    final g = repo.deities['ganapathy']!;
    expect(g.chantings, ['ganapathy_ashtottaram']);
    expect(g.rituals.eveningChant, 'ganapathy_ashtottaram');
    for (final id in [...g.chantings, ?g.rituals.eveningChant]) {
      expect(repo.stotras[id]!.deityIds, contains('ganapathy'), reason: id);
    }
    // Wednesday's song (founder, 29 Nov): Om Gam Ganapataye Namah, his own
    // moola mantram render by Guruswamy; never another god's recording.
    final songs = DailyRitualPlanner(repo).daySongs(g);
    expect(songs.map((x) => x.id), ['om_gam_ganapataye']);
    expect(songs.single.title.en, 'Om Gam Ganapataye Namah');
    expect(songs.single.audio.uri, 'manifest://audio.gs.ganapathy.moola_mantram');
    // Shiva's signature (Lingashtakam) leads his Today chanting.
    expect(repo.deities['shiva']!.chantings.first, 'lingashtakam');
  });

  test('every god with a sanctum plate has its display pic (founder report, 29 Nov 2026)', () {
    for (final id in DeityPlate.plates) {
      expect(File(DeityAvatar.faceAsset(id)).existsSync(), isTrue, reason: id);
    }
    expect(DeityAvatar.faceAsset('subrahmanya'), 'assets/plates/subrahmanya_face.jpg', reason: 'lands with his plate, no code change');
  });

  test('every god resolves to its own plate, never another god (founder bug, 2 Dec 2026; plates complete 2 Dec 2026)', () {
    for (final id in repo.deities.keys) {
      final plate = PoojaSetupBodyGate.plateFor(id);
      expect(plate, id, reason: '$id resolved to $plate');
      // The plate shown for the god is its own file — never a neighbour's,
      // and never the neutral stand-in now that every plate has landed.
      expect(DeityPlate.assetFor(id), 'assets/plates/$id.jpg', reason: id);
      expect(File('assets/plates/$id.jpg').existsSync(), isTrue, reason: id);
      expect(File('unity/kalpam-unity/Assets/Kalpam/Resources/Plates/$id/layout.json').existsSync(), isTrue, reason: id);
      // Every god is greeted with its own words (neutralGreeting is empty).
      expect(PoojaSetupBodyGate.greetingFor(repo.deities[id]!), isNotNull, reason: id);
      // The god's own pooja choices never borrow another god's recordings.
      for (final c in PoojaChoices.of(repo, repo.deities[id]!)) {
        for (final s in c.vidhanam.steps) {
          for (final ref in [s.voice, s.voiceBeforeName, s.voiceAfterName, s.voiceNamePrompt, s.voiceOpening]) {
            if (ref.uri.contains('audio.gs.')) {
              expect(ref.uri, contains('audio.gs.$id.'), reason: '$id step ${s.upachara} borrows $ref');
            }
          }
        }
      }
    }
    // The two gods from the founder's report, explicitly: their own plates
    // landed 2 Dec 2026, so they resolve to themselves now.
    expect(PoojaSetupBodyGate.plateFor('durga'), 'durga');
    expect(PoojaSetupBodyGate.plateFor('subrahmanya'), 'subrahmanya');
  });

  test('every everyday Archana opens with the god\'s moola mantram (founder texts)', () {
    final planner = DailyRitualPlanner(repo);
    const want = {
      'shiva': 'Om Namah Shivaya', 'hanuman': 'Om Hanumate Namah', 'ganapathy': 'Om Gam Ganapataye Namah',
      'sai_baba': 'Om Sai Ram', 'lakshmi': 'Om Shreem Mahalakshmyai Namah', 'venkateswara': 'Om Namo Venkatesaya',
      'surya': 'Om Suryaya Namah', 'ayyappa': 'Swamiye Saranam Ayyappa',
      'durga': 'Om Dum Durgayai Namah', 'subrahmanya': 'Om Saravanabhavaya Namah',
    };
    for (final e in want.entries) {
      final plan = planner.plan(repo.deities[e.key]!, RitualSlot.morning, form: ArchanaForm.short);
      final kinds = plan.steps.map((s) => s.kind).toList();
      final at = kinds.indexOf(RitualStepKind.mantram);
      expect(at, greaterThanOrEqualTo(0), reason: e.key);
      expect(kinds[at + 1], RitualStepKind.archana, reason: e.key);
      expect(plan.steps[at].stotra!.lines.single.translit, e.value, reason: e.key);
      // In the sanctum too (ritual vidhanam).
      final v = planner.toVidhanam(plan).steps.map((s) => s.upachara).toList();
      expect(v[v.indexOf('archana') - 1], 'moolamantram', reason: e.key);
    }
    // Every god's own Guruswamy render (Puppy, 29 Nov 2026); Shiva's old
    // library japa loop is replaced, not kept as an alternate.
    for (final g in want.keys) {
      final st = repo.stotras['moola_mantram_$g']!;
      expect(st.sung.uri, 'manifest://audio.gs.$g.moola_mantram', reason: g);
      expect(st.alternates, isEmpty, reason: g);
    }
  });

  test('Sunday: Aditya Hridayam is in the daily (short) morning ritual', () {
    final plan = DailyRitualPlanner(repo).plan(repo.deities['surya']!, RitualSlot.morning, form: ArchanaForm.short);
    expect(plan.steps.map((s) => s.kind), [
      RitualStepKind.sankalpam, RitualStepKind.chant, RitualStepKind.offering, RitualStepKind.deepam,
      RitualStepKind.mantram, RitualStepKind.archana, RitualStepKind.song, RitualStepKind.aarti,
    ]);
    expect(plan.steps[1].stotra!.id, 'aditya_hridayam');
  });

  test('morning and evening plans, Sunday Surya arghyam', () {
    final planner = DailyRitualPlanner(repo);
    final m = planner.plan(repo.deities['venkateswara']!, RitualSlot.morning);
    expect(m.steps.map((s) => s.kind), [RitualStepKind.sankalpam, RitualStepKind.suprabhatam, RitualStepKind.deepam, RitualStepKind.mantram, RitualStepKind.archana, RitualStepKind.song, RitualStepKind.aarti]);
    final sun = planner.plan(repo.deities['surya']!, RitualSlot.morning);
    expect(sun.steps.any((s) => s.kind == RitualStepKind.chant && s.stotra!.id == 'aditya_hridayam'), isTrue);
    expect(sun.steps.any((s) => s.kind == RitualStepKind.offering && s.offering == 'arghyam'), isTrue);
    final e = planner.plan(repo.deities['shiva']!, RitualSlot.evening);
    expect(e.steps.map((s) => s.kind), [RitualStepKind.deepam, RitualStepKind.aarti, RitualStepKind.chant, RitualStepKind.closing]);
    expect(e.steps[2].stotra!.id, 'lingashtakam');
  });

  test('after the Archana: the day song for every Day God (Sun stays chant-along)', () {
    final planner = DailyRitualPlanner(repo);
    // Day God weekday map: Mon Shiva … Sun Surya.
    const want = {
      'shiva': ['manifest://audio.free.lingashtakam'],
      'hanuman': ['manifest://audio.cc.hanuman_chalisa'],
      'ayyappa': ['manifest://audio.cc.harivarasanam_sailaja'],
      // Founder (1 Dec 2026): Guru Stotram, then Sai Saranam (audio only); the
      // "Telugu songs" track was a mislabelled Ashtottara loop and is gone.
      'sai_baba': ['manifest://audio.free.guru_stotram', 'manifest://audio.cc.sai_saranam'],
      'lakshmi': ['manifest://audio.free.lakshmi_aarti', 'manifest://audio.cc.lalitha_sahasranamam'],
      'durga': ['manifest://audio.free.lakshmi_aarti', 'manifest://audio.cc.lalitha_sahasranamam'],
      'venkateswara': ['manifest://audio.cc.vishnu_sahasranamam'],
      // Build 27: Surya's after-Archana song is Aditya Hridayam (its
      // recording is not bundled yet, so the slot is still a placeholder
      // and the sanctum flows filter the song out until it lands), and
      // Murugan's is his Ahvanam chant (a bundled bhajan pack).
      'surya': ['placeholder://audio/stotra/aditya_hridayam/sung'],
      'subrahmanya': ['manifest://audio.free.subrahmanya_chant'],
    };
    for (final e in want.entries) {
      final plan = planner.plan(repo.deities[e.key]!, RitualSlot.morning);
      final kinds = plan.steps.map((s) => s.kind).toList();
      final songs = plan.steps.where((s) => s.kind == RitualStepKind.song).expand((s) => s.songs).map((x) => x.audio.uri).toList();
      expect(songs, e.value, reason: e.key);
      if (songs.isNotEmpty) expect(kinds.indexOf(RitualStepKind.song), kinds.indexOf(RitualStepKind.archana) + 1, reason: e.key);
    }
  });

  test('Ayyappa ritual as a sanctum pooja: archana, and Harivarasanam only once at the closing', () {
    final planner = DailyRitualPlanner(repo);
    final d = repo.deities['ayyappa']!;
    final morning = planner.toVidhanam(planner.plan(d, RitualSlot.morning, form: ArchanaForm.short));
    expect(morning.steps.first.upachara, 'sankalpam');
    expect(morning.steps.singleWhere((s) => s.upachara == 'archana').target, planner.archanaNames(d, ArchanaForm.short).length);
    expect(morning.steps.last.upachara, 'closing');
    final evening = planner.toVidhanam(planner.plan(d, RitualSlot.evening));
    expect(evening.steps.where((s) => s.upachara == 'chant'), isEmpty);
    expect(evening.steps.map((s) => s.upachara), containsAllInOrder(['deepam', 'aarti', 'namaskaram', 'closing']));
  });

  test('the Archana is one form every day (16 names), no Short/Full choice', () async {
    final s = await state('2026-11-27T07:00:00+05:30');
    expect(s.archanaFormFor(s.today), ArchanaForm.short);
    expect(s.ritualPlan(RitualSlot.morning).form, ArchanaForm.short);
    expect(s.archanaFormFor(s.today.add(const Duration(days: 1))), ArchanaForm.short);
  });

  test('done-state and streak', () async {
    final s = await state('2026-11-27T07:00:00+05:30', {
      'ritual:2026-11-25': ['morning'], 'ritual:2026-11-26': ['morning', 'evening'],
    });
    expect(s.ritualDone(RitualSlot.morning), isFalse);
    expect(s.ritualStreak(RitualSlot.morning), 2, reason: 'today still ahead');
    await s.setRitualDone(RitualSlot.morning, true);
    expect(s.ritualStreak(RitualSlot.morning), 3);
    expect(s.ritualStreak(RitualSlot.evening), 1);
  });

  test('evening reminder anchors to my time or to local sunset', () async {
    final s = await state('2026-11-27T07:00:00+05:30');
    await s.setReminders(evening: const ReminderTime(18, 30));
    expect(s.ritualReminderAt(RitualSlot.evening), DateTime.utc(2026, 11, 27, 13, 0));
    await s.setEveningAnchor(EveningAnchor.sunset);
    expect(s.ritualReminderAt(RitualSlot.evening), s.panchang.sunset);
  });
}
