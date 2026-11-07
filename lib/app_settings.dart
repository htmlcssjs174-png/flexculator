import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'calculator/expression_engine.dart';

/// Accent colours the user can pick in Appearance.
class AccentOption {
  const AccentOption(this.name, this.color);
  final String name;
  final Color color;
}

const accentOptions = <AccentOption>[
  AccentOption('Orange', Color(0xFFFF9F0A)),
  AccentOption('Blue', Color(0xFF0A84FF)),
  AccentOption('Green', Color(0xFF30B158)),
  AccentOption('Teal', Color(0xFF14A3B8)),
  AccentOption('Indigo', Color(0xFF5E5CE6)),
  AccentOption('Purple', Color(0xFFAF52DE)),
  AccentOption('Pink', Color(0xFFFF375F)),
  AccentOption('Red', Color(0xFFE53935)),
];

/// App-wide preferences, persisted with shared_preferences.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs);

  static Future<AppSettings> load() async =>
      AppSettings._(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  static const _kThemeMode = 'theme_mode';
  static const _kAccent = 'accent_index';
  static const _kScientific = 'scientific_mode';
  static const _kAngle = 'angle_radians';
  static const _kShowVault = 'show_vault_in_menu';

  ThemeMode get themeMode =>
      ThemeMode.values[_prefs.getInt(_kThemeMode) ?? ThemeMode.dark.index];
  set themeMode(ThemeMode mode) => _set(() => _prefs.setInt(_kThemeMode, mode.index));

  int get accentIndex =>
      (_prefs.getInt(_kAccent) ?? 0).clamp(0, accentOptions.length - 1);
  set accentIndex(int i) => _set(() => _prefs.setInt(_kAccent, i));
  Color get accent => accentOptions[accentIndex].color;

  bool get scientific => _prefs.getBool(_kScientific) ?? false;
  set scientific(bool v) => _set(() => _prefs.setBool(_kScientific, v));

  AngleMode get angleMode =>
      (_prefs.getBool(_kAngle) ?? false) ? AngleMode.radians : AngleMode.degrees;
  set angleMode(AngleMode m) =>
      _set(() => _prefs.setBool(_kAngle, m == AngleMode.radians));

  /// When false the vault can only be opened with the secret calculator code.
  bool get showVaultInMenu => _prefs.getBool(_kShowVault) ?? true;
  set showVaultInMenu(bool v) => _set(() => _prefs.setBool(_kShowVault, v));

  void _set(Future<bool> Function() write) {
    write();
    notifyListeners();
  }
}

/// Makes [AppSettings] available to the widget tree and rebuilds dependants
/// when a setting changes.
class SettingsScope extends InheritedNotifier<AppSettings> {
  const SettingsScope({super.key, required AppSettings settings, required super.child})
      : super(notifier: settings);

  static AppSettings of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsScope>()!.notifier!;

  /// Access without subscribing to changes (for callbacks).
  static AppSettings read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SettingsScope>()!.notifier!;
}
