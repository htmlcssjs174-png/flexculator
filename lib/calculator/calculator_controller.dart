import 'package:flutter/foundation.dart';

import 'expression_engine.dart';

enum ChunkKind { digit, dot, result, op, lparen, rparen, func, constant, postfix }

/// One key press worth of input. Keeping input as chunks (instead of a raw
/// string) lets backspace delete `sin(` in one go and lets a previous result
/// keep its full precision while being displayed rounded.
@immutable
class Chunk {
  const Chunk(this.kind, this.display, [String? eval]) : eval = eval ?? display;

  final ChunkKind kind;
  final String display;
  final String eval;

  /// True if an expression can end right after this chunk.
  bool get endsValue =>
      kind == ChunkKind.digit ||
      kind == ChunkKind.dot ||
      kind == ChunkKind.result ||
      kind == ChunkKind.constant ||
      kind == ChunkKind.rparen ||
      kind == ChunkKind.postfix;

  bool get isNumberPart =>
      kind == ChunkKind.digit ||
      kind == ChunkKind.dot ||
      kind == ChunkKind.result;
}

class CalculatorController extends ChangeNotifier {
  CalculatorController({AngleMode angleMode = AngleMode.degrees})
      : _engine = ExpressionEngine(angleMode: angleMode);

  static const maxDigitsPerNumber = 15;

  final ExpressionEngine _engine;
  final List<Chunk> _chunks = [];

  String _history = '';
  String? _error;
  bool _justEvaluated = false;
  bool _inverse = false;

  // ---------------------------------------------------------------------------
  // State for the UI
  // ---------------------------------------------------------------------------

  /// The expression being typed, with thousands separators.
  String get expression {
    if (_chunks.isEmpty) return '0';
    return NumberFormatter.groupDigits(_chunks.map((c) => c.display).join());
  }

  /// Small line above the expression, e.g. `12 × 3 =` after pressing equals.
  String get history => _history;

  /// Live result shown while typing, or null.
  String? get preview {
    if (_justEvaluated || _error != null) return null;
    final hasOperation = _chunks.any((c) => !c.isNumberPart);
    if (!hasOperation) return null;
    final value = _engine.tryEvaluate(_evalString);
    return value == null ? null : NumberFormatter.format(value);
  }

  String? get error => _error;
  bool get justEvaluated => _justEvaluated;
  bool get isEmpty => _chunks.isEmpty;
  bool get inverse => _inverse;
  AngleMode get angleMode => _engine.angleMode;

  /// If the user typed only digits (4–8 of them), returns them so the page can
  /// check whether they are the vault PIN before evaluating.
  String? get pinCandidate {
    if (_justEvaluated || _chunks.isEmpty) return null;
    if (!_chunks.every((c) => c.kind == ChunkKind.digit)) return null;
    final digits = _chunks.map((c) => c.display).join();
    return digits.length >= 4 && digits.length <= 8 ? digits : null;
  }

  String get _evalString => _chunks.map((c) => c.eval).join();
  Chunk? get _last => _chunks.isEmpty ? null : _chunks.last;

  set angleMode(AngleMode mode) {
    _engine.angleMode = mode;
    notifyListeners();
  }

