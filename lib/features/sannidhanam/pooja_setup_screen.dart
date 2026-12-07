import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../core/audio/audio_manifest.dart';
import '../../core/content/localized.dart';
import '../../core/content/models.dart';
import '../../core/content/pack_repository.dart';
import '../../core/rituals/daily_rituals.dart';
import '../../core/voice/recitation.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../pooja_engine/pooja_session.dart';
import '../../pooja_engine/sanctum_bridge.dart';
import '../grantham/chant_player_screen.dart';
import '../padi/padi_pooja_screen.dart';
import 'placeholder_sanctum.dart';
import 'pooja_screen.dart';

/// Gods whose painted plate sanctum opens in the Sannidhanam: Ayyappa plus
/// the seven Day Gods (plates v2, 29 Nov 2026), and Durga + Murugan, whose
/// plates landed 2 Dec 2026 — all ten gods now open their own sanctum.
/// Every one runs the same 8-icon flow and Watch Mode; the plate only
/// changes the look.
class PoojaSetupBodyGate {
  static const openSanctums = {'ayyappa', 'surya', 'shiva', 'hanuman', 'ganapathy', 'sai_baba', 'lakshmi', 'venkateswara', 'durga', 'subrahmanya'};

  /// The god's own painted plate, or null while its plate is still being
  /// prepared (founder bug, 2 Dec 2026: Durga and Subrahmanya silently
  /// became Ayyappa). NEVER another god: a plateless god keeps its own
  /// pack, its own steps and the neutral stand-in sanctum (its own glyph
  /// medallion and colours) until its plate lands.
  static String? plateFor(String deityId) => openSanctums.contains(deityId) ? deityId : null;

  /// Gods whose sanctum waits for its plate and who are greeted neutrally
  /// meanwhile (build-21 N10). Empty since 2 Dec 2026: Durga's and
  /// Murugan's plates have landed, so every god is greeted with its own
  /// words.
  static const neutralGreeting = <String>{};

  /// The Sannidhanam greeting for the devotee's god: always that god's own
  /// (never the stand-in sanctum's god), or null for a neutral welcome.
  static LocalizedText? greetingFor(DeityPack d) => neutralGreeting.contains(d.id) ? null : d.greeting;

  /// Gods whose morning ritual runs inside the sanctum (one-tap Today pooja,
  /// Elder Mode). Only Ayyappa, whose ritual is the Guruswamy sequence; the
  /// other Day Gods keep the guided ritual screen, which plays their day song.
  static const ritualSanctums = {'ayyappa'};
}

/// Pushed from Today ("Daily Pooja"); the Sannidhanam tab shows the same body.
class PoojaSetupScreen extends StatelessWidget {
  const PoojaSetupScreen({super.key, required this.deityId});
  final String deityId;

  @override
  Widget build(BuildContext context) {
    final deity = context.app.repo.deities[deityId]!;
    return Scaffold(
      appBar: AppBar(title: BiL(deity.name, style: Theme.of(context).textTheme.titleLarge)),
      body: PoojaSetupBody(deityId: deityId),
    );
  }
}

/// The god's plate, mode (Hands-on / Watch), and exactly two poojas (founder
/// decision, 29 Nov 2026, for elderly devotees): the 5-minute Archana and the
/// Guruswamy Nitya Pooja. The Archana is one form everywhere (no Short/Full).
class PoojaSetupBody extends StatefulWidget {
  const PoojaSetupBody({super.key, required this.deityId, this.header});
  final String deityId;
  final Widget? header;

  @override
  State<PoojaSetupBody> createState() => _PoojaSetupBodyState();
}

class _PoojaSetupBodyState extends State<PoojaSetupBody> {
  PoojaMode? _mode;
  String? _vidhanamId;
  final _previewBridge = SanctumBridge();

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    final requested = app.repo.deities[widget.deityId]!;
    // The devotee's own god, always (founder bug, 2 Dec 2026): a god whose
    // painted plate has not landed yet is never swapped for another god —
    // its pooja runs in the neutral stand-in sanctum below.
    final deity = requested;
    // Founder rule (6 Dec 2026): every god's everyday pooja OPENS in
    // Darshan (Watch) mode; Hands-on is the devotee's choice, never the
    // starting point. No last-used mode is persisted for pooja start.
    final mode = _mode ?? PoojaMode.watch;
    final choices = PoojaChoices.of(app.repo, deity);
    final choice = choices.firstWhere((c) => c.id == _vidhanamId, orElse: () => choices.first);
    final sankalpam = app.sankalpam(deity: deity, vratam: null);

