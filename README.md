# CleanIG

沒有 Reels 入口的 iPhone 版 Instagram。用 SwiftUI + WKWebView 包住 Instagram 網頁版，並過濾 Reels。

個人自用專案，與 Instagram / Meta 無關。App 不會讀取或傳送你的帳號資料，登入狀態只存在自己的手機裡。

## 功能

- 隱藏導覽列的 Reels 按鈕，以及指向 `/reels/`、`/reel/` 的連結
- 隱藏首頁動態牆的影片貼文（照片與多張輪播貼文保留）
- 隱藏探索頁的推薦內容，只留搜尋功能
- 誤入 Reels 頁面時自動導回首頁
- 獨立圖示、沒有網址列、保留登入狀態、支援下拉重新整理
- 外部連結交給 Safari 開啟

## 已知限制

- 動態牆的影片一律隱藏，包含朋友發的影片
- 朋友私訊傳來的 Reels 也打不開
- Instagram 改版後，過濾規則可能需要更新
- 免費 Apple ID 簽署的 App 每 7 天要重新安裝一次

## 需求

- Mac 與 Xcode，建議至少留 20 GB 可用空間
- iOS 18.0 以上的 iPhone
- Apple ID（免費帳號即可）

## 使用步驟

### 第一次使用

1. 在這個 GitHub 頁面按 **Code → Download ZIP**，下載後解壓縮。
2. 照下面的[建立專案](#建立專案)，在 Xcode 建立 App 並貼上程式碼。
3. 照[安裝到 iPhone](#安裝到-iphone)，把 CleanIG 裝到手機。
4. 在手機主畫面打開 **CleanIG**，登入 Instagram。可能會要求輸入驗證碼。
5. 確認底部導覽列沒有 Reels 按鈕。
6. 建議移除官方 Instagram App，或把它移出主畫面，避免習慣性點開。

### 日常操作

| 想做的事 | 操作方式 |
|---|---|
| 重新整理 | 在頁面最上方往下拉 |
| 回上一頁 | 從螢幕左側邊緣往右滑 |
| 開外部連結 | 直接點，會自動用 Safari 開啟 |
| 點到 Reels | 連結不會有反應，或自動回到首頁 |

### 每 7 天更新一次

免費 Apple ID 的簽署到期後，App 會打不開。接上 Mac，照[安裝到 iPhone](#安裝到-iphone)重新安裝即可。**不要先刪除 App**，登入狀態通常會保留。

## 建立專案

1. 在 Xcode 建立 iOS App 專案（SwiftUI / Swift）。
2. 用 `MyApp/ContentView.swift` 取代專案裡的 `ContentView.swift`。
3. **General**：Supported Destinations 移除 Mac 和 Apple Vision；iOS 最低版本設為 18.0；Display Name 填 `CleanIG`。
4. **App 圖示**：
   - 打開專案的 **Assets**。如果沒有 AppIcon，按該欄底部的 **+ → iOS → iOS App Icon**，名稱要是 `AppIcon`
   - 把 `MyApp/Assets.xcassets/AppIcon.appiconset/AppIcon.png` 拖進 **Any Appearance** 格子，Dark 和 Tinted 留空
   - 到 **General → App Icons and Launch Screen**，在 App Icon 填 `AppIcon`
5. **Signing & Capabilities**：
   - 如果看到 **Set Up Signing…**，先點它並登入 Apple ID
   - Team 選自己的 Personal Team，Bundle Identifier 改成自己獨有的名稱
   - Camera 與 Microphone 的 Usage Description 必須填寫，否則拍照或錄影時可能閃退
6. 選一台 iPhone 模擬器，按 `⌘R` 測試。

## 安裝到 iPhone

先在手機開啟「設定 → 隱私權與安全性 → 開發者模式」。

**方法一：** 接上手機，在 Xcode 選擇該手機，按 `⌘R`。第一次需要準備較久，也需要較多硬碟空間。

**方法二（省空間）：**

1. 裝置選 **Any iOS Device (arm64)**，按 `⌘B`。
2. **Product → Show Build Folder in Finder**，找到 `Products/Debug-iphoneos/CleanIG.app`。
3. 在終端機執行：

   ```sh
   xcrun devicectl list devices
   xcrun devicectl device install app --device <裝置 ID> <CleanIG.app 的路徑>
   ```

出現「不受信任的開發者」時，到「設定 → 一般 → VPN 與裝置管理」點信任。

## 調整過濾規則

規則在 `ContentView.swift` 的 `ReelsFilter`。發現漏掉的入口時，在 `SELECTORS` 加一行 CSS 選擇器。

想在動態牆看回影片，把 `HIDE_FEED_VIDEOS` 改成 `false`。想看回探索頁的推薦，把 `HIDE_EXPLORE` 改成 `false`。

Debug 版本可以用 Mac Safari 的「開發」選單檢查手機上的網頁元素。

## 疑難排解

| 問題 | 處理方式 |
|---|---|
| `Build input file cannot be found: …/Info.plist` | 專案資料夾改過名。改回原名，或更新 Build Settings 的 Info.plist File |
| `Your team has no devices` | 接上 iPhone 後按 Try Again |
| `A 1024x1024 app store icon is required` | 圖片沒有放在 Any Appearance 格子 |
| `dyld_shared_cache_extract_dylibs failed` | 常見原因是 Mac 空間不足。清出空間並刪除 `~/Library/Developer/Xcode/iOS DeviceSupport` 的內容，或改用方法二 |
