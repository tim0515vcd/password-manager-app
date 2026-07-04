import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 包裝系統安全儲存（iOS Keychain / Android Keystore）。
///
/// 這裡只存放「不需要使用者記憶、但需要被系統保護」的機敏資料：
/// 目前是 SQLCipher 資料庫的開檔金鑰（隨機產生一次，之後固定不變）。
///
/// Master password 與 AES 加密金鑰**絕不**經過這個 service，
/// 它們只存在記憶體，見 [VaultCryptoService]。
class SecureStorageService {
  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock,
              ),
            );

  static const _dbKeyStorageKey = 'sqlcipher_db_key';

  final FlutterSecureStorage _storage;

  /// 回傳 SQLCipher 資料庫金鑰（16 進位字串），第一次呼叫時會產生並存起來。
  Future<String> getOrCreateDatabaseKey() async {
    final existing = await _storage.read(key: _dbKeyStorageKey);
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    final generated = _generateHexKey(32);
    await _storage.write(key: _dbKeyStorageKey, value: generated);
    return generated;
  }

  Future<void> clearAll() => _storage.deleteAll();

  String _generateHexKey(int lengthBytes) {
    final random = Random.secure();
    final bytes = Uint8List.fromList(
      List<int>.generate(lengthBytes, (_) => random.nextInt(256)),
    );
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}