    Widget section(Widget title) => Padding(padding: const EdgeInsets.fromLTRB(4, 20, 4, 8), child: title);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        ?widget.header,
        if (PoojaSetupBodyGate.plateFor(requested.id) == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GoldCard(
              key: const Key('sanctum-plate-coming'),
              child: Row(children: [
                const Icon(Icons.info_outline, color: K.gold),
                const SizedBox(width: 12),
                Expanded(child: Bi((l) => l.sanctumPlateComing(l.localeName == 'te' ? requested.name.of('te') : requested.name.of('en')), style: tt.bodyMedium)),
              ]),
            ),
          ),
        ClipRRect(
          borderRadius: BorderRadius.circular(K.radius),
          child: SizedBox(
            height: 300,
            child: DeityPlate(deity: deity, fallback: PlaceholderSanctum(bridge: _previewBridge, deity: deity)),
          ),
        ),
        section(Bi((l) => l.poojaHow, style: tt.titleMedium)),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _ModeCard(selected: mode == PoojaMode.handsOn, icon: Icons.back_hand_outlined,
              title: (l) => l.modeHandsOn, desc: (l) => l.modeHandsOnDesc, key: const Key('mode-handsOn'),
              onTap: () => setState(() => _mode = PoojaMode.handsOn))),
          const SizedBox(width: 12),
          Expanded(child: _ModeCard(selected: mode == PoojaMode.watch, icon: Icons.visibility_outlined,
              title: (l) => l.modeWatch, desc: (l) => l.modeWatchDesc, key: const Key('mode-watch'),
              onTap: () => setState(() => _mode = PoojaMode.watch))),
        ]),
        section(Bi((l) => l.choosePooja, style: tt.titleMedium)),
        for (final c in choices)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GoldCard(
              key: Key('pooja-choice-${c.id}'),
              onTap: () => setState(() => _vidhanamId = c.id),
              color: c.id == choice.id ? K.maroon : null,
              child: Row(children: [
                Icon(c.id == PoojaChoices.archanaId ? Icons.local_florist_outlined : c.id == PoojaChoices.dailyId ? Icons.wb_sunny_outlined : Icons.record_voice_over_outlined,
                    color: c.id == choice.id ? K.goldSoft : K.maroon),
                const SizedBox(width: 12),
                Expanded(
                  child: BiPair(context.t(c.vidhanam.name), context.t2(c.vidhanam.name),
                      style: tt.titleMedium?.copyWith(color: c.id == choice.id ? Colors.white : K.maroon)),
                ),
                if (c.id == choice.id) const Icon(Icons.check_circle, color: K.goldSoft),
              ]),
            ),
          ),
        if (deity.id == 'ayyappa')
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GoldCard(
              key: const Key('pooja-choice-padi'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                fullscreenDialog: true,
                builder: (_) => PadiPoojaScreen(deity: deity),
              )),
              child: Row(children: [
                const Icon(Icons.stairs_outlined, color: K.maroon),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    BiPair(context.l.padiTitle, context.l2.padiTitle, style: tt.titleMedium?.copyWith(color: K.maroon)),
                    Bi((l) => l.padiCardDesc, style: tt.bodySmall),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: K.maroon),
              ]),
            ),
          ),
        // Founder (6 Dec 2026): the 108 Sharanalu get their own entry on
        // the Ayyappa page itself, beside the Padi card — the song version
        // only (the spoken Sharanu Ghosha was removed the same day).
        if (deity.id == 'ayyappa')
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GoldCard(
              key: const Key('pooja-choice-sharanalu'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const ChantPlayerScreen(stotraId: 'ayyappa_saranam_108'),
              )),
              child: Row(children: [
                const Icon(Icons.music_note_outlined, color: K.maroon),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    BiPair(context.l.sharanaluTitle, context.l2.sharanaluTitle, style: tt.titleMedium?.copyWith(color: K.maroon)),
                    Bi((l) => l.sharanaluCardDesc, style: tt.bodySmall),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: K.maroon),
              ]),
            ),
          ),
        section(Bi((l) => l.sankalpamFor(app.devoteeName.isEmpty ? l.devotee : app.devoteeName), style: tt.titleMedium)),
        GoldCard(
          child: Text(sankalpam.full, style: tt.bodyMedium?.copyWith(height: 1.6)),
        ),
        const SizedBox(height: 24),
        FilledButton(
          key: const Key('begin-pooja'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => PoojaScreen(deity: deity, vidhanam: choice.vidhanam, mode: mode, sankalpamText: sankalpam.full),
          )),
          child: Bi((l) => l.beginPooja, style: tt.titleMedium?.copyWith(color: Colors.white), align: CrossAxisAlignment.center,
              secondaryColor: K.goldSoft),
        ),
      ],
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({super.key, required this.selected, required this.icon, required this.title, required this.desc, required this.onTap});
  final bool selected;
  final IconData icon;
  final String Function(AppLocalizations l) title, desc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return GoldCard(
      onTap: onTap,
      color: selected ? K.maroon : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: selected ? K.goldSoft : K.maroon),
          const Spacer(),
          if (selected) const Icon(Icons.check_circle, color: K.goldSoft, size: 20),
        ]),
        const SizedBox(height: 10),
        Bi(title, style: tt.titleSmall?.copyWith(color: selected ? Colors.white : K.maroon),
            secondaryColor: selected ? K.goldSoft : null),
        const SizedBox(height: 6),
        Text(desc(context.l), style: tt.bodySmall?.copyWith(color: selected ? Colors.white70 : K.inkSoft)),
      ]),
    );
  }
}

