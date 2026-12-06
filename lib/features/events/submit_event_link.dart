import 'package:url_launcher/url_launcher.dart';

/// The hosted Kalpam event-submission form (Google Forms), gated by
/// Dwarapalak before anything reaches the feed.
///
/// This is the ONE place the form URL lives — swap it here if the form is
/// ever replaced.
const String submitEventFormUrl =
    'https://docs.google.com/forms/d/e/1FAIpQLSfOgG27bKRu8JPPSy6fdFsiJaQzqQpbl7YVLdFtTPGkieyCww/viewform';

/// Opens the event-submission form in the device browser.
Future<bool> openSubmitEventForm() =>
    launchUrl(Uri.parse(submitEventFormUrl), mode: LaunchMode.externalApplication);
