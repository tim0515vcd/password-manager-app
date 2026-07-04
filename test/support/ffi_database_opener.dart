import 'package:password_manager_app/data/db/vault_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// 測試專用 opener：純 SQLite（不加密），用來驗證 Repository 的 CRUD/migration
/// 邏輯是否正確。sqflite_sqlcipher 是原生外掛，沒有裝置/模擬器無法在
/// `flutter test` 這種純 Dart VM 環境執行，所以正式的加密開檔邏輯改成在
/// [SqlCipherDatabaseOpener] 用同一份 schema 建置函式（[createVaultSchema] /
/// [upgradeVaultSchema]），只是透過這裡的假 opener 注入不同的 DatabaseFactory。
class FfiDatabaseOpener implements VaultDatabaseOpener {
  const FfiDatabaseOpener();

  static bool _initialized = false;

  static void ensureInitialized() {
    if (!_initialized) {
      sqfliteFfiInit();
      _initialized = true;
    }
  }

  @override
  Future<Database> open(String path) {
    ensureInitialized();
    return databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: kVaultSchemaVersion,
        onCreate: createVaultSchema,
        onUpgrade: upgradeVaultSchema,
      ),
    );
  }
}
