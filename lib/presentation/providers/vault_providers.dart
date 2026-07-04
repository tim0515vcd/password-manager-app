import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/vault_item.dart';
import '../../data/repositories/vault_repository.dart';

/// 在 main() 完成非同步初始化（開資料庫、讀 secure storage）後，
/// 用 ProviderScope overrides 注入實際的 repository 實例。
/// UI 程式碼完全不知道底下是 LocalVaultRepository 還是未來的 SyncVaultRepository。
final vaultRepositoryProvider = Provider<VaultRepository>((ref) {
  throw UnimplementedError('vaultRepositoryProvider must be overridden in main().');
});

enum AuthStatus { loading, needsSetup, locked, unlocked }

class AuthState {
  const AuthState({required this.status, this.errorMessage});

  final AuthStatus status;
  final String? errorMessage;
}

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._repository) : super(const AuthState(status: AuthStatus.loading)) {
    _checkSetup();
  }

  final VaultRepository _repository;

  Future<void> _checkSetup() async {
    final setUp = await _repository.isSetUp();
    state = AuthState(status: setUp ? AuthStatus.locked : AuthStatus.needsSetup);
  }

  Future<void> setUpMasterPassword(String masterPassword) async {
    await _repository.setUpMasterPassword(masterPassword);
    state = const AuthState(status: AuthStatus.unlocked);
  }

  Future<bool> unlock(String masterPassword) async {
    final ok = await _repository.unlock(masterPassword);
    state = ok
        ? const AuthState(status: AuthStatus.unlocked)
        : const AuthState(status: AuthStatus.locked, errorMessage: '密碼錯誤，請再試一次');
    return ok;
  }

  void lock() {
    _repository.lock();
    state = const AuthState(status: AuthStatus.locked);
  }
}

final authControllerProvider = StateNotifierProvider<AuthController, AuthState>((ref) {
  return AuthController(ref.watch(vaultRepositoryProvider));
});

/// 密碼清單。CRUD 之後呼叫 `ref.invalidate(vaultItemsProvider)` 觸發重新讀取。
final vaultItemsProvider = FutureProvider.autoDispose<List<VaultItem>>((ref) async {
  final repository = ref.watch(vaultRepositoryProvider);
  return repository.getAllItems();
});
