import 'package:flutter_test/flutter_test.dart';
import 'package:iphone_calculator/calculator/calculator_controller.dart';
import 'package:iphone_calculator/calculator/expression_engine.dart';

void main() {
  late CalculatorController c;
  setUp(() => c = CalculatorController());

  void type(String keys) {
    for (final k in keys.split(' ')) {
      switch (k) {
        case '+' || '−' || '×' || '÷' || '^':
          c.operator(k);
        case '.':
          c.decimal();
        case '=':
          c.equals();
        case '%' || '!' || '²':
          c.postfix(k);
        case '(':
          c.openParen();
        case ')':
          c.closeParen();
        case '±':
          c.toggleSign();
        case '⌫':
          c.backspace();
        case 'sin' || 'log' || 'ln' || '√':
          c.function(k);
        case 'π':
          c.constant(Sym.pi);
        default:
          for (final d in k.split('')) {
            c.digit(d);
          }
      }
    }
  }

  test('precedence through the keypad', () {
    type('2 + 3 × 4 =');
    expect(c.expression, '14');
    expect(c.history, '2+3×4 =');
  });

  test('continuing after a result with commas (old bug: became 0)', () {
    type('500 + 500 =');
    expect(c.expression, '1,000');
    type('× 2 =');
    expect(c.expression, '2,000');
  });

  test('result keeps full precision: 1 ÷ 3 × 3 = 1', () {
    type('1 ÷ 3 =');
    type('× 3 =');
    expect(c.expression, '1');
  });

  test('typing a digit after = starts a new calculation', () {
    type('2 + 2 = 7');
    expect(c.expression, '7');
  });

  test('live preview', () {
    type('12 × 3');
    expect(c.preview, '36');
    c.clear();
    type('12');
    expect(c.preview, null);
  });

  test('operator replacement and unary minus', () {
    type('5 + ×');
    expect(c.expression, '5×');
    type('− 3 =');
    expect(c.expression, '-15');
    c.clear();
    type('+');
    expect(c.isEmpty, isTrue, reason: 'cannot start with +');
  });

  test('only one decimal point per number, leading zero added', () {
    type('. 5 . 5');
    expect(c.expression, '0.55');
  });

  test('no leading zeros', () {
    type('0 0 7');
    expect(c.expression, '7');
  });

  test('digit limit per number', () {
    type('1234567890123456789');
    expect(c.expression, '123,456,789,012,345');
  });

  test('percent', () {
    type('50 + 10 % =');
    expect(c.expression, '55');
  });

  test('toggle sign', () {
    type('5 ±');
    expect(c.expression, '−5');
    type('±');
    expect(c.expression, '5');
    c.clear();
    type('3 + 4 ± =');
    expect(c.expression, '-1');
    c.clear();
    type('9 = ±');
    expect(c.expression, '-9');
  });

  test('error message keeps the expression', () {
    type('5 ÷ 0 =');
    expect(c.error, "Can't divide by 0");
    expect(c.expression, '5÷0');
    type('⌫ 5 =');
    expect(c.error, isNull);
    expect(c.expression, '1');
  });

  test('backspace removes a whole function', () {
    type('sin');
    expect(c.expression, 'sin(');
    type('⌫');
    expect(c.isEmpty, isTrue);
  });

  test('scientific through the keypad', () {
    type('sin 30 ) =');
    expect(c.expression, '0.5');
    c.clear();
    type('log 1000 =');
    expect(c.expression, '3');
    c.clear();
    type('2 π');
    expect(c.preview, NumberFormatter.format(2 * 3.141592653589793));
    c.clear();
    type('5 ! =');
    expect(c.expression, '120');
    c.clear();
    type('2 ^ 10 =');
    expect(c.expression, '1,024');
  });

  test('closing paren only when one is open', () {
    type('5 )');
    expect(c.expression, '5');
    type('× ( 2 + 3 ) =');
    expect(c.expression, '25');
  });

  test('inverse functions', () {
    c.toggleInverse();
    type('sin 0.5 =');
    expect(c.expression, '30');
    c.clear();
    c.toggleInverse();
    type('log 2 =');
    expect(c.expression, '100');
  });

  test('PIN candidate only for 4–8 plain digits', () {
    type('1234');
    expect(c.pinCandidate, '1234');
    type('5678');
    expect(c.pinCandidate, '12345678');
    type('9');
    expect(c.pinCandidate, isNull);
    c.clear();
    type('123');
    expect(c.pinCandidate, isNull);
    c.clear();
    type('12 + 34');
    expect(c.pinCandidate, isNull);
  });
}
