import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/security/password_hasher.dart';
import '../../../shared/providers.dart';

const _decoySalt = '00000000000000000000000000000000';

const _invalidLoginMessage =
    'Username atau password tidak sesuai. Jika sudah mencapai batas percobaan, '
    'tunggu 5 menit sebelum mencoba lagi.';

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

  Future<void> _matchPasswordWork(String password, String? storedHash) async {
    final completedWork = storedHash == null
        ? 0
        : passwordHashWorkFactor(storedHash);
    final remainingWork = passwordHashIterations - completedWork;
    if (remainingWork > 0) {
      await hashPassword(password, _decoySalt, iterations: remainingWork);
    }
  }

  Future<void> submit() async {
    if (!(formKey.currentState?.validate() ?? false)) return;
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final database = ref.read(databaseProvider);
      final password = passwordController.text;
      if (setupMode) {
        final salt = generatePasswordSalt();
        await database
            .into(database.adminAccounts)
            .insert(
              AdminAccountsCompanion.insert(
                username: usernameController.text.trim(),
                passwordHash: await hashPassword(password, salt),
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
        await _matchPasswordWork(password, null);
        if (!mounted) return;
        setState(() {
          loading = false;
          error = _invalidLoginMessage;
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
            password,
            account.passwordSalt,
            account.passwordHash,
          );
      await _matchPasswordWork(password, account?.passwordHash);
      if (!valid) {
        await database
            .registerFailedAdminLogin(username)
            .timeout(const Duration(seconds: 15));
        if (!mounted) return;
        setState(() {
          loading = false;
          error = _invalidLoginMessage;
        });
        return;
      }
      await database
          .clearAdminLoginFailures(username)
          .timeout(const Duration(seconds: 15));
      if (passwordHashNeedsRehash(account.passwordHash)) {
        await (database.update(
          database.adminAccounts,
        )..where((tbl) => tbl.id.equals(account.id))).write(
          AdminAccountsCompanion(
            passwordHash: Value(
              await hashPassword(password, account.passwordSalt),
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
                autofocus: true,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(maximumUsernameLength),
                ],
                decoration: const InputDecoration(
                  labelText: 'Username',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Username wajib diisi';
                  }
                  if (value.trim().length > maximumUsernameLength) {
                    return 'Username maksimal $maximumUsernameLength karakter';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: passwordController,
                obscureText: obscure,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(maximumPasswordLength),
                ],
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: obscure
                        ? 'Tampilkan password'
                        : 'Sembunyikan password',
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
                  if (value.length > maximumPasswordLength) {
                    return 'Password maksimal $maximumPasswordLength karakter';
                  }
                  if (setupMode && value.length < minimumPasswordLength) {
                    return 'Password minimal $minimumPasswordLength karakter';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => submit(),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 18,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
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
