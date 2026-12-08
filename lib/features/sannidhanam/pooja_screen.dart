import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../core/content/models.dart';
import '../../core/audio/kalpam_audio.dart' show sequencePlayer;
import '../../l10n/gen/app_localizations.dart';
import '../../core/voice/recitation.dart';
import '../../pooja_engine/pooja_session.dart';
import '../../pooja_engine/sanctum_bridge.dart';
import '../../pooja_engine/screen_awake.dart';
import 'sanctum_sounds.dart';
import '../../pooja_engine/tts_voice.dart';
import 'sanctum_view.dart';

/// The bottom panel's share of the sanctum view, sent to Unity so it can
/// fit the whole plate (deepam row, flower-shower landing zone) above the
/// panel. Build 28 (founder's small-screen finding, 5 Dec 2026): the cap
/// was 0.4, but on small phones (iPhone SE/mini class, taller still with
/// Elder Mode text) the panel's true share passes 0.4 — the clamped value
/// made Unity fit the plate into too tall a band and its bottom slid
/// behind the panel. The cap is now 0.55, and Unity's own clamps match.
double sanctumBottomInset(double panelHeight, double viewHeight) {
  if (viewHeight <= 0) return 0;
  return (panelHeight / viewHeight).clamp(0.0, 0.55);
}

/// The pooja itself: the sanctum fills the screen, a calm HUD below shows
/// the step, its mantra and what to do. No points, no streaks, no
/// notifications while this screen is open (NotificationGate).
class PoojaScreen extends StatefulWidget {
  const PoojaScreen({
    super.key,
    required this.deity,
    required this.vidhanam,
    required this.mode,
    required this.sankalpamText,
    this.voice,
    this.timeScale,
    this.useSensors,
    this.onCompleted,
  });

  /// Called once when the pooja reaches its closing (e.g. mark today's ritual done).
  final VoidCallback? onCompleted;

  /// Test hooks: fast Watch Mode, no platform sensors.
  static double debugTimeScale = 1;
  static bool debugUseSensors = true;

  /// Test hook: the session of the pooja on screen (device capture tests
  /// drive the gestures step by step).
  static final ValueNotifier<PoojaSession?> debugSession = ValueNotifier(null);

  final DeityPack deity;
  final PoojaVidhanam vidhanam;
  final PoojaMode mode;
  final String sankalpamText;
  final VoicePort? voice;
  final double? timeScale;
  final bool? useSensors;

  @override
  State<PoojaScreen> createState() => _PoojaScreenState();
}

class _PoojaScreenState extends State<PoojaScreen> {
  final _bridge = SanctumBridge();
  late final SanctumSounds _sounds = SanctumSounds(_bridge, widget.deity);
  late final PoojaSession _session;
  StreamSubscription<AccelerometerEvent>? _accel;
  final _clock = Stopwatch()..start();
  bool _reported = false;
  final bool _unity = SanctumView.willUseUnity;
  StreamSubscription<SanctumEvent>? _readySub;

  @override
  void initState() {
    super.initState();
    // The screen stays awake for the whole pooja (founder, 8 Dec 2026).
    unawaited(ScreenAwake.enable());
    final app = AppScope.read(context);
    final lang = app.lang;
    _session = PoojaSession(
      deity: widget.deity,
      vidhanam: widget.vidhanam,
      mode: widget.mode,
      bridge: _bridge,
      lang: lang,
      sankalpamText: widget.sankalpamText,
      devoteeName: app.devoteeName,
      gotra: app.gotra,
      sanctumExtra: {'recordedSfx': _sounds.recorded},
      voice: widget.voice ?? TtsVoice(lang),
      timeScale: widget.timeScale ?? PoojaScreen.debugTimeScale,
      sequencePlayer: sequencePlayer,
      resolve: Recitation.recordingFor,
    );
    PoojaScreen.debugSession.value = _session;
    if (widget.useSensors ?? PoojaScreen.debugUseSensors) {
      try {
        _accel = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen(
          (e) => _session.sceneRecognizer?.accel(e.x, e.y, e.z, _clock.elapsedMicroseconds / 1e6),
          onError: (_) {},
          cancelOnError: true,
        );
      } catch (_) {}
    }
    _session.addListener(() {
      if (_session.status == PoojaStatus.completed && !_reported) {
        _reported = true;
        widget.onCompleted?.call();
      }
    });
    if (_unity) {
      // The 3D sanctum takes a moment to load: begin once it says ready (or
      // once the stand-in has taken over, which also says ready).
      _readySub = _bridge.events.listen((e) {
        if (e.type == SanctumEventType.ready) _session.start();
      });
    } else {
      // let the sanctum subscribe first, then begin
      WidgetsBinding.instance.addPostFrameCallback((_) => _session.start());
    }
  }

