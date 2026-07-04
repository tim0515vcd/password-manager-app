import 'package:sqflite_common/sqlite_api.dart';

/// 目前唯一的 schema 版本，對應規畫書 4 節的資料模型。
const int kVaultSchemaVersion = 1;

/// 打開一個實作了 vault schema 的 SQLite 資料庫。
///
/// 正式環境用 [SqlCipherDatabaseOpener]（真的會加密），
/// 測試環境用 [PlainFfiDatabaseOpener]（純 SQLite，不加密，
/// 只用來驗證 CRUD/migration 邏輯本身正不正確 —— sqflite_sqlcipher
/// 底層是原生外掛，沒有裝置/模擬器無法在純 Dart 測試中執行）。
///
/// 兩者開出來的 [Database] 型別都來自 package:sqflite_common，
/// 上層 Repository 完全不需要知道實際是哪一個實作。
abstract class VaultDatabaseOpener {
  Future<Database> open(String path);
}

Future<void> createVaultSchema(Database db, int version) async {
  await db.execute('''
    CREATE TABLE vault_items (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      username TEXT,
      encrypted_password BLOB NOT NULL,
      encrypted_notes BLOB,
      url TEXT,
      category_id TEXT,
      is_favorite INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE categories (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      icon TEXT
    )
  ''');
  await db.execute('''
    CREATE TABLE vault_meta (
      kdf_salt_auth BLOB NOT NULL,
      kdf_salt_encryption BLOB NOT NULL,
      kdf_params TEXT NOT NULL,
      verification_hash BLOB NOT NULL,
      schema_version INTEGER NOT NULL
    )
  ''');
}

Future<void> upgradeVaultSchema(Database db, int oldVersion, int newVersion) async {
  // kVaultSchemaVersion 目前是 1，是唯一版本。
  // 未來新增欄位/資料表時，依 oldVersion 逐步往上 ALTER，不可略過中間版本。
}
