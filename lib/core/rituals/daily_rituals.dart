/// Daily Rituals: Nitya Archana, morning (sunrise) and evening (sunset).
///
/// The planner is pure data: it turns a god's pack into an ordered list of
/// ritual steps. The same plan drives the guided ritual screen for every god
/// and, where a sanctum exists, the pooja engine (via [toVidhanam]).
/// Archana length always comes from the pack (full = every name in the
/// namavali, short = the pack's shortCount), so the verified 108 names fill
/// in with no code change.
library;

import '../audio/audio_manifest.dart';
import '../content/localized.dart';
import '../content/models.dart';
import '../content/pack_repository.dart';

enum RitualSlot { morning, evening }

enum ArchanaForm { full, short }

enum RitualStepKind { sankalpam, suprabhatam, chant, offering, deepam, mantram, archana, song, aarti, closing }

/// A recording played as a ritual step (the day's song after the Archana).
class RitualSong {
  const RitualSong({required this.id, required this.title, required this.audio});
  final String id;
  final LocalizedText title;
  final MediaRef audio;
}

class RitualStep {
  const RitualStep(this.kind, {this.stotra, this.names = const [], this.offering, this.songs = const []});
  final RitualStepKind kind;

  /// Suprabhatam / chant / moola mantram text (and its recording slot).
  final StotraItem? stotra;

  /// Archana names (one flower each).
  final List<TextLine> names;

  /// e.g. 'arghyam' for Surya.
  final String? offering;

  /// The day's song(s) after the Archana, in order.
  final List<RitualSong> songs;
}

class RitualPlan {
  const RitualPlan({required this.slot, required this.deity, required this.form, required this.steps});
  final RitualSlot slot;
  final DeityPack deity;
  final ArchanaForm form;
  final List<RitualStep> steps;

  RitualStep? get archana {
    for (final s in steps) {
      if (s.kind == RitualStepKind.archana) return s;
    }
    return null;
  }
}

class DailyRitualPlanner {
  const DailyRitualPlanner(this.repo);
  final PackRepository repo;

  /// All archana names for [deity] (empty if the pack has none yet).
  List<TextLine> archanaNames(DeityPack deity, ArchanaForm form) {
    final s = repo.stotras[deity.rituals.archana];
    if (s == null) return const [];
    if (form == ArchanaForm.full) return s.lines;
    // The short form is paired with the pack's short recording; when that
    // recording is another pack's own chant, its names are the short text
    // (founder rule, 2 Dec 2026: screen words = sung words — Ayyappa's
    // short Archana chants the Shodasha Namavali, not the first 16 of the
    // 108 Saranams).
    final shortText = repo.stotraForSung(s.shortSung);
    if (shortText != null && shortText.id != s.id && shortText.lines.isNotEmpty) {
      return shortText.lines;
    }
    final n = deity.rituals.shortCount.clamp(1, s.lines.length);
    return s.lines.take(n).toList();
  }

  /// The after-Archana songs for [deity] (stotras or bhajans), with the
  /// recording slot of each. Which of them are bundled is the screen's call.
  List<RitualSong> daySongs(DeityPack deity) => [
        for (final id in deity.rituals.afterArchana)
          if (repo.stotras[id] case final s?)
            RitualSong(id: id, title: s.title, audio: s.sung)
          else if (repo.bhajans[id] case final b?)
            RitualSong(id: id, title: b.title, audio: b.audio),
      ];

  /// [deity]'s after-Archana songs as sanctum pooja steps (build 27,
  /// founder, 3 Dec 2026: after the day Pooja a bhajan for each god, in
  /// Hands-on and Darshan alike). One template for every god:
  /// - only songs whose recording is actually bundled become steps;
  /// - a song that IS the god's closing chant is not repeated — the
  ///   closing step already plays it (Ayyappa's Harivarasanam; the same
  ///   overlap exists for Durga's and Lakshmi's Lakshmi Aarti);
  /// - a song step is recited (no action): its recording is the step and
  ///   the step ends when the recording ends. It can always be skipped
  ///   (see PoojaSession.skipStep) — a song can run 56 minutes.
  List<PoojaStep> songSteps(DeityPack deity) => _songSteps(deity, daySongs(deity));