  void toggleInverse() {
    _inverse = !_inverse;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Input
  // ---------------------------------------------------------------------------

  void _startFreshIfEvaluated() {
    if (_justEvaluated) {
      _chunks.clear();
      _justEvaluated = false;
    }
    _error = null;
  }

  /// Keeps the previous result and continues the calculation with it.
  void _continueFromResult() {
    _justEvaluated = false;
    _error = null;
  }

  /// Chunks of the number currently being typed at the end.
  int _trailingNumberStart() {
    var i = _chunks.length;
    while (i > 0 && _chunks[i - 1].isNumberPart) {
      i--;
    }
    return i;
  }

  void digit(String d) {
    _startFreshIfEvaluated();
    final start = _trailingNumberStart();
    final number = _chunks.sublist(start);
    final digitCount = number.where((c) => c.kind == ChunkKind.digit).length;
    if (digitCount >= maxDigitsPerNumber) return;

    // Replace a lone leading zero: "0" then "5" -> "5".
    if (number.length == 1 && number.first.display == '0') {
      _chunks.removeLast();
    }
    _chunks.add(Chunk(ChunkKind.digit, d));
    notifyListeners();
  }

  void decimal() {
    _startFreshIfEvaluated();
    final start = _trailingNumberStart();
    final number = _chunks.sublist(start);
    if (number.any((c) => c.kind == ChunkKind.dot || c.kind == ChunkKind.result)) {
      return;
    }
    if (number.isEmpty) _chunks.add(const Chunk(ChunkKind.digit, '0'));
    _chunks.add(const Chunk(ChunkKind.dot, '.'));
    notifyListeners();
  }

  /// Binary operators: + − × ÷ ^
  void operator(String op) {
    _continueFromResult();
    final last = _last;

    if (last == null || last.kind == ChunkKind.lparen || last.kind == ChunkKind.func) {
      // Only a leading minus makes sense here: "−5", "(−3", "sin(−30".
      if (op == Sym.minus) _chunks.add(const Chunk(ChunkKind.op, Sym.minus));
      notifyListeners();
      return;
    }

    if (last.kind == ChunkKind.op) {
      // Allow a negative right-hand side: 5 × −3, 2 ^ −1.
      final allowsUnary = last.display == Sym.times ||
          last.display == Sym.divide ||
          last.display == Sym.power;
      if (op == Sym.minus && allowsUnary) {
        _chunks.add(const Chunk(ChunkKind.op, Sym.minus));
        notifyListeners();
        return;
      }
      // Otherwise replace the pending operator(s): "5 × −" then "+" -> "5 +".
      while (_last?.kind == ChunkKind.op) {
        _chunks.removeLast();
      }
      if (_chunks.isEmpty || !_last!.endsValue) {
        if (op == Sym.minus) _chunks.add(const Chunk(ChunkKind.op, Sym.minus));
        notifyListeners();
        return;
      }
    }

    _chunks.add(Chunk(ChunkKind.op, op));
    notifyListeners();
  }

  /// Postfix operators: % ! ² ⁻¹
  void postfix(String symbol) {
    _continueFromResult();
    if (_last == null || !_last!.endsValue) return;
    _chunks.add(Chunk(ChunkKind.postfix, symbol));
    notifyListeners();
  }

  /// Functions such as sin, log, √. Uses the inverse variant when INV is on.
  void function(String name) {
    _startFreshIfEvaluated();
    if (_inverse) {
      switch (name) {
        case 'sin':
        case 'cos':
        case 'tan':
          name = '$name⁻¹';
        case 'ln':
          _addImplicitTimes();
          _chunks
            ..add(const Chunk(ChunkKind.constant, Sym.e))
            ..add(const Chunk(ChunkKind.op, Sym.power))
            ..add(const Chunk(ChunkKind.lparen, '('));
          _inverse = false;
          notifyListeners();
          return;
        case 'log':
          _addImplicitTimes();
          _chunks
            ..add(const Chunk(ChunkKind.result, '10'))
            ..add(const Chunk(ChunkKind.op, Sym.power))
            ..add(const Chunk(ChunkKind.lparen, '('));
          _inverse = false;
          notifyListeners();
          return;
      }
      _inverse = false;
    }
    _chunks.add(Chunk(ChunkKind.func, '$name('));
    notifyListeners();
  }

  void _addImplicitTimes() {
    if (_last != null && _last!.endsValue) {
      _chunks.add(const Chunk(ChunkKind.op, Sym.times));
    }
  }

  void constant(String symbol) {
    _startFreshIfEvaluated();
    _chunks.add(Chunk(ChunkKind.constant, symbol));
    notifyListeners();
  }

  void openParen() {
    _startFreshIfEvaluated();
    _chunks.add(const Chunk(ChunkKind.lparen, '('));
    notifyListeners();
  }

  void closeParen() {
    _continueFromResult();
    final open = _chunks
        .where((c) => c.kind == ChunkKind.lparen || c.kind == ChunkKind.func)
        .length;
    final closed = _chunks.where((c) => c.kind == ChunkKind.rparen).length;
    if (open <= closed || _last == null || !_last!.endsValue) return;
    _chunks.add(const Chunk(ChunkKind.rparen, ')'));
    notifyListeners();
  }

  void toggleSign() {
    _error = null;
    if (_chunks.isEmpty) {
      _chunks.add(const Chunk(ChunkKind.op, Sym.minus));
      notifyListeners();
      return;
    }

    // After "=", negate the result in place.
    if (_justEvaluated && _chunks.length == 1) {
      final value = double.parse(_chunks.first.eval);
      _chunks[0] = _resultChunk(-value);
      notifyListeners();
      return;
    }
    _justEvaluated = false;

    final start = _trailingNumberStart();
    if (start == _chunks.length) {
      // No number at the end: behave like pressing minus.
      operator(Sym.minus);
      return;
    }

    final wrapped = start >= 2 &&
        _chunks[start - 1].display == Sym.minus &&
        _chunks[start - 2].kind == ChunkKind.lparen;
    if (wrapped) {
      _chunks.removeRange(start - 2, start);
    } else if (start == 1 && _chunks.first.display == Sym.minus) {
      _chunks.removeAt(0);
    } else if (start == 0) {
      _chunks.insert(0, const Chunk(ChunkKind.op, Sym.minus));
    } else {
      _chunks.insertAll(start, const [
        Chunk(ChunkKind.lparen, '('),
        Chunk(ChunkKind.op, Sym.minus),
      ]);
    }
    notifyListeners();
  }

  void backspace() {
    if (_justEvaluated) {
      clear();
      return;
    }
    _error = null;
    if (_chunks.isNotEmpty) _chunks.removeLast();
    notifyListeners();
  }

  void clear() {
    _chunks.clear();
    _history = '';
    _error = null;
    _justEvaluated = false;
    notifyListeners();
  }

  void equals() {
    if (_chunks.isEmpty || _justEvaluated) return;
    try {
      final value = _engine.evaluate(_evalString);
      _history = '$expression =';
      _chunks
        ..clear()
        ..add(_resultChunk(value));
      _justEvaluated = true;
      _error = null;
    } on CalcException catch (e) {
      _error = e.message;
    }
    notifyListeners();
  }

  Chunk _resultChunk(double value) => Chunk(
        ChunkKind.result,
        NumberFormatter.format(value, grouping: false),
        NumberFormatter.exact(value),
      );
}
