import 'package:flutter_test/flutter_test.dart';
import 'package:iphone_calculator/calculator/expression_engine.dart';

void main() {
  final engine = ExpressionEngine();
  String calc(String e) => NumberFormatter.format(engine.evaluate(e));

  setUp(() => engine.angleMode = AngleMode.degrees);

  group('basic arithmetic (bugs from the old calculator)', () {
    test('operator precedence', () {
      expect(calc('2+3×4'), '14');
      expect(calc('10−4÷2'), '8');
      expect(calc('2×3+4×5'), '26');
    });

    test('floating point noise is hidden', () {
      expect(calc('0.1+0.2'), '0.3');
      expect(calc('123456.1+0.2'), '123,456.3');
      expect(calc('1.1×1.1'), '1.21');
      expect(calc('0.3−0.1'), '0.2');
    });

    test('results with thousands separators can be reused', () {
      // Old app: 500 + 500 = "1,000", then × 2 parsed "1,000" as 0.
      final first = engine.evaluate('500+500');
      expect(calc('${NumberFormatter.exact(first)}×2'), '2,000');
      expect(calc('1,000×2'), '2,000');
    });

    test('carried results keep full precision', () {
      final third = engine.evaluate('1÷3');
      expect(calc('${NumberFormatter.exact(third)}×3'), '1');
      final tiny = engine.evaluate('1÷3000000000000');
      expect(NumberFormatter.exact(tiny), contains('E-'));
      expect(calc('${NumberFormatter.exact(tiny)}×3000000000000'), '1');
    });

    test('negative numbers', () {
      expect(calc('−5+3'), '-2');
      expect(calc('5×−3'), '-15');
      expect(calc('5−−3'), '8');
      expect(calc('−2^2'), '-4');
      expect(calc('(−2)^2'), '4');
    });

    test('divide by zero', () {
      expect(() => engine.evaluate('5÷0'), throwsA(isA<CalcException>()));
      expect(() => engine.evaluate('5÷(3−3)'), throwsA(isA<CalcException>()));
    });

    test('overflow is an error, not "Error" parsed as 0', () {
      expect(() => engine.evaluate('10^400'), throwsA(isA<CalcException>()));
    });

    test('percent like phone calculators', () {
      expect(calc('50+10%'), '55');
      expect(calc('200−25%'), '150');
      expect(calc('50×10%'), '5');
      expect(calc('10%'), '0.1');
      expect(calc('80÷50%'), '160');
    });

    test('ASCII operators are accepted', () {
      expect(calc('6*7-2/2'), '41');
    });
  });

  group('scientific', () {
    test('parentheses and auto-closing', () {
      expect(calc('(2+3)×4'), '20');
      expect(calc('2×(3+(4−1))'), '12');
      expect(calc('2×(3+4'), '14');
    });

    test('implicit multiplication', () {
      expect(calc('2(3+4)'), '14');
      expect(calc('(1+1)(2+2)'), '8');
      expect(calc('2π'), NumberFormatter.format(2 * 3.141592653589793));
    });

    test('powers and roots', () {
      expect(calc('2^10'), '1,024');
      expect(calc('2^3^2'), '512');
      expect(calc('√(16)'), '4');
      expect(calc('√(2)'), '1.41421356237');
      expect(calc('3²'), '9');
      expect(calc('4⁻¹'), '0.25');
      expect(() => engine.evaluate('√(−4)'), throwsA(isA<CalcException>()));
    });

    test('logarithms', () {
      expect(calc('log(1000)'), '3');
      expect(calc('ln(e)'), '1');
      expect(calc('log(100)+ln(1)'), '2');
      expect(() => engine.evaluate('log(0)'), throwsA(isA<CalcException>()));
      expect(() => engine.evaluate('ln(−1)'), throwsA(isA<CalcException>()));
    });

    test('trigonometry in degrees', () {
      expect(calc('sin(30)'), '0.5');
      expect(calc('cos(60)'), '0.5');
      expect(calc('cos(90)'), '0');
      expect(calc('sin(180)'), '0');
      expect(calc('tan(45)'), '1');
      expect(() => engine.evaluate('tan(90)'), throwsA(isA<CalcException>()));
      expect(calc('sin⁻¹(0.5)'), '30');
      expect(calc('tan⁻¹(1)'), '45');
    });

    test('trigonometry in radians', () {
      engine.angleMode = AngleMode.radians;
      expect(calc('sin(π)'), '0');
      expect(calc('cos(π)'), '-1');
      expect(calc('sin(π÷2)'), '1');
    });

    test('factorial', () {
      expect(calc('5!'), '120');
      expect(calc('0!'), '1');
      expect(calc('3!+1'), '7');
      expect(() => engine.evaluate('2.5!'), throwsA(isA<CalcException>()));
    });

    test('syntax errors', () {
      for (final bad in ['', '5+', '×5', '()', '5)', 'sin']) {
        expect(engine.tryEvaluate(bad), isNull, reason: bad);
      }
    });
  });

  group('formatting', () {
    test('grouping and trimming', () {
      expect(NumberFormatter.format(1234567), '1,234,567');
      expect(NumberFormatter.format(-1234.5), '-1,234.5');
      expect(NumberFormatter.format(2.50), '2.5');
      expect(NumberFormatter.format(-0.0), '0');
    });

    test('scientific notation for huge and tiny values', () {
      expect(NumberFormatter.format(1e20), '1E20');
      expect(NumberFormatter.format(1.5e-12), '1.5E-12');
      expect(calc('1E20×2'), '2E20');
    });

    test('groupDigits only touches integer parts', () {
      expect(NumberFormatter.groupDigits('1234567.1234+5000'), '1,234,567.1234+5,000');
    });
  });
}
