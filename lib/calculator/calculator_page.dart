import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_settings.dart';
import '../theme/app_theme.dart';
import 'calculator_controller.dart';
import 'expression_engine.dart';

/// The calculator body (the surrounding Scaffold/AppBar/Drawer is provided by
/// the home shell).
class CalculatorView extends StatefulWidget {
  const CalculatorView({super.key, required this.onSecretCode});

  /// Called when the user presses "=" after typing only digits. Returns true
  /// if the digits were the vault PIN (the vault is then opened and the
  /// calculator is cleared so the PIN does not stay on screen).
  final Future<bool> Function(String digits) onSecretCode;

  @override
  State<CalculatorView> createState() => _CalculatorViewState();
}

class _CalculatorViewState extends State<CalculatorView> {
  late final CalculatorController _calc;
  bool _checkingSecret = false;

  @override
  void initState() {
    super.initState();
    _calc = CalculatorController(angleMode: SettingsScope.read(context).angleMode);
  }

  @override
  void dispose() {
    _calc.dispose();
    super.dispose();
  }

  Future<void> _onEquals() async {
    final pin = _calc.pinCandidate;
    if (pin != null && !_checkingSecret) {
      _checkingSecret = true;
      try {
        if (await widget.onSecretCode(pin)) {
          _calc.clear();
          return;
        }
      } finally {
        _checkingSecret = false;
      }
    }
    _calc.equals();
  }

  void _toggleAngle() {
    final next =
        _calc.angleMode == AngleMode.degrees ? AngleMode.radians : AngleMode.degrees;
    _calc.angleMode = next;
    SettingsScope.read(context).angleMode = next;
  }

