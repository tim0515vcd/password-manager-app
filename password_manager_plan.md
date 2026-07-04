# 密碼管理 App 專案規畫書

## 1. 專案目標

打造一個個人使用的密碼管理行動 App，第一階段為純本機（不連網、不做雲端同步），
但架構上要預留同步擴充性，未來可以無痛加上跨裝置同步而不需重寫核心模組。

平台：iOS / Android（跨平台）
技術：Flutter（Dart）

---

## 2. 技術選型

| 項目 | 選用套件 | 用途 |
|---|---|---|
| 跨平台框架 | Flutter | UI + 業務邏輯 |
| 本機加密資料庫 | `sqlcipher_flutter_libs` + `sqflite_sqlcipher` | 加密 SQLite 儲存 |
| 系統安全儲存 | `flutter_secure_storage` | 存放 salt、包裝後的金鑰（呼叫 iOS Keychain / Android Keystore） |
| 生物辨識 | `local_auth` | Face ID / Touch ID / 指紋解鎖 |
| 金鑰派生 (KDF) | `argon2` (透過 FFI 綁定，或 `cryptography` package 中的 Argon2id 實作) | Master password → Encryption key |
| 加密演算法 | `cryptography` package 的 AES-256-GCM | 每筆密碼條目加密 |
| 狀態管理 | `riverpod` 或 `provider`（依熟悉度選一個） | App 狀態管理 |
| 剪貼簿 | Flutter 內建 `Clipboard` | 複製密碼，需搭配自動清除計時器 |

> 注意：Argon2id 在 Flutter 生態中沒有官方套件保證長期維護，實作時務必先確認
> 所選套件的 native 綁定在 iOS/Android 都能正確編譯，並寫一個獨立的加密單元測試
> 驗證 KDF 輸出的正確性與效能（避免在低階裝置上 UI 卡死，必要時丟到背景 thread /
> `compute()` 執行）。

---

## 3. 加密架構

```
使用者輸入 Master Password
        │
        ▼
   Argon2id (KDF)  ── 使用隨機 salt（存於 flutter_secure_storage，非加密資料庫本身）
        │
        ▼
   Encryption Key（僅存在記憶體，App 關閉或鎖定後立即清除，不落地）
        │
        ▼
   AES-256-GCM 加密每一筆 vault item（ciphertext + nonce + auth tag 一起存）
        │
        ▼
   加密後的 blob 存進 SQLCipher 資料庫
```

### 3.1 兩組獨立用途的雜湊，不可混用

- **驗證用 hash**：用來確認使用者輸入的 master password 是否正確（登入驗證），
  這組 hash 本身不能被拿來推導出 encryption key。
- **加密金鑰派生**：另一條 Argon2id 路徑（可用不同 salt 或不同 KDF 參數標籤區分），
  產生實際用於 AES 加密的 key。

這樣即使驗證用的 hash 未來因為某種原因洩漏，也不會直接暴露加密金鑰。

### 3.2 生物辨識的角色

生物辨識（Face ID / 指紋）**只是解鎖 App 的便利層**，不是唯一的安全邊界：

- Encryption key 用系統安全儲存（Keychain / Keystore）包裝一層，該層本身受生物辨識保護
- 即使拿到手機、生物辨識被繞過，沒有 master password 仍無法離線暴力破解出資料
  （因為資料庫是 SQLCipher 加密，金鑰不落地儲存明文）

### 3.3 KDF 參數建議（實作時依裝置效能微調）

- Argon2id：memory cost ≥ 64MB，iterations ≥ 3，parallelism 依裝置核心數調整
- 目標：單次派生時間落在 300ms～800ms 之間（太快不安全、太慢影響體感）

---

## 4. 資料模型

```sql
-- vault_items：每一筆密碼條目
CREATE TABLE vault_items (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    username TEXT,
    encrypted_password BLOB NOT NULL,   -- AES-256-GCM ciphertext + nonce + tag
    encrypted_notes BLOB,
    url TEXT,
    category_id TEXT,
    is_favorite INTEGER DEFAULT 0,
    created_at INTEGER NOT NULL,
    updated_at INTEGER NOT NULL
);

-- categories：分類
CREATE TABLE categories (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    icon TEXT
);

-- vault_meta：KDF 參數與驗證資訊（單一列即可）
CREATE TABLE vault_meta (
    kdf_salt_auth BLOB NOT NULL,
    kdf_salt_encryption BLOB NOT NULL,
    kdf_params TEXT NOT NULL,           -- JSON: memory/iterations/parallelism
    verification_hash BLOB NOT NULL,
    schema_version INTEGER NOT NULL
);
```

