/// The on-device freshness marker for Temple News (build 1.2.4).
///
/// There is no announcement banner: the dashboard's Ghanta Naadam
/// card and the News sub-tab inside Events are the announcement
/// surfaces, and each carries a "New" marker until the edition is
/// heard (the brief played) or read (the News sub-tab opened). Two
/// markers, one per surface, each holding the identity of the newest
/// edition that surface has acknowledged — kept only in
/// SharedPreferences on this device. No server, no push tokens, no
/// analytics: the "Data Not Collected" posture is unchanged.
library;

import 'package:shared_preferences/shared_preferences.dart';

/// Pure decision, kept separate for tests: an edition is new for a
/// surface when that surface HAS acknowledged an earlier edition
/// (a null acknowledgement is the first-ever open, which establishes
/// silently) and the acknowledged edition is not the current one.
bool newsEditionIsNew({required String? acknowledgedEdition, required String currentEdition}) =>
    acknowledgedEdition != null && acknowledgedEdition != currentEdition;

class NewsFreshnessStore {
  static const heardKey = 'news_heard_edition_v1';
  static const readKey = 'news_read_edition_v1';

  Future<String?> _get(String key) async => (await SharedPreferences.getInstance()).getString(key);

  Future<void> _set(String key, String edition) async =>
      (await SharedPreferences.getInstance()).setString(key, edition);

  /// First-ever open: when neither surface has ever acknowledged an
  /// edition, record the current one for both — silently, so the
  /// pre-install backlog never shows as "New". Returns true when it
  /// established. Called by whichever surface loads the feed first;
  /// later calls are no-ops.
  Future<bool> establishIfFirstOpen(String edition) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(heardKey) != null || prefs.getString(readKey) != null) return false;
    await prefs.setString(heardKey, edition);
    await prefs.setString(readKey, edition);
    return true;
  }

  Future<bool> briefIsNew(String edition) async =>
      newsEditionIsNew(acknowledgedEdition: await _get(heardKey), currentEdition: edition);

  Future<bool> listIsNew(String edition) async =>
      newsEditionIsNew(acknowledgedEdition: await _get(readKey), currentEdition: edition);

  /// The devotee played the brief: the card's marker clears.
  Future<void> markHeard(String edition) => _set(heardKey, edition);

  /// The devotee opened the News sub-tab: its marker clears.
  Future<void> markRead(String edition) => _set(readKey, edition);
}
