import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'secure_screen.dart';
import 'vault_auth.dart';

/// Turns on FLAG_SECURE (no screenshots, hidden in recents) while [child]
/// is on screen.
class VaultSecure extends StatefulWidget {
  const VaultSecure({super.key, required this.child});
  final Widget child;

  @override
  State<VaultSecure> createState() => _VaultSecureState();
}

class _VaultSecureState extends State<VaultSecure> {
  @override
  void initState() {
    super.initState();
    SecureScreen.enable();
  }

  @override
  void dispose() {
    SecureScreen.disable();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Numeric PIN entry with dots and an on-screen keypad (the system keyboard
/// is not used, so keyboard apps never see the PIN).
class PinEntryView extends StatefulWidget {
  const PinEntryView({
    super.key,
    required this.title,
    this.subtitle,
    required this.onSubmit,
    this.footer,
  });

  final String title;
  final String? subtitle;

  /// Returns an error message to show, or null on success.
  final Future<String?> Function(String pin) onSubmit;
  final Widget? footer;

  @override
  State<PinEntryView> createState() => _PinEntryViewState();
}

class _PinEntryViewState extends State<PinEntryView> {
  String _pin = '';
  String? _error;
  bool _busy = false;

  @override
  void didUpdateWidget(PinEntryView old) {
    super.didUpdateWidget(old);
    if (old.title != widget.title) {
      _pin = '';
      _error = null;
    }
  }

  void _add(String d) {
    if (_busy || _pin.length >= VaultAuth.maxPinLength) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin += d;
      _error = null;
    });
  }

  void _delete() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _submit() async {
    if (_busy || _pin.length < VaultAuth.minPinLength) return;
    setState(() => _busy = true);
    final error = await widget.onSubmit(_pin);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (error != null) {
        _error = error;
        _pin = '';
        HapticFeedback.heavyImpact();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canSubmit = _pin.length >= VaultAuth.minPinLength && !_busy;

    return SafeArea(
      child: Column(
        children: [
          const Spacer(),
          Icon(Icons.lock_outline, size: 40, color: scheme.primary),
          const SizedBox(height: 16),
          Text(widget.title, style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
          if (widget.subtitle != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 8, 32, 0),
              child: Text(
                widget.subtitle!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: 24),
          SizedBox(
            height: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < (_pin.length < 4 ? 4 : _pin.length); i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _pin.length ? scheme.primary : Colors.transparent,
                      border: Border.all(color: scheme.primary, width: 2),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 48,
            child: Center(
              child: _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_error ?? '', style: TextStyle(color: scheme.error)),
            ),
          ),
          const Spacer(),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                children: [
                  for (final row in const [
                    ['1', '2', '3'],
                    ['4', '5', '6'],
                    ['7', '8', '9'],
                  ])
                    Row(children: [for (final d in row) _key(Text(d), () => _add(d))]),
                  Row(children: [
                    _key(const Icon(Icons.backspace_outlined), _delete, label: 'Delete'),
                    _key(const Text('0'), () => _add('0')),
                    _key(
                      Icon(Icons.check, color: canSubmit ? scheme.onPrimary : null),
                      _submit,
                      label: 'OK',
                      filled: canSubmit,
                    ),
                  ]),
                ],
              ),
            ),
          ),
          if (widget.footer != null) widget.footer!,
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _key(Widget child, VoidCallback onTap, {String? label, bool filled = false}) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: AspectRatio(
          aspectRatio: 1.3,
          child: Semantics(
            label: label,
            button: true,
            child: Material(
              color: filled ? scheme.primary : scheme.surfaceContainerHighest,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onTap,
                child: Center(
                  child: DefaultTextStyle.merge(
                    style: const TextStyle(fontSize: 26),
                    child: child,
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
