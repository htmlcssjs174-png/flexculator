import 'package:flutter_test/flutter_test.dart';
import 'package:iphone_calculator/vault/vault_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('PBKDF2-HMAC-SHA256 matches RFC 7914 test vector', () {
    // RFC 7914 section 11: P="passwd", S="salt", c=1, dkLen=64 (first 32 bytes).
    final out = VaultAuth.pbkdf2('passwd'.codeUnits, 'salt'.codeUnits, 1);
    final hex = out.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    expect(hex, '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc');
  });

  test('set and verify PIN; PIN is not stored in plain text', () async {
    final auth = await VaultAuth.instance();
    await auth.clear();
    expect(auth.isSetUp, isFalse);
    await auth.setPin('2580');
    expect(auth.isSetUp, isTrue);

    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys()) {
      expect(prefs.get(key).toString(), isNot(contains('2580')));
    }

    expect(await auth.verifyPin('2580'), isA<PinOk>());
    expect(await auth.checkSecretCode('2580'), isTrue);
    expect(await auth.checkSecretCode('2581'), isFalse);
  });

  test('wrong attempts lead to lockout; secret code does not count', () async {
    final auth = await VaultAuth.instance();
    await auth.clear();
    await auth.setPin('1111');

    // Normal calculator use must never lock the vault.
    for (var i = 0; i < 10; i++) {
      await auth.checkSecretCode('9999');
    }
    expect(auth.lockoutRemaining, isNull);

    for (var i = 1; i < VaultAuth.maxAttempts; i++) {
      final r = await auth.verifyPin('0000');
      expect(r, isA<PinWrong>());
      expect((r as PinWrong).attemptsLeft, VaultAuth.maxAttempts - i);
    }
    expect(await auth.verifyPin('0000'), isA<PinLockedOut>());
    // Even the right PIN is refused during lockout.
    expect(await auth.verifyPin('1111'), isA<PinLockedOut>());
    expect(await auth.checkSecretCode('1111'), isFalse);
  });

  test('recovery answer is normalised', () async {
    final auth = await VaultAuth.instance();
    await auth.clear();
    await auth.setRecovery('Pet?', '  Mr   Whiskers ');
    expect(auth.recoveryQuestion, 'Pet?');
    expect(await auth.verifyRecoveryAnswer('mr whiskers'), isTrue);
    expect(await auth.verifyRecoveryAnswer('whiskers'), isFalse);
  });

  test('PIN validation', () {
    expect(VaultAuth.isValidPin('123'), isFalse);
    expect(VaultAuth.isValidPin('1234'), isTrue);
    expect(VaultAuth.isValidPin('12345678'), isTrue);
    expect(VaultAuth.isValidPin('123456789'), isFalse);
    expect(VaultAuth.isValidPin('12a4'), isFalse);
  });
}
