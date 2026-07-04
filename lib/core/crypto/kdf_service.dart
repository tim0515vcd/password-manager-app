import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show compute;

import 'kdf_params.dart';

class _DeriveRequest {
  const _DeriveRequest(this.password, this.salt, this.params);

  final String password;
  final List<int> salt;
  final KdfParams params;
}

Future<List<int>> _deriveKeyBytes(_DeriveRequest request) async {
  final algorithm = Argon2id(
    parallelism: request.params.parallelism,
    memory: request.params.memory,
    iterations: request.params.iterations,
    hashLength: request.params.hashLength,
  );
  final secretKey = await algorithm.deriveKeyFromPassword(
    password: request.password,
    nonce: request.salt,
  );
  return secretKey.extractBytes();
}

/// 封裝 Argon2id KDF。刻意提供兩條獨立路徑（見規畫書 3.1 節）：
///
/// - [deriveAuthHash]：驗證用 hash，只用來確認 master password 是否正確。
/// - [deriveEncryptionKey]：加密金鑰派生，走獨立的 salt，產生的 key 只存在記憶體。
///
/// 兩者一律使用不同 salt，即使其中一個 hash 外洩也不能反推另一個用途的金鑰。
///
/// 實際運算丟到 [compute] 的背景 isolate 執行，避免 Argon2id 這種刻意設計成
/// 慢速的運算卡住 UI thread。
class KdfService {
  const KdfService();

  Future<Uint8List> deriveAuthHash({
    required String masterPassword,
    required List<int> salt,
    KdfParams params = KdfParams.recommended,
  }) async {
    final bytes = await compute(
      _deriveKeyBytes,
      _DeriveRequest(masterPassword, salt, params),
    );
    return Uint8List.fromList(bytes);
  }

  Future<SecretKey> deriveEncryptionKey({
    required String masterPassword,
    required List<int> salt,
    KdfParams params = KdfParams.recommended,
  }) async {
    final bytes = await compute(
      _deriveKeyBytes,
      _DeriveRequest(masterPassword, salt, params),
    );
    return SecretKeyData(bytes);
  }

  /// 產生密碼學安全的隨機 salt。
  Uint8List generateSalt({int length = 16}) {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }

  /// 常數時間比較，避免 timing attack 洩漏 hash 差異位置。
  bool constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
