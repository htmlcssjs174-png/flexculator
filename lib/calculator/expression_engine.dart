import 'dart:math' as math;

/// Thrown when an expression cannot be evaluated.
class CalcException implements Exception {
  CalcException(this.message);
  final String message;

  @override
  String toString() => message;
}

enum AngleMode { degrees, radians }

/// Display symbols used by the keypad. The engine also accepts their ASCII
/// equivalents (`-`, `*`, `/`) so expressions are easy to write in tests.
class Sym {
  static const plus = '+';
  static const minus = '−';
  static const times = '×';
  static const divide = '÷';
  static const power = '^';
  static const percent = '%';
  static const factorial = '!';
  static const squared = '²';
  static const reciprocal = '⁻¹';
  static const pi = 'π';
  static const e = 'e';
  static const sqrt = '√';

  static const binaryOperators = {plus, minus, times, divide, power};
}

/// Functions that are written as `name(`.
const _functions = <String>[
  // Longest names first so the tokenizer prefers `sin⁻¹` over `sin`.
  'sin⁻¹', 'cos⁻¹', 'tan⁻¹',
  'sin', 'cos', 'tan', 'ln', 'log', Sym.sqrt,
];

enum _T { number, op, lparen, rparen, func, constant, postfix }

class _Token {
  const _Token(this.type, this.text, [this.value = 0]);
  final _T type;
  final String text;
  final double value;

  @override
  String toString() => text;
}

/// Value produced while parsing. [isPercent] marks a value that came
/// directly from `x%`, which lets `a + b%` mean "a plus b percent of a"
/// (the behaviour of phone calculators) while `a × b%` means `a × b/100`.
class _Val {
  const _Val(this.v, {this.isPercent = false});
  final double v;
  final bool isPercent;
}

/// Parses and evaluates calculator expressions with correct precedence:
///
///   ( )  >  postfix (! % ² ⁻¹)  >  ^ (right associative)  >  unary −
///        >  × ÷ (and implicit multiplication like `2π`)  >  + −
///
/// Missing closing brackets at the end are closed automatically.
class ExpressionEngine {
  ExpressionEngine({this.angleMode = AngleMode.degrees});

  AngleMode angleMode;

  late List<_Token> _tokens;
  int _pos = 0;

  double evaluate(String expression) {
    _tokens = _tokenize(expression);
    _pos = 0;
    if (_tokens.isEmpty) throw CalcException('Empty');

    final result = _parseExpression().v;
    if (_pos < _tokens.length) {
      throw CalcException('Syntax error');
    }
    return _check(result);
  }

