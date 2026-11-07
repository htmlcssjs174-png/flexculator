import 'package:flutter/material.dart';

import '../app_settings.dart';
import '../theme/app_theme.dart';

class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Appearance')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Theme', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined), label: Text('Light')),
              ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('Dark')),
              ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_outlined), label: Text('System')),
            ],
            selected: {settings.themeMode},
            onSelectionChanged: (s) => settings.themeMode = s.first,
          ),
          const SizedBox(height: 28),
          Text('Accent colour', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('Used for the operator keys and highlights.',
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 16),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              for (var i = 0; i < accentOptions.length; i++)
                Semantics(
                  label: '${accentOptions[i].name} accent',
                  selected: i == settings.accentIndex,
                  button: true,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => settings.accentIndex = i,
                    child: Column(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: accentOptions[i].color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: i == settings.accentIndex
                                  ? theme.colorScheme.onSurface
                                  : Colors.transparent,
                              width: 3,
                            ),
                          ),
                          child: i == settings.accentIndex
                              ? const Icon(Icons.check, color: Colors.white)
                              : null,
                        ),
                        const SizedBox(height: 6),
                        Text(accentOptions[i].name, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 28),
          Text('Preview', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          const _KeyPreview(),
        ],
      ),
    );
  }
}

class _KeyPreview extends StatelessWidget {
  const _KeyPreview();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = CalcPalette.of(context);
    Widget key(String label, Color bg, Color fg) => Expanded(
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: AspectRatio(
              aspectRatio: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Center(child: Text(label, style: TextStyle(color: fg, fontSize: 24))),
              ),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          key('AC', p.functionKey, p.functionText),
          key('8', p.numberKey, p.numberText),
          key('9', p.numberKey, p.numberText),
          key('×', p.operatorKey, p.operatorText),
        ],
      ),
    );
  }
}
