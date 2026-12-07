/// Padi Pooja (build 1.2.0): Ayyappa's 18 sacred steps, with the
/// Guruswamy's voice at every step, in BOTH modes — Hands-on step-tapping
/// is this pooja's designed interaction (founder, 5 Dec 2026), so the
/// vratam Darshan-only rule does not apply here.
///
/// The scene is the Unity `padi_pooja` scene (contract:
/// project-docs/padi/SCENE-CONTRACT.md); without a Unity build the
/// stand-in sanctum shows and the panel's step dots carry the tap.
/// The flow itself lives in [PadiFlowController]; this screen owns the
/// bridge, the audio and the panel.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../core/audio/audio_manifest.dart';
import '../../core/audio/audio_program.dart';
import '../../core/audio/kalpam_audio.dart';
import '../../core/content/models.dart';
import '../../core/voice/voice_guide.dart';
import '../../pooja_engine/pooja_session.dart' show NotificationGate;
import '../../pooja_engine/sanctum_bridge.dart';
import '../sannidhanam/pooja_screen.dart' show sanctumBottomInset;
import '../sannidhanam/sanctum_view.dart';
import 'padi_flow.dart';

class PadiPoojaScreen extends StatefulWidget {
  const PadiPoojaScreen({super.key, required this.deity, this.timeScale = 1.0});

  final DeityPack deity;
  final double timeScale;

  /// Test seam: the running flow, when a test opened this screen.
  static final debugFlow = ValueNotifier<PadiFlowController?>(null);

  @override
  State<PadiPoojaScreen> createState() => _PadiPoojaScreenState();
}

class _PadiPoojaScreenState extends State<PadiPoojaScreen> {
  final _bridge = SanctumBridge();
  late final PadiFlowController _flow;
  final bool _unity = SanctumView.willUseUnity;
  StreamSubscription<SanctumEvent>? _sub;
  AudioProgram? _program;
  Completer<void>? _programDone;