/// The two poojas a devotee chooses from in the Sannidhanam.
class PoojaChoice {
  const PoojaChoice(this.id, this.vidhanam);
  final String id;
  final PoojaVidhanam vidhanam;
}

class PoojaChoices {
  static const archanaId = 'archana5';
  static const guruswamyId = 'guruswamy_nitya';
  static const dailyId = PoojaSession.dailyPoojaId;

  /// The god's one Archana: its namavali, voiced by the short recording
  /// when there is one (Ayyappa: Guruswamy's 16-name Archana), else the full
  /// recording, else shown silently.
  static PoojaStep? archanaStep(PackRepository repo, DeityPack d) {
    // The god's own ritual archana first (Surya: the Dwadasa namavali).
    final own = d.rituals.archana;
    for (final id in [?own, ...d.stotras, ...d.chantings]) {
      final s = repo.stotras[id];
      if (s == null || !(id == own || s.category == 'ashtottaram' || s.category == 'saranam')) continue;
      final rec = !s.shortSung.isPlaceholder ? s.shortSung : s.sung;
      var names = s.lines.length > 16 && !s.shortSung.isPlaceholder ? s.lines.take(16).toList() : s.lines;
      // Founder rule (2 Dec 2026): the words on screen are the words being
      // sung. When the step's recording is another pack's own chant, that
      // pack's lines are what is chanted — show them, not this pack's.
      // (Ayyappa: the short Archana recording chants the 16-name Shodasha
      // Namavali, while the pack it is borrowed from holds the 108
      // Saranams; the step now displays the namavali names.)
      final sungText = repo.stotraForSung(rec);
      if (sungText != null && sungText.id != s.id && sungText.lines.isNotEmpty) {
        names = sungText.lines;
      }
      final step = PoojaStep.archana(
        title: const LocalizedText({'en': 'Archana', 'te': 'అర్చన'}),
        instruction: const LocalizedText({'en': 'Offer one flower for each name.', 'te': 'ప్రతి నామానికి ఒక పుష్పం సమర్పించండి.'}),
        names: names,
      );
      return step.withVoice(rec);
    }
    return null;
  }

  /// The god's own Guruswamy track for one everyday step.
  static MediaRef _gs(DeityPack d, String suffix) => MediaRef('manifest://audio.gs.${d.id}.$suffix');

