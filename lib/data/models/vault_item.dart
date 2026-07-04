/// 密碼條目的明文表示，只存在於解鎖後的記憶體中，
/// 由 Repository 負責在讀寫資料庫時做加解密。
class VaultItem {
  const VaultItem({
    required this.id,
    required this.title,
    this.username,
    required this.password,
    this.notes,
    this.url,
    this.categoryId,
    this.isFavorite = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String? username;
  final String password;
  final String? notes;
  final String? url;
  final String? categoryId;
  final bool isFavorite;
  final DateTime createdAt;
  final DateTime updatedAt;

  VaultItem copyWith({
    String? title,
    String? username,
    String? password,
    String? notes,
    String? url,
    String? categoryId,
    bool? isFavorite,
    DateTime? updatedAt,
  }) {
    return VaultItem(
      id: id,
      title: title ?? this.title,
      username: username ?? this.username,
      password: password ?? this.password,
      notes: notes ?? this.notes,
      url: url ?? this.url,
      categoryId: categoryId ?? this.categoryId,
      isFavorite: isFavorite ?? this.isFavorite,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
