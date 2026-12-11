# 島嶼時光：海岸搜尋 3D 原型

獨立 Godot **4.7.2-stable** 專案，Android arm64，Compatibility renderer。
應用程式 ID：`com.yunitrish.islandsearch.prototype`。不覆蓋 Taiwan Brawl、不讀寫正式背包或存檔、無網路權限。

## 試玩

手機橫向：左側搖桿移動；右側空白處拖曳旋轉；右下按鈕搜尋、拾取與卸貨。
人物移動方向相對鏡頭。先靠近並面向金色標記；搜尋後再按一次拾取。
隨身六格，返回起點推車卸貨，全部六件交付後顯示結果與重玩按鈕。
桌面可用 WASD、滑鼠右鍵拖曳、E。
離開不保存；Android 返回鍵離開試玩。

## 執行與驗證

設定 `GODOT_BIN` 為 Godot 4.7.2 執行檔，從此目錄執行：

```sh
"$GODOT_BIN" --editor --path .
"$GODOT_BIN" --headless --path . --script tests/verify.gd
"$GODOT_BIN" --path . --script tests/verify.gd
mkdir -p build
"$GODOT_BIN" --headless --path . --export-debug Android build/island-search.apk
adb install -r build/island-search.apk
adb shell monkey -p com.yunitrish.islandsearch.prototype 1
```

匯出需要同版本 Android export templates、Android SDK 及 JDK；在 Godot Editor Settings 設定 SDK 路徑。不將簽署憑證或本機工具路徑放入版本庫。
非 headless 測試另寫 `build/preview.png` 及四方向 `build/orbit-*.png`。Android 效能紀錄使用 `adb logcat -s godot` 查看每分鐘的 `PERF`；平均值為取樣 FPS 平均，非逐幀百分位數。

## 實作邊界

- `scripts/main.gd`：程序化完整 3D 場景、角色碰撞、鏡頭、互動射線、UI 與遮擋淡出。
- `scripts/controls.gd`：獨立多指移動／轉向，背景與失焦重設。
- `scripts/run_state.gd`：搜尋、拾取、容量、交付與結果資料，不依賴場景。
- `tests/verify.gd`：重複操作、滿包不消耗物品、距離／朝向／隔牆、角色碰撞與完整六點卸貨循環。

地面與道具採世界座標三平面材質投影：每張 32×32 程序材質對應一公尺，最近鄰取樣。共用色盤與光照；不使用前版背景 PNG。模型以公尺定尺寸，碰撞與外觀分離。屋頂與樹葉使用獨立 alpha 材質淡出，支援 Compatibility renderer。

搜尋點及位置固定、六個物品每件一格。海水為簡單高度動畫，沒有游泳；邊界有柵欄或海岸阻擋。沒有戰鬥、體力、製作、隨機地圖或正式存檔整合。

結果只在本機完成時印出：`schema_version`、`completed`、`items[{item_id, quantity}]`。目前 ID 是原型專用 ID，未宣稱對應正式遊戲物品；整合前需由遊戲內容表明確映射。

## 美術與驗收

這版是可操作的低多邊形美術樣板，不是已確認的最終美術。先用手機評估尺寸、旋轉遮擋與操作，再擴充資產。
Noto Sans CJK TC 字體來自 Noto 專案，授權見 `assets/OFL.txt`；其餘模型與材質由此專案程式產生。

驗證紀錄見 `VALIDATION.md`。接回 Flutter 前仍需獨立驗證引擎嵌入、返回／暫停、遊戲設定傳遞與資料交換。