  List<PoojaStep> _songSteps(DeityPack deity, List<RitualSong> songs) => [
        for (final song in songs)
          if (song.audio.uri != deity.closingAudio.uri && AudioManifest.instance.assetFor(song.audio) != null)
            PoojaStep(
              upachara: 'song',
              title: song.title,
              instruction: song.title,
              mantra: const LocalizedText({'en': ''}),
              voice: song.audio,
              action: PoojaAction.none,
              target: 1,
              // The step ends on the recording's end; the timeline length
              // is the recording's own, so Watch Mode never sits in silence
              // past it (an unknown length ends the wait at once and the
              // step completes when the recording does).
              autoDurationSec: (AudioManifest.instance.tracks[song.audio.uri.replaceFirst(AudioManifest.scheme, '')]?.durationSec ?? 0).toDouble(),
            ),
      ];

  RitualPlan plan(DeityPack deity, RitualSlot slot, {ArchanaForm form = ArchanaForm.full}) {
    final r = deity.rituals;
    StotraItem? st(String? id) => id == null ? null : repo.stotras[id];
    final steps = <RitualStep>[];
    if (slot == RitualSlot.morning) {
      steps.add(const RitualStep(RitualStepKind.sankalpam));
      final supra = st(r.suprabhatam);
      if (supra != null) steps.add(RitualStep(RitualStepKind.suprabhatam, stotra: supra));
      // e.g. Sunday: Aditya Hridayam + Surya arghyam / namaskaram. In every
      // Archana form (the daily form is the short one, so a full-only gate
      // kept Sunday's chant out of Sunday's ritual).
      final chant = st(r.morningChant);
      if (chant != null) steps.add(RitualStep(RitualStepKind.chant, stotra: chant));
      if (r.morningOffering != null) steps.add(RitualStep(RitualStepKind.offering, offering: r.morningOffering));
      steps.add(const RitualStep(RitualStepKind.deepam));
      final names = archanaNames(deity, form);
      // Founder, 29 Nov 2026: the Archana opens with the god's moola
      // mantram, chanted (its recording when bundled, else shown silently).
      final mantram = st(r.moolaMantram);
      if (names.isNotEmpty && mantram != null) steps.add(RitualStep(RitualStepKind.mantram, stotra: mantram));
      // The namavali's own recording slot (audio.sung) goes with the step.
      if (names.isNotEmpty) steps.add(RitualStep(RitualStepKind.archana, names: names, stotra: st(r.archana)));
      // The day's song: its real recording plays straight after the Archana.
      final songs = daySongs(deity);
      if (songs.isNotEmpty) steps.add(RitualStep(RitualStepKind.song, songs: songs));
      steps.add(const RitualStep(RitualStepKind.aarti));
    } else {
      steps.add(const RitualStep(RitualStepKind.deepam));
      steps.add(const RitualStep(RitualStepKind.aarti));
      final chant = st(r.eveningChant);
      if (chant != null) steps.add(RitualStep(RitualStepKind.chant, stotra: chant));
      steps.add(const RitualStep(RitualStepKind.closing));
    }
    return RitualPlan(slot: slot, deity: deity, form: form, steps: steps);
  }

  /// The god's moola mantram as a pooja step at the Archana's opening
  /// (Hands-on and Watch Mode): its recording plays when bundled; with no
  /// recording the line is shown and the step moves on by itself.
  static PoojaStep moolaMantramStep(StotraItem m) => PoojaStep(
        upachara: 'moolamantram',
        title: const LocalizedText({'en': 'Moola Mantram', 'te': 'మూల మంత్రం'}),
        instruction: const LocalizedText({'en': 'Chant the moola mantram with folded hands.', 'te': 'చేతులు జోడించి మూల మంత్రం జపించండి.'}),
        mantra: LocalizedText({'en': m.lines.map((l) => l.translit).join(' '), 'te': m.lines.map((l) => l.script).join(' ')}),
        voice: m.sung,
        action: PoojaAction.none,
        target: 1,
        autoDurationSec: 6,
      );

