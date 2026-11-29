import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_embed_unity/flutter_embed_unity.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../core/content/models.dart';
import '../../pooja_engine/gestures.dart';
import '../../pooja_engine/sanctum_bridge.dart';
import 'placeholder_sanctum.dart';

/// Builds with the Unity sanctum embedded (CI passes
/// `--dart-define=KALPAM_UNITY=true` only when it has linked a real Unity
/// export into the iOS/Android project). Without it the app never touches
/// Unity and the Flutter stand-in is used, exactly as before.
const bool kUnitySanctumBuild = bool.fromEnvironment('KALPAM_UNITY');

/// The Sannidhanam renderer behind [SanctumBridge]: the real 3D Unity
/// sanctum when this build has one, else the Flutter stand-in. If Unity has
/// not said `ready` within [unityTimeout] the stand-in takes over for the
/// rest of the app session, so a pooja can always be completed.
class SanctumView extends StatefulWidget {
  const SanctumView({super.key, required this.bridge, required this.deity, this.recognizer});

  final SanctumBridge bridge;
  final DeityPack deity;
  final UpacharaRecognizer? Function()? recognizer;

  static Duration unityTimeout = const Duration(seconds: 15);

  /// Set once Unity failed to come up; later poojas go straight to the stand-in.
  static bool unityFailed = false;

  /// Whether a new SanctumView will try Unity first.
  static bool get willUseUnity =>
      kUnitySanctumBuild && !unityFailed && !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  @override
  State<SanctumView> createState() => _SanctumViewState();
}

class _SanctumViewState extends State<SanctumView> {
  late bool _unity = SanctumView.willUseUnity;
  bool _ready = false;
  final List<String> _queue = [];
  int _seq = 0;
  StreamSubscription<SanctumCommand>? _sub;
  Timer? _hello;
  Timer? _timeout;
  Timer? _slowTimer;

  /// D12: after 4 s without `ready`, one calm line under the spinner.
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    if (_unity) {
      _sub = widget.bridge.commands.listen(_forward);
      // Unity stays loaded between poojas, so it may already be running and
      // will not announce itself again: ask until it answers.
      _hello = Timer.periodic(const Duration(milliseconds: 800), (_) => _post(SanctumCommand.hello().encode(widget.bridge.sessionId, -1)));
      _timeout = Timer(SanctumView.unityTimeout, _fallBack);
      _slowTimer = Timer(const Duration(seconds: 4), () {
        if (mounted && !_ready) setState(() => _slow = true);
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _hello?.cancel();
    _timeout?.cancel();
    _slowTimer?.cancel();
    super.dispose();
  }

  void _post(String json) {
    try {
      sendToUnity('KalpamSanctum', 'OnFlutterMessage', json);
    } catch (e) {
      debugPrint('[sanctum] sendToUnity failed: $e');
    }
  }

  void _forward(SanctumCommand c) {
    final json = c.encode(widget.bridge.sessionId, _seq++);
    if (_ready) {
      _post(json);
    } else {
      _queue.add(json);
    }
    if (c.type == 'cue' && c.payload['cue'] == 'coconut' || c.type == 'effect' && c.payload['effect'] == 'coconut') {
      HapticFeedback.heavyImpact();
    }
  }

  void _onUnity(String raw) {
    SanctumEvent e;
    try {
      e = SanctumEvent.decode(raw);
    } catch (_) {
      debugPrint('[sanctum] unreadable message from Unity: $raw');
      return;
    }
    if (e.type == SanctumEventType.ready && !_ready) {
      _ready = true;
      _hello?.cancel();
      _timeout?.cancel();
      for (final j in _queue) {
        _post(j);
      }
      _queue.clear();
      if (mounted) setState(() {});
    }
    widget.bridge.emit(e);
  }

  void _fallBack() {
    if (_ready || !mounted) return;
    debugPrint('[sanctum] Unity did not answer in ${SanctumView.unityTimeout.inSeconds}s, using the stand-in');
    SanctumView.unityFailed = true;
    _hello?.cancel();
    _sub?.cancel();
    setState(() => _unity = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_unity) {
      return PlaceholderSanctum(bridge: widget.bridge, deity: widget.deity, recognizer: widget.recognizer);
    }
    return Stack(fit: StackFit.expand, children: [
      EmbedUnity(key: const Key('unity-sanctum'), onMessageFromUnity: _onUnity),
      SanctumInputLayer(bridge: widget.bridge, recognizer: widget.recognizer),
      if (!_ready)
        ColoredBox(
          color: const Color(0xFF1A0A06),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const CircularProgressIndicator(color: K.goldBright, strokeWidth: 2),
              if (_slow) ...[
                const SizedBox(height: 16),
                Text(context.l.preparingSanctum,
                    key: const Key('sanctum-preparing'),
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: K.goldSoft)),
              ],
            ]),
          ),
        ),
    ]);
  }
}

