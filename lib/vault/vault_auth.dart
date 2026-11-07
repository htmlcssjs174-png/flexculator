import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

sealed class PinResult {
  const PinResult();
}

class PinOk extends PinResult {
  const PinOk();
}

class PinWrong extends PinResult {
  const PinWrong(this.attemptsLeft);
  final int attemptsLeft;
}

class PinLockedOut extends PinResult {
  const PinLockedOut(this.remaining);
  final Duration remaining;
}

const recoveryQuestions = <String>[
  'What was the name of your first pet?',
  'What city were you born in?',
  'What is your favourite teacher\'s name?',
  'What was your childhood nickname?',
  'What is the name of your best childhood friend?',
];

/// Stores the vault PIN and recovery answer as salted PBKDF2-SHA256 hashes.
/// The PIN itself is never written to disk.
class VaultAuth {
  VaultAuth._(this._prefs);

  static VaultAuth? _instance;
  static Future<VaultAuth> instance() async =>
      _instance ??= VaultAuth._(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  static const minPinLength = 4;
  static const maxPinLength = 8;
  static const maxAttempts = 5;
  static const lockoutDuration = Duration(seconds: 30);
  static const _iterations = 20000;

  static const _kPinHash = 'vault_pin_hash';
  static const _kPinSalt = 'vault_pin_salt';
  static const _kQuestion = 'vault_recovery_question';
  static const _kAnswerHash = 'vault_recovery_hash';
  static const _kAnswerSalt = 'vault_recovery_salt';
  static const _kFailed = 'vault_failed_attempts';
  static const _kLockedUntil = 'vault_locked_until';

  bool get isSetUp => _prefs.getString(_kPinHash) != null;
  String? get recoveryQuestion => _prefs.getString(_kQuestion);

  static bool isValidPin(String pin) =>
      pin.length >= minPinLength &&
      pin.length <= maxPinLength &&
      RegExp(r'^\d+$').hasMatch(pin);

  Future<void> setPin(String pin) async {
    assert(isValidPin(pin));
    final salt = _randomSalt();
    await _prefs.setString(_kPinSalt, salt);
    await _prefs.setString(_kPinHash, await _hash(pin, salt));
    await _resetAttempts();
  }

  Future<void> setRecovery(String question, String answer) async {
    final salt = _randomSalt();
    await _prefs.setString(_kQuestion, question);
    await _prefs.setString(_kAnswerSalt, salt);
    await _prefs.setString(_kAnswerHash, await _hash(_normalize(answer), salt));
  }

  /// Full check used by the lock screen: counts failures and locks out.
  Future<PinResult> verifyPin(String pin) async {
    final locked = lockoutRemaining;
    if (locked != null) return PinLockedOut(locked);

    if (await _matches(pin)) {
      await _resetAttempts();
      return const PinOk();
    }

    final failed = (_prefs.getInt(_kFailed) ?? 0) + 1;
    if (failed >= maxAttempts) {
      await _prefs.setInt(_kFailed, 0);
      final until = DateTime.now().add(lockoutDuration);
      await _prefs.setInt(_kLockedUntil, until.millisecondsSinceEpoch);
      return const PinLockedOut(lockoutDuration);
    }
    await _prefs.setInt(_kFailed, failed);
    return PinWrong(maxAttempts - failed);
  }

  /// Quiet check used by the calculator "=" key. Normal calculations must not
  /// count as failed attempts, so this never increments the counter, but it
  /// still respects an active lockout.
  Future<bool> checkSecretCode(String digits) async {
    if (!isSetUp || !isValidPin(digits) || lockoutRemaining != null) return false;
    return _matches(digits);
  }

  Future<bool> verifyRecoveryAnswer(String answer) async {
    final hash = _prefs.getString(_kAnswerHash);
    final salt = _prefs.getString(_kAnswerSalt);
    if (hash == null || salt == null) return false;
    return _constantTimeEquals(await _hash(_normalize(answer), salt), hash);
  }

  Duration? get lockoutRemaining {
    final until = _prefs.getInt(_kLockedUntil);
    if (until == null) return null;
    final remaining =
        DateTime.fromMillisecondsSinceEpoch(until).difference(DateTime.now());
    return remaining.isNegative ? null : remaining;
  }

  Future<void> clear() async {
    for (final k in [_kPinHash, _kPinSalt, _kQuestion, _kAnswerHash, _kAnswerSalt, _kFailed, _kLockedUntil]) {
      await _prefs.remove(k);
    }
  }

  // ---------------------------------------------------------------------------

  Future<bool> _matches(String pin) async {
    final hash = _prefs.getString(_kPinHash);
    final salt = _prefs.getString(_kPinSalt);
    if (hash == null || salt == null) return false;
    return _constantTimeEquals(await _hash(pin, salt), hash);
  }

  Future<void> _resetAttempts() async {
    await _prefs.remove(_kFailed);
    await _prefs.remove(_kLockedUntil);
  }

  static String _normalize(String s) =>
      s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static String _randomSalt() {
    final r = Random.secure();
    return base64Encode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  /// PBKDF2-HMAC-SHA256 with one 32-byte block, run off the UI thread.
  static Future<String> _hash(String secret, String salt) => Isolate.run(
        () => base64Encode(pbkdf2(utf8.encode(secret), base64Decode(salt), _iterations)),
      );

  static Uint8List pbkdf2(List<int> password, List<int> salt, int iterations) {
    final hmac = Hmac(sha256, password);
    var u = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
    final result = Uint8List.fromList(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < result.length; j++) {
        result[j] ^= u[j];
      }
    }
    return result;
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
