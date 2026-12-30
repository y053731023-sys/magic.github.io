# EyeTest App（PWA ＋ 原生 iOS / Android 實體紅外線專案）

本專案提供 **兩種 App 形式**，且共用同一份核心原始碼 `../eyestest.html`（日後更新網頁功能後，原生 App 執行 `npm run sync` 即可同步）：

---

## 方式一：iPhone / Android 立即安裝 PWA 桌面全螢幕 App（10 秒完成、免電腦）

1. 用手機打開網址：
   `https://y053731023-sys.github.io/magic.github.io/eyestest.html`
2. **iPhone（Safari）**：點底部「分享」按鈕（方框＋向上箭頭）→ 點「**加入主畫面**」→ 名稱已預設為 **`EyeTest`** 與極簡黑白圖示 → 點「新增」。
3. **Android（Chrome）**：長按視力表標題進後台 →「表演設定」→ 點「**安裝 App**」（或 Chrome 選單「安裝應用程式」）。
4. 從桌面點開 `EyeTest` 即為**無網址列全螢幕 App**，且內建 Service Worker，**飛航模式／地下室無網路也能 100% 離線執行**。

> 註：PWA 仍受限於瀏覽器沙盒，無法存取實體紅外線，請使用內建的前鏡頭近距感應、翻蓋、輕晃或藍牙遙控。

---

## 方式二：原生 App（真正開啟 iPhone / Android「實體紅外線距離感應器」，零鏡頭綠點！）

本目錄（`eyestest-app/`）已內建 Capacitor 6 專案與原生紅外線外掛：
- **iOS**：`native-plugins/ios/InfraredProximityPlugin.swift`（使用 `UIDevice.current.isProximityMonitoringEnabled`，完全不開鏡頭、無綠點）
- **Android**：`native-plugins/android/InfraredProximityPlugin.java`（使用 `Sensor.TYPE_PROXIMITY`，完全不開鏡頭、無綠點、不黑屏、暗室也精準）

執行到最後一步時，App 會自動呼叫 `InfraredProximity.stop()` 徹底關閉硬體紅外線與觸控，可安心交給觀眾檢查！

### A. 雲端一鍵編譯（免本機裝 Xcode / Android Studio）
1. 打開 GitHub 倉庫的 **Actions** 分頁。
2. 點左側 **Build EyeTest Native App (iOS & Android)** → 點右上角 **Run workflow**。
3. 編譯完成後在 **Artifacts** 區塊即可下載：
   - **Android**：`EyeTest-Android-APK`（解壓縮後傳到手機直接安裝 `.apk`）。
   - **iOS**：`EyeTest-iOS-Unsigned-IPA`（可用 AltStore / Sideloadly / 自己 Apple ID 簽章側載到 iPhone）。

### B. Mac 本機用 Xcode 直接安裝到自己的 iPhone（推薦）
```bash
cd eyestest-app
npm install
npm run setup:ios
npm run open:ios
```
在 Xcode 中：
1. 點左側 `App` → `Signing & Capabilities` → 選擇你的個人 Apple ID（免費帳號即可，不需年費）。
2. 插上 iPhone，按左上角 ▶ 編譯安裝，桌面就會出現極簡黑白圖示的 **`EyeTest`** 原生 App！
3. 打開 App 後長按標題 1.2 秒進後台 →「隔空感應」→ 會自動顯示 **「硬體紅外線已就緒」**！

### C. 本機用 Android Studio 編譯
```bash
cd eyestest-app
npm install
npm run setup:android
npm run open:android
```