---

## 5. 架構分層（Repository Pattern，為未來同步預留擴充）

```
UI 層（Flutter Widgets）
        │
        ▼
Vault Manager（業務邏輯：新增/編輯/刪除、密碼產生器、搜尋）
        │
        ▼
Encryption Layer（Argon2id + AES-256-GCM，封裝加解密細節）
        │
        ▼
VaultRepository（抽象介面，UI 與業務邏輯只依賴這個介面）
        │
   ┌────┴─────┐
   ▼          ▼
LocalVaultRepository       SyncVaultRepository（未來實作）
（SQLCipher，現在使用）      （本機 + 遠端 API，處理版本衝突，
                              上傳前資料已加密，伺服器零知識）
```

**關鍵原則**：UI 層與 Vault Manager 完全不知道資料存在哪裡，只認識
`VaultRepository` 這個介面。之後要加同步功能，只需新增一個實作類別並替換注入實例，
其他層不需修改。

---

## 6. 功能開發階段

### 第一階段：核心 Vault（MVP）
- [ ] Flutter 專案初始化，設定套件依賴
- [ ] Master password 首次設定流程（產生兩組 salt、寫入 vault_meta）
- [ ] Master password 登入驗證流程
- [ ] Argon2id KDF 實作 + 單元測試
- [ ] AES-256-GCM 加解密模組 + 單元測試
- [ ] SQLCipher 資料庫初始化與 migration 機制
- [ ] 密碼條目 CRUD（新增／編輯／刪除／列表）
- [ ] VaultRepository 介面 + LocalVaultRepository 實作

### 第二階段：使用體驗
- [ ] 生物辨識解鎖（Face ID / 指紋），含降級為 master password 的 fallback
- [ ] 自動鎖定（App 進背景或閒置超過設定時間）
- [ ] 密碼產生器（可調長度、大小寫/數字/符號組合）
- [ ] 複製到剪貼簿 + 自動清除計時（例如 30 秒後清空）
- [ ] 分類與搜尋功能
- [ ] 收藏／常用項目

### 第三階段：強化與未來擴充
- [ ] 匯出加密備份檔（本機檔案，仍保持加密狀態）
- [ ] 匯入備份檔
- [ ] SyncVaultRepository 介面設計驗證（先不實作遠端，只驗證抽象是否夠用）
- [ ] （之後）雲端同步協定設計：zero-knowledge 上傳、衝突處理（last-write-wins
      或 vector clock）

---

## 7. 安全檢查清單（實作時務必遵守）

- [ ] Master password 與 encryption key **絕不**以明文形式寫入 log、崩潰報告或磁碟
- [ ] Encryption key 只存在記憶體中，App 鎖定或背景化時立即從記憶體清除
- [ ] 資料庫檔案本身必須是 SQLCipher 加密，不可有明文的 SQLite fallback
- [ ] 剪貼簿複製密碼後要設定自動清除，並在可能的情況下標記為「敏感內容」
      （iOS/Android 有對應 API 可避免密碼被剪貼簿歷史或雲端同步剪貼簿記錄）
- [ ] 螢幕截圖／App 切換預覽要遮蔽敏感畫面（Android `FLAG_SECURE`、
      iOS 在 App 切換到背景時切換成遮蔽畫面）
- [ ] 所有加密相關程式碼要有對應單元測試，不能只靠手動測試
- [ ] 不要自己發明或簡化加密演算法，一律使用經過驗證的函式庫

---

## 8. 給 Claude Code 的實作備註

- 優先完成第一階段的核心加密與資料層，並附上單元測試，確認 KDF 與 AES-GCM
  的正確性後才開始接 UI。
- 每個安全相關模組（KDF、加解密、金鑰管理）請獨立成檔案並附測試，
  方便日後 review 與稽核。
- Repository 介面請一開始就抽象化，即使第一階段只有本機實作，也要讓
  之後新增 SyncVaultRepository 時不需修改 UI 或 Vault Manager 的呼叫方式。
