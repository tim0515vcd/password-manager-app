import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// AES-256-GCM 加解密單一欄位的資料。
///
/// 輸出格式為 nonce + ciphertext + auth tag 串接成單一 BLOB，
/// 對應規畫書 3 節與 4 節「ciphertext + nonce + auth tag 一起存」的要求。
class AesGcmService {
  const AesGcmService();

  AesGcm get _algorithm => AesGcm.with256bits();

  Future<Uint8List> encrypt({
    required List<int> plainBytes,
    required SecretKey key,
  }) async {
    final secretBox = await _algorithm.encrypt(plainBytes, secretKey: key);
    return secretBox.concatenation();
  }

  Future<Uint8List> decrypt({
    required List<int> cipherBytes,
    required SecretKey key,
  }) async {
    final algorithm = _algorithm;
    final secretBox = SecretBox.fromConcatenation(
      cipherBytes,
      nonceLength: algorithm.nonceLength,
      macLength: algorithm.macAlgorithm.macLength,
    );
    final clearBytes = await algorithm.decrypt(secretBox, secretKey: key);
    return Uint8List.fromList(clearBytes);
  }
}
