import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../core/content/localized.dart';
import '../../core/content/models.dart';
import '../../core/content/pack_repository.dart';
import '../../core/rituals/daily_rituals.dart';
import '../../core/voice/recitation.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../pooja_engine/pooja_session.dart';
import '../../pooja_engine/sanctum_bridge.dart';
import 'placeholder_sanctum.dart';
import 'pooja_screen.dart';

/// Gods whose painted plate sanctum opens in the Sannidhanam: Ayyappa plus
/// the seven Day Gods (plates v2, 29 Nov 2026). Every one runs the same
/// 8-icon flow and Watch Mode; the plate only changes the look.
class PoojaSetupBodyGate {
  static const openSanctums = {'ayyappa', 'surya', 'shiva', 'hanuman', 'ganapathy', 'sai_baba', 'lakshmi', 'venkateswara'};
  static String openFor(String deityId) => openSanctums.contains(deityId) ? deityId : 'ayyappa';

  /// Gods whose sanctum waits for its plate and who are greeted neutrally
  /// meanwhile (build-21 N10). Durga is greeted with her own words.
  static const neutralGreeting = {'subrahmanya'};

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
    final deity = app.repo.deities[PoojaSetupBodyGate.openFor(requested.id)]!;
    final mode = _mode ?? (app.elderMode ? PoojaMode.watch : PoojaMode.handsOn);
    final choices = PoojaChoices.of(app.repo, deity);
    final choice = choices.firstWhere((c) => c.id == _vidhanamId, orElse: () => choices.first);
    final sankalpam = app.sankalpam(deity: deity, vratam: null);

    Widget section(Widget title) => Padding(padding: const EdgeInsets.fromLTRB(4, 20, 4, 8), child: title);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        ?widget.header,
        if (requested.id != deity.id)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GoldCard(
              child: Row(children: [
                const Icon(Icons.info_outline, color: K.gold),
                const SizedBox(width: 12),
                Expanded(child: Bi((l) => l.sanctumAfterReview(l.localeName == 'te' ? requested.name.of('te') : requested.name.of('en')), style: tt.bodyMedium)),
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
      final names = s.lines.length > 16 && !s.shortSung.isPlaceholder ? s.lines.take(16).toList() : s.lines;
      final step = PoojaStep.archana(
        title: const LocalizedText({'en': 'Archana', 'te': 'అర్చన'}),
        instruction: const LocalizedText({'en': 'Offer one flower for each name.', 'te': 'ప్రతి నామానికి ఒక పుష్పం సమర్పించండి.'}),
        names: names,
      );
      return step.withVoice(rec);
    }
    return null;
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
      steps: archana == null ? base.steps : base.withArchana(archana, opening: opening).steps,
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

/// The god's painted sanctum plate (Ayyappa + the Day God plates v2); any
/// other god keeps the stand-in until its plate arrives.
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