  @override
  void dispose() {
    unawaited(ScreenAwake.disable());
    _accel?.cancel();
    _readySub?.cancel();
    if (PoojaScreen.debugSession.value == _session) PoojaScreen.debugSession.value = null;
    _reported = true; // leaving early is not completing
    _session.end();
    final v = _session.voice;
    if (v is TtsVoice) v.dispose();
    _session.dispose();
    unawaited(_sounds.dispose());
    super.dispose();
  }

  String _liquid(AppLocalizations l, String id) => switch (id) {
    'water' => l.liquidWater,
    'milk' => l.liquidMilk,
    'panchamrutam' => l.liquidPanchamrutam,
    'ghee' => l.liquidGhee,
    _ => id,
  };

  final _sanctumKey = GlobalKey();
  final _panelKey = GlobalKey();
  double _sentBottom = -1;

  /// D11: Unity fits the plate above the bottom panel. Measured after each
  /// layout; sent when the panel's share of the view changes (mode switch,
  /// name pause, completion).
  void _sendInsets() {
    final view = _sanctumKey.currentContext?.findRenderObject() as RenderBox?;
    final panel = _panelKey.currentContext?.findRenderObject() as RenderBox?;
    if (view == null || panel == null || !view.hasSize || !panel.hasSize || view.size.height <= 0) return;
    final bottom = sanctumBottomInset(panel.size.height, view.size.height);
    if ((bottom - _sentBottom).abs() < 0.02) return;
    _sentBottom = bottom;
    _bridge.send(SanctumCommand.setInsets(top: 0.04, bottom: double.parse(bottom.toStringAsFixed(3))));
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        backgroundColor: const Color(0xFF1A0A06),
        body: ListenableBuilder(
          listenable: _session,
          builder: (context, _) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _sendInsets();
            });
            return Stack(
              children: [
                // The sanctum fills the screen below the top bar. During a
                // hands-on gesture step the panel shrinks to a slim strip, so the
                // devotee's swipe, pour or circle lands on the sanctum itself.
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 96,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  // Touching the scene performs nothing (actions fire only from the
                  // icon bar); only the armed aarti plate follows the finger.
                  child: ClipRect(
                    key: _sanctumKey,
                    child: SanctumView(bridge: _bridge, deity: widget.deity, recognizer: () => _session.sceneRecognizer),
                  ),
                ),
                Positioned(top: 0, left: 0, right: 0, child: SafeArea(child: _topBar(context))),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: KeyedSubtree(key: _panelKey, child: _session.status == PoojaStatus.completed ? _complete(context) : _hud(context)),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final s = _session;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                key: const Key('pooja-close'),
                tooltip: context.l.endPooja,
                icon: const Icon(Icons.close, color: K.goldSoft),
                onPressed: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: Text(
                  context.t(widget.vidhanam.name),
                  style: tt.titleMedium?.copyWith(color: K.goldSoft),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (s.status != PoojaStatus.completed)
                Text(context.l.stepOf(s.stepIndex + 1, s.stepCount), style: tt.labelMedium?.copyWith(color: K.goldSoft)),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: s.overallProgress,
                minHeight: 3,
                backgroundColor: Colors.white12,
                valueColor: const AlwaysStoppedAnimation(K.goldBright),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                // D17 (founder brief, 29 Nov 2026): the 3D build shows the
                // founder's painted plates, so no idol chip there; only the
                // flat stand-in sanctum keeps its label.
                if (!_unity || SanctumView.unityFailed) PlaceholderChip(context.l.placeholderSanctum),
                // This step has no Guruswamy recording: shown, not spoken
                // (device TTS is off; ASSETS_TODO lists the missing files).
                // Since 2 Dec 2026 a step WITH a recording speaks it in
                // both modes, so the chip means exactly "no recording yet".
                if (Recitation.usesPlaceholder(_session.step.voice) && _session.step.upachara != 'sankalpam')
                  PlaceholderChip(context.l.placeholderVoice),
                if (_session.waitingForVoice) PlaceholderChip(context.l.guruswamyFinishing),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _hud(BuildContext context) {
    final s = _session;
    final step = s.step;
    final archana = step.action == PoojaAction.archana && step.names.isNotEmpty;
    final mantra = step.mantra.of(context.app.lang);
    // The upachara icon bar shows on EVERY step in both modes (founder
    // contract, 29 Nov 2026); the strip itself says which mode runs and
    // behaves per mode (build-21 audit R3).
    return _iconStrip(context, s, archana, mantra);
  }

  /// Hands-on: the step's title and text (silent: no voice during actions)
  /// and the upachara icon bar. Actions fire only from these icons; the
  /// glowing icon is the one this step waits for.
  Widget _iconStrip(BuildContext context, PoojaSession s, bool archana, String mantra) {
    final tt = Theme.of(context).textTheme;
    final step = s.step;
    final expected = s.expectedIcon;
    final running = s.runningAction;
    final stopped = s.status == PoojaStatus.stopped;
    final held = s.status == PoojaStatus.paused || stopped;
    // Every tap answers (founder brief, 29 Nov 2026): an inert icon says
    // why in this line.
    final hint = stopped
        ? context.l.poojaStopped
        : s.namePause
        ? context.l.hintNamePause
        : running != null
        ? (s.lastTap == 'busy' ? context.l.tapWait : context.l.actionRunning(UpacharaBar.labelOf(context.l, running)))
        : expected == null
        ? context.l.beingPerformed
        : context.l.hintTapIcon;
    final watch = s.mode == PoojaMode.watch;
    return Container(
      key: Key('gesture-strip-${s.mode.name}'),
      color: K.maroonDeep.withValues(alpha: 0.9),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Which mode is running, always visible: Watch performs every
            // step for the devotee; Hands-on waits for the glowing icon.
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
              child: Row(
                key: Key('mode-badge-${s.mode.name}'),
                children: [
                  Icon(watch ? Icons.visibility_outlined : Icons.back_hand_outlined, color: K.goldBright, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      watch ? '${context.l.modeWatch} · ${context.l.beingPerformed}' : context.l.modeHandsOn,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.labelMedium?.copyWith(color: K.goldBright),
                    ),
                  ),
                  if (s.showsCount)
                    Text(
                      context.l.countOf(s.actionsDone, step.target),
                      key: const Key('action-count'),
                      style: tt.labelMedium?.copyWith(color: Colors.white),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Expanded(
                    child: BiL(
                      step.title,
                      style: tt.titleMedium?.copyWith(color: K.goldSoft),
                      secondaryColor: Colors.white70,
                    ),
                  ),
                  if (archana)
                    Text(context.l.nameOf(s.nameIndex + 1, step.names.length), style: tt.labelMedium?.copyWith(color: K.goldSoft)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: s.namePause
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          s.sankalpamNameLine,
                          key: const Key('sankalpam-name-line'),
                          style: tt.titleMedium?.copyWith(color: K.goldSoft, fontFamily: K.teluguSerif, height: 1.3),
                        ),
                        Text(s.sankalpamNameTranslit, style: tt.bodySmall?.copyWith(color: Colors.white70)),
                      ],
                    )
                  : archana
                  ? Text(
                      '${step.names[s.nameIndex].script}  ·  ${step.names[s.nameIndex].translit}',
                      key: const Key('archana-name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tt.titleMedium?.copyWith(color: Colors.white, fontFamily: K.teluguSerif),
                    )
                  : Text(
                      mantra.isNotEmpty ? mantra : context.t(step.instruction),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tt.bodyMedium?.copyWith(color: K.goldSoft, fontFamily: K.teluguSerif),
                    ),
            ),
            if (step.options.isNotEmpty) ...[
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                children: [
                  for (final o in step.options)
                    ChoiceChip(
                      key: Key('option-$o'),
                      selected: s.chosenOption == o,
                      onSelected: (_) => s.chooseOption(o),
                      label: Text(_liquid(context.l, o)),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 6),
            UpacharaBar(session: s),
            Row(
              children: [
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    hint,
                    key: ValueKey('gesture-hint-${s.tapSerial}'),
                    maxLines: 2,
                    style: tt.labelLarge?.copyWith(color: K.goldBright),
                  ),
                ),
                // Stop on the running action: ends it at once, marks nothing done.
                if (running != null)
                  FilledButton.icon(
                    key: const Key('action-stop'),
                    onPressed: s.stopAction,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      backgroundColor: K.goldSoft,
                      foregroundColor: K.maroonDeep,
                    ),
                    icon: const Icon(Icons.stop_rounded),
                    label: Text(context.l.actionStop),
                  ),
              ],
            ),
            Row(
              children: [
                // ±10 s (founder addendum 2) beside Play/Pause while a Guruswamy
                // step recording plays; never in Watch Mode.
                if (s.canSeek)
                  _SeekButton(key: const Key('seek-back'), back: true, tooltip: context.l.seekBack10, onPressed: () => s.seekVoice(-10)),
                IconButton(
                  key: const Key('pause'),
                  iconSize: 32,
                  constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
                  tooltip: held ? context.l.resume : context.l.pause,
                  onPressed: held ? s.resume : s.pause,
                  icon: Icon(held ? Icons.play_arrow : Icons.pause, color: Colors.white),
                ),
                if (s.canSeek)
                  _SeekButton(
                    key: const Key('seek-forward'),
                    back: false,
                    tooltip: context.l.seekForward10,
                    onPressed: () => s.seekVoice(10),
                  ),
                // A song step (build 27) can run 56 minutes: it can always
                // be skipped, in both modes, and the pooja moves on.
                if (s.canSkipStep)
                  IconButton(
                    key: const Key('skip-step'),
                    iconSize: 32,
                    constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
                    tooltip: context.l.skip,
                    onPressed: s.skipStep,
                    icon: const Icon(Icons.skip_next_rounded, color: Colors.white),
                  ),
                const Spacer(),
                if (!stopped)
                  IconButton(
                    key: const Key('pooja-stop'),
                    tooltip: context.l.stopPooja,
                    constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
                    onPressed: s.stop,
                    icon: const Icon(Icons.stop_circle_outlined, color: K.goldSoft, size: 30),
                  ),
                // Narrow phones (402 pt, Telugu): the label wraps instead of
                // pushing the row past the screen edge (iOS run 6).
                if (!watch)
                  Flexible(
                    child: TextButton(
                      key: const Key('do-for-me'),
                      onPressed: s.performForMe,
                      style: TextButton.styleFrom(foregroundColor: K.goldSoft, minimumSize: const Size(0, 44)),
                      child: Text(context.l.doItForMe, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                // Vratam flows are Darshan-only (founder rule, 5 Dec
                // 2026): no mode switch is offered for them.
                if (!s.modeLocked) _ModeSwitch(session: s),
              ],
            ),
            if (running != null)
              _ActionProgress(session: s)
            else if (s.stepProgress > 0)
              LinearProgressIndicator(
                value: s.stepProgress,
                minHeight: 2,
                backgroundColor: Colors.white12,
                valueColor: const AlwaysStoppedAnimation(K.saffron),
              ),
          ],
        ),
      ),
    );
  }

  Widget _complete(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final god = context.t(widget.deity.name);
    return Container(
      color: K.maroonDeep.withValues(alpha: 0.94),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.local_florist, color: K.goldBright, size: 34),
            const SizedBox(height: 10),
            Bi(
              (l) => l.poojaComplete,
              style: tt.headlineSmall?.copyWith(color: K.goldSoft),
              align: CrossAxisAlignment.center,
              secondaryColor: Colors.white70,
            ),
            const SizedBox(height: 8),
            Text(
              context.l.poojaCompleteMsg(god),
              textAlign: TextAlign.center,
              style: tt.bodyLarge?.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 4),
            Text(
              context.t(widget.deity.closingName),
              textAlign: TextAlign.center,
              style: tt.bodySmall?.copyWith(color: Colors.white70),
            ),
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('pooja-done'),
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: K.goldBright,
                foregroundColor: K.maroonDeep,
              ),
              child: Text(context.l.backToToday),
            ),
          ],
        ),
      ),
    );
  }
}

