/// The vratam screens (Phase A flagship, build-21 audit N1): Samagri,
/// Vidhanam, Katha, Udyapanam and Tracker — the founder's section order
/// (7 Dec 2026), Samagri first and the Tracker kept last — built on the
/// vratam pack (e.g. assets/packs/vratams/ayyappa_mandala.json) and the
/// deeksha record in AppState. Reached from the Today hero (Join /
/// Continue, Today's Katha, Samagri checklist, Begin Udyapanam) and from
/// vratam notifications.
///
/// Streaks live only here (reverence rule: never inside the sanctum).
/// Katha has no recordings yet, so it is text only with the honest chip
/// (founder decision D-A: no device-TTS voice).
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../core/content/localized.dart';
import '../../core/content/models.dart';
import '../../core/content/pack_repository.dart';
import '../../core/voice/recitation.dart';
import '../../pooja_engine/pooja_session.dart';
import '../../pooja_engine/screen_awake.dart';
import '../sannidhanam/pooja_screen.dart';
import '../sannidhanam/pooja_setup_screen.dart';
import '../today/today_screen.dart' show DayRing;
import 'join_sheet.dart';

enum VratamTab { katha, samagri, sankalpam, vidhanam, tracker, udyapanam }

class VratamScreen extends StatefulWidget {
  const VratamScreen({super.key, required this.vratamId, this.initialTab = VratamTab.samagri});
  final String vratamId;
  final VratamTab initialTab;

  /// The five tabs, in the founder's order (7 Dec 2026): Samagri,
  /// Vidhanam, Katha, Udyapanam, Tracker. The screen opens on Samagri.
  /// Sankalpam opens the Tracker, which carries the Sankalpam text.
  static const tabs = [VratamTab.samagri, VratamTab.vidhanam, VratamTab.katha, VratamTab.udyapanam, VratamTab.tracker];
  static int indexOf(VratamTab t) => switch (t) {
    VratamTab.samagri => 0,
    VratamTab.vidhanam => 1,
    VratamTab.katha => 2,
    VratamTab.udyapanam => 3,
    _ => 4,
  };

  @override
  State<VratamScreen> createState() => _VratamScreenState();
}

