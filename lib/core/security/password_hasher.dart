import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// PBKDF2-HMAC-SHA256 iterations used when a new password hash is created.
///
/// OWASP recommends 600,000 iterations for PBKDF2-SHA256. This desktop POS uses
/// 310,000 as a measured compromise: a login takes about two seconds on the
/// slowest hardware we measured and the work runs in an isolate, so the UI
/// stays responsive. Hashes stored with the legacy format or a lower iteration
/// count are upgraded automatically on the next successful login.
const passwordHashIterations = 310000;

/// Rejects stored hashes that require more than twice the configured work
/// factor, preventing corrupted or malicious databases from stalling login.
const maximumPasswordHashIterations = passwordHashIterations * 2;

/// Prefix of hashes produced by [hashPassword]. The suffix marks the UTF-8
/// password encoding introduced in the security audit.
const passwordHashPrefix = 'pbkdf2-sha256';

/// Minimum accepted admin password length.
const minimumPasswordLength = 8;

/// Maximum accepted password length. PBKDF2 cost grows with input length, so
/// extremely long inputs are rejected before hashing.
const maximumPasswordLength = 128;

/// Maximum accepted username length.
const maximumUsernameLength = 64;

String _derive({
  required String password,
  required String salt,
  required int iterations,
  required bool utf8Password,
}) {
  final passwordBytes = utf8Password
      ? utf8.encode(password)
      : password.codeUnits;
  final saltBytes = [...utf8.encode(salt), 0, 0, 0, 1];
  final hmac = Hmac(sha256, passwordBytes);
  var u = hmac.convert(saltBytes).bytes;
  final result = List<int>.from(u);
  for (var i = 1; i < iterations; i++) {
    u = hmac.convert(u).bytes;
    for (var j = 0; j < result.length; j++) {
      result[j] ^= u[j];
    }
  }
  return result
      .take(32)
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
}

/// Compares two hexadecimal hashes without exiting on the first mismatch.
bool _constantTimeEquals(String a, String b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var i = 0; i < a.length; i++) {
    difference |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return difference == 0;
}

/// Returns a random 16-byte hex salt.
String generatePasswordSalt([Random? random]) {
  final source = random ?? Random.secure();
  return List.generate(
    16,
    (_) => source.nextInt(256),
  ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
}

/// Returns the accepted PBKDF2 work factor in [stored], or 0 for legacy,
/// malformed, or unreasonably expensive hashes.
int passwordHashWorkFactor(String stored) {
  if (!stored.startsWith('$passwordHashPrefix:') &&
      !stored.startsWith('pbkdf2:')) {
    return 0;
  }
  final parts = stored.split(':');
  if (parts.length != 4) return 0;
  final iterations = int.tryParse(parts[1]);
  if (iterations == null ||
      iterations <= 0 ||
      iterations > maximumPasswordHashIterations) {
    return 0;
  }
  return iterations;
}

/// Hashes [password] as `pbkdf2-sha256:<iterations>:<salt>:<hash>`.
Future<String> hashPassword(
  String password,
  String salt, {
  int iterations = passwordHashIterations,
}) async {
  if (iterations <= 0 || iterations > maximumPasswordHashIterations) {
    throw RangeError.range(
      iterations,
      1,
      maximumPasswordHashIterations,
      'iterations',
    );
  }
  final derived = await Isolate.run(
    () => _derive(
      password: password,
      salt: salt,
      iterations: iterations,
      utf8Password: true,
    ),
  );
  return '$passwordHashPrefix:$iterations:$salt:$derived';
}

/// Verifies [password] against [stored].
///
/// Supports the current `pbkdf2-sha256:` format, the legacy `pbkdf2:` format
/// (UTF-16 code units) and the original unsalted-prefix `<sha256>` format so
/// existing installations keep working after an upgrade.
Future<bool> verifyPassword(String password, String salt, String stored) async {
  if (stored.startsWith('$passwordHashPrefix:')) {
    final parts = stored.split(':');
    if (parts.length != 4) return false;
    final iterations = passwordHashWorkFactor(stored);
    if (iterations == 0) return false;
    final derived = await Isolate.run(
      () => _derive(
        password: password,
        salt: salt,
        iterations: iterations,
        utf8Password: true,
      ),
    );
    return _constantTimeEquals(parts[3], derived);
  }
  if (stored.startsWith('pbkdf2:')) {
    final parts = stored.split(':');
    if (parts.length != 4) return false;
    final iterations = passwordHashWorkFactor(stored);
    if (iterations == 0) return false;
    final derived = await Isolate.run(
      () => _derive(
        password: password,
        salt: salt,
        iterations: iterations,
        utf8Password: false,
      ),
    );
    return _constantTimeEquals(parts[3], derived);
  }
  final legacy = sha256.convert('$salt$password'.codeUnits).toString();
  return _constantTimeEquals(stored, legacy);
}

/// Whether [stored] should be replaced by a hash with the current parameters
/// after a successful login (legacy format or too few iterations).
bool passwordHashNeedsRehash(String stored) {
  if (!stored.startsWith('$passwordHashPrefix:')) return true;
  final iterations = passwordHashWorkFactor(stored);
  return iterations < passwordHashIterations;
}