/// ±10 s in the curved-arrow convention, large for elderly hands.
class _SeekButton extends StatelessWidget {
  const _SeekButton({super.key, required this.back, required this.tooltip, required this.onPressed});
  final bool back;
  final String tooltip;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    iconSize: 34,
    constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
    onPressed: onPressed,
    icon: Icon(back ? Icons.replay_10_rounded : Icons.forward_10_rounded, color: Colors.white),
  );
}

/// How far the running action is (its fixed length).
class _ActionProgress extends StatefulWidget {
  const _ActionProgress({required this.session});
  final PoojaSession session;
  @override
  State<_ActionProgress> createState() => _ActionProgressState();
}

class _ActionProgressState extends State<_ActionProgress> with SingleTickerProviderStateMixin {
  late final AnimationController _tick = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();
  @override
  void dispose() {
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _tick,
    builder: (context, _) {
      final s = widget.session;
      final v = s.runningSeconds <= 0 ? 0.0 : (s.runningElapsed / s.runningSeconds).clamp(0.0, 1.0);
      return LinearProgressIndicator(
        key: const Key('action-progress'),
        value: v,
        minHeight: 3,
        backgroundColor: Colors.white12,
        valueColor: const AlwaysStoppedAnimation(K.saffron),
      );
    },
  );
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.session});
  final PoojaSession session;
  @override
  Widget build(BuildContext context) {
    final watch = session.mode == PoojaMode.watch;
    return IconButton.filled(
      key: const Key('switch-mode'),
      tooltip: watch ? context.l.modeHandsOn : context.l.modeWatch,
      style: IconButton.styleFrom(backgroundColor: Colors.white12, foregroundColor: K.goldSoft, minimumSize: const Size(52, 52)),
      onPressed: () => session.switchMode(watch ? PoojaMode.handsOn : PoojaMode.watch),
      icon: Icon(watch ? Icons.back_hand_outlined : Icons.visibility_outlined),
    );
  }
}