  /// The moola mantram that opens [deity]'s Archana, if the pack names one.
  StotraItem? moolaMantram(DeityPack deity) {
    final id = deity.rituals.moolaMantram;
    return id == null ? null : repo.stotras[id];
  }

  /// The plan as a pooja for the sanctum (Hands-on or Watch Mode). Upachara
  /// steps are borrowed from the god's own vidhanam so mantras and gestures
  /// stay identical to the full pooja.
  PoojaVidhanam toVidhanam(RitualPlan plan) {
    final d = plan.deity;
    final base = [...d.poojas.expand((p) => p.steps)];
    PoojaStep? up(String u) {
      for (final s in base) {
        if (s.upachara == u) return s;
      }
      return null;
    }

    final out = <PoojaStep>[];
    void add(PoojaStep? s) {
      if (s != null) out.add(s);
    }

    for (final s in plan.steps) {
      switch (s.kind) {
        case RitualStepKind.sankalpam:
          add(up('sankalpam'));
          add(up('bell'));
        case RitualStepKind.suprabhatam || RitualStepKind.chant:
          final t = s.stotra!;
          // The closing already plays this chant (Ayyappa: Harivarasanam).
          if (d.closingAudio.uri.endsWith('/${t.id}') || d.closingAudio.uri == t.sung.uri) continue;
          out.add(PoojaStep(
            upachara: 'chant',
            title: t.title,
            instruction: t.title,
            mantra: LocalizedText({'en': t.lines.map((l) => l.translit).join(' '), 'te': t.lines.map((l) => l.script).join(' ')}),
            voice: MediaRef.none,
            action: PoojaAction.none,
            target: 1,
            autoDurationSec: (t.lines.length * 6).clamp(10, 120).toDouble(),
          ));
        case RitualStepKind.offering:
          add(up(s.offering!) ?? up('arghyam'));
        case RitualStepKind.deepam:
          add(up('deepam'));
        case RitualStepKind.mantram:
          out.add(moolaMantramStep(s.stotra!));
        case RitualStepKind.archana:
          out.add(PoojaStep.archana(
            title: const LocalizedText({'en': 'Nitya Archana', 'te': 'నిత్య అర్చన'}),
            instruction: const LocalizedText({'en': 'Offer one flower for each name.', 'te': 'ప్రతి నామానికి ఒక పుష్పం సమర్పించండి.'}),
            names: s.names,
          ));
        case RitualStepKind.song:
          // The day's songs join the sanctum pooja as recited steps
          // (build 27), the same steps the everyday flow appends after its
          // closing: bundled recordings only, and never a repeat of the
          // god's closing chant, which the closing step plays.
          out.addAll(_songSteps(d, s.songs));
        case RitualStepKind.aarti:
          add(up('aarti'));
        case RitualStepKind.closing:
          add(up('namaskaram'));
      }
    }
    // Every pooja ends with the god's closing (Ayyappa: Harivarasanam, curtains).
    add(up('closing'));
    final total = out.fold<double>(0, (a, s) => a + s.autoDurationSec).round();
    return PoojaVidhanam(
      id: 'ritual_${plan.slot.name}_${plan.form.name}',
      name: plan.slot == RitualSlot.morning
          ? const LocalizedText({'en': 'Morning Nitya Archana', 'te': 'ఉదయ నిత్య అర్చన'})
          : const LocalizedText({'en': 'Evening Deeparadhana', 'te': 'సాయంత్ర దీపారాధన'}),
      lengthMin: (total / 60).ceil(),
      steps: out,
    );
  }
}
