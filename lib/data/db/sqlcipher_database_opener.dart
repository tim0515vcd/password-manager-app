import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_sqlcipher/sqflite.dart' as cipher;

import 'vault_database.dart';

/// 正式環境使用的 opener：用 SQLCipher 開啟真的會加密的資料庫檔案。
///
/// [password] 是 SQLCipher 的開檔金鑰，不是使用者的 master password ——
/// 這把金鑰隨機產生一次後存在 flutter_secure_storage
/// （見 [SecureStorageService.getOrCreateDatabaseKey]），
/// 負責保護整個資料庫檔案本身；master password 走另一條 Argon2id 路徑，
/// 只用來做登入驗證與 AES-256-GCM 欄位加密。兩者職責分開。
class SqlCipherDatabaseOpener implements VaultDatabaseOpener {
  const SqlCipherDatabaseOpener({required this.password});

  final String password;

  @override
  Future<Database> open(String path) {
    return cipher.openDatabase(
      path,
      password: password,
      version: kVaultSchemaVersion,
      onCreate: createVaultSchema,
      onUpgrade: upgradeVaultSchema,
    );
  }
}