  /// Returns null instead of throwing; used for the live preview.
  double? tryEvaluate(String expression) {
    try {
      return evaluate(expression);
    } on CalcException {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // Tokenizer
  // ---------------------------------------------------------------------------

  static final _numberPattern = RegExp(r'(\d+\.?\d*|\.\d+)(E[+\-−]?\d+)?');

  List<_Token> _tokenize(String input) {
    final s = input
        .replaceAll(' ', '')
        .replaceAll(',', '')
        .replaceAll('-', Sym.minus)
        .replaceAll('*', Sym.times)
        .replaceAll('/', Sym.divide);
    final tokens = <_Token>[];
    var i = 0;

    while (i < s.length) {
      final ch = s[i];

      final numMatch = _numberPattern.matchAsPrefix(s, i);
      if (numMatch != null) {
        final text = numMatch.group(0)!;
        var literal = text.replaceAll('−', '-');
        if (literal.endsWith('.')) literal = literal.substring(0, literal.length - 1);
        final value = double.tryParse(literal);
        if (value == null) throw CalcException('Syntax error');
        tokens.add(_Token(_T.number, text, value));
        i += text.length;
        continue;
      }

      final func = _functions.firstWhere(
        (f) => s.startsWith(f, i),
        orElse: () => '',
      );
      if (func.isNotEmpty) {
        tokens.add(_Token(_T.func, func));
        i += func.length;
        continue;
      }

      if (s.startsWith(Sym.reciprocal, i)) {
        tokens.add(const _Token(_T.postfix, Sym.reciprocal));
        i += Sym.reciprocal.length;
        continue;
      }

      switch (ch) {
        case Sym.plus:
        case Sym.minus:
        case Sym.times:
        case Sym.divide:
        case Sym.power:
          tokens.add(_Token(_T.op, ch));
        case '(':
          tokens.add(const _Token(_T.lparen, '('));
        case ')':
          tokens.add(const _Token(_T.rparen, ')'));
        case Sym.pi:
          tokens.add(const _Token(_T.constant, Sym.pi, math.pi));
        case Sym.e:
          tokens.add(const _Token(_T.constant, Sym.e, math.e));
        case Sym.percent:
        case Sym.factorial:
        case Sym.squared:
          tokens.add(_Token(_T.postfix, ch));
        default:
          throw CalcException('Syntax error');
      }
      i++;
    }
    return tokens;
  }

  // ---------------------------------------------------------------------------
  // Recursive-descent parser
  // ---------------------------------------------------------------------------

  _Token? get _peek => _pos < _tokens.length ? _tokens[_pos] : null;

  bool _peekOp(String op) {
    final t = _peek;
    return t != null && t.type == _T.op && t.text == op;
  }

  // expression := term (('+' | '−') term)*
  _Val _parseExpression() {
    var left = _parseTerm();
    while (_peekOp(Sym.plus) || _peekOp(Sym.minus)) {
      final op = _tokens[_pos++].text;
      final right = _parseTerm();
      // `200 + 10%` -> 220, `200 − 10%` -> 180.
      final r = right.isPercent ? left.v * right.v : right.v;
      left = _Val(op == Sym.plus ? left.v + r : left.v - r);
    }
    return left;
  }

  // term := unary (('×' | '÷') unary | <implicit ×> unary)*
  _Val _parseTerm() {
    var left = _parseUnary();
    while (true) {
      if (_peekOp(Sym.times) || _peekOp(Sym.divide)) {
        final op = _tokens[_pos++].text;
        final right = _parseUnary();
        if (op == Sym.times) {
          left = _Val(left.v * right.v);
        } else {
          if (right.v == 0) throw CalcException("Can't divide by 0");
          left = _Val(left.v / right.v);
        }
      } else if (_startsImplicitOperand()) {
        // 2π, 3(4+1), 2sin(30), (1+1)(2+2)
        final right = _parseUnary();
        left = _Val(left.v * right.v);
      } else {
        return left;
      }
    }
  }

  bool _startsImplicitOperand() {
    final t = _peek;
    if (t == null) return false;
    return t.type == _T.number ||
        t.type == _T.constant ||
        t.type == _T.func ||
        t.type == _T.lparen;
  }

  // unary := ('−' | '+') unary | power
  // Lower than ^ so that −2^2 = −4, matching standard math notation.
  _Val _parseUnary() {
    if (_peekOp(Sym.minus)) {
      _pos++;
      final v = _parseUnary();
      return _Val(-v.v, isPercent: v.isPercent);
    }
    if (_peekOp(Sym.plus)) {
      _pos++;
      return _parseUnary();
    }
    return _parsePower();
  }

  // power := postfix ('^' unary)?   (right associative: 2^3^2 = 2^9)
  _Val _parsePower() {
    final base = _parsePostfix();
    if (_peekOp(Sym.power)) {
      _pos++;
      final exponent = _parseUnary();
      return _Val(_pow(base.v, exponent.v));
    }
    return base;
  }

  // postfix := primary ('!' | '%' | '²' | '⁻¹')*
  _Val _parsePostfix() {
    var val = _parsePrimary();
    while (_peek?.type == _T.postfix) {
      final op = _tokens[_pos++].text;
      switch (op) {
        case Sym.percent:
          val = _Val(val.v / 100, isPercent: true);
        case Sym.factorial:
          val = _Val(_factorial(val.v));
        case Sym.squared:
          val = _Val(val.v * val.v);
        case Sym.reciprocal:
          if (val.v == 0) throw CalcException("Can't divide by 0");
          val = _Val(1 / val.v);
      }
    }
    return val;
  }

  _Val _parsePrimary() {
    final t = _peek;
    if (t == null) throw CalcException('Incomplete');

    switch (t.type) {
      case _T.number:
      case _T.constant:
        _pos++;
        return _Val(t.value);
      case _T.lparen:
        _pos++;
        final inner = _parseExpression();
        _expectClosingParen();
        return _Val(inner.v);
      case _T.func:
        _pos++;
        if (_peek?.type != _T.lparen) throw CalcException('Syntax error');
        _pos++;
        final arg = _parseExpression();
        _expectClosingParen();
        return _Val(_applyFunction(t.text, arg.v));
      case _T.op:
      case _T.rparen:
      case _T.postfix:
        throw CalcException('Syntax error');
    }
  }

  void _expectClosingParen() {
    if (_peek == null) return; // auto-close at end of input
    if (_peek!.type != _T.rparen) throw CalcException('Syntax error');
    _pos++;
  }

  // ---------------------------------------------------------------------------
  // Math helpers
  // ---------------------------------------------------------------------------

  double _toRadians(double x) =>
      angleMode == AngleMode.degrees ? x * math.pi / 180 : x;

  double _fromRadians(double x) =>
      angleMode == AngleMode.degrees ? x * 180 / math.pi : x;

  /// Removes floating point noise like sin(180°) = 1.2e-16.
  static double _snap(double x) => x.abs() < 1e-12 ? 0 : x;

  double _applyFunction(String name, double x) {
    switch (name) {
      case 'sin':
        if (angleMode == AngleMode.degrees && x % 180 == 0) return 0;
        return _snap(math.sin(_toRadians(x)));
      case 'cos':
        if (angleMode == AngleMode.degrees && (x - 90) % 180 == 0) return 0;
        return _snap(math.cos(_toRadians(x)));
      case 'tan':
        if (angleMode == AngleMode.degrees) {
          if ((x - 90) % 180 == 0) throw CalcException('Undefined');
          if (x % 180 == 0) return 0;
        }
        final c = math.cos(_toRadians(x));
        if (c.abs() < 1e-15) throw CalcException('Undefined');
        return _snap(math.tan(_toRadians(x)));
      case 'sin⁻¹':
        if (x < -1 || x > 1) throw CalcException('Invalid input');
        return _snap(_fromRadians(math.asin(x)));
      case 'cos⁻¹':
        if (x < -1 || x > 1) throw CalcException('Invalid input');
        return _snap(_fromRadians(math.acos(x)));
      case 'tan⁻¹':
        return _snap(_fromRadians(math.atan(x)));
      case 'ln':
        if (x <= 0) throw CalcException('Invalid input');
        return math.log(x);
      case 'log':
        if (x <= 0) throw CalcException('Invalid input');
        return math.log(x) / math.ln10;
      case Sym.sqrt:
        if (x < 0) throw CalcException('Invalid input');
        return math.sqrt(x);
    }
    throw CalcException('Syntax error');
  }

  double _pow(double base, double exponent) {
    if (base == 0 && exponent < 0) throw CalcException("Can't divide by 0");
    final r = math.pow(base, exponent).toDouble();
    if (r.isNaN) throw CalcException('Invalid input');
    return r;
  }

  double _factorial(double x) {
    if (x < 0 || x != x.roundToDouble()) {
      throw CalcException('Invalid input');
    }
    if (x > 170) throw CalcException('Overflow');
    var r = 1.0;
    for (var i = 2; i <= x; i++) {
      r *= i;
    }
    return r;
  }

  static double _check(double v) {
    if (v.isNaN) throw CalcException('Invalid input');
    if (v.isInfinite) throw CalcException('Overflow');
    return v;
  }
}

// -----------------------------------------------------------------------------
// Formatting
// -----------------------------------------------------------------------------

class NumberFormatter {
  /// Significant digits shown. Doubles carry ~15-17 digits, so 12 hides
  /// floating point noise such as 0.1 + 0.2 = 0.30000000000000004.
  static const significantDigits = 12;

  /// Formats a result for display, e.g. `1234.5` -> `1,234.5`,
  /// `1e20` -> `1E20`.
  static String format(double value, {bool grouping = true}) {
    if (value.isNaN || value.isInfinite) return 'Error';
    if (value == 0) return '0';

    final abs = value.abs();
    if (abs >= 1e12 || abs < 1e-9) {
      return _scientific(value);
    }

    var text = value.toStringAsPrecision(significantDigits);
    if (text.contains('e')) return _scientific(value);
    if (text.contains('.')) {
      text = text.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    }
    if (text == '-0') return '0';
    return grouping ? groupDigits(text) : text;
  }

  static String _scientific(double value) {
    final text = value.toStringAsExponential(significantDigits - 3);
    final parts = text.split('e');
    var mantissa = parts[0];
    if (mantissa.contains('.')) {
      mantissa = mantissa
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '');
    }
    final exponent = int.parse(parts[1]);
    return '${mantissa}E$exponent';
  }

  /// A full precision, engine-parsable representation of [value].
  /// Used when a previous result is carried into the next calculation so
  /// that 1 ÷ 3 = then × 3 gives exactly 1.
  static String exact(double value) {
    var text = value.toString();
    if (text.contains('e')) {
      text = text.replaceAll('e+', 'E').replaceAll('e', 'E');
    }
    return text;
  }

  /// Adds thousands separators to every number inside [text], leaving
  /// decimals and exponents untouched.
  static String groupDigits(String text) {
    return text.replaceAllMapped(
      RegExp(r'(\d+)(\.\d*)?(E-?\d+)?'),
      (m) {
        final intPart = m.group(1)!;
        return _addCommas(intPart) + (m.group(2) ?? '') + (m.group(3) ?? '');
      },
    );
  }

  static String _addCommas(String digits) {
    if (digits.length <= 3) return digits;
    final buffer = StringBuffer();
    final first = digits.length % 3 == 0 ? 3 : digits.length % 3;
    buffer.write(digits.substring(0, first));
    for (var i = first; i < digits.length; i += 3) {
      buffer
        ..write(',')
        ..write(digits.substring(i, i + 3));
    }
    return buffer.toString();
  }
}