class _VratamScreenState extends State<VratamScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: VratamScreen.tabs.length, vsync: this, initialIndex: VratamScreen.indexOf(widget.initialTab));

  @override
  void initState() {
    super.initState();
    // The screen stays awake while the devotee is with the vratam
    // (founder, 8 Dec 2026: no auto-lock during any pooja).
    unawaited(ScreenAwake.enable());
  }

  @override
  void dispose() {
    unawaited(ScreenAwake.disable());
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    final v = app.repo.vratams[widget.vratamId];
    if (v == null) {
      return Scaffold(appBar: AppBar(), body: Center(child: Text(widget.vratamId)));
    }
    return Scaffold(
      appBar: AppBar(
        title: BiL(v.name, style: tt.titleLarge),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: K.maroon,
          indicatorColor: K.gold,
          tabs: [
            Tab(key: const ValueKey('vratam-tab-samagri'), text: context.l.samagri),
            Tab(key: const ValueKey('vratam-tab-vidhanam'), text: context.l.vidhanam),
            Tab(key: const ValueKey('vratam-tab-katha'), text: context.l.katha),
            Tab(key: const ValueKey('vratam-tab-udyapanam'), text: context.l.udyapanam),
            Tab(key: const ValueKey('vratam-tab-tracker'), text: context.l.tracker),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _SamagriTab(vratam: v),
          _VidhanamTab(vratam: v),
          _KathaTab(vratam: v),
          _UdyapanamTab(vratam: v, onVidhanam: () => _tabs.animateTo(1)),
          _TrackerTab(vratam: v, onUdyapanam: () => _tabs.animateTo(3)),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ Tracker

class _TrackerTab extends StatelessWidget {
  const _TrackerTab({required this.vratam, required this.onUdyapanam});
  final VratamPack vratam;
  final VoidCallback onUdyapanam;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    final r = app.deekshas[vratam.id];
    final deity = app.repo.deities[vratam.deityId];
    final children = <Widget>[];
    if (r == null) {
      // Not joined yet: what it is, and the one button to begin.
      children.addAll([
        GoldCard(
          key: const ValueKey('vratam-not-joined'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(context.t(vratam.summary), style: tt.bodyLarge),
            const SizedBox(height: 8),
            Text(context.l.joinDaysStandard(vratam.defaultDays), style: tt.bodySmall?.copyWith(color: K.inkSoft)),
            const SizedBox(height: 14),
            FilledButton.icon(
              key: const ValueKey('vratam-start'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              onPressed: () => showJoinVratamSheet(context, vratam),
              icon: const Icon(Icons.self_improvement),
              label: Text(context.l.startDeeksha),
            ),
          ]),
        ),
      ]);
    } else {
      final today = app.today;
      final day = r.dayNumber(today);
      final started = day >= 1;
      final finished = r.isFinished(today);
      final req = app.requiredChecks(vratam);
      final checks = r.checksOn(today);
      children.addAll([
        GoldCard(
          key: const ValueKey('vratam-tracker'),
          child: Row(children: [
            DayRing(day: day.clamp(0, r.totalDays), total: r.totalDays, size: 104),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  started ? context.l.dayOf(day.clamp(1, r.totalDays), r.totalDays) : context.l.startsIn(1 - day),
                  key: const ValueKey('vratam-day'),
                  style: tt.titleLarge?.copyWith(color: K.maroon),
                ),
                const SizedBox(height: 4),
                if (started && !finished) Text(context.l.daysLeft(r.daysLeft(today)), style: tt.bodyMedium),
                if (started) Text(context.l.streak(r.streak(today, req)), key: const ValueKey('vratam-streak'), style: tt.bodySmall?.copyWith(color: K.inkSoft)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        if (finished || (started && day >= r.totalDays))
          FilledButton.icon(
            key: const ValueKey('vratam-go-udyapanam'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: K.gold),
            onPressed: onUdyapanam,
            icon: const Icon(Icons.flag_outlined),
            label: Text(context.l.beginUdyapanam),
          ),
        if (deity != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('vratam-today-pooja'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PoojaSetupScreen(deityId: deity.id))),
            icon: const Icon(Icons.temple_hindu_outlined),
            label: BiL(deity.name, style: tt.titleSmall),
          ),
        ],
        if (started && !finished) ...[
          _checkSection(context, context.l.morning, 'm', vratam.morningChecklist, checks),
          _checkSection(context, context.l.evening, 'e', vratam.eveningChecklist, checks),
        ],
        if (deity != null) ...[
          _heading(context, context.l.joinSankalpam),
          GoldCard(
            key: const ValueKey('vratam-sankalpam'),
            child: Text(app.sankalpam(deity: deity, vratam: vratam).full, style: tt.bodyMedium?.copyWith(height: 1.6)),
          ),
        ],
      ]);
    }
    if (vratam.rules.isNotEmpty) {
      children.addAll([_heading(context, context.l.rules), _bullets(context, vratam.rules)]);
    }
    if (vratam.fasting.isNotEmpty) {
      children.addAll([_heading(context, context.l.fasting), _bullets(context, vratam.fasting)]);
    }
    if (r != null) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: TextButton(
            key: const ValueKey('vratam-cancel'),
            onPressed: () => _confirmCancel(context, app),
            child: Text(context.l.stopDeeksha, style: const TextStyle(color: K.inkSoft)),
          ),
        ),
      );
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 32), children: children);
  }

  Future<void> _confirmCancel(BuildContext context, AppState app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(c.l.stopDeekshaConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(MaterialLocalizations.of(c).cancelButtonLabel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(MaterialLocalizations.of(c).okButtonLabel)),
        ],
      ),
    );
    if (ok == true) await app.cancelDeeksha(vratam.id);
  }

  Widget _checkSection(BuildContext context, String title, String prefix, List<ChecklistItem> items, Set<String> done) {
    if (items.isEmpty) return const SizedBox.shrink();
    final app = context.app;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _heading(context, title),
      GoldCard(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: [
          for (final c in items)
            CheckboxListTile(
              key: ValueKey('check-$prefix:${c.id}'),
              value: done.contains('$prefix:${c.id}'),
              onChanged: (_) => app.toggleCheck(vratam.id, '$prefix:${c.id}'),
              title: Text(context.t(c.text)),
              subtitle: c.detail == null ? null : Text(context.t(c.detail!)),
              activeColor: K.maroon,
              controlAffinity: ListTileControlAffinity.leading,
            ),
        ]),
      ),
    ]);
  }
}

Widget _heading(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
  child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: K.maroon)),
);

Widget _bullets(BuildContext context, List<LocalizedText> items) => GoldCard(
  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    for (final t in items)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.only(top: 7, right: 10), child: Icon(Icons.circle, size: 6, color: K.gold)),
          Expanded(child: Text(context.t(t), style: Theme.of(context).textTheme.bodyMedium)),
        ]),
      ),
  ]),
);

// ------------------------------------------------------------------ Katha

