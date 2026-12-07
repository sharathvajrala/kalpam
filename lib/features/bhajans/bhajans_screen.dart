import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../core/content/models.dart';
import '../../core/voice/recitation.dart';
import '../grantham/grantham_screen.dart';
import 'bhajan_player_screen.dart';

/// Bhajans tab: only real recordings (bhajans reset, founder decision of
/// 29 Nov 2026: the recordings delivered with the audio work, nothing read
/// by a device voice, no placeholder tracks). The season playlist on top,
/// then your god's recordings, then every other god's. One tap plays.
class BhajansScreen extends StatelessWidget {
  const BhajansScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    final repo = app.repo;
    final season = app.hero?.season;
    bool ok(String id) => repo.bhajans.containsKey(id) && Recitation.recordingFor(repo.bhajans[id]!.audio) != null;
    final seasonIds = (season?.bhajanSet ?? const <String>[]).where(ok).toList();

    List<String> idsFor(DeityPack d) => d.bhajans.where(ok).toList();
    // Recorded songs and stotras of the god (Guruswamy's pooja recordings
    // stay in the pooja and the Archana).
    List<StotraItem> songsFor(DeityPack d) => [
          for (final id in {...d.stotras, ...d.chantings})
            if (repo.stotras[id] case final st?)
              if (!st.sung.uri.startsWith('manifest://audio.gs.') && Recitation.recordingFor(st.sung) != null) st,
        ];
    final gods = [app.deity, ...repo.deities.values.where((d) => d.id != app.deity.id)]
        .where((d) => idsFor(d).isNotEmpty || songsFor(d).isNotEmpty);

    Widget section(Widget title, List<String> ids, {Key? key, bool playAll = false, List<StotraItem> songs = const []}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GoldCard(
            key: key,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // Title and Play all side by side; stacked when text is large.
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (playAll) title else SizedBox(width: double.infinity, child: title),
                  if (playAll)
                    FilledButton.icon(
                      key: const ValueKey('season-play-all'),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => BhajanPlayerScreen(bhajanId: ids.first, playlistIds: ids))),
                      icon: const Icon(Icons.play_arrow),
                      label: Text(context.l.playAll),
                    ),
                ],
              ),
              for (final (i, id) in ids.indexed) ...[
                if (i > 0) const Divider(height: 1),
                _BhajanTile(bhajan: repo.bhajans[id]!, queue: ids),
              ],
              for (final (i, st) in songs.indexed) ...[
                if (i > 0 || ids.isNotEmpty) const Divider(height: 1),
                _SongTile(stotra: st),
              ],
            ]),
          ),
        );

    return SafeArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, context.app.elderMode ? 120 : 24), // room for the Elder Mode mic
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
            child: Bi((l) => l.tabBhajans, style: tt.headlineMedium?.copyWith(color: K.maroon)),
          ),
          // Grantham lives here now (build 1.1.1): the stotra library
          // moved inside Bhajans when its own bottom tab went away.
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GoldCard(
              key: const Key('bhajans-grantham-entry'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GranthamPage())),
              child: Row(children: [
                const Icon(Icons.menu_book_outlined, color: K.maroon, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    BiPair(context.l.tabGrantham, context.l2.tabGrantham, style: tt.titleMedium?.copyWith(color: K.maroon)),
                    Bi((l) => l.granthamCardDesc, style: tt.bodySmall),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: K.maroon),
              ]),
            ),
          ),
          if (seasonIds.isNotEmpty)
            section(
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Bi((l) => l.seasonPlaylist, style: tt.labelLarge?.copyWith(color: K.gold)),
                BiL(season!.title, style: tt.titleMedium?.copyWith(color: K.maroon)),
              ]),
              seasonIds,
              key: const ValueKey('season-playlist'),
              playAll: true,
            ),
          for (final d in gods)
            section(BiL(d.name, style: tt.titleMedium?.copyWith(color: K.maroon)), idsFor(d), songs: songsFor(d), key: ValueKey('bhajans-${d.id}')),
        ],
      ),
    );
  }
}

class _BhajanTile extends StatelessWidget {
  const _BhajanTile({required this.bhajan, required this.queue});
  final BhajanItem bhajan;
  final List<String> queue;
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return InkWell(
      key: ValueKey('bhajan-${bhajan.id}'),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => BhajanPlayerScreen(bhajanId: bhajan.id, playlistIds: queue))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          const Icon(Icons.music_note_outlined, color: K.gold),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              BiL(bhajan.title, style: tt.titleSmall),
              Text(
                  bhajan.isChant
                      ? '${AppScope.of(context).lang == 'te' ? 'నామ జపం' : 'Chant'} · ${context.l.aboutMin((bhajan.durationSec / 60).round())}'
                      : context.l.aboutMin((bhajan.durationSec / 60).round()),
                  style: tt.bodySmall?.copyWith(color: K.inkSoft)),
            ]),
          ),
          const Icon(Icons.play_circle_outline, color: K.maroon),
        ]),
      ),
    );
  }
}

/// A recorded song or stotra: one tap opens the bhajan player, already
/// playing (title + god, plus the text only where it was supplied).
class _SongTile extends StatelessWidget {
  const _SongTile({required this.stotra});
  final StotraItem stotra;
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return InkWell(
      key: ValueKey('song-${stotra.id}'),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BhajanPlayerScreen(stotraId: stotra.id))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          const Icon(Icons.music_note_outlined, color: K.gold),
          const SizedBox(width: 12),
          Expanded(child: BiL(stotra.title, style: tt.titleSmall)),
          const Icon(Icons.play_circle_outline, color: K.maroon),
        ]),
      ),
    );
  }
}
