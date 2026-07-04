import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'aes_gcm_service.dart';
import 'kdf_params.dart';
import 'kdf_service.dart';

/// 持有目前 session 的 encryption key（僅存在記憶體）。
///
/// [lock] 會立即捨棄 key 的參照；Dart 的 GC 無法保證明確歸零記憶體，
/// 但至少讓 key 在 App 鎖定後不再可從這個 service 被存取到，
/// 符合規畫書 7 節「App 鎖定或背景化時立即從記憶體清除」的要求。
class VaultCryptoService {
  VaultCryptoService({
    KdfService? kdfService,
    AesGcmService? aesGcmService,
  })  : _kdf = kdfService ?? const KdfService(),
        _aes = aesGcmService ?? const AesGcmService();

  final KdfService _kdf;
  final AesGcmService _aes;

  SecretKey? _encryptionKey;

  bool get isUnlocked => _encryptionKey != null;

  Future<void> unlock({
    required String masterPassword,
    required List<int> encryptionSalt,
    required KdfParams params,
  }) async {
    _encryptionKey = await _kdf.deriveEncryptionKey(
      masterPassword: masterPassword,
      salt: encryptionSalt,
      params: params,
    );
  }

  void lock() {
    _encryptionKey = null;
  }

  Future<Uint8List> encryptText(String plainText) {
    return _aes.encrypt(
      plainBytes: utf8.encode(plainText),
      key: _requireKey(),
    );
  }

  Future<String> decryptText(List<int> cipherBytes) async {
    final bytes = await _aes.decrypt(cipherBytes: cipherBytes, key: _requireKey());
    return utf8.decode(bytes);
  }

  SecretKey _requireKey() {
    final key = _encryptionKey;
    if (key == null) {
      throw StateError('Vault is locked: encryption key is not available.');
    }
    return key;
  }
}
