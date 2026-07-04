import 'package:flutter_test/flutter_test.dart';
import 'package:password_manager_app/core/crypto/kdf_params.dart';
import 'package:password_manager_app/core/crypto/kdf_service.dart';
import 'package:password_manager_app/core/crypto/vault_crypto_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const testParams = KdfParams(memory: 8192, iterations: 2, parallelism: 1);
  final salt = const KdfService().generateSalt();

  test('unlock 之後可以加解密，lock 之後不能再操作', () async {
    final service = VaultCryptoService();

    await service.unlock(
      masterPassword: 'master password',
      encryptionSalt: salt,
      params: testParams,
    );
    expect(service.isUnlocked, isTrue);

    final cipherBytes = await service.encryptText('my secret password');
    final decrypted = await service.decryptText(cipherBytes);
    expect(decrypted, 'my secret password');

    service.lock();
    expect(service.isUnlocked, isFalse);

    expect(() => service.encryptText('anything'), throwsStateError);
    expect(() => service.decryptText(cipherBytes), throwsStateError);
  });

  test('沒有 unlock 就直接操作會丟出例外', () async {
    final service = VaultCryptoService();
    expect(() => service.encryptText('x'), throwsStateError);
  });
}
