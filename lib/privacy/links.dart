import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'privacy_policy.dart';

/// Hosted privacy policy (the same page linked from the Play Store listing).
const kPrivacyPolicyUrl = 'https://kamal-7861.github.io/flexculator-privacy-policy/';

// These take the navigator/messenger rather than a BuildContext so callers can
// grab them before closing the drawer (whose context is then disposed).

/// Opens the hosted privacy policy in the browser. If no browser is available,
/// falls back to the built-in copy so the policy is always reachable.
Future<void> openPrivacyPolicy(NavigatorState navigator) async {
  if (!await _launch(Uri.parse(kPrivacyPolicyUrl)) && navigator.mounted) {
    navigator.push(MaterialPageRoute(builder: (_) => const PrivacyPolicyPage()));
  }
}

/// Opens the user's email app addressed to the developer.
Future<void> contactDeveloper(ScaffoldMessengerState messenger) async {
  final uri = Uri(
    scheme: 'mailto',
    path: kContactEmail,
    query: 'subject=${Uri.encodeComponent('$kAppName feedback')}',
  );
  if (!await _launch(uri) && messenger.mounted) {
    messenger.showSnackBar(
      const SnackBar(content: Text('No email app found. Write to $kContactEmail')),
    );
  }
}

Future<bool> _launch(Uri uri) async {
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
