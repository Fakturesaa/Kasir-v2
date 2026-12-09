import 'dart:math';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../shared/providers.dart';

String _pbkdf2WithIterations((String, String, int) input) {
  final (password, salt, iterations) = input;
  final passwordBytes = password.codeUnits;
  final saltBytes = [...salt.codeUnits, 0, 0, 0, 1];
  final hmac = Hmac(sha256, passwordBytes);
  var u = hmac.convert(saltBytes).bytes;
  var result = List<int>.from(u);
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

class AdminLoginDialog extends ConsumerStatefulWidget {
  const AdminLoginDialog({super.key});

  @override
  ConsumerState<AdminLoginDialog> createState() => _AdminLoginDialogState();
}

class _AdminLoginDialogState extends ConsumerState<AdminLoginDialog> {
  final formKey = GlobalKey<FormState>();
  final usernameController = TextEditingController();
  final passwordController = TextEditingController();
  bool setupMode = false;
  bool obscure = true;
  bool loading = true;
  bool accountCheckFailed = false;
  String? error;

  @override
  void initState() {
    super.initState();
    Future.microtask(checkAccounts);
  }

  Future<void> checkAccounts() async {
    setState(() {
      loading = true;
      accountCheckFailed = false;
      error = null;
    });
    try {
      final database = ref.read(databaseProvider);
      final count = await database.adminAccounts.count().getSingle().timeout(
        const Duration(seconds: 15),
      );
      if (!mounted) return;
      setState(() {
        setupMode = count == 0;
        loading = false;
      });
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        accountCheckFailed = true;
        loading = false;
        error = 'Database gagal dibuka: $exception';
      });
    }
  }

  static const _pbkdf2Iterations = 120000;

  Future<String> hashPassword(String password, String salt) async =>
      'pbkdf2:$_pbkdf2Iterations:$salt:${await Isolate.run(() => _pbkdf2WithIterations((password, salt, _pbkdf2Iterations)))}';

  Future<bool> verifyPassword(
    String password,
    String salt,
    String stored,
  ) async {
    if (stored.startsWith('pbkdf2:')) {
      final parts = stored.split(':');
      if (parts.length != 4) return false;
      final iterations = int.tryParse(parts[1]);
      if (iterations == null) return false;
      final derived = await Isolate.run(
        () => _pbkdf2WithIterations((password, salt, iterations)),
      );
      return parts[3] == derived;
    }
    return stored == sha256.convert('$salt$password'.codeUnits).toString();
  }

  String _lockMessage(DateTime lockedUntil) =>
      'Terlalu banyak percobaan. Coba lagi pada '
      '${lockedUntil.hour.toString().padLeft(2, '0')}:'
      '${lockedUntil.minute.toString().padLeft(2, '0')}';

  Future<void> submit() async {
    if (!(formKey.currentState?.validate() ?? false)) return;
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final database = ref.read(databaseProvider);
      if (setupMode) {
        final random = Random.secure();
        final salt = List.generate(
          16,
          (_) => random.nextInt(256),
        ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
        await database
            .into(database.adminAccounts)
            .insert(
              AdminAccountsCompanion.insert(
                username: usernameController.text.trim(),
                passwordHash: await hashPassword(passwordController.text, salt),
                passwordSalt: salt,
              ),
            );
        if (!mounted) return;
        Navigator.pop(context, true);
        return;
      }

      final username = usernameController.text.trim();
      final lockedUntil = await database
          .adminLockedUntil(username)
          .timeout(const Duration(seconds: 15));
      if (lockedUntil != null) {
        if (!mounted) return;
        setState(() {
          loading = false;
          error = _lockMessage(lockedUntil);
        });
        return;
      }
      final account =
          await (database.select(database.adminAccounts)
                ..where((tbl) => tbl.username.equals(username)))
              .getSingleOrNull()
              .timeout(const Duration(seconds: 15));
      final valid =
          account != null &&
          await verifyPassword(
            passwordController.text,
            account.passwordSalt,
            account.passwordHash,
          );
      if (!valid) {
        final state = await database
            .registerFailedAdminLogin(username)
            .timeout(const Duration(seconds: 15));
        if (!mounted) return;
        setState(() {
          loading = false;
          final lock = state.lockedUntil;
          if (lock != null) {
            error = _lockMessage(lock);
          } else {
            error = state.failedAttempts > 0
                ? 'Username atau password tidak sesuai (${state.failedAttempts}/5)'
                : 'Username atau password tidak sesuai';
          }
        });
        return;
      }
      await database
          .clearAdminLoginFailures(username)
          .timeout(const Duration(seconds: 15));
      final adminAccount = account;
      if (!adminAccount.passwordHash.startsWith('pbkdf2:')) {
        await (database.update(
          database.adminAccounts,
        )..where((tbl) => tbl.id.equals(adminAccount.id))).write(
          AdminAccountsCompanion(
            passwordHash: Value(
              await hashPassword(
                passwordController.text,
                adminAccount.passwordSalt,
              ),
            ),
          ),
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (exception) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = 'Login gagal diproses: $exception';
      });
    }
  }

  @override
  void dispose() {
    usernameController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const AlertDialog(
        content: SizedBox(
          height: 80,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (accountCheckFailed) {
      return AlertDialog(
        title: const Text('Tidak dapat membuka database'),
        content: Text(error ?? 'Periksa database lalu coba lagi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Tutup'),
          ),
          FilledButton.icon(
            onPressed: checkAccounts,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      );
    }
    return AlertDialog(
      title: Text(setupMode ? 'Setup Admin Pertama' : 'Login Admin'),
      content: SizedBox(
        width: 380,
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (setupMode)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Belum ada akun admin. Buat kredensial untuk mengamankan dashboard.',
                  ),
                ),
              TextFormField(
                controller: usernameController,
                decoration: const InputDecoration(
                  labelText: 'Username',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? 'Username wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: passwordController,
                obscureText: obscure,
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => obscure = !obscure),
                    icon: Icon(
                      obscure ? Icons.visibility_off : Icons.visibility,
                    ),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Password wajib diisi';
                  }
                  if (setupMode && value.length < 8) {
                    return 'Password minimal 8 karakter';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => submit(),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: TextStyle(color: Colors.red.shade700)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: submit,
          child: Text(setupMode ? 'Buat Admin' : 'Masuk'),
        ),
      ],
    );
  }
}
