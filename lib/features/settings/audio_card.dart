import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../core/audio/audio_manifest.dart';
import '../../core/audio/music_bed.dart';
import '../../core/audio/voice_select.dart';
import '../../core/voice/voice_guide.dart';

/// Settings: "Background music during chanting" (default on) with its
/// volume, the bed track, the chanting voice in use, and audio credits
/// (CC-BY / CC-BY-SA / FAL attributions must ship in the app).
class AudioCard extends StatefulWidget {
  const AudioCard({super.key});

  @override
  State<AudioCard> createState() => _AudioCardState();
}

class _AudioCardState extends State<AudioCard> {
  double? _dragging;

  @override
  void initState() {
    super.initState();
    // Resolve the voice so Settings can name it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) VoiceGuide.instance.choiceFor(AppScope.read(context).lang);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final l = context.l;
    final tt = Theme.of(context).textTheme;
    final bed = MusicBed.instance;
    final pct = ((_dragging ?? app.bedVolume) * 100).round();
    return GoldCard(
      key: const ValueKey('audio-card'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SwitchListTile(
          key: const ValueKey('bed-switch'),
          contentPadding: EdgeInsets.zero,
          value: app.bedEnabled,
          onChanged: (v) => app.setBed(enabled: v),
          title: Bi((l) => l.bgMusic, style: tt.titleMedium?.copyWith(color: K.maroon)),
          subtitle: Text(l.bgMusicDesc),
        ),
        Row(children: [
          Text(l.bgVolume, style: tt.labelLarge),
          Expanded(
            child: Slider(
              key: const ValueKey('bed-volume'),
              value: _dragging ?? app.bedVolume,
              max: MusicBed.maxVolume,
              divisions: 35,
              label: '$pct%',
              onChanged: app.bedEnabled
                  ? (v) {
                      setState(() => _dragging = v);
                      bed.configure(volume: v); // live while dragging
                    }
                  : null,
              onChangeEnd: (v) {
                setState(() => _dragging = null);
                app.setBed(volume: v);
              },
            ),
          ),
          SizedBox(width: 44, child: Text('$pct%', style: tt.labelLarge, textAlign: TextAlign.end)),
        ]),
        if (bed.available.length > 1)
          SegmentedButton<BedTrack>(
            key: const ValueKey('bed-track'),
            segments: [
              ButtonSegment(value: BedTrack.drone, label: Text(l.bedDrone)),
              ButtonSegment(value: BedTrack.om, label: Text(l.bedOm)),
            ],
            selected: {app.bedTrack},
            onSelectionChanged: app.bedEnabled ? (v) => app.setBed(track: v.first) : null,
          ),
        const Divider(height: 24),
        ValueListenableBuilder<Map<String, VoiceChoice>>(
          valueListenable: VoiceGuide.instance.choices,
          builder: (context, choices, _) {
            final c = choices[app.lang];
            return ListTile(
              key: const ValueKey('chanting-voice'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.record_voice_over_outlined, color: K.maroon),
              title: Text(l.chantingVoice),
              subtitle: Text([if (c != null) '${c.name} (${c.locale})', l.chantingVoiceDesc].join('\n')),
            );
          },
        ),
        ExpansionTile(
          key: const ValueKey('audio-credits'),
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 8),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          title: Text(l.audioCredits, style: tt.titleSmall),
          children: [
            Text(l.droneCredit, style: tt.bodySmall),
            for (final t in AudioManifest.instance.bundledTracks)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('${t.credit}\n${t.sourcePage}', style: tt.bodySmall),
              ),
          ],
        ),
      ]),
    );
  }
}