class _KathaTab extends StatelessWidget {
  const _KathaTab({required this.vratam});
  final VratamPack vratam;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    final r = app.deekshas[vratam.id];
    final day = r == null ? 1 : r.dayNumber(app.today).clamp(1, r.totalDays);
    final today = vratam.kathaForDay(day);
    if (vratam.katha.isEmpty) return const SizedBox.shrink();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        for (final k in vratam.katha)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GoldCard(
              key: ValueKey('katha-${k.chapter}'),
              color: identical(k, today) ? K.goldSoft.withValues(alpha: 0.45) : null,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: BiL(k.title, style: tt.titleMedium?.copyWith(color: K.maroon))),
                  if (identical(k, today)) Text(context.l.todayKatha, key: const ValueKey('katha-today'), style: tt.labelMedium?.copyWith(color: K.gold)),
                ]),
                const SizedBox(height: 8),
                Text(context.t(k.text), style: tt.bodyMedium?.copyWith(height: 1.6)),
                // D-A: no recording yet, so no play button, only the chip.
                if (Recitation.usesPlaceholder(k.audio)) ...[
                  const SizedBox(height: 8),
                  PlaceholderChip(context.l.placeholderVoice),
                ],
              ]),
            ),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------------ Samagri

class _SamagriTab extends StatelessWidget {
  const _SamagriTab({required this.vratam});
  final VratamPack vratam;

  @override
  Widget build(BuildContext context) {
    final front = vratam.extraChecklist('irumudiFront');
    final back = vratam.extraChecklist('irumudiBack');
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _list(context, context.l.samagriChecklist, 'samagri', vratam.samagri),
        if (front.isNotEmpty) _list(context, context.l.irumudiFront, 'irumudiFront', front),
        if (back.isNotEmpty) _list(context, context.l.irumudiBack, 'irumudiBack', back),
      ],
    );
  }

  /// A checklist that works before and during the vratam (kept per vratam,
  /// not per day: what is packed stays packed).
  Widget _list(BuildContext context, String title, String key, List<ChecklistItem> items) {
    final app = context.app;
    final k = '${vratam.id}:$key';
    final done = app.checklist(k);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _heading(context, '$title · ${done.length}/${items.length}'),
      GoldCard(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: [
          for (final c in items)
            CheckboxListTile(
              key: ValueKey('samagri-$key-${c.id}'),
              value: done.contains(c.id),
              onChanged: (_) => app.toggleChecklist(k, c.id),
              title: Text(context.t(c.text)),
              subtitle: c.detail == null ? null : Text(context.t(c.detail!)),
              activeColor: K.maroon,
              controlAffinity: ListTileControlAffinity.leading,
            ),
        ]),
      ),
    ]);
  }
}

// ------------------------------------------------------------------ Vidhanam

/// The vratam's DAILY vidhanam, when its pack declares one
/// (`vidhanamPoojaId`) against a registry deity — founder decision,
/// 13 Dec 2026 (build 1.2.5): the Mandala Deeksha's daily Vidhanam is
/// not a separate flow and not the Shodasha pooja; it is the everyday
/// 5-minute Ayyappa Archana, the deity's own Archana choice
/// ([PoojaChoices.archanaId]), kept as the deeksha's daily routine.
/// 'archana5' resolves to the deity's Archana choice; any other declared
/// id resolves to the deity pooja of that id. The steps are re-wrapped
/// as a vratam flow (Darshan-only, engine-enforced) under the vratam's
/// own id. Null when the pack declares nothing resolvable — its own
/// `udyapanam` steps then ARE its vidhanam (Satyanarayana: the full
/// 77-step flow lives under that key, SATYANARAYANA-TEXT-VERIFIED §4)
/// and both tabs keep their original behaviour.
PoojaVidhanam? dailyVidhanamFor(PackRepository repo, VratamPack vratam) {
  final deity = repo.deities[vratam.deityId];
  if (deity == null) return null;
  if (vratam.vidhanamPoojaId == PoojaChoices.archanaId) {
    for (final c in PoojaChoices.of(repo, deity)) {
      if (c.id == PoojaChoices.archanaId) {
        return PoojaVidhanam(id: '${vratam.id}:vidhanam', name: c.vidhanam.name, lengthMin: c.vidhanam.lengthMin, steps: c.vidhanam.steps, kind: PoojaFlowKind.vratam);
      }
    }
    return null;
  }
  final p = deity.pooja(vratam.vidhanamPoojaId);
  if (p == null) return null;
  return PoojaVidhanam(id: '${vratam.id}:vidhanam', name: p.name, lengthMin: p.lengthMin, steps: p.steps, kind: PoojaFlowKind.vratam);
}