/// Transparent touch surface over the Unity view. Raw touches go to the
/// same pure-Dart recognizers the stand-in uses, so gesture rules live in
/// one place (lib/pooja_engine/gestures.dart); the 3D sanctum only renders
/// the resulting effects and cues.
class SanctumInputLayer extends StatefulWidget {
  const SanctumInputLayer({super.key, required this.bridge, this.recognizer});
  final SanctumBridge bridge;
  final UpacharaRecognizer? Function()? recognizer;

  @override
  State<SanctumInputLayer> createState() => _SanctumInputLayerState();
}

class _SanctumInputLayerState extends State<SanctumInputLayer> {
  final _clock = Stopwatch()..start();
  bool _auto = false;
  String? _upachara;
  StreamSubscription<SanctumCommand>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.bridge.commands.listen((c) {
      if (c.type == 'beginStep') {
        _auto = false;
        _upachara = c.payload['upachara'] as String?;
      } else if (c.type == 'autoPerform') {
        _auto = true;
        _upachara = c.payload['upachara'] as String?;
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  double get _t => _clock.elapsedMicroseconds / 1e6;
  UpacharaRecognizer? get _rec => _auto ? null : widget.recognizer?.call();
  Vec _n(Offset p, Size s) => Vec(p.dx / s.width, p.dy / s.height);

  // Parallax: the painted sanctum's layers slide with the devotee's drag.
  Offset? _dragStart;
  double _lastLook = -1;

  void _look(Offset? p, Size s, {bool force = false}) {
    if (!force && _t - _lastLook < 1 / 30) return;
    _lastLook = _t;
    final d = (p == null || _dragStart == null) ? Offset.zero : (p - _dragStart!);
    final dx = (d.dx / s.width).clamp(-1.0, 1.0), dy = (d.dy / s.height).clamp(-1.0, 1.0);
    widget.bridge.send(SanctumCommand('effect', {
      'upachara': _upachara,
      'effect': 'look:${dx.toStringAsFixed(3)},${dy.toStringAsFixed(3)}',
    }));
  }

  void _hold(bool on) {
    // The shankh blows from its icon only; a long press on the scene does
    // nothing unless the scene is live (the armed aarti).
    if (_upachara == 'shankh' && !_auto && _rec != null) {
      widget.bridge.send(SanctumCommand('effect', {'upachara': _upachara, 'effect': on ? 'hold:1' : 'hold:0'}));
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      return GestureDetector(
        key: const Key('sanctum-input'),
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          _rec?.tap(_n(d.localPosition, size));
          HapticFeedback.selectionClick();
        },
        onPanStart: (d) {
          _dragStart = d.localPosition;
          _rec?.down(_n(d.localPosition, size), _t);
        },
        onPanUpdate: (d) {
          _rec?.move(_n(d.localPosition, size), _t);
          _look(d.localPosition, size);
        },
        onPanEnd: (d) {
          _rec?.up(_n(d.localPosition, size), _t,
              velocity: Vec(d.velocity.pixelsPerSecond.dx / size.width, d.velocity.pixelsPerSecond.dy / size.height));
          _dragStart = null;
          _look(null, size, force: true);
        },
        onLongPressStart: (_) {
          _rec?.holdStart(_t);
          _hold(true);
        },
        onLongPressEnd: (_) {
          _rec?.holdEnd(_t);
          _hold(false);
        },
        child: const SizedBox.expand(),
      );
    });
  }
}
