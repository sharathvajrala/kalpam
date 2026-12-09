import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/content/models.dart';
import '../../pooja_engine/gestures.dart';
import '../../pooja_engine/sanctum_bridge.dart';

/// Flutter-drawn stand-in for the Unity sanctum (ASSETS_TODO.md
/// 3d.ayyappa.sanctum). Implements the full [SanctumBridge] protocol:
/// every upachara is interactive in Hands-on mode and animates itself in
/// Watch Mode, so the pooja flow is complete end-to-end today.
class PlaceholderSanctum extends StatefulWidget {
  const PlaceholderSanctum({super.key, required this.bridge, required this.deity, this.recognizer});
  final SanctumBridge bridge;
  final DeityPack deity;

  /// Test seams (scene-completion batch): the Padi scene's flower
  /// offerings (steps whose petals rest on the tread) and whether the
  /// closing aarathi plate is presented, mirrored by the state so
  /// tests can assert the scene state without reaching into it.
  static final debugPadiFlowers = ValueNotifier<Set<int>>(const {});
  static final debugPadiAarti = ValueNotifier<bool>(false);

  /// The active step's recognizer (from the pooja engine). Raw touches go
  /// here; when null the sanctum is a passive darshan view.
  final UpacharaRecognizer? Function()? recognizer;

  @override
  State<PlaceholderSanctum> createState() => _PlaceholderSanctumState();
}

class _Flower {
  _Flower(this.x, this.y, this.vy, this.spin, this.color, {this.settle = 0.78});
  double x, y, vy, spin;
  final Color color;

  /// Height where the flower comes to rest (archana flowers pile at the feet).
  final double settle;
  bool resting = false;
}

