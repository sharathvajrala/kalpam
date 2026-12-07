import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../core/content/models.dart';
import '../padi/padi_pooja_screen.dart';
import 'stotra_tile.dart';

/// Grantham: the built-in stotra library. Parayanam today on top, then
/// the library by god (your god first) or by category. Since build
/// 1.1.1 it lives inside the Bhajans tab (see [GranthamPage]); the
/// screen itself is unchanged.
class GranthamScreen extends StatefulWidget {
  const GranthamScreen({super.key, this.showHeader = true});

  /// False when hosted by [GranthamPage], whose AppBar carries the title.
  final bool showHeader;
  @override
  State<GranthamScreen> createState() => _GranthamScreenState();
}

class _GranthamScreenState extends State<GranthamScreen> {
  bool _byGod = true;

  /// Phase A core set leads the library (Ayyappa set, Vishnu and Lalitha
  /// Sahasranamam, Hanuman Chalisa).
  static const coreOrder = ['ayyappa_saranam_108', 'harivarasanam', 'maladharana_mantram', 'vishnu_sahasranamam', 'lalitha_sahasranamam', 'hanuman_chalisa'];

  int _rank(StotraItem s) {
    final i = coreOrder.indexOf(s.id);
    return i < 0 ? coreOrder.length : i;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    final all = app.repo.stotras.values.toList()..sort((a, b) => _rank(a).compareTo(_rank(b)));
    final today = app.repo.parayanamFor(app.today.weekday);

    Widget group(Widget title, List<StotraItem> items) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GoldCard(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              title,
              for (final (i, s) in items.indexed) ...[
                if (i > 0) const Divider(height: 1),
                StotraTile(stotra: s),
              ],
            ]),
          ),
        );

    final groups = <Widget>[];
    if (_byGod) {
      final gods = [app.deity, ...app.repo.deities.values.where((d) => d.id != app.deity.id)];
      gods.sort((a, b) {
        if (a.id == app.deity.id) return -1;
        if (b.id == app.deity.id) return 1;
        int r(d) => all.indexWhere((s) => s.deityIds.contains(d.id));
        return r(a).compareTo(r(b));
      });
      for (final d in gods) {
        final items = all.where((s) => s.deityIds.contains(d.id)).toList();
        if (items.isNotEmpty) groups.add(group(BiL(d.name, style: tt.titleMedium?.copyWith(color: K.maroon)), items));
      }
    } else {
      final cats = <String, List<StotraItem>>{};
      for (final s in all) {
        cats.putIfAbsent(s.category, () => []).add(s);
      }
      for (final e in cats.entries) {
        groups.add(group(Bi((l) => categoryLabel(l, e.key), style: tt.titleMedium?.copyWith(color: K.maroon)), e.value));
      }
    }

    return SafeArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, context.app.elderMode ? 120 : 24), // room for the Elder Mode mic
        children: [
          if (widget.showHeader)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
              child: Bi((l) => l.tabGrantham, style: tt.headlineMedium?.copyWith(color: K.maroon)),
            ),
          if (today.isNotEmpty)
            group(Bi((l) => l.parayanamToday, style: tt.titleMedium?.copyWith(color: K.gold)), today),
          // Padi Pooja entry (build 1.2.0): the 18-step worship sits in the
          // library beside Ayyappa's own texts and the Mandala deeksha.
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GoldCard(
              key: const Key('grantham-padi-pooja'),
              onTap: () {
                final ayyappa = app.repo.deities['ayyappa'];
                if (ayyappa == null) return;
                Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => PadiPoojaScreen(deity: ayyappa)));
              },
              child: Row(children: [
                const Icon(Icons.stairs_outlined, color: K.maroon),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    BiPair(context.l.padiTitle, context.l2.padiTitle, style: tt.titleMedium?.copyWith(color: K.maroon)),
                    Bi((l) => l.padiCardDesc, style: tt.bodySmall),
                  ]),
                ),
                const Icon(Icons.chevron_right, color: K.maroon),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(spacing: 8, children: [
              ChoiceChip(
                key: const ValueKey('grantham-by-god'),
                selected: _byGod,
                onSelected: (_) => setState(() => _byGod = true),
                label: Bi((l) => l.byGod, style: tt.labelLarge),
              ),
              ChoiceChip(
                key: const ValueKey('grantham-by-category'),
                selected: !_byGod,
                onSelected: (_) => setState(() => _byGod = false),
                label: Bi((l) => l.byCategory, style: tt.labelLarge),
              ),
            ]),
          ),
          ...groups,
        ],
      ),
    );
  }
}

/// Grantham as a pushed page (build 1.1.1): the library moved inside
/// the Bhajans tab when its own bottom tab went away — the Bhajans
/// entry card, the Today chant shortcut and the Elder voice command
/// all land here.
class GranthamPage extends StatelessWidget {
  const GranthamPage({super.key});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Bi((l) => l.tabGrantham, style: tt.titleLarge)),
      body: const GranthamScreen(showHeader: false),
    );
  }
}
