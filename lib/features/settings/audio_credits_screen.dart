import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';

/// Settings → About → Audio credits: the full assets/audio/SOURCES.md as
/// shipped (every recording, its artist, source and licence). CC-BY /
/// CC-BY-SA / FAL attributions must appear in the app, so this shows the
/// file itself rather than a summary of it.
class AudioCreditsScreen extends StatelessWidget {
  const AudioCreditsScreen({super.key, this.bundle});

  /// Test seam.
  final AssetBundle? bundle;

  static const path = 'assets/audio/SOURCES.md';

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Bi((l) => l.audioCredits, style: tt.titleLarge)),
      body: FutureBuilder<String>(
        future: (bundle ?? rootBundle).loadString(path),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return ListView(
            key: const ValueKey('audio-credits-list'),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Text(context.l.droneCredit, style: tt.bodyMedium),
              const SizedBox(height: 12),
              ..._render(context, snap.data!),
            ],
          );
        },
      ),
    );
  }

  /// Minimal Markdown: headings, bullets (with wrapped continuation lines)
  /// and paragraphs. URLs stay as plain, selectable text.
  List<Widget> _render(BuildContext context, String md) {
    final tt = Theme.of(context).textTheme;
    final out = <Widget>[];
    final para = <String>[];
    var bullet = false;

    void flush() {
      if (para.isEmpty) return;
      final text = para.join(' ');
      out.add(Padding(
        padding: EdgeInsets.only(bottom: 8, left: bullet ? 8 : 0),
        child: SelectableText(bullet ? '•  $text' : text, style: tt.bodyMedium?.copyWith(height: 1.45)),
      ));
      para.clear();
      bullet = false;
    }

    for (final raw in md.split('\n')) {
      final line = raw.trimRight();
      if (line.startsWith('#')) {
        flush();
        final level = line.indexOf(' ');
        final text = line.substring(level + 1);
        out.add(Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 6),
          child: Text(text, style: (level <= 1 ? tt.titleLarge : tt.titleMedium)?.copyWith(color: K.maroon)),
        ));
      } else if (line.trim().isEmpty) {
        flush();
      } else if (line.startsWith('- ')) {
        flush();
        bullet = true;
        para.add(line.substring(2));
      } else {
        para.add(line.trim());
      }
    }
    flush();
    return out;
  }
}
