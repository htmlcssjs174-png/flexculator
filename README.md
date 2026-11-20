# Flexculator

A calculator app for Android and iOS with a hidden private vault.

## Features

- **Calculator.** Correct operator precedence, live result preview, smart `%`
  (`50 + 10% = 55`), backspace, `+/−`, and long-press `⌫` to clear.
- **Scientific calculator.** Parentheses, sin/cos/tan and their inverses,
  DEG/RAD, ln, log, eˣ, 10ˣ, √, xʸ, x², ¹/x, x!, π and e.
- **Unit converter.** Temperature, length, weight, area, volume, speed, time,
  data, pressure, energy and angle.
- **Private vault.** Type your PIN on the calculator and press `=`. Store
  photos, videos, files and notes that are hidden from the Gallery. Blocks
  screenshots, auto-locks, and has a recovery question. See
  [docs/private-vault-research.md](docs/private-vault-research.md).
- **Appearance.** Light, dark or system theme, with 8 accent colours.
- **Privacy policy.** Available in the app (drawer → Privacy Policy) and in
  [PRIVACY_POLICY.md](PRIVACY_POLICY.md).

All features are reachable from the navigation drawer.

## Project structure

```
lib/
  main.dart                    app entry, theme wiring
  app_settings.dart            persisted preferences
  home_shell.dart              scaffold + navigation drawer
  calculator/                  expression engine, input controller, UI
  converter/                   unit definitions and converter UI
  vault/                       PIN auth, private storage, vault screens
  settings/appearance_page.dart
  privacy/privacy_policy.dart
```

## Development

```bash
flutter pub get
flutter test        # engine, controller, vault auth and widget tests
flutter run
```

Release signing: create `android/key.properties` (`storeFile`, `storePassword`,
`keyAlias`, `keyPassword`). Without it, release builds use the debug key so
the project still builds. Never commit `key.properties` or the keystore; both
are git-ignored.

Hosted privacy policy (used for the Play Store listing):
https://htmlcssjs174-png.github.io/flexculator-privacy-policy/