  /// Build 27 part 2b (founder, 4 Dec 2026): Venkateswara's Edu Kondala
  /// call as a recited step — the recording is the step, and the screen
  /// shows the call's own line, the words being sung at that moment (the
  /// moola mantram step carries its chanted line the same way, in the
  /// mantra). Its length is the recording's own, from the manifest.
  static PoojaStep _eduKondalaStep(MediaRef voice) => PoojaStep(
        upachara: 'edu_kondala',
        title: const LocalizedText({'en': 'Edu Kondala Call', 'te': 'ఏడుకొండల పిలుపు'}),
        instruction: const LocalizedText({
          'en': 'Chant the Edu Kondala call with folded hands.',
          'te': 'చేతులు జోడించి ఏడుకొండల పిలుపు పలకండి.',
        }),
        mantra: const LocalizedText({
          'en': 'Edu Kondalavada Venkata Ramana Govinda Govinda',
          'te': 'ఏడుకొండలవాడా వెంకటరమణా గోవిందా గోవిందా',
        }),
        voice: voice,
        action: PoojaAction.none,
        target: 1,
        autoDurationSec: (AudioManifest.instance.tracks['audio.gs.venkateswara.edu_kondala']?.durationSec ?? 0).toDouble(),
      );

  /// The first step with [upachara] in any of the god's own poojas.
  static PoojaStep? _borrow(DeityPack d, String upachara) {
    for (final p in d.poojas) {
      for (final s in p.steps) {
        if (s.upachara == upachara) return s;
      }
    }
    return null;
  }

  /// Steps the two light packs (Sai Baba, Surya) do not carry, built on
  /// Ayyappa's template — same titles, instructions, actions and timings —
  /// with the god's own mantra line, in the pack's own convention
  /// ("Om Sai Ram — …" / "Om Suryaya Namaha — …").
  static PoojaStep _templateStep(DeityPack d, String upachara) {
    final sai = d.id == 'sai_baba';
    final mantraHead = sai ? ('Om Sai Ram', 'ఓం సాయి రామ్') : ('Om Suryaya Namaha', 'ఓం సూర్యాయ నమః');
    PoojaStep make(LocalizedText title, LocalizedText instruction, PoojaAction action, int target, double secs, (String, String) offering) => PoojaStep(
          upachara: upachara,
          title: title,
          instruction: instruction,
          mantra: LocalizedText({'en': '${mantraHead.$1} — ${offering.$1}', 'te': '${mantraHead.$2} — ${offering.$2}'}),
          voice: _gs(d, switch (upachara) {'dhoopam' => 'step_25', 'coconut' => 'coconut', _ => 'step_31'}),
          action: action,
          target: target,
          autoDurationSec: secs,
        );
    return switch (upachara) {
      'dhoopam' => make(
          const LocalizedText({'en': 'Dhoopam', 'te': 'ధూపం'}),
          const LocalizedText({'en': 'Wave the incense: draw three circles.', 'te': 'ధూపం: మూడు వలయాలు గీయండి.'}),
          PoojaAction.dragCircle, 3, 10, ('dhoopam aaghrapayami', 'ధూపం ఆఘ్రాపయామి')),
      'coconut' => make(
          const LocalizedText({'en': 'Coconut', 'te': 'కొబ్బరికాయ'}),
          const LocalizedText({'en': 'Break the coconut: swipe down firmly.', 'te': 'కొబ్బరికాయ కొట్టండి: గట్టిగా కిందికి స్వైప్ చేయండి.'}),
          PoojaAction.swipeDown, 1, 6, ('narikelam samarpayami', 'నారికేళం సమర్పయామి')),
      _ => make(
          const LocalizedText({'en': 'Mantrapushpam', 'te': 'మంత్రపుష్పం'}),
          const LocalizedText({'en': 'Offer flowers with folded hands.', 'te': 'చేతులు జోడించి మంత్రపుష్పం సమర్పించండి.'}),
          PoojaAction.shower, 1, 15, ('mantrapushpam samarpayami', 'మంత్రపుష్పం సమర్పయామి')),
    };
  }

