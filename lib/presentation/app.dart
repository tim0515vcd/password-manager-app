import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/vault_providers.dart';
import 'screens/login_screen.dart';
import 'screens/setup_master_password_screen.dart';
import 'screens/vault_list_screen.dart';

class PasswordManagerApp extends StatelessWidget {
  const PasswordManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '密碼管理',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const _AuthGate(),
    );
  }
}

class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);

    switch (authState.status) {
      case AuthStatus.loading:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case AuthStatus.needsSetup:
        return const SetupMasterPasswordScreen();
      case AuthStatus.locked:
        return const LoginScreen();
      case AuthStatus.unlocked:
        return const VaultListScreen();
    }
  }
}