/// The Vidhanam tab: the vratam's pooja itself — its steps in order and
/// the door into the sanctum. A pack that declares a daily vidhanam
/// (Mandala → the everyday Archana) lists and launches THAT here, and
/// its closing steps live in the Udyapanam tab; a pack without one
/// stores its whole vidhanam under its `udyapanam` key and the launched
/// [PoojaVidhanam] keeps that id (Satyanarayana, unchanged).
class _VidhanamTab extends StatelessWidget {
  const _VidhanamTab({required this.vratam});
  final VratamPack vratam;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    final r = app.deekshas[vratam.id];
    // The registry deity when the vratam's god has one (Mandala →
    // Ayyappa); otherwise the pack's own sanctum host (Satyanarayana,
    // build 28) — its pooja opens its own sanctum and plate.
    final deity = app.repo.deities[vratam.deityId] ?? vratam.sanctumHost;
    final daily = dailyVidhanamFor(app.repo, vratam);
    final steps = daily?.steps ?? vratam.udyapanam;
    final done = r?.completedAt != null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        GoldCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, s) in steps.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CircleAvatar(radius: 13, backgroundColor: K.goldSoft, child: Text('${i + 1}', style: tt.labelMedium?.copyWith(color: K.maroon))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      BiL(s.title, style: tt.titleSmall?.copyWith(color: K.maroon)),
                      Text(context.t(s.instruction), style: tt.bodySmall),
                    ]),
                  ),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        if (done)
          GoldCard(
            key: const ValueKey('vidhanam-done'),
            child: Row(children: [
              const Icon(Icons.check_circle, color: K.success),
              const SizedBox(width: 10),
              Expanded(child: Text(context.l.poojaComplete, style: tt.titleMedium)),
            ]),
          )
        else if (r != null && deity != null && daily != null)
          FilledButton.icon(
            key: const ValueKey('vidhanam-begin'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                fullscreenDialog: true,
                builder: (_) => PoojaScreen(
                  deity: deity,
                  // The deeksha's daily routine, launched in Darshan
                  // mode — vratams have no Hands-on variant (founder
                  // rule, 5 Dec 2026; the engine enforces it too, see
                  // modeForFlow).
                  vidhanam: daily,
                  mode: PoojaMode.watch,
                  sankalpamText: app.sankalpam(deity: deity, vratam: vratam).full,
                  // Finishing the day's Archana marks the day's pooja in
                  // the tracker (the pack's morning "pooja" check, where
                  // it carries one) — it does NOT complete the deeksha;
                  // only the Udyapanam does (founder, 13 Dec 2026).
                  onCompleted: () {
                    if (vratam.morningChecklist.any((c) => c.id == 'pooja')) {
                      unawaited(app.markCheck(vratam.id, 'm:pooja'));
                    }
                  },
                ),
              ),
            ),
            icon: const Icon(Icons.temple_hindu_outlined),
            label: Text(context.l.beginPooja),
          )
        else if (r != null && deity != null)
          FilledButton.icon(
            key: const ValueKey('vidhanam-begin'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                fullscreenDialog: true,
                builder: (_) => PoojaScreen(
                  deity: deity,
                  // A vratam's own pooja: marked [PoojaFlowKind.vratam]
                  // and launched in Darshan mode — vratams have no
                  // Hands-on variant (founder rule, 5 Dec 2026; the
                  // engine enforces it too, see modeForFlow).
                  vidhanam: PoojaVidhanam(id: '${vratam.id}:udyapanam', name: LocalizedText({'en': context.l.vidhanam, 'te': context.l2.vidhanam}), lengthMin: 5, steps: vratam.udyapanam, kind: PoojaFlowKind.vratam),
                  mode: PoojaMode.watch,
                  sankalpamText: app.sankalpam(deity: deity, vratam: vratam).full,
                  onCompleted: () => app.completeDeeksha(vratam.id),
                ),
              ),
            ),
            icon: const Icon(Icons.flag),
            label: Text(context.l.beginUdyapanam),
          )
        else
          FilledButton.icon(
            key: const ValueKey('vidhanam-join-first'),
            onPressed: () => showJoinVratamSheet(context, vratam),
            icon: const Icon(Icons.self_improvement),
            label: Text(context.l.startDeeksha),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------------ Udyapanam

/// The Udyapanam tab: the conclusion of the vratam. Two shapes:
/// a pack with a daily vidhanam (Mandala) keeps its closing steps HERE,
/// with their own Begin — performing them is what completes the
/// deeksha (founder, 13 Dec 2026). A pack without one follows the
/// verified vidhi: no separate concluding rite — the vratam ends inside
/// the Vidhanam, with its closing steps (SATYANARAYANA-TEXT-VERIFIED
/// §4) — so its tab shows those closing steps and the completion state,
/// and points the devotee to the Vidhanam tab to perform them.
class _UdyapanamTab extends StatelessWidget {
  const _UdyapanamTab({required this.vratam, required this.onVidhanam});
  final VratamPack vratam;
  final VoidCallback onVidhanam;

  /// The closing steps of the flow: from Sarvopachara to the end where
  /// the pack has one, else the last four steps.
  List<PoojaStep> get _closing {
    final steps = vratam.udyapanam;
    final at = steps.indexWhere((s) => s.upachara == 'sarvopachara');
    if (at >= 0) return steps.sublist(at);
    return steps.length <= 4 ? steps : steps.sublist(steps.length - 4);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    final r = app.deekshas[vratam.id];
    final done = r?.completedAt != null;
    if (dailyVidhanamFor(app.repo, vratam) != null) {
      // Mandala shape: the closing steps live here, with their own
      // Begin; completing THIS flow completes the deeksha.
      final deity = app.repo.deities[vratam.deityId] ?? vratam.sanctumHost;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          GoldCard(
            child: Text(context.l.udyapanamClosingIntro, style: tt.bodyMedium?.copyWith(height: 1.6)),
          ),
          const SizedBox(height: 12),
          GoldCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, s) in _closing.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    CircleAvatar(radius: 13, backgroundColor: K.goldSoft, child: Text('${i + 1}', style: tt.labelMedium?.copyWith(color: K.maroon))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        BiL(s.title, style: tt.titleSmall?.copyWith(color: K.maroon)),
                        Text(context.t(s.instruction), style: tt.bodySmall),
                      ]),
                    ),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 16),
          if (done)
            GoldCard(
              key: const ValueKey('udyapanam-done'),
              child: Row(children: [
                const Icon(Icons.check_circle, color: K.success),
                const SizedBox(width: 10),
                Expanded(child: Text(context.l.poojaComplete, style: tt.titleMedium)),
              ]),
            )
          else if (r != null && deity != null)
            FilledButton.icon(
              key: const ValueKey('udyapanam-begin'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  fullscreenDialog: true,
                  builder: (_) => PoojaScreen(
                    deity: deity,
                    // The deeksha's closing rite: a vratam flow, Darshan
                    // mode only (founder rule, 5 Dec 2026).
                    vidhanam: PoojaVidhanam(id: '${vratam.id}:udyapanam', name: LocalizedText({'en': context.l.vidhanam, 'te': context.l2.vidhanam}), lengthMin: 5, steps: vratam.udyapanam, kind: PoojaFlowKind.vratam),
                    mode: PoojaMode.watch,
                    sankalpamText: app.sankalpam(deity: deity, vratam: vratam).full,
                    onCompleted: () => app.completeDeeksha(vratam.id),
                  ),
                ),
              ),
              icon: const Icon(Icons.flag),
              label: Text(context.l.beginUdyapanam),
            )
          else
            FilledButton.icon(
              key: const ValueKey('udyapanam-join-first'),
              onPressed: () => showJoinVratamSheet(context, vratam),
              icon: const Icon(Icons.self_improvement),
              label: Text(context.l.startDeeksha),
            ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        GoldCard(
          child: Text(context.l.udyapanamIntro, style: tt.bodyMedium?.copyWith(height: 1.6)),
        ),
        const SizedBox(height: 12),
        GoldCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, s) in _closing.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CircleAvatar(radius: 13, backgroundColor: K.goldSoft, child: Text('${i + 1}', style: tt.labelMedium?.copyWith(color: K.maroon))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      BiL(s.title, style: tt.titleSmall?.copyWith(color: K.maroon)),
                      Text(context.t(s.instruction), style: tt.bodySmall),
                    ]),
                  ),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        if (done)
          GoldCard(
            key: const ValueKey('udyapanam-done'),
            child: Row(children: [
              const Icon(Icons.check_circle, color: K.success),
              const SizedBox(width: 10),
              Expanded(child: Text(context.l.poojaComplete, style: tt.titleMedium)),
            ]),
          )
        else
          FilledButton.icon(
            key: const ValueKey('udyapanam-go-vidhanam'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            onPressed: onVidhanam,
            icon: const Icon(Icons.temple_hindu_outlined),
            label: Text(context.l.vidhanam),
          ),
      ],
    );
  }
}
