import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import 'deity_avatar.dart';

/// Day God (the default) or a god the user pins. Used on Today (My God),
/// in Settings, and as the god step of onboarding.
Future<void> showGodPicker(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: K.ivory,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
        child: SingleChildScrollView(child: GodChoices(onPicked: () => Navigator.pop(ctx))),
      ),
    ),
  );
}

/// Day God card on top (recommended), then "Choose my god instead".
class GodChoices extends StatelessWidget {
  const GodChoices({super.key, this.onPicked, this.padding = const EdgeInsets.symmetric(horizontal: 16)});
  final VoidCallback? onPicked;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final tt = Theme.of(context).textTheme;
    Future<void> pick(String id) async {
      await AppScope.read(context).setProfile(deity: id);
      onPicked?.call();
    }

    final today = app.weekdayGod;
    return Padding(
      padding: padding,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GoldCard(
          key: const ValueKey('pick-day-god'),
          onTap: () => pick(AppState.dayGodId),
          color: app.dayGodMode ? K.goldSoft.withValues(alpha: 0.5) : null,
          child: Row(children: [
            const Icon(Icons.calendar_view_week, color: K.maroon, size: 36),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Bi((l) => l.dayGodTitle, style: tt.titleMedium?.copyWith(color: K.maroon)),
                const SizedBox(height: 4),
                Text(context.l.dayGodDefault, style: tt.bodySmall),
                const SizedBox(height: 4),
                Text(context.l.chooseByDayDesc, style: tt.bodySmall?.copyWith(color: K.inkSoft)),
                if (today != null) ...[
                  const SizedBox(height: 6),
                  Text('${context.l.weekdayGod}: ${context.t(today.name)}',
                      style: tt.labelLarge?.copyWith(color: K.gold)),
                ],
              ]),
            ),
            if (app.dayGodMode) const Icon(Icons.check_circle, color: K.maroon),
          ]),
        ),
        const SizedBox(height: 16),
        Bi((l) => l.chooseMyGod, style: tt.titleSmall?.copyWith(color: K.maroon)),
        const SizedBox(height: 6),
        for (final d in app.repo.deities.values.where((d) => !d.isLight))
          ListTile(
            key: ValueKey('god-${d.id}'),
            contentPadding: EdgeInsets.zero,
            leading: DeityAvatar(deity: d, size: 40),
            title: Text(d.name.of(app.lang)),
            subtitle: Text(d.name.of(app.lang == 'en' ? 'te' : 'en')),
            trailing: !app.dayGodMode && app.deityId == d.id ? const Icon(Icons.check, color: K.maroon) : null,
            onTap: () => pick(d.id),
          ),
        const SizedBox(height: 8),
      ]),
    );
  }
}
