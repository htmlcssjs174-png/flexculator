import 'package:flutter/material.dart';

import '../app_settings.dart';
import 'pin_pad.dart';
import 'vault_auth.dart';
import 'vault_gate.dart';
import 'vault_storage.dart';

class VaultSettingsPage extends StatelessWidget {
  const VaultSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    return VaultSecure(
      child: Scaffold(
        appBar: AppBar(title: const Text('Vault settings')),
        body: ListView(
          children: [
            const ListTile(
              leading: Icon(Icons.calculate_outlined),
              title: Text('How to open the vault'),
              subtitle: Text('On the calculator, type your PIN and press "=".'),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.visibility_outlined),
              title: const Text('Show "Private Vault" in menu'),
              subtitle: const Text(
                  'Turn off to keep the vault completely hidden. It can then only be opened with your PIN on the calculator.'),
              value: settings.showVaultInMenu,
              onChanged: (v) => settings.showVaultInMenu = v,
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.pin_outlined),
              title: const Text('Change PIN'),
              onTap: () async {
                final changed = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => const VaultSetupPage(changePinOnly: true)),
                );
                if (changed == true && context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('PIN changed')));
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.help_outline),
              title: const Text('Change recovery question'),
              onTap: () => _changeRecovery(context),
            ),
            const Divider(),
            ListTile(
              leading: Icon(Icons.delete_forever_outlined, color: Theme.of(context).colorScheme.error),
              title: Text('Delete vault',
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
              subtitle: const Text('Permanently deletes all photos, files and notes and removes the PIN.'),
              onTap: () => _deleteVault(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changeRecovery(BuildContext context) async {
    final question = TextEditingController(text: recoveryQuestions.first);
    final answer = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Recovery question'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: question,
              decoration: const InputDecoration(labelText: 'Question', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: answer,
              decoration: const InputDecoration(labelText: 'Answer', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && question.text.trim().isNotEmpty && answer.text.trim().length >= 2) {
      await (await VaultAuth.instance()).setRecovery(question.text.trim(), answer.text);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Recovery question saved')));
      }
    }
    question.dispose();
    answer.dispose();
  }

  Future<void> _deleteVault(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded),
        title: const Text('Delete everything?'),
        content: const Text(
            'All photos, videos, files and notes in the vault will be permanently deleted. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await (await VaultStorage.instance()).wipe();
    await (await VaultAuth.instance()).clear();
    if (context.mounted) {
      SettingsScope.read(context).showVaultInMenu = true;
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }
}
