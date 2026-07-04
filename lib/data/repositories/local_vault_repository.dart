import 'dart:convert';
import 'dart:typed_data';

import 'package:sqflite_common/sqlite_api.dart';

import '../../core/crypto/kdf_params.dart';
import '../../core/crypto/kdf_service.dart';
import '../../core/crypto/vault_crypto_service.dart';
import '../db/vault_database.dart';
import '../models/category.dart';
import '../models/vault_item.dart';
import 'vault_repository.dart';

/// [VaultRepository] 的本機實作：SQLCipher（或測試用的純 SQLite）+
/// 欄位級 AES-256-GCM。
///
/// Master password 驗證與加密金鑰派生都在這裡串起來，UI 層只需要呼叫
/// [unlock] / [lock] / CRUD 方法，不需要知道底下用了哪些演算法。
class LocalVaultRepository implements VaultRepository {
  LocalVaultRepository({
    required VaultDatabaseOpener databaseOpener,
    required String databasePath,
    KdfService? kdfService,
    VaultCryptoService? cryptoService,
  })  : _databaseOpener = databaseOpener,
        _databasePath = databasePath,
        _kdf = kdfService ?? const KdfService(),
        _crypto = cryptoService ?? VaultCryptoService();

  final VaultDatabaseOpener _databaseOpener;
  final String _databasePath;
  final KdfService _kdf;
  final VaultCryptoService _crypto;

  Database? _db;

  Database get _requireDb {
    final db = _db;
    if (db == null) {
      throw StateError('Repository not initialized: call initialize() first.');
    }
    return db;
  }

  @override
  Future<void> initialize() async {
    _db = await _databaseOpener.open(_databasePath);
  }

  @override
  bool get isUnlocked => _crypto.isUnlocked;

  @override
  Future<bool> isSetUp() async {
    final rows = await _requireDb.query('vault_meta', limit: 1);
    return rows.isNotEmpty;
  }

  @override
  Future<void> setUpMasterPassword(String masterPassword) async {
    final authSalt = _kdf.generateSalt();
    final encryptionSalt = _kdf.generateSalt();
    const params = KdfParams.recommended;

    final verificationHash = await _kdf.deriveAuthHash(
      masterPassword: masterPassword,
      salt: authSalt,
      params: params,
    );

    await _requireDb.insert('vault_meta', {
      'kdf_salt_auth': authSalt,
      'kdf_salt_encryption': encryptionSalt,
      'kdf_params': jsonEncode(params.toJson()),
      'verification_hash': verificationHash,
      'schema_version': kVaultSchemaVersion,
    });

    await _crypto.unlock(
      masterPassword: masterPassword,
      encryptionSalt: encryptionSalt,
      params: params,
    );
  }

  @override
  Future<bool> unlock(String masterPassword) async {
    final rows = await _requireDb.query('vault_meta', limit: 1);
    if (rows.isEmpty) {
      throw StateError('Vault has not been set up yet.');
    }
    final row = rows.first;

    final authSalt = row['kdf_salt_auth'] as Uint8List;
    final encryptionSalt = row['kdf_salt_encryption'] as Uint8List;
    final params = KdfParams.fromJson(
      jsonDecode(row['kdf_params'] as String) as Map<String, dynamic>,
    );
    final storedHash = row['verification_hash'] as Uint8List;

    final candidateHash = await _kdf.deriveAuthHash(
      masterPassword: masterPassword,
      salt: authSalt,
      params: params,
    );

    if (!_kdf.constantTimeEquals(candidateHash, storedHash)) {
      return false;
    }

    await _crypto.unlock(
      masterPassword: masterPassword,
      encryptionSalt: encryptionSalt,
      params: params,
    );
    return true;
  }

  @override
  void lock() => _crypto.lock();

  @override
  Future<List<VaultItem>> getAllItems() async {
    final rows = await _requireDb.query('vault_items', orderBy: 'updated_at DESC');
    final items = <VaultItem>[];
    for (final row in rows) {
      items.add(await _rowToItem(row));
    }
    return items;
  }

  @override
  Future<VaultItem?> getItemById(String id) async {
    final rows = await _requireDb.query(
      'vault_items',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _rowToItem(rows.first);
  }

  @override
  Future<void> addItem(VaultItem item) async {
    await _requireDb.insert('vault_items', await _itemToRow(item));
  }

  @override
  Future<void> updateItem(VaultItem item) async {
    final row = await _itemToRow(item);
    await _requireDb.update(
      'vault_items',
      row,
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  @override
  Future<void> deleteItem(String id) async {
    await _requireDb.delete('vault_items', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<List<Category>> getAllCategories() async {
    final rows = await _requireDb.query('categories', orderBy: 'name ASC');
    return rows
        .map((row) => Category(
              id: row['id'] as String,
              name: row['name'] as String,
              icon: row['icon'] as String?,
            ))
        .toList();
  }

  @override
  Future<void> addCategory(Category category) async {
    await _requireDb.insert('categories', {
      'id': category.id,
      'name': category.name,
      'icon': category.icon,
    });
  }

  @override
  Future<void> deleteCategory(String id) async {
    await _requireDb.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> close() async {
    _crypto.lock();
    await _db?.close();
    _db = null;
  }

  Future<VaultItem> _rowToItem(Map<String, Object?> row) async {
    final encryptedPassword = row['encrypted_password'] as Uint8List;
    final encryptedNotes = row['encrypted_notes'] as Uint8List?;

    return VaultItem(
      id: row['id'] as String,
      title: row['title'] as String,
      username: row['username'] as String?,
      password: await _crypto.decryptText(encryptedPassword),
      notes: encryptedNotes == null ? null : await _crypto.decryptText(encryptedNotes),
      url: row['url'] as String?,
      categoryId: row['category_id'] as String?,
      isFavorite: (row['is_favorite'] as int) != 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int),
    );
  }

  Future<Map<String, Object?>> _itemToRow(VaultItem item) async {
    return {
      'id': item.id,
      'title': item.title,
      'username': item.username,
      'encrypted_password': await _crypto.encryptText(item.password),
      'encrypted_notes': item.notes == null ? null : await _crypto.encryptText(item.notes!),
      'url': item.url,
      'category_id': item.categoryId,
      'is_favorite': item.isFavorite ? 1 : 0,
      'created_at': item.createdAt.millisecondsSinceEpoch,
      'updated_at': item.updatedAt.millisecondsSinceEpoch,
    };
  }
}