  @override
  Widget build(BuildContext context) {
    final scientific = SettingsScope.of(context).scientific;
    return ListenableBuilder(
      listenable: _calc,
      builder: (context, _) => Column(
        children: [
          Expanded(flex: scientific ? 3 : 5, child: _Display(calc: _calc, scientific: scientific)),
          Expanded(
            flex: scientific ? 9 : 6,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
              child: Column(
                children: [
                  if (scientific) ..._scientificRows(),
                  ..._basicRows(compact: scientific),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _scientificRows() {
    final inv = _calc.inverse;
    return [
      _row([
        _Key.sci(inv ? 'INV ✓' : 'INV', _calc.toggleInverse, highlighted: inv),
        _Key.sci(_calc.angleMode == AngleMode.degrees ? 'DEG' : 'RAD', _toggleAngle),
        _Key.sci('(', _calc.openParen),
        _Key.sci(')', _calc.closeParen),
      ], compact: true),
      _row([
        _Key.sci(inv ? 'sin⁻¹' : 'sin', () => _calc.function('sin')),
        _Key.sci(inv ? 'cos⁻¹' : 'cos', () => _calc.function('cos')),
        _Key.sci(inv ? 'tan⁻¹' : 'tan', () => _calc.function('tan')),
        _Key.sci('xʸ', () => _calc.operator(Sym.power)),
      ], compact: true),
      _row([
        _Key.sci(inv ? 'eˣ' : 'ln', () => _calc.function('ln')),
        _Key.sci(inv ? '10ˣ' : 'log', () => _calc.function('log')),
        _Key.sci('√', () => _calc.function(Sym.sqrt)),
        _Key.sci('x!', () => _calc.postfix(Sym.factorial)),
      ], compact: true),
      _row([
        _Key.sci('π', () => _calc.constant(Sym.pi)),
        _Key.sci('e', () => _calc.constant(Sym.e)),
        _Key.sci('x²', () => _calc.postfix(Sym.squared)),
        _Key.sci('¹/x', () => _calc.postfix(Sym.reciprocal)),
      ], compact: true),
    ];
  }

  List<Widget> _basicRows({required bool compact}) {
    _Key n(String d) => _Key.number(d, () => _calc.digit(d));
    return [
      _row([
        _Key.function('AC', _calc.clear),
        _Key.function('⌫', _calc.backspace, onLongPress: _calc.clear, semantic: 'Backspace'),
        _Key.function('%', () => _calc.postfix(Sym.percent)),
        _Key.operator(Sym.divide, () => _calc.operator(Sym.divide)),
      ], compact: compact),
      _row([n('7'), n('8'), n('9'), _Key.operator(Sym.times, () => _calc.operator(Sym.times))],
          compact: compact),
      _row([n('4'), n('5'), n('6'), _Key.operator(Sym.minus, () => _calc.operator(Sym.minus))],
          compact: compact),
      _row([n('1'), n('2'), n('3'), _Key.operator(Sym.plus, () => _calc.operator(Sym.plus))],
          compact: compact),
      _row([
        _Key.number('+/−', _calc.toggleSign),
        n('0'),
        _Key.number('.', _calc.decimal),
        _Key.operator('=', _onEquals),
      ], compact: compact),
    ];
  }

  Widget _row(List<_Key> keys, {required bool compact}) => Expanded(
        child: Row(
          children: [
            for (final k in keys) Expanded(child: _KeyButton(spec: k, compact: compact)),
          ],
        ),
      );
}

// -----------------------------------------------------------------------------
// Display
// -----------------------------------------------------------------------------

class _Display extends StatelessWidget {
  const _Display({required this.calc, required this.scientific});

  final CalculatorController calc;
  final bool scientific;

  double _fontSize(String text, double maxSize) {
    final len = text.length;
    if (len <= 8) return maxSize;
    if (len <= 11) return maxSize * 0.78;
    if (len <= 15) return maxSize * 0.6;
    return maxSize * 0.48;
  }

  @override
  Widget build(BuildContext context) {
    final p = CalcPalette.of(context);
    final main = calc.expression;
    final maxSize = scientific ? 52.0 : 72.0;
    final preview = calc.preview;
    final error = calc.error;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      // Full width so the right-aligned text hugs the right edge instead of the
      // whole display shrinking to its content and being centred.
      child: SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (scientific)
              Align(
                alignment: Alignment.topLeft,
                child: Text(
                  calc.angleMode == AngleMode.degrees ? 'DEG' : 'RAD',
                  style: TextStyle(color: p.secondaryText, fontSize: 13, letterSpacing: 1),
                ),
              ),
            const Spacer(),
            Text(
              calc.history,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.secondaryText, fontSize: 22),
            ),
            const SizedBox(height: 4),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: Semantics(
                liveRegion: true,
                child: Text(
                  main,
                  maxLines: 1,
                  style: TextStyle(
                    color: p.displayText,
                    fontSize: _fontSize(main, maxSize),
                    fontWeight: FontWeight.w300,
                    height: 1.1,
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 32,
              child: error != null
                  ? Text(error, style: TextStyle(color: p.errorText, fontSize: 22))
                  : Text(
                      preview == null ? '' : '= $preview',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.secondaryText, fontSize: 24),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Keys
// -----------------------------------------------------------------------------

enum _KeyType { number, function, operator, scientific }

class _Key {
  const _Key._(this.label, this.type, this.onTap,
      {this.onLongPress, this.semantic, this.highlighted = false});

  factory _Key.number(String l, VoidCallback t) => _Key._(l, _KeyType.number, t);
  factory _Key.function(String l, VoidCallback t,
          {VoidCallback? onLongPress, String? semantic}) =>
      _Key._(l, _KeyType.function, t, onLongPress: onLongPress, semantic: semantic);
  factory _Key.operator(String l, VoidCallback t) => _Key._(l, _KeyType.operator, t);
  factory _Key.sci(String l, VoidCallback t, {bool highlighted = false}) =>
      _Key._(l, _KeyType.scientific, t, highlighted: highlighted);

  final String label;
  final _KeyType type;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String? semantic;
  final bool highlighted;
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({required this.spec, required this.compact});

  final _Key spec;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = CalcPalette.of(context);
    final (bg, fg) = switch (spec.type) {
      _KeyType.number => (p.numberKey, p.numberText),
      _KeyType.function => (p.functionKey, p.functionText),
      _KeyType.operator => (p.operatorKey, p.operatorText),
      _KeyType.scientific => spec.highlighted
          ? (p.operatorKey, p.operatorText)
          : (p.scientificKey, p.scientificText),
    };
    final double fontSize = switch (spec.type) {
      _KeyType.scientific => 17,
      _ => compact ? 24 : 30,
    };

    return Padding(
      padding: EdgeInsets.all(compact ? 4 : 6),
      child: Semantics(
        button: true,
        label: spec.semantic ?? spec.label,
        excludeSemantics: true,
        child: Material(
          color: bg,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              spec.onTap();
            },
            onLongPress: spec.onLongPress,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    spec.label,
                    style: TextStyle(color: fg, fontSize: fontSize, fontWeight: FontWeight.w400),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
