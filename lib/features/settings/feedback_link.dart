import 'package:url_launcher/url_launcher.dart';

/// The hosted Kalpam feedback form (Google Forms), reviewed by Dwarapalak.
///
/// This is the ONE place the form URL lives — swap it here if the form is
/// ever replaced.
const String feedbackFormUrl =
    'https://docs.google.com/forms/d/e/1FAIpQLSd7Y7E44jFQriK8VTModIhnzz_LH8NgLtdxtFuxcjRllVy_ZA/viewform';

/// Opens the feedback form in the device browser.
Future<bool> openFeedbackForm() =>
    launchUrl(Uri.parse(feedbackFormUrl), mode: LaunchMode.externalApplication);
