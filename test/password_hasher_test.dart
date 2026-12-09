import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_pos/core/security/password_hasher.dart';

void main() {
  const salt = '0123456789abcdef0123456789abcdef';

  test('generates random 16-byte hex salts', () {
    final first = generatePasswordSalt();
    final second = generatePasswordSalt();
    expect(first, hasLength(32));
    expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(first), isTrue);
    expect(first, isNot(second));
  });

  test('hashes with the current format and verifies the password', () async {
    final stored = await hashPassword('password123', salt, iterations: 1000);
    expect(stored, startsWith('pbkdf2-sha256:1000:$salt:'));
    expect(stored.split(':').last, hasLength(64));
    expect(await verifyPassword('password123', salt, stored), isTrue);
    expect(await verifyPassword('password124', salt, stored), isFalse);
  });

  test('supports non-ASCII passwords with UTF-8 encoding', () async {
    final stored = await hashPassword('pässwörd☕', salt, iterations: 1000);
    expect(await verifyPassword('pässwörd☕', salt, stored), isTrue);
    expect(await verifyPassword('passwörd☕', salt, stored), isFalse);
  });

  test('verifies legacy pbkdf2 hashes and requests a rehash', () async {
    // ASCII passwords produce the same derivation with UTF-16 code units and
    // UTF-8, so this is a valid legacy hash.
    final legacy = (await hashPassword(
      'password123',
      salt,
      iterations: 1000,
    )).replaceFirst('pbkdf2-sha256:', 'pbkdf2:');
    expect(await verifyPassword('password123', salt, legacy), isTrue);
    expect(passwordHashNeedsRehash(legacy), isTrue);
  });

  test('verifies original sha256 hashes and requests a rehash', () async {
    final legacy = sha256.convert('${salt}password123'.codeUnits).toString();
    expect(await verifyPassword('password123', salt, legacy), isTrue);
    expect(await verifyPassword('wrong', salt, legacy), isFalse);
    expect(passwordHashNeedsRehash(legacy), isTrue);
  });

  test('rehashes only when the iteration count is below the target', () async {
    final weak = await hashPassword('password123', salt, iterations: 1000);
    expect(passwordHashNeedsRehash(weak), isTrue);
    final current = await hashPassword(
      'password123',
      salt,
      iterations: passwordHashIterations,
    );
    expect(passwordHashNeedsRehash(current), isFalse);
  });

  test('rejects malformed stored hashes', () async {
    expect(
      await verifyPassword('password123', salt, 'pbkdf2-sha256:x:y'),
      isFalse,
    );
    expect(
      await verifyPassword('password123', salt, 'pbkdf2:0:$salt:abc'),
      isFalse,
    );
  });

  test('rejects stored hashes with an unreasonable work factor', () async {
    final iterations = passwordHashIterations * 2 + 1;
    final stored =
        '$passwordHashPrefix:$iterations:$salt:'
        '0000000000000000000000000000000000000000000000000000000000000000';

    expect(passwordHashNeedsRehash(stored), isTrue);
    expect(await verifyPassword('password123', salt, stored), isFalse);
  });
}