/// The upachara icon bar (Hands-on, Watch, Guruswamy Pooja): Deepam, Pushpam, Dhoopam,
/// Aarathi, Bell, Shankham, Coconut, Naivedyam, and "Offer" for a step
/// without an icon of its own. The icon the step waits for pulses
/// (Hands-on only; in Watch Mode nothing waits, so nothing pulses).
class UpacharaBar extends StatefulWidget {
  const UpacharaBar({super.key, required this.session});
  final PoojaSession session;

  static String labelOf(AppLocalizations l, String id) => _UpacharaBarState._labelOf(l, id);

  @override
  State<UpacharaBar> createState() => _UpacharaBarState();
}

class _UpacharaBarState extends State<UpacharaBar> {
  static const _itemWidth = 68.0;
  final _scroll = ScrollController();
  String? _shown;

  PoojaSession get session => widget.session;

  /// Keeps the glowing icon on screen: when the step changes, the bar
  /// slides to it, so an elderly devotee never has to hunt for it.
  void _reveal(String? expected, List<String> ids) {
    if (expected == null || expected == _shown) return;
    _shown = expected;
    final i = ids.indexOf(expected);
    if (i < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final pos = _scroll.position;
      final target = (i * _itemWidth - (pos.viewportDimension - _itemWidth) / 2).clamp(0.0, pos.maxScrollExtent);
      _scroll.animateTo(target, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  static const _glyph = {
    'deepam': '\u{1FA94}', // diya lamp
    'pushpam': '\u{1F33C}', // blossom
    'aarti': '\u{1F525}', // flame
    'bell': '\u{1F514}',
    'shankh': '\u{1F41A}', // spiral shell
    'coconut': '\u{1F965}',
    'naivedyam': '\u{1F34C}', // banana
    PoojaSession.offerIcon: '\u{1F64F}', // folded hands
  };

  String _label(AppLocalizations l, String id) => UpacharaBar.labelOf(l, id);

  static String _labelOf(AppLocalizations l, String id) => switch (id) {
    'deepam' => l.iconDeepam,
    'pushpam' => l.iconPushpam,
    'dhoopam' => l.iconDhoopam,
    'aarti' => l.iconAarathi,
    'bell' => l.iconBell,
    'shankh' => l.iconShankham,
    'coconut' => l.iconCoconut,
    'naivedyam' => l.iconNaivedyam,
    _ => l.iconOffer,
  };

  @override
  Widget build(BuildContext context) {
    final expected = session.expectedIcon;
    final ids = [...PoojaSession.icons, if (expected == PoojaSession.offerIcon) PoojaSession.offerIcon];
    _reveal(expected, ids);
    return SizedBox(
      height: 84,
      child: ListView(
        key: const Key('upachara-bar'),
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        children: [
          for (final id in ids)
            _UpacharaIcon(
              id: id,
              glyph: _glyph[id],
              label: _label(context.l, id),
              glow: id == expected,
              dim: session.runningAction != null && id != session.runningAction && id != 'bell' && id != 'shankh',
              onTap: () {
                final ok = session.offer(id);
                // Every tap answers: a click when it performs, a buzz when inert.
                if (ok) {
                  HapticFeedback.selectionClick();
                } else if (session.lastTap == 'busy' || session.lastTap == 'pause' || session.lastTap == 'idle') {
                  HapticFeedback.mediumImpact();
                } else {
                  HapticFeedback.lightImpact();
                }
              },
            ),
        ],
      ),
    );
  }
}

class _UpacharaIcon extends StatefulWidget {
  const _UpacharaIcon({
    required this.id,
    required this.glyph,
    required this.label,
    required this.glow,
    required this.onTap,
    this.dim = false,
  });
  final String id;
  final String? glyph;
  final String label;
  final bool glow;

  /// Inert while another action runs (still tappable: it says why).
  final bool dim;
  final VoidCallback onTap;

  @override
  State<_UpacharaIcon> createState() => _UpacharaIconState();
}

class _UpacharaIconState extends State<_UpacharaIcon> with SingleTickerProviderStateMixin {
  /// The waiting icon PULSES (build 27, founder, 3 Dec 2026): a static
  /// glow was not read as "tap me to continue", so the icon the step waits
  /// for breathes — a smooth swell of light and size, never a strobe.
  /// [PoojaSession.expectedIcon] is Hands-on only, so nothing pulses in
  /// Watch Mode or the guided pooja.
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 950));
  late final Animation<double> _breath = CurvedAnimation(parent: _pulse, curve: Curves.easeInOut);

  @override
  void initState() {
    super.initState();
    if (widget.glow) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_UpacharaIcon old) {
    super.didUpdateWidget(old);
    if (widget.glow && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!widget.glow && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final glow = widget.glow;
    return Semantics(
      button: true,
      label: widget.label,
      child: InkWell(
        key: Key('icon-${widget.id}'),
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(16),
        child: Opacity(
          opacity: widget.dim ? 0.45 : 1,
          child: SizedBox(
            width: 68,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  key: glow ? Key('icon-pulse-${widget.id}') : null,
                  animation: _breath,
                  builder: (context, child) {
                    final t = glow ? _breath.value : 0.0;
                    return Transform.scale(
                      scale: 1 + 0.07 * t,
                      child: Container(
                        width: 50,
                        height: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: glow ? K.goldBright.withValues(alpha: 0.28 + 0.22 * t) : Colors.white10,
                          border: Border.all(color: glow ? K.goldBright : Colors.white24, width: glow ? 2.5 + 0.5 * t : 1),
                          boxShadow: glow ? [BoxShadow(color: K.goldBright.withValues(alpha: 0.6 + 0.25 * t), blurRadius: 14 + 10 * t)] : null,
                        ),
                        child: child,
                      ),
                    );
                  },
                  child: widget.glyph != null
                      ? Text(widget.glyph!, style: const TextStyle(fontSize: 26))
                      : const CustomPaint(size: Size(26, 26), painter: _DhoopamPainter()),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.labelSmall?.copyWith(color: glow ? K.goldBright : Colors.white70, fontWeight: glow ? FontWeight.w700 : null),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dhoopam (incense) has no emoji: a stick in its stand with rising smoke.
class _DhoopamPainter extends CustomPainter {
  const _DhoopamPainter();
  @override
  void paint(Canvas c, Size s) {
    final stick = Paint()
      ..color = const Color(0xFFB5651D)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(s.width * 0.5, s.height * 0.95), Offset(s.width * 0.5, s.height * 0.45), stick);
    c.drawCircle(Offset(s.width * 0.5, s.height * 0.43), 2.2, Paint()..color = const Color(0xFFFF7A1A));
    c.drawRRect(
      RRect.fromLTRBR(s.width * 0.28, s.height * 0.88, s.width * 0.72, s.height, const Radius.circular(2)),
      Paint()..color = const Color(0xFFD4AF37),
    );
    final smoke = Paint()
      ..color = Colors.white70
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final p = Path()..moveTo(s.width * 0.5, s.height * 0.38);
    p.cubicTo(s.width * 0.25, s.height * 0.28, s.width * 0.75, s.height * 0.18, s.width * 0.45, 0);
    c.drawPath(p, smoke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
