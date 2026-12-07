/// Flutter <-> 3D-engine message protocol for the Sannidhanam.
///
/// The Unity module (Phase A.2, see ARCHITECTURE.md) and the Flutter
/// placeholder sanctum both implement this. Messages carry a session id and
/// sequence number so v1.1 live group pooja can relay them between phones.
library;

import 'dart:async';
import 'dart:convert';

import '../core/content/models.dart';

class SanctumCommand {
  const SanctumCommand(this.type, this.payload);
  final String type;
  final Map<String, Object?> payload;

  /// [extra] carries the data-driven state the 3D sanctum dresses itself
  /// with (deity id and colours, closing type, archana name count from the
  /// pack, the devotee's name and gotram for the sankalpam).
  factory SanctumCommand.loadSanctum(String sceneId, {required String alankaram, String? season, Map<String, Object?> extra = const {}}) =>
      SanctumCommand('loadSanctum', {'sceneId': sceneId, 'alankaram': alankaram, 'season': season, ...extra});
  factory SanctumCommand.beginStep(String upachara, {required PoojaAction action, int target = 1, String? option}) =>
      SanctumCommand('beginStep', {'upachara': upachara, 'action': action.name, 'target': target, 'option': option});
  factory SanctumCommand.autoPerform(String upachara, {String? option}) =>
      SanctumCommand('autoPerform', {'upachara': upachara, 'option': option});
  factory SanctumCommand.peakEvent(String id) => SanctumCommand('peakEvent', {'id': id});

  /// Stop: every running Unity effect (orbit, smoke, pour, sounds) ends at
  /// once and the scene returns to idle. Nothing is marked done.
  factory SanctumCommand.stopAll() => const SanctumCommand('stopAll', {});
  /// D11: the share of the sanctum view hidden under the top bar and the
  /// bottom panel, so Unity fits the plate (floor, deepam) above the panel.
  factory SanctumCommand.setInsets({required double top, required double bottom}) =>
      SanctumCommand('setInsets', {'top': top, 'bottom': bottom});
  factory SanctumCommand.setQuality(int tier) => SanctumCommand('setQuality', {'tier': tier});

  /// Asks a (possibly already running) Unity sanctum to answer `ready`.
  factory SanctumCommand.hello() => const SanctumCommand('hello', {});

  String encode(String sessionId, int seq) => jsonEncode({'v': 1, 'session': sessionId, 'seq': seq, 'type': type, ...payload});
}

enum SanctumEventType {
  ready,
  actionDone,
  progress,
  fps,
  error,

  /// Padi Pooja scene events (project-docs/padi/SCENE-CONTRACT.md): the
  /// scene built, a step tapped (Hands-on), a step's lamp lit, all 18 lit.
  padiReady,
  padiStepTapped,
  padiStepLit,
  padiComplete,
}

String _hex(int argb) => '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Sanctum state the engine sends with loadSanctum. Pure data, god-agnostic.
Map<String, Object?> sanctumStateFor(DeityPack deity, PoojaVidhanam vidhanam, {String devoteeName = '', String gotram = ''}) {
  final archana = vidhanam.steps.where((s) => s.action == PoojaAction.archana).toList();
  final archanaCount = archana.isEmpty ? 0 : (archana.first.names.isNotEmpty ? archana.first.names.length : archana.first.target);
  return {
    'deityId': deity.id,
    'primary': _hex(deity.primaryColor),
    'accent': _hex(deity.accentColor),
    'closingType': deity.closingType,
    'archanaCount': archanaCount,
    'devoteeName': devoteeName,
    'gotram': gotram,
  };
}

class SanctumEvent {
  const SanctumEvent(this.type, {this.upachara, this.value, this.message});
  final SanctumEventType type;
  final String? upachara;
  final double? value;

  /// The text of an `error` event.
  final String? message;

  static SanctumEvent decode(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return SanctumEvent(
      SanctumEventType.values.byName(j['type'] as String),
      upachara: j['upachara'] as String?,
      value: (j['value'] as num?)?.toDouble(),
      message: j['message'] as String?,
    );
  }
}

/// Transport-agnostic bridge. The Unity implementation forwards [send] to
/// `UnityWidgetController.postMessage` and feeds [events] from
/// `onUnityMessage`; the placeholder renderer pushes events directly.
class SanctumBridge {
  SanctumBridge({this.sessionId = 'local'});

  final String sessionId;
  int _seq = 0;
  final _events = StreamController<SanctumEvent>.broadcast(sync: true);
  final _commands = StreamController<SanctumCommand>.broadcast(sync: true);
  final List<String> sentLog = [];

  Stream<SanctumEvent> get events => _events.stream;
  Stream<SanctumCommand> get commands => _commands.stream;

  void send(SanctumCommand c) {
    sentLog.add(c.encode(sessionId, _seq++));
    _commands.add(c);
  }

  /// Called by the renderer.
  void emit(SanctumEvent e) => _events.add(e);

  void dispose() {
    _events.close();
    _commands.close();
  }
}
