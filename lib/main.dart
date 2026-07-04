import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'core/security/secure_storage_service.dart';
import 'data/db/sqlcipher_database_opener.dart';
import 'data/repositories/local_vault_repository.dart';
import 'data/repositories/vault_repository.dart';
import 'presentation/app.dart';
import 'presentation/providers/vault_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final repository = await _buildVaultRepository();

  runApp(
    ProviderScope(
      overrides: [vaultRepositoryProvider.overrideWithValue(repository)],
      child: const PasswordManagerApp(),
    ),
  );
}

/// 開資料庫前要先準備好 SQLCipher 金鑰（存在 Keychain / Keystore）與檔案路徑，
/// 這些都是非同步操作，所以在 runApp 之前先完成。
Future<VaultRepository> _buildVaultRepository() async {
  final secureStorage = SecureStorageService();
  final databaseKey = await secureStorage.getOrCreateDatabaseKey();

  final documentsDir = await getApplicationDocumentsDirectory();
  final databasePath = p.join(documentsDir.path, 'vault.db');

  final repository = LocalVaultRepository(
    databaseOpener: SqlCipherDatabaseOpener(password: databaseKey),
    databasePath: databasePath,
  );
  await repository.initialize();
  return repository;
}
