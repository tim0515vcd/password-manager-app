import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:password_manager_app/core/crypto/aes_gcm_service.dart';

void main() {
  const aes = AesGcmService();

  Future<SecretKey> randomKey() => AesGcm.with256bits().newSecretKey();

  group('AesGcmService encrypt/decrypt round trip', () {
    test('加密後解密可以還原原始資料', () async {
      final key = await randomKey();
      final plainBytes = utf8.encode('correct horse battery staple');

      final cipherBytes = await aes.encrypt(plainBytes: plainBytes, key: key);
      final decrypted = await aes.decrypt(cipherBytes: cipherBytes, key: key);

      expect(utf8.decode(decrypted), 'correct horse battery staple');
    });

    test('同樣明文每次加密的密文都不同（nonce 隨機）', () async {
      final key = await randomKey();
      final plainBytes = utf8.encode('same plaintext');

      final cipher1 = await aes.encrypt(plainBytes: plainBytes, key: key);
      final cipher2 = await aes.encrypt(plainBytes: plainBytes, key: key);

      expect(cipher1, isNot(equals(cipher2)));
    });

    test('輸出的 BLOB 包含 nonce(12 bytes) + ciphertext + tag(16 bytes)', () async {
      final key = await randomKey();
      final plainBytes = utf8.encode('hello');

      final cipherBytes = await aes.encrypt(plainBytes: plainBytes, key: key);

      // nonce(12) + plaintext(5) + tag(16) = 33
      expect(cipherBytes.length, 12 + plainBytes.length + 16);
    });

    test('用錯誤的金鑰解密會丟出例外（驗證 auth tag 生效）', () async {
      final key = await randomKey();
      final wrongKey = await randomKey();
      final cipherBytes = await aes.encrypt(
        plainBytes: utf8.encode('secret'),
        key: key,
      );

      expect(
        () => aes.decrypt(cipherBytes: cipherBytes, key: wrongKey),
        throwsA(isA<SecretBoxAuthenticationError>()),
      );
    });

    test('密文被竄改後解密會失敗（完整性保護生效）', () async {
      final key = await randomKey();
      final cipherBytes = await aes.encrypt(
        plainBytes: utf8.encode('do not tamper with me'),
        key: key,
      );
      final tampered = List<int>.from(cipherBytes);
      tampered[tampered.length - 1] ^= 0xFF; // 竄改最後一個 byte（落在 auth tag 範圍）

      expect(
        () => aes.decrypt(cipherBytes: tampered, key: key),
        throwsA(isA<SecretBoxAuthenticationError>()),
      );
    });

    test('可以正確處理空字串', () async {
      final key = await randomKey();
      final cipherBytes = await aes.encrypt(plainBytes: utf8.encode(''), key: key);
      final decrypted = await aes.decrypt(cipherBytes: cipherBytes, key: key);
      expect(utf8.decode(decrypted), '');
    });
  });
}