  @override
  void initState() {
    super.initState();
    final app = AppScope.read(context);
    _flow = PadiFlowController(
      playClip: _playClip,
      send: _bridge.send,
      sayName: (line) => VoiceGuide.instance.speakSankalpamName(line),
      stopClip: _stopClip,
      devoteeName: app.devoteeName,
      gotram: app.gotra,
      songAvailable: AudioManifest.instance.assetFor(const MediaRef('manifest://${PadiClips.song}')) != null,
      timeScale: widget.timeScale,
    );
    PadiPoojaScreen.debugFlow.value = _flow;
    NotificationGate.poojaActive.value = true;
    _bridge.send(
      SanctumCommand.loadSanctum('padi_pooja', alankaram: 'daily', extra: {'deityId': widget.deity.id, 'devoteeName': app.devoteeName, 'gotram': app.gotra}),
    );
    _bridge.send(const SanctumCommand('padiMode', {'mode': 'handsOn'}));
    _sub = _bridge.events.listen((e) {
      if (e.type == SanctumEventType.ready) {
        _flow.start();
      } else {
        _flow.onEvent(e);
      }
    });
    if (!_unity) {
      // The stand-in also says ready, but begin after first frame regardless
      // (the PoojaScreen pattern) so a missed ready never stalls the pooja.
      WidgetsBinding.instance.addPostFrameCallback((_) => _flow.start());
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    if (PadiPoojaScreen.debugFlow.value == _flow) PadiPoojaScreen.debugFlow.value = null;
    NotificationGate.poojaActive.value = false;
    _bridge.send(SanctumCommand.stopAll());
    _flow.dispose();
    _bridge.dispose();
    super.dispose();
  }

  /// Plays one manifest track through the audio service (lock-screen
  /// controls, interruption handling) and completes when it ends. A track
  /// whose file is not in this build's bundle completes at once.
  Future<void> _playClip(String trackId) async {
    final track = AudioManifest.instance.tracks[trackId];
    final asset = track == null ? null : AudioManifest.instance.assetFor(MediaRef('manifest://$trackId'));
    if (track == null || asset == null) return;
    final app = AppScope.read(context);
    final done = Completer<void>();
    final p = recordingProgram(id: trackId, title: track.title, artist: track.artist, lang: app.lang, asset: asset, player: recordingPlayer);
    _program = p;
    _programDone = done;
    p.onFinished = () {
      if (!done.isCompleted) done.complete();
    };
    await KalpamAudio.instance.attach(p);
    await KalpamAudio.instance.play();
    await done.future;
    if (identical(_program, p)) {
      _program = null;
      _programDone = null;
    }
    await KalpamAudio.instance.detach(p);
    p.dispose();
  }

  void _stopClip() {
    final p = _program;
    final done = _programDone;
    _program = null;
    _programDone = null;
    if (p != null) {
      p.onFinished = null;
      unawaited(KalpamAudio.instance.detach(p).whenComplete(p.dispose));
    }
    if (done != null && !done.isCompleted) done.complete();
  }

  final _sanctumKey = GlobalKey();
  final _panelKey = GlobalKey();
  double _sentBottom = -1;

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
    return Scaffold(
      backgroundColor: const Color(0xFF1A0A06),
      body: ListenableBuilder(
        listenable: _flow,
        builder: (context, _) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _sendInsets();
          });
          return Stack(
            children: [
              Positioned(
                top: MediaQuery.paddingOf(context).top + 96,
                left: 0,
                right: 0,
                bottom: 0,
                child: ClipRect(key: _sanctumKey, child: SanctumView(bridge: _bridge, deity: widget.deity)),
              ),
              Positioned(top: 0, left: 0, right: 0, child: SafeArea(child: _topBar(context))),
              Positioned(left: 0, right: 0, bottom: 0, child: KeyedSubtree(key: _panelKey, child: _panel(context))),
            ],
          );
        },
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
      child: Row(
        children: [
          IconButton(
            key: const Key('padi-close'),
            tooltip: context.l.endPooja,
            icon: const Icon(Icons.close, color: K.goldSoft),
            onPressed: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Text(context.l.padiTitle, style: tt.titleMedium?.copyWith(color: K.goldSoft), overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }

  Widget _modeToggle(BuildContext context) {
    Widget chip(String label, bool on, VoidCallback tap) => GestureDetector(
          onTap: tap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: on ? K.gold : Colors.transparent,
              border: Border.all(color: K.gold.withValues(alpha: 0.7)),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: on ? K.maroonDeep : K.goldSoft)),
          ),
        );
    // A Wrap, not a Row: at 375 px the two long bilingual labels
    // overflowed the panel by 9 px (found in the 1.0.3 audit); now the
    // Watch chip wraps under the Hands-on chip instead.
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.end,
      children: [
        chip(context.l.modeHandsOn, _flow.handsOn, () => _flow.setHandsOn(true)),
        chip(context.l.modeWatch, !_flow.handsOn, () => _flow.setHandsOn(false)),
      ],
    );
  }

  Widget _panel(BuildContext context) {
    final l = context.l;
    final tt = Theme.of(context).textTheme;
    final f = _flow;
    final children = <Widget>[
      // The mode toggle lives in the panel, not the top bar: both modes
      // are always offered and the labels are long in both languages.
      Align(alignment: Alignment.centerRight, child: _modeToggle(context)),
      const SizedBox(height: 8),
    ];
    if (f.namePause) {
      children.addAll([
        Text(f.sankalpamNameLine, key: const Key('padi-name-line'), textAlign: TextAlign.center, style: tt.titleLarge?.copyWith(color: K.goldBright)),
        const SizedBox(height: 4),
        Text(f.sankalpamNameTranslit, textAlign: TextAlign.center, style: tt.bodyMedium?.copyWith(color: K.goldSoft)),
      ]);
    } else if (f.phase == PadiPhase.steps && f.currentStepInfo != null) {
      final info = f.currentStepInfo!;
      children.addAll([
        Text(l.padiStepLabel(info.n), style: tt.labelLarge?.copyWith(color: K.goldSoft)),
        const SizedBox(height: 2),
        Text(context.t(info.meaning), style: tt.titleLarge?.copyWith(color: K.maroonDeep, fontWeight: FontWeight.w700)),
        Text(context.t(info.group), style: tt.bodySmall?.copyWith(color: K.goldSoft)),
        if (f.awaitingTap) ...[
          const SizedBox(height: 6),
          Text(l.padiTapStepHint(info.n), key: const Key('padi-tap-hint'), style: tt.bodyMedium?.copyWith(color: K.goldBright)),
        ],
      ]);
    } else if (f.phase == PadiPhase.song) {
      children.addAll([
        Text(l.padiSongPhase, style: tt.titleMedium?.copyWith(color: K.maroonDeep, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(l.padiSongCredit, style: tt.bodySmall?.copyWith(color: K.goldSoft)),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            key: const Key('padi-skip-song'),
            onPressed: _flow.skipSong,
            child: Text(l.padiSkipSong, style: const TextStyle(color: K.goldBright, fontWeight: FontWeight.w700)),
          ),
        ),
      ]);
    } else if (f.phase == PadiPhase.done) {
      children.addAll([
        Text(l.padiCompleteMsg, key: const Key('padi-complete'), textAlign: TextAlign.center, style: tt.titleMedium?.copyWith(color: K.goldBright, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        FilledButton(
          key: const Key('padi-done'),
          style: FilledButton.styleFrom(backgroundColor: K.gold, foregroundColor: K.maroonDeep),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.doneButton),
        ),
      ]);
    } else {
      children.add(
        Text(
          f.phase == PadiPhase.sankalpam ? l.padiSankalpam : (f.phase == PadiPhase.closing ? l.padiClosingPhase : l.padiTitle),
          style: tt.titleMedium?.copyWith(color: K.maroonDeep, fontWeight: FontWeight.w700),
        ),
      );
    }
    // The 18 step lamps, always visible once the steps begin.
    if (f.phase == PadiPhase.steps || f.phase == PadiPhase.song || f.phase == PadiPhase.closing || f.phase == PadiPhase.done) {
      children.addAll([const SizedBox(height: 10), _stepDots(context)]);
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
      decoration: const BoxDecoration(
        color: K.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: K.gold, width: 1)),
      ),
      child: SafeArea(top: false, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
    );
  }

  Widget _stepDots(BuildContext context) {
    final f = _flow;
    return Wrap(
      key: const Key('padi-step-dots'),
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var n = 1; n <= 18; n++)
          GestureDetector(
            onTap: (!_unity && f.awaitingTap && n == f.currentStep) ? () => f.tapStep(n) : null,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: n <= f.litCount ? K.gold : Colors.transparent,
                border: Border.all(color: n == f.currentStep ? K.goldBright : K.gold.withValues(alpha: 0.6), width: n == f.currentStep ? 2 : 1),
              ),
              child: Center(
                child: Text('$n', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: n <= f.litCount ? K.maroonDeep : K.goldSoft)),
              ),
            ),
          ),
      ],
    );
  }
}