  /// THE EVERYDAY ARCHANA (founder spec, 2 Dec 2026, evening — supersedes
  /// the same morning's order after his build-24 phone check) — one fixed
  /// order for every god, Ayyappa's template, only the god's own content
  /// changes: moola mantram → Deepam → Dhoopam → Pushpam → Sankalpam →
  /// Archana → Naivedyam → Kobbari → Aarthi → Mantrapushpam → Namaskaram →
  /// closing → the god's after-Archana song(s) (build 27). One god carries
  /// two extra steps inside the order: Venkateswara's Edu Kondala call
  /// sounds immediately before and immediately after his Archana (founder,
  /// 4 Dec 2026). The offerings
  /// come first; the Sankalpam and the names come
  /// after them; there is no standalone Ganta step (the bell still rings
  /// inside the Dhoopam and Aarthi actions). Every step carries the god's
  /// own Guruswamy recording, so
  /// Guruswamy speaks the instruction at every step in both modes: the
  /// pack steps point at placeholder voices, so the step voices are wired
  /// here to the per-god tracks (step_03/23/25/27/29/31/36, the Archana-16
  /// render, and the spoken pushpam / bell / coconut instructions).
  /// Sai Baba's Archana keeps the full Ashtottaram recording (founder,
  /// 1 Dec 2026) inside this same structure.
  static List<PoojaStep> everydaySteps(PackRepository repo, DeityPack d) {
    final planner = DailyRitualPlanner(repo);
    final m = planner.moolaMantram(d);
    final opening = m == null ? null : DailyRitualPlanner.moolaMantramStep(m);
    var archana = archanaStep(repo, d);
    if (archana != null && archana.voice.isPlaceholder) {
      // The god's namavali has no recording of its own (the 16-name packs
      // point at placeholders): the god's own Archana-16 Guruswamy render
      // speaks it. A god WITH a namavali recording keeps it — Ayyappa's
      // short 16, Sai Baba's full Ashtottaram cycle (founder, 1 Dec 2026).
      archana = archana.withVoice(_gs(d, 'archana_16'));
    }
    // Build 27 part 2b (founder, 4 Dec 2026): for Venkateswara alone, the
    // Edu Kondala call wraps the Archana — once immediately before it and
    // once immediately after it (before Naivedyam), the two honest
    // boundaries of the Archana-16, which is one continuous recording with
    // no seams to weave into. Only when the call's recording is bundled:
    // a spoken step never enters the flow silent. The founder's repetition
    // guard admits this one recording exactly twice (see QueueGuard).
    final eduKondala = d.id == 'venkateswara' && archana != null && AudioManifest.instance.assetFor(_gs(d, 'edu_kondala')) != null
        ? _eduKondalaStep(_gs(d, 'edu_kondala'))
        : null;
    PoojaStep voiced(String upachara, String suffix) {
      final s = _borrow(d, upachara) ?? _templateStep(d, upachara);
      return s.withVoice(_gs(d, suffix));
    }

    return [
      ?opening,
      voiced('deepam', 'step_03'),
      voiced('dhoopam', 'step_25'),
      voiced('pushpam', 'pushpam'),
      ?_borrow(d, 'sankalpam'),
      ?eduKondala,
      ?archana,
      ?eduKondala,
      voiced('naivedyam', 'step_27'),
      voiced('coconut', 'coconut'),
      voiced('aarti', 'step_29'),
      voiced('mantrapushpam', 'step_31'),
      voiced('namaskaram', 'step_23'),
      voiced('closing', 'step_36'),
      // Build 27 (founder, 3 Dec 2026): the god's after-Archana song(s)
      // close the pooja, in Hands-on and Darshan alike — bundled
      // recordings only, and never a repeat of the closing chant the
      // closing step just played (Ayyappa's Harivarasanam).
      ...planner.songSteps(d),
    ];
  }

  /// Short names for the Archana label (the pack names are long).
  static const _short = {'sai_baba': ('Sai Baba', 'సాయిబాబా')};

  /// True when the god's Archana plays the whole namavali recording (no
  /// short-form recording), so it runs far past five minutes.
  static bool archanaIsFullNamavali(PackRepository repo, DeityPack d) {
    final own = d.rituals.archana;
    final s = own == null ? null : repo.stotras[own];
    return s != null && Recitation.recordingFor(s.shortSung) == null && Recitation.recordingFor(s.sung) != null;
  }

