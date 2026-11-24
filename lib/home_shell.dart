import 'package:flutter/material.dart';

import 'app_settings.dart';
import 'calculator/calculator_page.dart';
import 'converter/converter_page.dart';
import 'privacy/links.dart';
import 'settings/appearance_page.dart';
import 'vault/vault_gate.dart';

/// Shown in the About dialog. Keep in sync with `version:` in pubspec.yaml.
const kAppVersion = '1.1.2';

enum Section { calculator, converter }

/// Main screen: hosts the calculator and converter and the navigation drawer.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  Section _section = Section.calculator;

  void _show(Section s, {bool? scientific}) {
    setState(() => _section = s);
    if (scientific != null) SettingsScope.read(context).scientific = scientific;
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final isCalc = _section == Section.calculator;

    return PopScope(
      // Back from the converter returns to the calculator instead of exiting.
      canPop: isCalc,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _show(Section.calculator);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(isCalc ? (settings.scientific ? 'Scientific' : 'Calculator') : 'Unit Converter'),
          actions: [
            if (isCalc)
              IconButton(
                tooltip: settings.scientific ? 'Basic calculator' : 'Scientific calculator',
                icon: Icon(settings.scientific ? Icons.calculate_outlined : Icons.functions),
                onPressed: () => settings.scientific = !settings.scientific,
              ),
          ],
        ),
        drawer: _AppDrawer(
          section: _section,
          scientific: settings.scientific,
          showVault: settings.showVaultInMenu,
          onSelect: _show,
          onOpenVault: () => VaultGate.openFromMenu(context),
        ),
        body: SafeArea(
          top: false,
          child: IndexedStack(
            index: _section.index,
            children: [
              CalculatorView(onSecretCode: (digits) => VaultGate.tryOpenWithCode(context, digits)),
              const ConverterView(),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppDrawer extends StatelessWidget {
  const _AppDrawer({
    required this.section,
    required this.scientific,
    required this.showVault,
    required this.onSelect,
    required this.onOpenVault,
  });

  final Section section;
  final bool scientific;
  final bool showVault;
  final void Function(Section, {bool? scientific}) onSelect;
  final VoidCallback onOpenVault;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    void close() => Navigator.of(context).pop();
    void push(Widget page) {
      close();
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    }

    final current = switch ((section, scientific)) {
      (Section.calculator, false) => 0,
      (Section.calculator, true) => 1,
      (Section.converter, _) => 2,
    };

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 16, 16, 16),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset('assets/icon/flexculator_app_icon.png', width: 44, height: 44),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text('Flexculator',
                        overflow: TextOverflow.ellipsis, style: theme.textTheme.titleLarge),
                  ),
                ],
              ),
            ),
            _tile(context, Icons.calculate_outlined, 'Calculator', selected: current == 0, () {
              close();
              onSelect(Section.calculator, scientific: false);
            }),
            _tile(context, Icons.functions, 'Scientific calculator', selected: current == 1, () {
              close();
              onSelect(Section.calculator, scientific: true);
            }),
            _tile(context, Icons.swap_horiz, 'Unit converter', selected: current == 2, () {
              close();
              onSelect(Section.converter);
            }),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 28, vertical: 8),
              child: Divider(),
            ),
            if (showVault)
              _tile(context, Icons.lock_outline, 'Private Vault', () {
                close();
                onOpenVault();
              }),
            _tile(context, Icons.palette_outlined, 'Appearance', () => push(const AppearancePage())),
            _tile(context, Icons.privacy_tip_outlined, 'Privacy Policy', () {
              final navigator = Navigator.of(context);
              close();
              openPrivacyPolicy(navigator);
            }),
            _tile(context, Icons.mail_outline, 'Contact developer', () {
              final messenger = ScaffoldMessenger.of(context);
              close();
              contactDeveloper(messenger);
            }),
            _tile(context, Icons.info_outline, 'About', () {
              close();
              showAboutDialog(
                context: context,
                applicationName: 'Flexculator',
                applicationVersion: kAppVersion,
                applicationIcon: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset('assets/icon/flexculator_app_icon.png', width: 48, height: 48),
                ),
                applicationLegalese: 'Calculator, scientific calculator and unit converter.',
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, IconData icon, String label, VoidCallback onTap,
      {bool selected = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: ListTile(
        shape: const StadiumBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        selected: selected,
        selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
        selectedColor: Theme.of(context).colorScheme.onSecondaryContainer,
        leading: Icon(icon),
        title: Text(label),
        onTap: onTap,
      ),
    );
  }
}
