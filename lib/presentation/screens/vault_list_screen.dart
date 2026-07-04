import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/vault_providers.dart';
import 'item_edit_screen.dart';

class VaultListScreen extends ConsumerWidget {
  const VaultListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(vaultItemsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('我的密碼'),
        actions: [
          IconButton(
            icon: const Icon(Icons.lock_outline),
            tooltip: '鎖定',
            onPressed: () => ref.read(authControllerProvider.notifier).lock(),
          ),
        ],
      ),
      body: itemsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text('讀取失敗：$error')),
        data: (items) {
          if (items.isEmpty) {
            return const Center(child: Text('還沒有任何密碼，點右下角新增一筆吧'));
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final item = items[index];
              return ListTile(
                title: Text(item.title),
                subtitle: item.username == null ? null : Text(item.username!),
                trailing: item.isFavorite ? const Icon(Icons.star, color: Colors.amber) : null,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ItemEditScreen(existingItem: item)),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ItemEditScreen()),
        ),
        child: const Icon(Icons.add),
      ),
    );
  }
}
