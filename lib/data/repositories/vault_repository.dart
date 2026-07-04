import '../models/category.dart';
import '../models/vault_item.dart';

/// UI 與業務邏輯層唯一依賴的抽象介面。
///
/// 今天只有 [LocalVaultRepository]（SQLCipher）這個實作；未來要加同步功能時，
/// 新增一個 SyncVaultRepository 實作這個介面即可替換，呼叫端完全不需要改動。
/// 見規畫書第 5 節「架構分層」。
abstract class VaultRepository {
  Future<void> initialize();

  /// vault 是否已完成首次設定（vault_meta 是否存在）。
  Future<bool> isSetUp();

  /// 首次設定 master password：產生兩組 salt，寫入 vault_meta。
  Future<void> setUpMasterPassword(String masterPassword);

  /// 驗證 master password 是否正確；成功時會一併 unlock 加密金鑰。
  Future<bool> unlock(String masterPassword);

  /// 立即從記憶體清除加密金鑰。
  void lock();

  bool get isUnlocked;

  Future<List<VaultItem>> getAllItems();

  Future<VaultItem?> getItemById(String id);

  Future<void> addItem(VaultItem item);

  Future<void> updateItem(VaultItem item);

  Future<void> deleteItem(String id);

  Future<List<Category>> getAllCategories();

  Future<void> addCategory(Category category);

  Future<void> deleteCategory(String id);

  Future<void> close();
}
