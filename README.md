# 拍卡考勤（第一版）

離線、原生的 EM 卡拍卡考勤。iPad 用 SwiftUI，Android 用 Kotlin。讀卡器以 **HID 鍵盤模式** 運作：拍卡會輸入卡號並送出 Enter。

這一版沒有 Laravel 後台，也沒有職員模式。主畫面只做拍卡顯示與今日人數。

## 專案位置

- iPad：`ios/StudentAttend.xcodeproj`
- Android：`android/`
- 示範名單：`shared/sample-roster.json`（兩個 App 各自內建同一份）

## 沒有讀卡器時怎樣測試

主畫面下方有 **測試卡號** 欄。輸入 EM 卡號（包括前導零），按 **送出**。iPad 數字鍵盤上方亦有 **確認卡號**；外接鍵盤可按 Return。

示範卡號：

| 卡號 | 班別 | 中文姓名 | 英文姓名 |
|---|---|---|---|
| 1000000001 | 1A | 陳大文 | Chan Tai Man |
| 1000000002 | 1A | 李小明 | Lee Siu Ming |
| 1000000003 | 2B | 王美玲 | Wong Mei Ling |
| 1000000004 | 3C | 張志強 | Cheung Chi Keung |
| 1000000005 | 6B | 林嘉欣 | Lam Ka Yan |
| 1000000006 | 4A | 黃俊傑 | Wong Chun Kit |
| 0007679246 | 測試 | 測試卡 | Test Card |

未登記卡可試 `9999999999`。`00007679246` 未登記，不會當成 `0007679246`。同一張已簽到卡再送一次，會顯示黃色「已簽到」。

## 主畫面

1. 未拍卡：顯示「請拍卡」
2. 拍卡後：大相片預留位、班別、中文名、英文名
3. 成功綠色、重複黃色、未登記紅色
4. 底部：今日到校人數 / 名單人數（大字）
5. 主畫面顯示即時日期同時間

約 4 秒後回到「請拍卡」，方便下一位學生。

## 開啟 iPad App

1. 用 Xcode 打開 `ios/StudentAttend.xcodeproj`
2. 選 iPad 模擬器或實機
3. Run

實機請用本機 Xcode 安裝，並配對藍牙 HID 讀卡器後再拍真卡。藍牙鍵盤模式可能收起螢幕鍵盤，所以畫面保留測試欄，沒有讀卡器也能走完整流程。

若改過 `ios/project.yml`，可在 `ios/` 執行 `xcodegen generate`。

## 開啟 Android App

用 Android Studio 打開 `android/`，或在已安裝 Android SDK 的機器執行：

```bash
cd android
./gradlew :app:assembleDebug
```

Type-C HID 讀卡器插上後，拍卡會以鍵盤事件輸入卡號並送出。

## 這一版未做

職員 PIN、匯入匯出、手動簽到、每班統計、遲到規則、相片檔名規則、Laravel 同步。這些留待之後，而且不會放在主畫面。
