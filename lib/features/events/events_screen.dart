import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import 'events_repository.dart';
import 'kalpam_event.dart';
import 'submit_event_link.dart';

/// Events tab (build 28): curated temple and community listings from the
/// hosted feed, for the user's Panchangam city by default. Kalpam lists,
/// does not organize — no booking, no payments; event submissions arrive
/// through the hosted form and are Dwarapalak-gated before listing.
class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key, this.repository});

  /// Injectable for tests; the app uses the hosted feed.
  final EventsRepository? repository;

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  late final EventsRepository _repo = widget.repository ?? EventsRepository();
  List<KalpamEvent>? _events;
  String? _city;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cached = await _repo.cached();
    if (!mounted) return;
    if (cached != null) setState(() => _events = cached);
    try {
      final fresh = await _repo.refresh();
      if (!mounted) return;
      setState(() {
        _events = fresh;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      if (_events == null) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final l = context.l;
    final tt = Theme.of(context).textTheme;
    final events = _events;

    // The tab header — title, the lists-not-organize framing and the
    // Submit an Event card — renders in every state (loading, offline,
    // empty, loaded), so the submission door is always visible.
    final header = <Widget>[
      Text(l.tabEvents, style: tt.headlineSmall?.copyWith(color: K.maroon, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text(l.eventsDisclaimer, style: tt.bodyMedium?.copyWith(color: K.inkSoft)),
      const SizedBox(height: 12),
      const _SubmitEventCard(),
      const SizedBox(height: 12),
    ];

    if (events == null) {
      return Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              ...header,
              const SizedBox(height: 36),
              Center(
                child: _failed
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(l.eventsLoadFailed, style: tt.bodyLarge, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: () {
                              setState(() => _failed = false);
                              _load();
                            },
                            child: Text(l.eventsRetry),
                          ),
                        ],
                      )
                    : const CircularProgressIndicator(),
              ),
            ],
          ),
        ),
      );
    }

    final cities = {for (final e in events) e.city}.toList()..sort();
    // Default: the user's Panchangam city pick, when the feed covers it.
    final home = app.city.name.en;
    _city ??= cities.contains(home)
        ? home
        : (cities.isEmpty ? null : cities.first);
    final shown = _city == null ? events : [for (final e in events) if (e.city == _city) e];

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            ...header,
            if (cities.length > 1)
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final c in cities)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(c),
                          selected: c == _city,
                          onSelected: (_) => setState(() => _city = c),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Text(l.eventsNoListings, textAlign: TextAlign.center, style: tt.bodyLarge),
              ),
            for (final e in shown) _EventCard(event: e),
          ],
        ),
      ),
    );
  }
}

/// The Submit an Event door at the top of the tab: opens the hosted
/// submission form in the device browser, mirroring the Settings →
/// Feedback row. Submissions are verified by Dwarapalak before listing —
/// the framing the tab header promises.
class _SubmitEventCard extends StatelessWidget {
  const _SubmitEventCard();

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return GoldCard(
      key: const ValueKey('events-submit-card'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: ListTile(
        key: const ValueKey('events-submit'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.edit_calendar_outlined, color: K.maroon),
        title: Text(l.eventsSubmit),
        subtitle: Text(l.eventsSubmitDesc),
        trailing: const Icon(Icons.chevron_right),
        onTap: openSubmitEventForm,
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event});
  final KalpamEvent event;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final tt = Theme.of(context).textTheme;
    final e = event;
    final when = [e.dates, e.recurrence, e.time].where((s) => s.isNotEmpty).join(' · ');
    final where = [e.venue, e.area].where((s) => s.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GoldCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(e.title, style: tt.titleMedium?.copyWith(color: K.maroon, fontWeight: FontWeight.w700))),
                if (e.category.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: K.goldSoft.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(e.category, style: tt.labelSmall?.copyWith(color: K.maroonDeep)),
                  ),
              ],
            ),
            if (when.isNotEmpty) ...[
              const SizedBox(height: 6),
              _line(context, Icons.event_outlined, when),
            ],
            if (where.isNotEmpty) _line(context, Icons.place_outlined, where),
            if (e.address.isNotEmpty && e.address != e.venue) _line(context, Icons.map_outlined, e.address),
            if (e.organizer.isNotEmpty) _line(context, Icons.groups_outlined, e.organizer),
            if (e.cost.isNotEmpty) _line(context, Icons.payments_outlined, e.cost),
            if (e.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(e.description, style: tt.bodyMedium),
            ],
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              children: [
                if (e.callUri != null)
                  TextButton.icon(
                    onPressed: () => launchUrl(e.callUri!),
                    icon: const Icon(Icons.call_outlined, size: 18),
                    label: Text(l.eventsCall),
                  ),
                if (e.calendarUri != null)
                  TextButton.icon(
                    onPressed: () => launchUrl(e.calendarUri!, mode: LaunchMode.externalApplication),
                    icon: const Icon(Icons.calendar_month_outlined, size: 18),
                    label: Text(l.eventsCalendar),
                  ),
                TextButton.icon(
                  onPressed: () => SharePlus.instance.share(ShareParams(text: e.shareText, subject: e.title)),
                  icon: const Icon(Icons.share_outlined, size: 18),
                  label: Text(l.eventsShare),
                ),
                if (e.sourceUrl.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => launchUrl(Uri.parse(e.sourceUrl), mode: LaunchMode.externalApplication),
                    icon: const Icon(Icons.open_in_new_outlined, size: 18),
                    label: Text(l.eventsSource),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(BuildContext context, IconData icon, String text) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: K.saffron),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: tt.bodyMedium?.copyWith(color: K.inkSoft))),
        ],
      ),
    );
  }
}
