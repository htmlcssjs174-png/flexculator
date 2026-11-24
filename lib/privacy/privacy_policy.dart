import 'package:flutter/material.dart';

import 'links.dart';

const kAppName = 'Flexculator';
const kDeveloperName = 'Flexculator Developer';
const kContactEmail = 'm.kam2812005@gmail.com';
const kPolicyLastUpdated = 'November 19, 2026';

/// The same text is published in PRIVACY_POLICY.md at the repository root
/// (host that file, e.g. with GitHub Pages, for the Play Store listing).
const privacyPolicySections = <(String, String)>[
  (
    'Overview',
    '$kAppName is a calculator, scientific calculator and unit converter with an optional '
        'private vault. We built it to work completely offline. This policy explains what '
        'information the app handles and how.'
  ),
  (
    'Information we collect',
    'None. $kAppName does not collect, transmit, sell or share any personal information. '
        'The app has no accounts, no analytics, no advertising and no tracking, and it does '
        'not request the Internet permission, so nothing you do in the app can leave your '
        'device through it.'
  ),
  (
    'Calculations and settings',
    'Calculations are performed on your device and are not stored. Your preferences '
        '(theme, accent colour, calculator mode) are saved locally on your device.'
  ),
  (
    'Private vault',
    'Photos, videos, files and notes you add to the vault are copied into the app\'s private '
        'storage on your device. This storage is protected by the operating system: other '
        'apps, the gallery and file managers cannot access it, and the device encrypts it at '
        'rest. Your vault PIN and recovery answer are never stored as plain text; only a '
        'salted, one-way hash is kept on the device. We never receive any vault content, '
        'PIN or recovery answer, so we cannot recover them for you.'
  ),
  (
    'Permissions',
    '• Photos and videos: used to show your photos inside the app so you can choose which '
        'ones to hide. The items you choose are copied into the vault and, after you confirm '
        'the system prompt, the originals are deleted from your gallery. The app does not '
        'read, analyse or upload any other photos. If you prefer not to grant this access, '
        'you can use the system photo picker instead; then only copies are made and the '
        'originals stay in your gallery.\n'
        '• Files: used only when you choose files to add to the vault.\n'
        '• Save to gallery: used only when you choose "Unhide" to move a vault item back to '
        'your gallery (on older Android versions this requires the storage permission).\n'
        'The app also blocks screenshots while the vault is open to protect its content.'
  ),
  (
    'Backups and data deletion',
    'Vault content is excluded from cloud backups and stays only on your device. You can '
        'delete individual items or the whole vault at any time in the app. Uninstalling the '
        'app or clearing its data permanently deletes all vault content and settings, so '
        'keep your own copies of anything important.'
  ),
  (
    'Sharing',
    'Content only leaves the vault when you explicitly choose "Share / Export" or '
        '"Unhide". Once shared, it is handled by the app or service you selected.'
  ),
  (
    'Children',
    '$kAppName does not knowingly collect any information from anyone, including children '
        'under 13.'
  ),
  (
    'Changes to this policy',
    'If this policy changes, the updated version will be published in the app and on our '
        'policy page with a new "last updated" date.'
  ),
  (
    'Contact',
    'Questions about this policy? Contact $kDeveloperName at $kContactEmail.'
  ),
];

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy Policy')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Card(
              elevation: 0,
              color: theme.colorScheme.primaryContainer,
              child: ListTile(
                leading: Icon(Icons.verified_user_outlined, color: theme.colorScheme.onPrimaryContainer),
                title: Text('Your data stays on your device',
                    style: TextStyle(color: theme.colorScheme.onPrimaryContainer)),
                subtitle: Text('No accounts, no ads, no analytics, no internet access.',
                    style: TextStyle(color: theme.colorScheme.onPrimaryContainer)),
              ),
            ),
            Card(
              elevation: 0,
              child: ListTile(
                leading: const Icon(Icons.mail_outline),
                title: const Text('Contact the developer'),
                subtitle: const Text(kContactEmail),
                onTap: () => contactDeveloper(ScaffoldMessenger.of(context)),
              ),
            ),
            const SizedBox(height: 8),
            Text('Last updated: $kPolicyLastUpdated',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            for (final (title, body) in privacyPolicySections) ...[
              const SizedBox(height: 20),
              Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Text(body, style: theme.textTheme.bodyMedium?.copyWith(height: 1.45)),
            ],
          ],
        ),
      ),
    );
  }
}
