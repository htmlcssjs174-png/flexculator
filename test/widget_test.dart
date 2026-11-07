import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iphone_calculator/app_settings.dart';
import 'package:iphone_calculator/converter/units.dart';
import 'package:iphone_calculator/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpApp(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final settings = await AppSettings.load();
  await tester.pumpWidget(FlexculatorApp(settings: settings));
  await tester.pumpAndSettle();
}

Future<void> tapKeys(WidgetTester tester, List<String> keys) async {
  for (final k in keys) {
    await tester.tap(find.bySemanticsLabel(k).last);
    await tester.pump();
  }
}

void main() {
  testWidgets('calculator computes with precedence', (tester) async {
    await pumpApp(tester);
    await tapKeys(tester, ['2', '+', '3', '×', '4']);
    expect(find.text('= 14'), findsOneWidget);
    await tapKeys(tester, ['=']);
    expect(find.text('14'), findsOneWidget);
    expect(find.text('2+3×4 ='), findsOneWidget);
  });

  testWidgets('scientific mode shows extra keys', (tester) async {
    await pumpApp(tester);
    expect(find.bySemanticsLabel('sin'), findsNothing);
    await tester.tap(find.byTooltip('Scientific calculator'));
    await tester.pumpAndSettle();
    await tapKeys(tester, ['log', '1', '0', '0', '0', '=']);
    expect(find.text('3'), findsWidgets);
    expect(find.text('log(1,000 ='), findsOneWidget);
  });

  testWidgets('drawer has all features', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    for (final label in [
      'Calculator',
      'Scientific calculator',
      'Unit converter',
      'Private Vault',
      'Appearance',
      'Privacy Policy',
      'About',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
  });

  testWidgets('switching to light mode from Appearance', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    final ctx = tester.element(find.text('Accent colour'));
    expect(Theme.of(ctx).brightness, Brightness.light);
  });

  testWidgets('unit converter converts temperature', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unit converter'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '100');
    await tester.pumpAndSettle();
    expect(find.text('212'), findsOneWidget); // 100 °C -> °F
    expect(find.text('373.15 K'), findsOneWidget);
  });

  test('unit conversions', () {
    UnitCategory cat(String n) => unitCategories.firstWhere((c) => c.name == n);
    Unit u(UnitCategory c, String n) => c.units.firstWhere((x) => x.name == n);
    final t = cat('Temperature');
    expect(t.convert(-40, u(t, 'Celsius'), u(t, 'Fahrenheit')), closeTo(-40, 1e-9));
    expect(t.convert(32, u(t, 'Fahrenheit'), u(t, 'Kelvin')), closeTo(273.15, 1e-9));
    expect(t.convert(0, u(t, 'Kelvin'), u(t, 'Rankine')), closeTo(0, 1e-9));
    final l = cat('Length');
    expect(l.convert(1, u(l, 'Mile'), u(l, 'Kilometer')), closeTo(1.609344, 1e-12));
    expect(l.convert(12, u(l, 'Inch'), u(l, 'Foot')), closeTo(1, 1e-12));
    final w = cat('Weight');
    expect(w.convert(1, u(w, 'Kilogram'), u(w, 'Pound')), closeTo(2.20462262, 1e-8));
  });
}
