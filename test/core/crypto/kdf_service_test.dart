import 'package:flutter_test/flutter_test.dart';
import 'package:password_manager_app/core/crypto/kdf_params.dart';
import 'package:password_manager_app/core/crypto/kdf_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const kdf = KdfService();

  // 測試用參數刻意調低，避免拖慢測試套件；正式環境一律使用 KdfParams.recommended。
  const testParams = KdfParams(memory: 8192, iterations: 2, parallelism: 1);

  group('KdfService.deriveAuthHash', () {
    test('同樣的 password + salt + params 會得到相同結果（確定性）', () async {
      final salt = kdf.generateSalt();
      final hash1 = await kdf.deriveAuthHash(
        masterPassword: 'correct horse battery staple',
        salt: salt,
        params: testParams,
      );
      final hash2 = await kdf.deriveAuthHash(
        masterPassword: 'correct horse battery staple',
        salt: salt,
        params: testParams,
      );
      expect(hash1, equals(hash2));
    });

    test('不同 salt 會得到不同結果', () async {
      final hash1 = await kdf.deriveAuthHash(
        masterPassword: 'same password',
        salt: kdf.generateSalt(),
        params: testParams,
      );
      final hash2 = await kdf.deriveAuthHash(
        masterPassword: 'same password',
        salt: kdf.generateSalt(),
        params: testParams,
      );
      expect(hash1, isNot(equals(hash2)));
    });

    test('不同密碼會得到不同結果', () async {
      final salt = kdf.generateSalt();
      final hash1 = await kdf.deriveAuthHash(
        masterPassword: 'password-a',
        salt: salt,
        params: testParams,
      );
      final hash2 = await kdf.deriveAuthHash(
        masterPassword: 'password-b',
        salt: salt,
        params: testParams,
      );
      expect(hash1, isNot(equals(hash2)));
    });

    test('輸出長度符合 hashLength 設定', () async {
      final hash = await kdf.deriveAuthHash(
        masterPassword: 'pw',
        salt: kdf.generateSalt(),
        params: testParams,
      );
      expect(hash.length, testParams.hashLength);
    });
  });

  group('驗證用 hash 與加密金鑰派生互不相通', () {
    test('同一組密碼，不同 salt 路徑得到的 key material 完全不同', () async {
      final authSalt = kdf.generateSalt();
      final encryptionSalt = kdf.generateSalt();
      const password = 'same master password';

      final authHash = await kdf.deriveAuthHash(
        masterPassword: password,
        salt: authSalt,
        params: testParams,
      );
      final encryptionKey = await kdf.deriveEncryptionKey(
        masterPassword: password,
        salt: encryptionSalt,
        params: testParams,
      );
      final encryptionKeyBytes = await encryptionKey.extractBytes();

      expect(authHash, isNot(equals(encryptionKeyBytes)));
    });

    test('用驗證用的 salt 去跑加密金鑰路徑，仍能重現同樣的驗證 hash', () async {
      // 這條測試只是釐清：兩條路徑本質上是同一個 KDF，差別純粹在於 salt 不同，
      // 而不是演算法不同。只要 salt 相同，兩個路徑就會得到相同的 key material。
      final salt = kdf.generateSalt();
      const password = 'pw';

      final authHash = await kdf.deriveAuthHash(
        masterPassword: password,
        salt: salt,
        params: testParams,
      );
      final encryptionKey = await kdf.deriveEncryptionKey(
        masterPassword: password,
        salt: salt,
        params: testParams,
      );
      final encryptionKeyBytes = await encryptionKey.extractBytes();

      expect(authHash, equals(encryptionKeyBytes));
    });
  });

  group('generateSalt', () {
    test('每次產生的 salt 都不同', () {
      final salt1 = kdf.generateSalt();
      final salt2 = kdf.generateSalt();
      expect(salt1, isNot(equals(salt2)));
    });

    test('長度可自訂', () {
      expect(kdf.generateSalt(length: 32).length, 32);
      expect(kdf.generateSalt().length, 16);
    });
  });

  group('constantTimeEquals', () {
    test('相同內容回傳 true', () {
      expect(kdf.constantTimeEquals([1, 2, 3], [1, 2, 3]), isTrue);
    });

    test('不同內容回傳 false', () {
      expect(kdf.constantTimeEquals([1, 2, 3], [1, 2, 4]), isFalse);
    });

    test('長度不同回傳 false', () {
      expect(kdf.constantTimeEquals([1, 2, 3], [1, 2]), isFalse);
    });
  });

  test('推薦參數（64MB/3 次迭代）能在合理時間內完成，且不會卡死', () async {
    final salt = kdf.generateSalt();
    final stopwatch = Stopwatch()..start();
    await kdf.deriveAuthHash(
      masterPassword: 'performance check',
      salt: salt,
      params: KdfParams.recommended,
    );
    stopwatch.stop();
    // 只驗證「有限時間內完成」，不對精確毫秒數斷言（機器效能落差大）。
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 10)));
  }, timeout: const Timeout(Duration(seconds: 15)));
}