class _PlaceholderSanctumState extends State<PlaceholderSanctum> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final StreamSubscription<SanctumCommand> _sub;
  final _rand = math.Random(7);
  Duration _last = Duration.zero;
  double _time = 0;

  // scene state
  String? _upachara;
  bool _auto = false;
  String? _option;
  bool _lampLit = false;
  final List<_Flower> _flowers = [];
  Offset? _plate; // aarti / dhoopam position (0..1 space)
  double _plateOrbit = -1; // >=0 while a Watch Mode circle is running
  double _pour = 0; // 0..1 abhishekam stream
  double _pourTarget = 0;
  double _coconut = 0; // 0 whole -> 1 broken
  double _bellSwing = 0;
  double _shankh = 0;
  double _curtain = 0; // 0 open -> 1 closed
  bool _closingCurtains = false;
  double _glow = 0;
  double _walk = 0; // pradakshina progress within current round
  double _walkTarget = 0;
  double _tray = 0; // naivedyam / tambulam tray rising to the idol
  double _drape = 0; // vastram drape
  double? _holdStart;

  // Padi Pooja scene state (project-docs/padi/SCENE-CONTRACT.md): when
  // the loaded scene is padi_pooja the stand-in draws the 18-step
  // staircase instead of the everyday sanctum, tracks the lit lamps and
  // reports step taps — the full contract, so a build without Unity
  // still delivers the whole pooja (and the wiring can be tested).
  String? _sceneId;
  bool get _padi => _sceneId == 'padi_pooja';
  String _padiPhase = 'opening';
  int _padiStep = 0;
  final Set<int> _padiLit = {};

  /// Steps that have received their flower offering (scene-completion
  /// batch, Item B): `padiCompleteStep` showers petals onto the step
  /// and a scatter of petals then rests on its tread, matching the
  /// spoken instruction ("light the lamp and offer flowers").
  final Set<int> _padiFlowers = {};

  /// The closing aarathi plate is presented before Swamy (Item C):
  /// set by the flow's `aartiCircle` cue during the closing phase;
  /// the plate then circles (the shared orbit animation) and stays
  /// visible, lit, for the rest of the closing.
  bool _padiAarti = false;

  /// The sanctum-phase offerings (Item F): the abhishekam pour and
  /// the naivedyam tray, set by the flow's cues and drawn while their
  /// phase runs — the stand-in's minimal form of the Unity scene's
  /// kindi and tray (which the Padi scene un-hides for those phases).
  bool _padiPour = false;
  bool _padiTray = false;

  void _syncPadiDebug() {
    PlaceholderSanctum.debugPadiFlowers.value = Set.unmodifiable(_padiFlowers);
    PlaceholderSanctum.debugPadiAarti.value = _padiAarti;
  }

  // Content insets from the hosting screen (setInsets): the staircase
  // and the idol live inside the band they leave visible, exactly as
  // Unity's PadiScene fits its content to the same fractions.
  double _insetTop = 0.04;
  double _insetBottom = 0.15;
  double get _bandH => 1 - _insetTop - _insetBottom;
  double relToAbs(double rel) => _insetTop + rel * _bandH;

  /// Staircase geometry, as fractions of the view (shared by the
  /// painter and the tap hit-test, so what is drawn is what is tapped).
  static const padiTopY = 0.50;
  static const padiBottomY = 0.985;
  static const padiLeftX = 0.10;
  static const padiRightX = 0.90;
  static double padiBandH = (padiBottomY - padiTopY) / 18;
  static double padiBandTop(int n) => padiBottomY - n * padiBandH;
  static int padiStepAt(double x, double y) {
    if (x < padiLeftX || x > padiRightX || y < padiTopY || y > padiBottomY) return 0;
    return ((padiBottomY - y) / padiBandH).ceil().clamp(1, 18);
  }

  void _emitLater(SanctumEvent e) => scheduleMicrotask(() {
        if (mounted) widget.bridge.emit(e);
      });

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    _sub = widget.bridge.commands.listen(_onCommand);
    scheduleMicrotask(() => widget.bridge.emit(const SanctumEvent(SanctumEventType.ready)));
  }

  @override
  void dispose() {
    if (_padi) {
      PlaceholderSanctum.debugPadiFlowers.value = const {};
      PlaceholderSanctum.debugPadiAarti.value = false;
    }
    _ticker.dispose();
    _sub.cancel();
    super.dispose();
  }

  void _onCommand(SanctumCommand c) {
    switch (c.type) {
      case 'setInsets':
        _insetTop = (c.payload['top'] as num?)?.toDouble() ?? _insetTop;
        _insetBottom = ((c.payload['bottom'] as num?)?.toDouble() ?? _insetBottom).clamp(0.0, 0.55);
      case 'loadSanctum':
        _sceneId = c.payload['sceneId'] as String?;
        if (_padi) {
          _padiPhase = 'opening';
          _padiStep = 0;
          _padiLit.clear();
          _padiFlowers.clear();
          _padiAarti = false;
          _padiPour = false;
          _padiTray = false;
        }
      case 'padiPhase':
        _padiPhase = c.payload['phase'] as String? ?? 'opening';
        _padiStep = (c.payload['step'] as num?)?.toInt() ?? _padiStep;
      case 'padiMode':
        // The stand-in accepts taps in Hands-on only through the flow's
        // own validation; the mode itself needs no state here.
        break;
      case 'padiCompleteStep':
        final n = (c.payload['step'] as num?)?.toInt() ?? 0;
        if (n >= 1 && n <= 18 && _padiLit.add(n)) {
          // The step's flower offering (Item B): petals shower onto
          // the step and come to rest on its tread.
          _padiFlowers.add(n);
          _spawnStepFlowers(n);
          _emitLater(SanctumEvent(SanctumEventType.padiStepLit, value: n.toDouble()));
          if (_padiLit.length == 18) _emitLater(const SanctumEvent(SanctumEventType.padiComplete, value: 18));
        }
      case 'padiRestore':
        final k = ((c.payload['lit'] as num?)?.toInt() ?? 0).clamp(0, 18);
        _padiLit
          ..clear()
          ..addAll([for (var n = 1; n <= k; n++) n]);
        _padiFlowers
          ..clear()
          ..addAll([for (var n = 1; n <= k; n++) n]);
      case 'padiReset':
        _padiLit.clear();
        _padiFlowers.clear();
        _padiAarti = false;
        _padiPour = false;
        _padiTray = false;
        _padiPhase = 'opening';
        _padiStep = 0;
      case 'beginStep':
        _upachara = c.payload['upachara'] as String?;
        _option = c.payload['option'] as String?;
        _auto = false;
        _resetStepVisuals();
      case 'autoPerform':
        _upachara = c.payload['upachara'] as String?;
        _option = c.payload['option'] as String?;
        _auto = true;
        _resetStepVisuals();
      case 'cue':
        _cue(c.payload['cue'] as String, c.payload['arg']);
      case 'effect':
        _effect(c.payload['effect'] as String);
      case 'closeSanctum':
        _upachara = 'closing';
        _closingCurtains = widget.deity.closingType == 'curtains';
    }
    if (_padi) _syncPadiDebug();
  }

  void _resetStepVisuals() {
    _pour = 0;
    _pourTarget = 0;
    _walk = 0;
    _walkTarget = 0;
    _plateOrbit = -1;
    _tray = 0;
    if (_upachara == 'aarti' || _upachara == 'dhoopam') _plate = const Offset(0.5, 0.62);
    if (_upachara == 'coconut') _coconut = 0;
  }

  /// Watch Mode choreography cues (and hands-on action effects).
  void _cue(String cue, Object? arg) {
    switch (cue) {
      case 'lightLamp':
        _lampLit = true;
      case 'flowers':
        final n = (arg as int?) ?? 20;
        _spawnFlowers(n, archana: _upachara == 'archana');
      case 'aartiCircle' || 'dhoopCircle':
        _plateOrbit = 0;
        // Padi closing (Item C): the aarathi plate is presented before
        // Swamy for the closing aarathi — drawn by the Padi painter
        // while this flag stands.
        if (_padi && cue == 'aartiCircle') {
          _padiAarti = true;
          _syncPadiDebug();
        }
      case 'pour':
        _option = arg as String? ?? _option;
        _pourTarget = 1;
        if (_padi) _padiPour = true;
      case 'coconut':
        _coconut = 0.01;
        HapticFeedback.heavyImpact();
      case 'bell':
        _bellSwing = 1;
      case 'shankh':
        _shankh = 1;
      case 'walkAround':
        _walkTarget = _walk.floorToDouble() + 1;
      case 'offerTray':
        _tray = 0.01;
        if (_padi) _padiTray = true;
      case 'drape':
        _drape = 0.01;
      case 'curtainsClose':
        _closingCurtains = true;
    }
  }

  /// Live feedback from the recognizers while the devotee acts.
  void _effect(String e) {
    final parts = e.split(':');
    final arg = parts.length > 1 ? parts[1] : '';
    switch (parts.first) {
      case 'tap':
        // Padi Pooja: a tap at viewport fractions (top-left origin) on
        // the staircase. The flow validates it (active step, Hands-on).
        if (_padi) {
          final xy = arg.split(',').map(double.tryParse).toList();
          if (xy.length == 2 && xy[0] != null && xy[1] != null) {
            // viewport fractions → band-relative, matching the painter
            final relY = (xy[1]! - _insetTop) / _bandH;
            final n = padiStepAt(xy[0]!, relY);
            if (n > 0) _emitLater(SanctumEvent(SanctumEventType.padiStepTapped, value: n.toDouble()));
          }
        }
      case 'plate':
        final xy = arg.split(',').map(double.parse).toList();
        _plate = Offset(xy[0], xy[1]);
      case 'flowers':
        _spawnFlowers(int.tryParse(arg) ?? 1, archana: _upachara == 'archana');
      case 'pour':
        _pour = double.tryParse(arg) ?? 0;
      case 'walk':
        _walk = double.tryParse(arg) ?? 0;
      case 'coconut':
        _cue('coconut', null);
      case 'bell':
        _bellSwing = 1;
      case 'shankh':
        _shankh = 1;
    }
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    _time += dt;
    for (final f in _flowers) {
      if (f.resting) continue;
      f.vy += 0.35 * dt;
      f.y += f.vy * dt;
      f.x += math.sin(_time * 2 + f.spin) * 0.02 * dt;
      if (f.y >= f.settle && f.settle < 0.78) {
        f.y = f.settle;
        f.resting = true;
      }
    }
    _flowers.removeWhere((f) => !f.resting && f.y > 0.78);
    if (_flowers.length > 300) _flowers.removeRange(0, _flowers.length - 300); // perf budget
    _bellSwing *= math.pow(0.04, dt).toDouble();
    _shankh = math.max(0, _shankh - dt * 0.6);
    _glow = 0.5 + 0.5 * math.sin(_time * 1.3);
    if (_coconut > 0) _coconut = math.min(1, _coconut + dt * 3);
    if (_tray > 0) _tray = math.min(1, _tray + dt * 0.8);
    if (_drape > 0) _drape = math.min(1, _drape + dt * 0.7);
    if (_auto && _pourTarget > _pour) _pour = math.min(_pourTarget, _pour + dt * 0.35);
    if (_walkTarget > _walk) _walk = math.min(_walkTarget, _walk + dt * 0.25);
    if (_plateOrbit >= 0) {
      _plateOrbit += dt * 1.6;
      final a = _plateOrbit;
      _plate = Offset(0.5 + 0.18 * math.cos(a), 0.55 + 0.12 * math.sin(a));
      if (_plateOrbit >= 2 * math.pi) _plateOrbit = -1;
    }
    if (_auto && (_upachara == 'pushpam' || _upachara == 'mantrapushpam') && _rand.nextDouble() < 0.3) _spawnFlowers(1);
    if (_closingCurtains) _curtain = math.min(1, _curtain + dt * 0.12);
    if (_holdStart != null) _shankh = math.min(1, (_time - _holdStart!) / 0.8);
    setState(() {});
  }

  /// Item B: a petal shower onto step [n] — petals fall from above
  /// the staircase and come to rest scattered on that step's tread.
  void _spawnStepFlowers(int n) {
    const colors = [Color(0xFFF2A33A), Color(0xFFE85D2A), Color(0xFFF7E07A), Color(0xFFD94B6A)];
    final treadY = relToAbs(padiBandTop(n) + padiBandH * 0.55);
    for (var i = 0; i < 14; i++) {
      _flowers.add(_Flower(
        padiLeftX + 0.06 + _rand.nextDouble() * (padiRightX - padiLeftX - 0.12),
        treadY - 0.10 - _rand.nextDouble() * 0.12,
        0.05 + _rand.nextDouble() * 0.08,
        _rand.nextDouble() * 6,
        colors[_rand.nextInt(colors.length)],
        settle: treadY + _rand.nextDouble() * 0.006,
      ));
    }
  }

  void _spawnFlowers(int n, {bool archana = false}) {
    const colors = [Color(0xFFF2A33A), Color(0xFFE85D2A), Color(0xFFF7E07A), Color(0xFFD94B6A)];
    for (var i = 0; i < n; i++) {
      _flowers.add(archana
          ? _Flower(0.42 + _rand.nextDouble() * 0.16, 0.2, 0.15, _rand.nextDouble() * 6, colors[_rand.nextInt(colors.length)],
              settle: 0.585 + _rand.nextDouble() * 0.02)
          : _Flower(0.3 + _rand.nextDouble() * 0.4, -0.05 - _rand.nextDouble() * 0.2, 0.05 + _rand.nextDouble() * 0.1,
              _rand.nextDouble() * 6, colors[_rand.nextInt(colors.length)]));
    }
  }

  // ------------------------------------------------- raw input -> recognizer
  UpacharaRecognizer? get _rec => _auto ? null : widget.recognizer?.call();
  Vec _n(Offset p, Size s) => Vec(p.dx / s.width, p.dy / s.height);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          _rec?.tap(_n(d.localPosition, size));
          HapticFeedback.selectionClick();
        },
        onPanStart: (d) => _rec?.down(_n(d.localPosition, size), _time),
        onPanUpdate: (d) => _rec?.move(_n(d.localPosition, size), _time),
        onPanEnd: (d) => _rec?.up(_n(d.localPosition, size), _time,
            velocity: Vec(d.velocity.pixelsPerSecond.dx / size.width, d.velocity.pixelsPerSecond.dy / size.height)),
        onLongPressStart: (_) {
          _rec?.holdStart(_time);
          if (_upachara == 'shankh' && !_auto) _holdStart = _time;
        },
        onLongPressEnd: (_) {
          _rec?.holdEnd(_time);
          _holdStart = null;
        },
        child: Semantics(
          label: 'Sanctum of ${widget.deity.name.en}',
          child: CustomPaint(
            key: _padi ? const Key('padi-standin') : null,
            size: size,
            painter: _SanctumPainter(this),
          ),
        ),
      );
    });
  }
}

