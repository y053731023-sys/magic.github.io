# EyeTest iPhone / Android 原生 App ＋ PWA

本專案與根目錄 `../eyestest.html` 共用單一原始碼，支援 **iPhone 雙模式原生紅外線** 與 **跨 App 雙向跳轉（含系統「照片」App）**。

---

## 一、iPhone 原生 App 獨家功能

### 1. 雙模式原生紅外線（後台「隔空感應」自由切換）
- **實體近接紅外線（`UIDevice` Proximity）**：完全不開鏡頭、**零綠點**、暗室 100% 精準（手靠近時 iOS 系統會短暫黑屏約 0.1 秒再亮起，適合揮手一閃切換）。
- **Face ID TrueDepth 紅外線測距（`AVDepthData`，iPhone X 以上）**：**螢幕完全不黑屏**、可自訂 `6–32 cm` 公分觸發距離、後台可即時看到公分數，暗室精準且不怕背景移動誤觸（右上角會有蘋果硬體綠點）。
- 執行到最後一步時自動呼叫 `stop()` 關閉紅外線與觸控，交給觀眾檢查零破綻。

### 2. 跨 App 跳轉（支援系統「照片」、備忘錄、捷徑與自訂 App）
- **兩種跳轉方式**：
  1. **排進表演流程**：在「流程編排」加入 **`跳轉 App`** 效果（例如排在最後一步，手一揮就結束表演並秒跳 iPhone 內建「照片」App）。
  2. **隱蔽手勢隨時跳轉**：表演中或結束後，**雙指同時輕點螢幕**即可瞬間跳轉（不影響單指操作）。
- **內建常用目標**：
  - iPhone 照片／Android 相簿：`photos-redirect://`（Android 自動嘗試 Google 相簿／三星相簿／系統相簿）
  - iPhone 備忘錄：`mobilenotes://`
  - iOS 捷徑：`shortcuts://run-shortcut?name=你的捷徑名稱`
  - Android 任意 App：`pkg:套件名稱`（例如 `pkg:com.google.android.calculator`）
  - 任何其他自訂 App URL Scheme（例如 `myapp://`）

### 3. 藍牙無線遙控（通吃模式：自拍器＋翻頁戒指＋簡報筆＋按鍵學習）
- **藍牙自拍器（音量鍵遙控器）**：在 iOS／Android 原生 App 內自動攔截 `VolumeUp`／`VolumeDown` 並**隱藏系統音量條**，無限次觸發；結束鎖定或回到後台時自動恢復正常音量鍵。
- **抖音藍牙翻頁戒指／簡報筆／藍牙鍵盤**：網頁版與原生 App 皆直接支援，內建**「翻頁戒指滑動相容」**（上滑／左滑＝下一步，下滑／右滑＝上一步）。
- **按鍵學習模式（Key Learn）**：在後台「感應／藍牙」點一下「學習按鍵」，按一下手上的藍牙裝置即自動記住對應按鍵。

### 4. Apple Watch 連動（偽裝極簡黑底時鐘錶面）
`eyestest-app/watch-app/` 已內建完整 watchOS SwiftUI 手錶端原始碼，透過 `WatchConnectivity` 與 iPhone 離線藍牙直連：
- **偽裝純黑電子錶畫面**：顯示日期與大字時間，觀眾瞥到完全不會起疑；最底部以極淡微小字低調顯示目前步驟（如 `3/8 變「上」`）或 `已鎖定`。
- **操作方式**：輕點手錶螢幕**右半邊（62%）＝下一步**、**左半邊（38%）＝上一步**；切換時手腕輕震確認，最後一步自動鎖定後手錶也會同步上鎖防誤觸。

#### 在 Xcode 加入 Apple Watch Target（只需 30 秒）
1. 執行 `npm run setup:ios && npm run open:ios` 開啟 Xcode。
2. 點選單 **File → New → Target → watchOS → App**，名稱填 `EyeTestWatch`，勾選 **Watch App for Existing iOS App**（選擇 `App`）。
3. 刪掉 Xcode 預設產生的 `ContentView.swift` 與 App 入口檔，把 `eyestest-app/watch-app/` 裡的 3 個檔案拖進 `EyeTestWatch` 資料夾：
   - `EyeTestWatchApp.swift`
   - `WatchSessionManager.swift`
   - `StealthClockView.swift`
4. 確認 `App` 與 `EyeTestWatch` 的 Signing Team 都選同一個 Apple ID，按 ▶ 即可同時安裝到 iPhone 與 Apple Watch！

### 5. 從 iPhone「照片」App 隱形秒跳回 `EyeTest`（背面輕點設定）
`EyeTest` 原生 App 已自動註冊 `eyetest://` 深度連結，支援以下指令：
- `eyetest://` — 切回 EyeTest
- `eyetest://start` — 切回 EyeTest 並**自動開始表演**
- `eyetest://reset` — 切回並重置回初始畫面
- `eyetest://backstage` — 切回並直接開後台
- `eyetest://step/3` — 切回並直接顯示第 3 步

**強烈推薦設定（30 秒完成，從任何系統 App 敲手機背面兩下秒回 EyeTest）：**
1. 打開 iPhone 內建「**捷徑**」App → 新增捷徑 → 加入動作「**打開 URL**」→ 填入 `eyetest://start` → 命名為 `回視力表`。
2. 打開 iPhone「**設定**」→「**輔助使用**」→「**觸控**」→「**背面輕點**」→「**點兩下**」→ 選擇剛剛建好的 `回視力表`。
3. 表演跳進「照片」App 後，手指輕敲手機背面兩下就能無痕瞬間跳回 `EyeTest`！

---

## 二、如何安裝到你的 iPhone

### 方式 A：Mac + Xcode 直接裝到自己的 iPhone（免費 Apple ID 即可，最穩）
```bash
cd eyestest-app
npm install
npm run setup:ios
npm run open:ios
```
1. 在 Xcode 點左側 `App` → `Signing & Capabilities` → `Team` 選擇你的個人 Apple ID。
2. 插上 iPhone，按左上角 ▶ 編譯安裝，桌面就會出現極簡黑白圖示的 **`EyeTest`** 原生 App。
3. 第一次開啟若跳出「未受信任的開發者」，到 iPhone「設定 → 一般 → VPN 與裝置管理」點信任即可。

### 方式 B：沒有 Mac？用 GitHub Actions 雲端編譯 `.ipa`（搭配 AltStore / Sideloadly 側載）
1. 打開 GitHub 倉庫的 **Actions** 分頁 → 點左側 **Build EyeTest Native App (iOS & Android)** → 點 **Run workflow**（可選 `ios` / `android` / `both`）。
2. 完成後於 **Artifacts** 下載 `EyeTest-iOS-Unsigned-IPA`（或 `EyeTest-Android-APK`）。
3. iPhone 使用 Windows/Mac 電腦上的 **Sideloadly** 或 **AltStore** 簽章安裝 `.ipa` 至手機。

### 方式 C：免電腦 10 秒安裝 PWA（不含原生紅外線，使用前鏡頭／翻蓋／輕晃）
用 iPhone Safari 打開 `https://y053731023-sys.github.io/magic.github.io/eyestest.html` → 點分享 →「加入主畫面」。
