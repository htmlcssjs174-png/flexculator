import 'package:flutter/material.dart';

/// Colours for the calculator keypad, derived from brightness + accent.
@immutable
class CalcPalette extends ThemeExtension<CalcPalette> {
  const CalcPalette({
    required this.background,
    required this.numberKey,
    required this.numberText,
    required this.functionKey,
    required this.functionText,
    required this.scientificKey,
    required this.scientificText,
    required this.operatorKey,
    required this.operatorText,
    required this.displayText,
    required this.secondaryText,
    required this.errorText,
  });

  final Color background;
  final Color numberKey;
  final Color numberText;
  final Color functionKey;
  final Color functionText;
  final Color scientificKey;
  final Color scientificText;
  final Color operatorKey;
  final Color operatorText;
  final Color displayText;
  final Color secondaryText;
  final Color errorText;

  static CalcPalette of(BuildContext context) =>
      Theme.of(context).extension<CalcPalette>()!;

  factory CalcPalette.forBrightness(Brightness brightness, Color accent) {
    final onAccent =
        ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
            ? Colors.white
            : Colors.black;
    if (brightness == Brightness.dark) {
      return CalcPalette(
        background: Colors.black,
        numberKey: const Color(0xFF333333),
        numberText: Colors.white,
        functionKey: const Color(0xFFA5A5A5),
        functionText: Colors.black,
        scientificKey: const Color(0xFF1F1F21),
        scientificText: Colors.white,
        operatorKey: accent,
        operatorText: onAccent,
        displayText: Colors.white,
        secondaryText: const Color(0xFF8E8E93),
        errorText: const Color(0xFFFF6B6B),
      );
    }
    return CalcPalette(
      background: const Color(0xFFF2F2F7),
      numberKey: Colors.white,
      numberText: Colors.black,
      functionKey: const Color(0xFFD4D4D8),
      functionText: Colors.black,
      scientificKey: const Color(0xFFE5E5EA),
      scientificText: Colors.black,
      operatorKey: accent,
      operatorText: onAccent,
      displayText: Colors.black,
      secondaryText: const Color(0xFF6C6C70),
      errorText: const Color(0xFFD32F2F),
    );
  }

  @override
  CalcPalette copyWith() => this;

  @override
  CalcPalette lerp(CalcPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return CalcPalette(
      background: l(background, other.background),
      numberKey: l(numberKey, other.numberKey),
      numberText: l(numberText, other.numberText),
      functionKey: l(functionKey, other.functionKey),
      functionText: l(functionText, other.functionText),
      scientificKey: l(scientificKey, other.scientificKey),
      scientificText: l(scientificText, other.scientificText),
      operatorKey: l(operatorKey, other.operatorKey),
      operatorText: l(operatorText, other.operatorText),
      displayText: l(displayText, other.displayText),
      secondaryText: l(secondaryText, other.secondaryText),
      errorText: l(errorText, other.errorText),
    );
  }
}

ThemeData buildTheme(Brightness brightness, Color accent) {
  final palette = CalcPalette.forBrightness(brightness, accent);
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: brightness,
  ).copyWith(
    primary: accent,
    onPrimary: palette.operatorText,
    surface: brightness == Brightness.dark ? const Color(0xFF121214) : Colors.white,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: palette.background,
    appBarTheme: AppBarTheme(
      backgroundColor: palette.background,
      foregroundColor: palette.displayText,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: brightness == Brightness.dark
          ? const Color(0xFF151517)
          : Colors.white,
    ),
    extensions: [palette],
  );
}