class _SanctumPainter extends CustomPainter {
  _SanctumPainter(this.s);
  final _PlaceholderSanctumState s;

  /// The Padi Pooja stand-in: Ayyappa above, the 18 panchaloha steps
  /// rising to him, a deepam on every tread, the guardians at the foot.
  /// Lit lamps burn; the active step is outlined in bright gold.
  void _paintPadi(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final deity = s.widget.deity;
    final primary = Color(deity.primaryColor);
    final accent = Color(deity.accentColor);
    // band-relative → pixels: the content honours the screen's insets
    double y(double rel) => s.relToAbs(rel) * h;
    final bandPx = s._bandH * h;

    canvas.drawRect(Offset.zero & size, Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [const Color(0xFF1A0A06), Color.lerp(primary, Colors.black, 0.5)!, const Color(0xFF2A140A)])
          .createShader(Offset.zero & size));

    // golden arch + idol, in the upper sanctum above the staircase
    final glowC = Offset(w / 2, y(0.26));
    canvas.drawCircle(glowC, w * 0.24, Paint()
      ..shader = RadialGradient(colors: [accent.withValues(alpha: 0.35 + 0.08 * s._glow), Colors.transparent])
          .createShader(Rect.fromCircle(center: glowC, radius: w * 0.24)));
    final archRect = Rect.fromCenter(center: Offset(w / 2, y(0.27)), width: w * 0.52, height: bandPx * 0.44);
    final arch = Path()
      ..moveTo(archRect.left, archRect.bottom)
      ..lineTo(archRect.left, archRect.top + archRect.width / 2)
      ..arcToPoint(Offset(archRect.right, archRect.top + archRect.width / 2), radius: Radius.circular(archRect.width / 2))
      ..lineTo(archRect.right, archRect.bottom);
    canvas.drawPath(arch, Paint()
      ..color = accent.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.02);
    final body = Path()
      ..moveTo(w * 0.42, y(0.40))
      ..quadraticBezierTo(w * 0.5, y(0.28), w * 0.58, y(0.40))
      ..close();
    canvas.drawPath(body, Paint()..color = Color.lerp(primary, Colors.black, 0.2)!);
    canvas.drawCircle(Offset(w / 2, y(0.235)), w * 0.055, Paint()..color = Color.lerp(primary, Colors.black, 0.1)!);
    canvas.drawCircle(Offset(w / 2, y(0.235)), w * 0.055, Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    final tp = TextPainter(
      text: TextSpan(text: deity.idolGlyph, style: TextStyle(fontFamily: K.teluguSerif, color: K.goldSoft, fontSize: w * 0.045, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(w / 2 - tp.width / 2, y(0.235) - tp.height / 2));

    // the staircase: 18 gold steps, step 1 at the foot, step 18 at the top
    final bandH = _PlaceholderSanctumState.padiBandH * bandPx;
    final left = _PlaceholderSanctumState.padiLeftX * w;
    final right = _PlaceholderSanctumState.padiRightX * w;
    for (var n = 1; n <= 18; n++) {
      final top = y(_PlaceholderSanctumState.padiBandTop(n));
      final rect = Rect.fromLTWH(left, top, right - left, bandH);
      final shade = 0.55 + 0.45 * (n / 18);
      canvas.drawRect(rect, Paint()..color = Color.lerp(const Color(0xFF6E521F), const Color(0xFFC9A227), shade)!);
      // bright nosing along the step's front (lower) edge
      canvas.drawRect(Rect.fromLTWH(left, top + bandH - 2, right - left, 2), Paint()..color = const Color(0xFFE2B04C));
      // the step's deepam, at the middle of the tread
      final lampC = Offset(w / 2, top + bandH * 0.45);
      canvas.drawOval(Rect.fromCenter(center: lampC, width: w * 0.055, height: bandH * 0.34), Paint()..color = const Color(0xFF8A6A1F));
      if (s._padiLit.contains(n)) _flame(canvas, lampC.translate(0, -bandH * 0.1), w * 0.016, s._time + n);
      // the active step glows, waiting for the devotee's tap
      if (s._padiPhase == 'step' && s._padiStep == n) {
        canvas.drawRect(rect.inflate(1), Paint()
          ..color = K.goldBright.withValues(alpha: 0.55 + 0.35 * s._glow)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5);
      }
    }

    // the flower offerings resting on the completed steps' treads
    // (Item B): a scatter of petals per offered step, drawn from a
    // per-step seed so the scatter is stable frame to frame.
    const petalColors = [Color(0xFFF2A33A), Color(0xFFE85D2A), Color(0xFFF7E07A), Color(0xFFD94B6A)];
    for (final n in s._padiFlowers) {
      final rng = math.Random(n * 31 + 7);
      final top = y(_PlaceholderSanctumState.padiBandTop(n));
      for (var i = 0; i < 9; i++) {
        final px = left + (right - left) * (0.08 + rng.nextDouble() * 0.84);
        final py = top + bandH * (0.25 + rng.nextDouble() * 0.6);
        canvas.drawOval(Rect.fromCenter(center: Offset(px, py), width: w * 0.016, height: bandH * 0.22),
            Paint()..color = petalColors[rng.nextInt(petalColors.length)].withValues(alpha: 0.9));
      }
    }

    // petals still falling (the step shower, Item B)
    for (final f in s._flowers) {
      final p = Offset(f.x * w, f.y * h);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(f.spin + s._time);
      for (var i = 0; i < 5; i++) {
        canvas.rotate(2 * math.pi / 5);
        canvas.drawOval(Rect.fromCenter(center: const Offset(0, -4), width: 5, height: 8), Paint()..color = f.color);
      }
      canvas.restore();
    }

    // The abhishekam pour (Item F): the kindi above the idol, the
    // stream falling on Swamy while the abhishekam phase runs.
    if (s._padiPour && s._padiPhase == 'abhishekam') {
      final kx = w / 2, ky = y(0.10);
      canvas.drawOval(Rect.fromCenter(center: Offset(kx, ky), width: w * 0.11, height: bandPx * 0.028), Paint()..color = accent);
      canvas.drawLine(Offset(kx, ky + bandPx * 0.012), Offset(kx, y(0.225)), Paint()
        ..color = const Color(0xFFF8F4EA).withValues(alpha: 0.85)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round);
    }

    // The naivedyam tray (Item F): the offering plate raised before
    // the idol while the naivedyam phase runs.
    if (s._padiTray && s._padiPhase == 'naivedyam') {
      final c = Offset(w / 2, y(0.44));
      canvas.drawOval(Rect.fromCenter(center: c, width: w * 0.22, height: bandPx * 0.04), Paint()..color = accent);
      canvas.drawCircle(c.translate(-w * 0.04, -bandPx * 0.014), w * 0.024, Paint()..color = const Color(0xFFF5E6C8));
      canvas.drawCircle(c.translate(w * 0.04, -bandPx * 0.014), w * 0.024, Paint()..color = const Color(0xFFF5E6C8));
    }

    // The closing aarathi (Item C): the plate, lit, presented before
    // Swamy and circling while the orbit runs, then resting visible.
    if (s._padiAarti) {
      final c = s._plate != null ? Offset(s._plate!.dx * w, s._plate!.dy * h) : Offset(w / 2, y(0.44));
      canvas.drawOval(Rect.fromCenter(center: c, width: w * 0.17, height: bandPx * 0.045), Paint()..color = accent);
      canvas.drawOval(Rect.fromCenter(center: c, width: w * 0.13, height: bandPx * 0.032), Paint()..color = const Color(0xFF8A6A1F));
      _flame(canvas, c.translate(0, -bandPx * 0.012), w * 0.02, s._time);
    }

    // guardians at the foot of the steps — painted standing figures,
    // as the Unity scene's guardian plates show them (scene-completion
    // batch, Item A): Valiya Kadutha Swami at the LEFT with his long
    // staff, Karuppu Swami at the RIGHT with his curved arival. No
    // boards, no text — figures only.
    _guardian(canvas, Offset(w * 0.05, y(_PlaceholderSanctumState.padiBottomY)), bandPx, w, accent, karuppu: false);
    _guardian(canvas, Offset(w * 0.95, y(_PlaceholderSanctumState.padiBottomY)), bandPx, w, accent, karuppu: true);
  }

  /// One guardian figure standing at [foot] (its base point): dark
  /// powerful body, gold crown and waist band, a marigold garland;
  /// Karuppu carries the curved arival, Valiya Kadutha the long staff.
  void _guardian(Canvas canvas, Offset foot, double bandPx, double w, Color accent, {required bool karuppu}) {
    final hgt = bandPx * 0.30;
    final bodyW = w * 0.052;
    final dark = Paint()..color = const Color(0xFF2E1B12);
    final gold = Paint()..color = accent;
    // legs and torso
    canvas.drawRect(Rect.fromLTRB(foot.dx - bodyW * 0.5, foot.dy - hgt * 0.42, foot.dx - bodyW * 0.08, foot.dy), dark);
    canvas.drawRect(Rect.fromLTRB(foot.dx + bodyW * 0.08, foot.dy - hgt * 0.42, foot.dx + bodyW * 0.5, foot.dy), dark);
    canvas.drawPath(
      Path()
        ..moveTo(foot.dx - bodyW * 0.62, foot.dy - hgt * 0.38)
        ..lineTo(foot.dx - bodyW * 0.42, foot.dy - hgt * 0.86)
        ..lineTo(foot.dx + bodyW * 0.42, foot.dy - hgt * 0.86)
        ..lineTo(foot.dx + bodyW * 0.62, foot.dy - hgt * 0.38)
        ..close(),
      dark,
    );
    // gold waist band
    canvas.drawRect(Rect.fromLTRB(foot.dx - bodyW * 0.46, foot.dy - hgt * 0.44, foot.dx + bodyW * 0.46, foot.dy - hgt * 0.38), gold);
    // head and crown
    canvas.drawCircle(Offset(foot.dx, foot.dy - hgt * 0.93), bodyW * 0.34, dark);
    canvas.drawPath(
      Path()
        ..moveTo(foot.dx - bodyW * 0.34, foot.dy - hgt * 0.99)
        ..lineTo(foot.dx, foot.dy - hgt * 1.12)
        ..lineTo(foot.dx + bodyW * 0.34, foot.dy - hgt * 0.99)
        ..close(),
      gold,
    );
    // garland
    canvas.drawArc(Rect.fromCenter(center: Offset(foot.dx, foot.dy - hgt * 0.82), width: bodyW * 0.8, height: hgt * 0.22), 0.15 * math.pi, 0.7 * math.pi, false,
        Paint()
          ..color = const Color(0xFFF2A33A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2);
    // the weapon arm, raised at the outer side
    final outX = karuppu ? foot.dx + bodyW * 0.85 : foot.dx - bodyW * 0.85;
    canvas.drawLine(Offset(foot.dx + (karuppu ? bodyW * 0.4 : -bodyW * 0.4), foot.dy - hgt * 0.78), Offset(outX, foot.dy - hgt * 0.98),
        Paint()
          ..color = const Color(0xFF2E1B12)
          ..strokeWidth = bodyW * 0.22
          ..strokeCap = StrokeCap.round);
    if (karuppu) {
      // the curved arival blade
      final blade = Path()
        ..moveTo(outX, foot.dy - hgt * 0.98)
        ..quadraticBezierTo(outX + bodyW * 0.55, foot.dy - hgt * 1.10, outX + bodyW * 0.30, foot.dy - hgt * 1.30);
      canvas.drawPath(blade, Paint()
        ..color = const Color(0xFFD9D9D9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round);
    } else {
      // the long staff, planted at the ground
      canvas.drawLine(Offset(outX, foot.dy - hgt * 1.18), Offset(outX, foot.dy), Paint()
        ..color = const Color(0xFF8A6A1F)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round);
      canvas.drawCircle(Offset(outX, foot.dy - hgt * 1.20), 3.2, gold);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (s._padi) {
      _paintPadi(canvas, size);
      return;
    }
    final w = size.width, h = size.height;
    final deity = s.widget.deity;
    final primary = Color(deity.primaryColor);
    final accent = Color(deity.accentColor);

    // backdrop: inner sanctum walls
    canvas.drawRect(Offset.zero & size, Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [const Color(0xFF1A0A06), Color.lerp(primary, Colors.black, 0.5)!, const Color(0xFF2A140A)])
          .createShader(Offset.zero & size));

    // golden arch (prabhavali)
    final archRect = Rect.fromCenter(center: Offset(w / 2, h * 0.42), width: w * 0.62, height: h * 0.62);
    final arch = Path()
      ..moveTo(archRect.left, archRect.bottom)
      ..lineTo(archRect.left, archRect.top + archRect.width / 2)
      ..arcToPoint(Offset(archRect.right, archRect.top + archRect.width / 2), radius: Radius.circular(archRect.width / 2))
      ..lineTo(archRect.right, archRect.bottom);
    canvas.drawPath(arch, Paint()
      ..color = accent.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.025);
    canvas.drawPath(arch, Paint()..color = accent.withValues(alpha: 0.08));

    // divine glow behind the idol (stronger when the lamp is lit)
    final glowC = Offset(w / 2, h * 0.4);
    canvas.drawCircle(glowC, w * 0.26, Paint()
      ..shader = RadialGradient(colors: [
        accent.withValues(alpha: (s._lampLit ? 0.55 : 0.25) + 0.1 * s._glow),
        Colors.transparent,
      ]).createShader(Rect.fromCircle(center: glowC, radius: w * 0.26)));

    // stylised idol: peetham + seated silhouette + medallion face
    final base = Offset(w / 2, h * 0.62);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: base, width: w * 0.32, height: h * 0.05), const Radius.circular(6)),
        Paint()..color = accent);
    final body = Path()
      ..moveTo(w * 0.38, h * 0.6)
      ..quadraticBezierTo(w * 0.5, h * 0.44, w * 0.62, h * 0.6)
      ..close();
    canvas.drawPath(body, Paint()..color = Color.lerp(primary, Colors.black, 0.2)!);
    canvas.drawCircle(Offset(w / 2, h * 0.38), w * 0.075, Paint()..color = Color.lerp(primary, Colors.black, 0.1)!);
    canvas.drawCircle(Offset(w / 2, h * 0.38), w * 0.075, Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5);
    final tp = TextPainter(
      text: TextSpan(text: deity.idolGlyph, style: TextStyle(fontFamily: K.teluguSerif, color: K.goldSoft, fontSize: w * 0.06, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(w / 2 - tp.width / 2, h * 0.38 - tp.height / 2));
    // crown
    final crown = Path()
      ..moveTo(w * 0.44, h * 0.31)
      ..lineTo(w * 0.47, h * 0.26)
      ..lineTo(w * 0.5, h * 0.3)
      ..lineTo(w * 0.53, h * 0.26)
      ..lineTo(w * 0.56, h * 0.31)
      ..close();
    canvas.drawPath(crown, Paint()..color = accent);

    // abhishekam stream
    if (s._upachara == 'abhishekam' && s._pour > 0.02) {
      final liquid = switch (s._option) {
        'milk' => const Color(0xFFF8F4EA),
        'ghee' => const Color(0xFFF3C969),
        'panchamrutam' => const Color(0xFFE9C9A0),
        _ => const Color(0xFFB9E0F2),
      };
      final top = Offset(w / 2, h * 0.16);
      canvas.drawLine(top, Offset(w / 2, h * (0.16 + 0.44 * s._pour)), Paint()
        ..color = liquid.withValues(alpha: 0.85)
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round);
      canvas.drawOval(Rect.fromCenter(center: Offset(w / 2, h * 0.14), width: w * 0.12, height: h * 0.03), Paint()..color = accent);
    }

    // lamps (left and right)
    for (final x in [w * 0.2, w * 0.8]) {
      final lampBase = Offset(x, h * 0.74);
      canvas.drawOval(Rect.fromCenter(center: lampBase, width: w * 0.12, height: h * 0.025), Paint()..color = accent);
      canvas.drawRect(Rect.fromCenter(center: Offset(x, h * 0.79), width: w * 0.015, height: h * 0.08), Paint()..color = accent.withValues(alpha: 0.8));
      if (s._lampLit) _flame(canvas, Offset(x, h * 0.72), w * 0.03, s._time);
    }

    // flowers
    for (final f in s._flowers) {
      final p = Offset(f.x * w, f.y * h);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(f.spin + s._time);
      for (var i = 0; i < 5; i++) {
        canvas.rotate(2 * math.pi / 5);
        canvas.drawOval(Rect.fromCenter(center: const Offset(0, -4), width: 5, height: 8), Paint()..color = f.color);
      }
      canvas.restore();
    }

    // coconut
    if (s._upachara == 'coconut') {
      final c = Offset(w / 2, h * 0.7);
      final split = s._coconut * w * 0.04;
      final shell = Paint()..color = const Color(0xFF7A4B26);
      canvas.drawArc(Rect.fromCircle(center: c.translate(-split, 0), radius: w * 0.05), math.pi / 2, math.pi, true, shell);
      canvas.drawArc(Rect.fromCircle(center: c.translate(split, 0), radius: w * 0.05), -math.pi / 2, math.pi, true, shell);
      if (s._coconut > 0.5) {
        canvas.drawCircle(c, w * 0.035, Paint()..color = const Color(0xFFF7F3E8));
      }
    }

    // naivedyam / tambulam tray rising to the idol
    if (s._tray > 0 && (s._upachara == 'naivedyam' || s._upachara == 'tambulam')) {
      final y = h * (0.78 - 0.1 * Curves.easeOut.transform(s._tray));
      final c = Offset(w / 2, y);
      canvas.drawOval(Rect.fromCenter(center: c, width: w * 0.22, height: h * 0.035), Paint()..color = accent);
      final food = s._upachara == 'naivedyam' ? const Color(0xFFF5E6C8) : const Color(0xFF3E8E41);
      canvas.drawCircle(c.translate(-w * 0.04, -h * 0.012), w * 0.025, Paint()..color = food);
      canvas.drawCircle(c.translate(w * 0.04, -h * 0.012), w * 0.025, Paint()..color = food);
    }

    // vastram drape over the shoulders
    if (s._drape > 0) {
      final a = Curves.easeOut.transform(s._drape);
      final drape = Path()
        ..moveTo(w * 0.4, h * 0.47)
        ..quadraticBezierTo(w * 0.5, h * (0.47 + 0.08 * a), w * 0.6, h * 0.47)
        ..lineTo(w * 0.6, h * (0.47 + 0.03 * a))
        ..quadraticBezierTo(w * 0.5, h * (0.5 + 0.08 * a), w * 0.4, h * (0.47 + 0.03 * a))
        ..close();
      canvas.drawPath(drape, Paint()..color = const Color(0xFFE0A526).withValues(alpha: 0.9 * a));
    }

    // aarti plate / dhoopam following the finger
    if ((s._upachara == 'aarti' || s._upachara == 'dhoopam') && s._plate != null) {
      final p = Offset(s._plate!.dx * w, s._plate!.dy * h);
      canvas.drawOval(Rect.fromCenter(center: p, width: w * 0.16, height: h * 0.03), Paint()..color = accent);
      if (s._upachara == 'aarti') {
        _flame(canvas, p.translate(0, -h * 0.02), w * 0.035, s._time);
      } else {
        for (var i = 0; i < 3; i++) {
          final y = p.dy - h * 0.03 - i * h * 0.03;
          canvas.drawCircle(Offset(p.dx + math.sin(s._time * 2 + i) * 6, y), 6 + i * 3.0,
              Paint()..color = Colors.white.withValues(alpha: 0.12 - i * 0.03));
        }
      }
    }

    // bell (top-right) swings
    canvas.save();
    canvas.translate(w * 0.86, h * 0.08);
    canvas.rotate(math.sin(s._time * 18) * 0.5 * s._bellSwing);
    canvas.drawLine(Offset.zero, Offset(0, h * 0.05), Paint()
      ..color = accent
      ..strokeWidth = 2);
    final bell = Path()
      ..moveTo(-w * 0.035, h * 0.1)
      ..quadraticBezierTo(-w * 0.03, h * 0.05, 0, h * 0.05)
      ..quadraticBezierTo(w * 0.03, h * 0.05, w * 0.035, h * 0.1)
      ..close();
    canvas.drawPath(bell, Paint()..color = accent);
    canvas.restore();

    // shankh ripple
    if (s._shankh > 0) {
      for (var i = 0; i < 3; i++) {
        canvas.drawCircle(Offset(w * 0.14, h * 0.1), (i + 1) * 14 * s._shankh, Paint()
          ..color = K.goldSoft.withValues(alpha: 0.4 * (1 - s._shankh * i / 3))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
      }
    }

    // pradakshina: devotee marker orbiting the sanctum
    if (s._upachara == 'pradakshina') {
      final a = -math.pi / 2 + s._walk * 2 * math.pi;
      final p = Offset(w / 2 + math.cos(a) * w * 0.4, h * 0.45 + math.sin(a) * h * 0.36);
      canvas.drawCircle(p, 8, Paint()..color = K.saffron);
      canvas.drawCircle(Offset(w / 2, h * 0.45), w * 0.4, Paint()
        ..color = K.saffron.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5);
    }

    // curtains (closing: nada closes)
    if (s._curtain > 0) {
      final cw = w / 2 * s._curtain;
      final cur = Paint()
        ..shader = const LinearGradient(colors: [Color(0xFF7A0F1F), Color(0xFFA31B2F), Color(0xFF7A0F1F)])
            .createShader(Offset.zero & size);
      canvas.drawRect(Rect.fromLTWH(0, 0, cw, h), cur);
      canvas.drawRect(Rect.fromLTWH(w - cw, 0, cw, h), cur);
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.04), Paint()..color = accent);
    }
  }

  void _flame(Canvas canvas, Offset base, double r, double t) {
    final flicker = 1 + 0.12 * math.sin(t * 17) + 0.08 * math.sin(t * 29);
    canvas.drawCircle(base.translate(0, -r * 0.6), r * 2.2, Paint()
      ..shader = RadialGradient(colors: [const Color(0x88FFB347), Colors.transparent])
          .createShader(Rect.fromCircle(center: base.translate(0, -r * 0.6), radius: r * 2.2)));
    final f = Path()
      ..moveTo(base.dx - r * 0.5, base.dy)
      ..quadraticBezierTo(base.dx - r * 0.6, base.dy - r * 1.2 * flicker, base.dx, base.dy - r * 2 * flicker)
      ..quadraticBezierTo(base.dx + r * 0.6, base.dy - r * 1.2 * flicker, base.dx + r * 0.5, base.dy)
      ..close();
    canvas.drawPath(f, Paint()..color = const Color(0xFFFFC94A));
    canvas.drawCircle(base.translate(0, -r * 0.4), r * 0.3, Paint()..color = const Color(0xFFFFF3C4));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
