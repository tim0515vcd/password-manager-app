// 端對端 widget test：涵蓋「首次設定 -> 新增密碼 -> 鎖定 -> 解鎖」整條路徑。
//
// 因為 sqflite_sqlcipher 是原生外掛，這裡改用測試專用的 FfiDatabaseOpener
// （純 SQLite，不加密）注入同一份 LocalVaultRepository，driving 一模一樣的
// UI/Provider 邏輯，藉此在沒有裝置/模擬器的情況下驗證整個畫面流程可以跑通。
//
// 這裡刻意不用 `pumpAndSettle()`：畫面上同時有「不確定進度的
// CircularProgressIndicator」（讀清單時）與「輸入框的閃爍游標」（打完字之後），
// 兩者都是會無限重新排程畫面更新的動畫，會讓 pumpAndSettle 永遠偵測不到
// 「沒有排程中的更新」而逾時。改用「輪詢目標文字出現」+「固定次數推進畫面」
// 取代，兩者都不依賴「完全靜止」這個永遠不會發生的條件。
//
// 另外要注意：`find.text()` 除了比對 `Text` widget，也會比對
// `EditableText`（也就是 TextField 內部）目前的文字內容。所以絕對不能拿
// 「剛剛自己打進輸入框的字」（例如這裡的 'GitHub'）當作「畫面已經跳轉」的
// 判斷依據 —— 打完字的當下就會立刻命中，跟畫面有沒有真的存完/跳轉完全無關。
// 一律等待畫面本身才會出現的文字（例如 AppBar 標題）。

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:password_manager_app/data/repositories/local_vault_repository.dart';
import 'package:password_manager_app/data/repositories/vault_repository.dart';
import 'package:password_manager_app/presentation/app.dart';
import 'package:password_manager_app/presentation/providers/vault_providers.dart';
import 'package:sqflite_common/sqlite_api.dart' show inMemoryDatabasePath;

import 'support/ffi_database_opener.dart';

Future<VaultRepository> _buildTestRepository() async {
  final repository = LocalVaultRepository(
    databaseOpener: const FfiDatabaseOpener(),
    databasePath: inMemoryDatabasePath,
  );
  await repository.initialize();
  return repository;
}

/// 手動輪詢直到 [finder] 找到東西為止，取代 `pumpAndSettle()`。
Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration step = const Duration(milliseconds: 100),
  int maxTries = 100,
}) async {
  for (var i = 0; i < maxTries; i++) {
    if (finder.evaluate().isNotEmpty) return;
    // 這裡故意用真的 Future.delayed（而不是 tester.pump(duration)）：
    // 我們人在 tester.runAsync() 的真實 Zone 裡，真的等待一小段時間才能讓
    // compute() isolate / sqflite_common_ffi 背景 isolate 的訊息真的有機會
    // 被處理到；tester.pump(duration) 只是推進假時鐘，不會真的把控制權交還
    // 給事件迴圈。
    await Future<void>.delayed(step);
    await tester.pump();
  }
  throw StateError('等待逾時，畫面上找不到：$finder');
}

/// 固定推進幾個影格，讓有限長度的路由轉場動畫跑完，
/// 不用 pumpAndSettle() 的「直到完全靜止」語意（會被閃爍游標卡死）。
Future<void> _pumpFrames(
  WidgetTester tester, {
  int count = 20,
  Duration step = const Duration(milliseconds: 16),
}) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(step);
  }
}

void main() {
  testWidgets('首次設定 -> 新增密碼 -> 鎖定 -> 解鎖 全流程', (WidgetTester tester) async {
    // Argon2id 用 compute() 真的會 spawn 一個 OS isolate，sqflite_common_ffi
    // 也是靠背景 isolate 執行查詢，這些「真的」非同步工作沒有包在
    // tester.runAsync() 裡的話，testWidgets 的 fake-async zone 會讓它們永遠
    // 收不到完成通知。
    await tester.runAsync(() async {
      final repository = await _buildTestRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [vaultRepositoryProvider.overrideWithValue(repository)],
          child: const PasswordManagerApp(),
        ),
      );

      // 尚未設定過，應該先看到設定主密碼畫面。
      await _pumpUntilFound(tester, find.text('設定主密碼'));

      final setupFields = find.byType(TextFormField);
      await tester.enterText(setupFields.at(0), 'my master password');
      await tester.enterText(setupFields.at(1), 'my master password');
      await tester.tap(find.text('建立密碼庫'));

      // 設定完成（含一次 Argon2id 派生）後自動解鎖，進入密碼清單畫面。
      // 清單本身也是非同步讀出來的（FutureProvider），所以要等的是空清單文字，
      // 而不是只等 AppBar 標題出現。
      await _pumpUntilFound(tester, find.text('還沒有任何密碼，點右下角新增一筆吧'));
      expect(find.text('我的密碼'), findsOneWidget);

      // 新增一筆密碼。
      await tester.tap(find.byIcon(Icons.add));
      await _pumpUntilFound(tester, find.text('新增密碼'));
      await _pumpFrames(tester); // 讓 push 轉場動畫跑完，避免下一個 tap 打在轉場中的畫面上。

      final itemFields = find.byType(TextFormField);
      await tester.enterText(itemFields.at(0), 'GitHub'); // 名稱
      await tester.enterText(itemFields.at(1), 'octocat'); // 帳號
      await tester.enterText(itemFields.at(2), 's3cr3t-password'); // 密碼
      await tester.tap(find.text('儲存'));

      // 回到清單。注意：不能拿 'GitHub' 當「畫面已跳轉」的訊號，因為它同時也是
      // 剛剛打進輸入框裡的文字，畫面還沒跳轉前 find.text() 就會誤判為「找到了」。
      // 先用只有 VaultListScreen 才有的 AppBar 標題確認畫面真的跳轉完成，
      // 跳轉完成、ItemEditScreen 已經 dispose 之後，'GitHub' 才能拿來當
      // 「清單資料真的讀出來了」的訊號（此時不會再跟輸入框搞混）。
      await _pumpUntilFound(tester, find.text('我的密碼'));
      await _pumpFrames(tester); // 讓 pop 轉場動畫跑完。
      await _pumpUntilFound(tester, find.text('GitHub'));
      expect(find.text('octocat'), findsOneWidget);

      // 鎖定 App。
      await tester.tap(find.byIcon(Icons.lock_outline));
      await _pumpUntilFound(tester, find.text('解鎖密碼庫'));

      // 密碼錯誤時應該顯示錯誤訊息，且停留在登入畫面。
      await tester.enterText(find.byType(TextField), 'wrong password');
      await tester.tap(find.text('解鎖'));
      await _pumpUntilFound(tester, find.text('密碼錯誤，請再試一次'));

      // 用正確密碼解鎖，資料應該還在（沒有因為鎖定/解鎖而遺失或洩漏到明文儲存）。
      // 一樣分兩階段等：先等畫面真的跳轉回清單，再等清單資料真的讀出來。
      await tester.enterText(find.byType(TextField), 'my master password');
      await tester.tap(find.text('解鎖'));
      await _pumpUntilFound(tester, find.text('我的密碼'));
      await _pumpUntilFound(tester, find.text('GitHub'));

      await repository.close();
    });
  });
}
