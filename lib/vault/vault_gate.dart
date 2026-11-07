import 'package:flutter/material.dart';

import 'pin_pad.dart';
import 'vault_auth.dart';
import 'vault_home_page.dart';

/// Entry points into the vault.
class VaultGate {
  /// From the drawer: set up the vault if needed, otherwise ask for the PIN.
  static Future<void> openFromMenu(BuildContext context) async {
    final auth = await VaultAuth.instance();
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => auth.isSetUp ? const VaultLockPage() : const VaultSetupPage(),
    ));
  }

  /// From the calculator: typing the PIN then "=" opens the vault directly.
  static Future<bool> tryOpenWithCode(BuildContext context, String digits) async {
    final auth = await VaultAuth.instance();
    if (!await auth.checkSecretCode(digits)) return false;
    if (!context.mounted) return false;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VaultHomePage()));
    return true;
  }
}

// -----------------------------------------------------------------------------
// Setup / change PIN
// -----------------------------------------------------------------------------

enum _Step { intro, create, confirm, recovery }

class VaultSetupPage extends StatefulWidget {
  /// When true only asks for a new PIN (used by "Change PIN" and recovery)
  /// and pops with `true` when done.
  const VaultSetupPage({super.key, this.changePinOnly = false, this.openVaultWhenDone = false});

  final bool changePinOnly;
  final bool openVaultWhenDone;

  @override
  State<VaultSetupPage> createState() => _VaultSetupPageState();
}

class _VaultSetupPageState extends State<VaultSetupPage> {
  late _Step _step = widget.changePinOnly ? _Step.create : _Step.intro;
  String _firstPin = '';

  final _answer = TextEditingController();
  final _customQuestion = TextEditingController();
  String _question = recoveryQuestions.first;
  bool _useCustom = false;

  @override
  void dispose() {
    _answer.dispose();
    _customQuestion.dispose();
    super.dispose();
  }

  Future<void> _finishPin(String pin) async {
    final auth = await VaultAuth.instance();
    await auth.setPin(pin);
    if (!mounted) return;
    if (widget.changePinOnly) {
      if (widget.openVaultWhenDone) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const VaultHomePage()),
        );
      } else {
        Navigator.of(context).pop(true);
      }
    } else {
      setState(() => _step = _Step.recovery);
    }
  }

  Future<void> _finishRecovery() async {
    final question = _useCustom ? _customQuestion.text.trim() : _question;
    if (question.isEmpty || _answer.text.trim().length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please choose a question and enter an answer.')),
      );
      return;
    }
    final auth = await VaultAuth.instance();
    await auth.setRecovery(question, _answer.text);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const VaultHomePage(showWelcome: true)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return VaultSecure(
      child: Scaffold(
        appBar: AppBar(title: Text(widget.changePinOnly ? 'New PIN' : 'Set up Private Vault')),
        body: switch (_step) {
          _Step.intro => _intro(context),
          _Step.create => PinEntryView(
              title: 'Create a PIN',
              subtitle: 'Use ${VaultAuth.minPinLength}–${VaultAuth.maxPinLength} digits.',
              onSubmit: (pin) async {
                setState(() {
                  _firstPin = pin;
                  _step = _Step.confirm;
                });
                return null;
              },
            ),
          _Step.confirm => PinEntryView(
              title: 'Confirm your PIN',
              subtitle: 'Enter the same PIN again.',
              onSubmit: (pin) async {
                if (pin != _firstPin) {
                  setState(() => _step = _Step.create);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("PINs didn't match. Try again.")),
                  );
                  return null;
                }
                await _finishPin(pin);
                return null;
              },
            ),
          _Step.recovery => _recovery(context),
        },
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final theme = Theme.of(context);
    Widget point(IconData icon, String title, String text) => ListTile(
          leading: Icon(icon, color: theme.colorScheme.primary),
          title: Text(title),
          subtitle: Text(text),
        );
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Icon(Icons.shield_outlined, size: 64, color: theme.colorScheme.primary),
          const SizedBox(height: 12),
          Text('Your hidden, private space',
              textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 16),
          point(Icons.calculate_outlined, 'Opens from the calculator',
              'Type your PIN on the calculator and press "=" to open the vault. To anyone else it is just a calculator.'),
          point(Icons.photo_library_outlined, 'Hidden from Gallery',
              'Photos, videos and files you add are stored inside the app\'s private storage, where the Gallery, file managers and other apps cannot see them.'),
          point(Icons.screenshot_monitor_outlined, 'Screenshot protection',
              'Screenshots are blocked and the vault is hidden in the recent apps screen. It locks itself when you leave the app.'),
          point(Icons.warning_amber_outlined, 'Keep in mind',
              'Vault content is stored only on this device. It is deleted if you uninstall the app or clear its data, so keep backups of anything important.'),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => setState(() => _step = _Step.create),
            child: const Text('Create PIN'),
          ),
        ],
      ),
    );
  }

  Widget _recovery(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Recovery question', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            'If you forget your PIN, answering this question lets you set a new one. '
            'Without it there is no way to recover the vault.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          DropdownButtonFormField<String>(
            initialValue: _question,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Question', border: OutlineInputBorder()),
            items: [
              for (final q in recoveryQuestions) DropdownMenuItem(value: q, child: Text(q)),
              const DropdownMenuItem(value: '', child: Text('Write my own question')),
            ],
            onChanged: (v) => setState(() {
              _useCustom = v == '';
              if (!_useCustom) _question = v!;
            }),
          ),
          if (_useCustom) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _customQuestion,
              decoration: const InputDecoration(labelText: 'Your question', border: OutlineInputBorder()),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _answer,
            decoration: const InputDecoration(
              labelText: 'Answer',
              helperText: 'Not case sensitive',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _finishRecovery, child: const Text('Finish setup')),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Lock screen
// -----------------------------------------------------------------------------

class VaultLockPage extends StatelessWidget {
  const VaultLockPage({super.key});

  @override
  Widget build(BuildContext context) {
    return VaultSecure(
      child: Scaffold(
        appBar: AppBar(title: const Text('Private Vault')),
        body: PinEntryView(
          title: 'Enter PIN',
          subtitle: 'Tip: you can also type your PIN on the calculator and press "=".',
          onSubmit: (pin) async {
            final auth = await VaultAuth.instance();
            final result = await auth.verifyPin(pin);
            switch (result) {
              case PinOk():
                if (context.mounted) {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const VaultHomePage()),
                  );
                }
                return null;
              case PinWrong(:final attemptsLeft):
                return 'Wrong PIN. $attemptsLeft attempt${attemptsLeft == 1 ? '' : 's'} left.';
              case PinLockedOut(:final remaining):
                return 'Too many attempts. Try again in ${remaining.inSeconds + 1}s.';
            }
          },
          footer: TextButton(
            onPressed: () => _forgotPin(context),
            child: const Text('Forgot PIN?'),
          ),
        ),
      ),
    );
  }

  Future<void> _forgotPin(BuildContext context) async {
    final auth = await VaultAuth.instance();
    final question = auth.recoveryQuestion;
    if (!context.mounted) return;
    if (question == null) {
      showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('No recovery question'),
          content: const Text('A recovery question was not set up, so the PIN cannot be reset.'),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
      return;
    }

    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Reset PIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(question),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Answer', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final correct = await auth.verifyRecoveryAnswer(controller.text);
              if (c.mounted) Navigator.pop(c, correct);
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!context.mounted || ok == null) return;

    if (!ok) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('That answer is not correct.')));
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => const VaultSetupPage(changePinOnly: true, openVaultWhenDone: true),
    ));
  }
}
