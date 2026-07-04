import 'package:flutter_test/flutter_test.dart';
import 'package:password_manager_app/data/models/category.dart';
import 'package:password_manager_app/data/models/vault_item.dart';
import 'package:password_manager_app/data/repositories/local_vault_repository.dart';
import 'package:password_manager_app/data/repositories/vault_repository.dart';
import 'package:sqflite_common/sqlite_api.dart' show inMemoryDatabasePath;

import '../../support/ffi_database_opener.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late VaultRepository repository;

  setUp(() async {
    // 每個測試用獨立的 in-memory 資料庫，避免互相汙染。
    repository = LocalVaultRepository(
      databaseOpener: const FfiDatabaseOpener(),
      databasePath: inMemoryDatabasePath,
    );
    await repository.initialize();
  });

  tearDown(() async {
    await repository.close();
  });

  group('首次設定與登入驗證', () {
    test('尚未設定時 isSetUp 回傳 false', () async {
      expect(await repository.isSetUp(), isFalse);
    });

    test('setUpMasterPassword 之後 isSetUp 回傳 true 且自動解鎖', () async {
      await repository.setUpMasterPassword('correct horse battery staple');
      expect(await repository.isSetUp(), isTrue);
      expect(repository.isUnlocked, isTrue);
    });

    test('用正確密碼 unlock 會成功並解鎖加密金鑰', () async {
      await repository.setUpMasterPassword('my master password');
      repository.lock();
      expect(repository.isUnlocked, isFalse);

      final ok = await repository.unlock('my master password');
      expect(ok, isTrue);
      expect(repository.isUnlocked, isTrue);
    });

    test('用錯誤密碼 unlock 會失敗且不解鎖', () async {
      await repository.setUpMasterPassword('my master password');
      repository.lock();

      final ok = await repository.unlock('wrong password');
      expect(ok, isFalse);
      expect(repository.isUnlocked, isFalse);
    });

    test('lock 之後金鑰立即從記憶體清除，CRUD 會因為未解鎖而失敗', () async {
      await repository.setUpMasterPassword('pw');
      final item = _sampleItem(id: '1');
      await repository.addItem(item);

      repository.lock();

      expect(() => repository.getAllItems(), throwsStateError);
    });
  });

  group('密碼條目 CRUD', () {
    setUp(() async {
      await repository.setUpMasterPassword('pw-for-crud-tests');
    });

    test('新增後可以讀回，且密碼/備註內容正確解密', () async {
      final item = _sampleItem(id: '1', password: 's3cr3t', notes: 'note here');
      await repository.addItem(item);

      final fetched = await repository.getItemById('1');
      expect(fetched, isNotNull);
      expect(fetched!.password, 's3cr3t');
      expect(fetched.notes, 'note here');
      expect(fetched.title, item.title);
    });

    test('getAllItems 回傳所有已新增的條目', () async {
      await repository.addItem(_sampleItem(id: '1'));
      await repository.addItem(_sampleItem(id: '2'));

      final items = await repository.getAllItems();
      expect(items.map((e) => e.id).toSet(), {'1', '2'});
    });

    test('updateItem 會覆蓋原本的欄位，包含重新加密密碼', () async {
      await repository.addItem(_sampleItem(id: '1', password: 'old-pw'));

      final original = await repository.getItemById('1');
      final updated = original!.copyWith(password: 'new-pw', title: 'renamed');
      await repository.updateItem(updated);

      final fetched = await repository.getItemById('1');
      expect(fetched!.password, 'new-pw');
      expect(fetched.title, 'renamed');
    });

    test('deleteItem 之後查不到該筆資料', () async {
      await repository.addItem(_sampleItem(id: '1'));
      await repository.deleteItem('1');

      expect(await repository.getItemById('1'), isNull);
    });

    test('notes 為 null 時可以正確處理，不會嘗試解密', () async {
      await repository.addItem(_sampleItem(id: '1', notes: null));
      final fetched = await repository.getItemById('1');
      expect(fetched!.notes, isNull);
    });
  });

  group('分類 CRUD', () {
    setUp(() async {
      await repository.setUpMasterPassword('pw');
    });

    test('新增分類後可以列出', () async {
      await repository.addCategory(const Category(id: 'c1', name: '社群媒體'));
      final categories = await repository.getAllCategories();
      expect(categories, hasLength(1));
      expect(categories.first.name, '社群媒體');
    });

    test('刪除分類後列表清空', () async {
      await repository.addCategory(const Category(id: 'c1', name: 'test'));
      await repository.deleteCategory('c1');
      expect(await repository.getAllCategories(), isEmpty);
    });
  });
}

VaultItem _sampleItem({
  required String id,
  String password = 'default-password',
  String? notes = 'default note',
}) {
  final now = DateTime.now();
  return VaultItem(
    id: id,
    title: 'Example $id',
    username: 'user_$id',
    password: password,
    notes: notes,
    url: 'https://example.com',
    createdAt: now,
    updatedAt: now,
  );
}