  /// Founder brief, 29 Nov 2026: three poojas, in this order.
  /// 1. Archana: the short nitya pooja with the 16-name Archana (under 5 min).
  /// 2. Daily Pooja: the full vidhanam with step 24 replaced by the 16-name
  ///    Archana, one gapless queue (about 20 min).
  /// 3. Guruswamy Nitya Pooja: every step in Guruswamy's voice, unchanged.
  static List<PoojaChoice> of(PackRepository repo, DeityPack d) {
    final base = d.pooja('nitya5') ?? d.poojas.first;
    final archana = archanaStep(repo, d);
    // Founder, 29 Nov 2026: the Archana opens with the god's moola mantram.
    final m = DailyRitualPlanner(repo).moolaMantram(d);
    final opening = m == null ? null : DailyRitualPlanner.moolaMantramStep(m);
    // The Daily Pooja is one gapless Guruswamy queue: the mantram enters it
    // only once its recording is bundled (no silent gap in the queue).
    final heardOpening = opening != null && Recitation.recordingFor(opening.voice) != null ? opening : null;
    // Founder, 1 Dec 2026: a label never promises a time it does not keep.
    // An Archana voiced by the god's full namavali recording (Sai Baba: the
    // 108-name cycle, about 13 min) drops the "5-minute" promise.
    final full = archana != null && archanaIsFullNamavali(repo, d);
    final five = PoojaVidhanam(
      id: archanaId,
      name: full
          ? LocalizedText({
              'en': '${_short[d.id]?.$1 ?? d.name.of('en')} Archana — with full Ashtottaram',
              'te': '${_short[d.id]?.$2 ?? d.name.of('te')} అర్చన — సంపూర్ణ అష్టోత్తరంతో',
            })
          : const LocalizedText({'en': '5-minute Archana', 'te': '5 నిమిషాల అర్చన'}),
      lengthMin: full ? 16 : 5,
      // Founder spec, 2 Dec 2026 (evening): the everyday Archana is the
      // fixed 12-step order (see everydaySteps), not the raw nitya5 list.
      steps: archana == null ? base.steps : everydaySteps(repo, d),
    );
    final gs = d.pooja(guruswamyId);
    final at24 = gs == null ? -1 : gs.steps.indexWhere((s) => s.voice.uri.endsWith('.step_24'));
    final daily = gs == null || archana == null || at24 < 0
        ? null
        : PoojaVidhanam(
            id: dailyId,
            name: const LocalizedText({'en': 'Daily Pooja', 'te': 'దైనిక పూజ'}),
            lengthMin: 20,
            steps: [...gs.steps.take(at24), ?heardOpening, archana, ...gs.steps.skip(at24 + 1)],
          );
    return [
      PoojaChoice(archanaId, five),
      if (daily != null) PoojaChoice(dailyId, daily),
      if (gs != null)
        PoojaChoice(guruswamyId, PoojaVidhanam(
          id: gs.id,
          name: const LocalizedText({'en': 'Guruswamy Nitya Pooja', 'te': 'గురుస్వామి నిత్య పూజ'}),
          lengthMin: gs.lengthMin,
          steps: gs.steps,
        )),
    ];
  }
}

/// The god's painted sanctum plate. Every god has its own plate since
/// 2 Dec 2026 (Durga + Murugan completed the set); the fallback only covers
/// a plate file failing to load.
class DeityPlate extends StatelessWidget {
  const DeityPlate({super.key, required this.deity, required this.fallback});
  final DeityPack deity;
  final Widget fallback;

  static const plates = PoojaSetupBodyGate.openSanctums;
  static String? assetFor(String id) => plates.contains(id) ? 'assets/plates/$id.jpg' : null;

  @override
  Widget build(BuildContext context) {
    final a = assetFor(deity.id);
    if (a == null) return fallback;
    return Image.asset(a, key: Key('deity-plate-${deity.id}'), fit: BoxFit.cover, alignment: const Alignment(0, -0.35),
        errorBuilder: (_, _, _) => fallback);
  }
}
