import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../core/audio/voice_select.dart';
import '../../core/voice/voice_guide.dart';
import 'audio_credits_screen.dart';

/// Settings: the chanting voice in use and audio credits
/// (CC-BY / CC-BY-SA / FAL attributions must ship in the app).
class AudioCard extends StatefulWidget {
  const AudioCard({super.key});

  @override
  State<AudioCard> createState() => _AudioCardState();
}

class _AudioCardState extends State<AudioCard> {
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
    return GoldCard(
      key: const ValueKey('audio-card'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
        ListTile(
          key: const ValueKey('audio-credits'),
          contentPadding: EdgeInsets.zero,
          title: Text(l.audioCredits, style: tt.titleSmall),
          subtitle: Text(l.audioCreditsDesc),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AudioCreditsScreen())),
        ),
      ]),
    );
  }
}
