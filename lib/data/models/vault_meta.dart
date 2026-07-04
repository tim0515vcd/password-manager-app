import 'dart:typed_data';

import '../../core/crypto/kdf_params.dart';

/// 對應 vault_meta 資料表：KDF 參數與登入驗證資訊，全庫只有一列。
class VaultMeta {
  const VaultMeta({
    required this.kdfSaltAuth,
    required this.kdfSaltEncryption,
    required this.kdfParams,
    required this.verificationHash,
    required this.schemaVersion,
  });

  final Uint8List kdfSaltAuth;
  final Uint8List kdfSaltEncryption;
  final KdfParams kdfParams;
  final Uint8List verificationHash;
  final int schemaVersion;
}
