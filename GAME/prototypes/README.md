# 借我肩膀 v3 灰盒

這是 Shoulder Switch 的獨立驗證場景。問題是 Echo 1 能否載著 Echo 2 走回箱子 A、跳上去並站穩，接著由 Echo 2 從它頭上起跳按 E，開啟限時門。

## 重跑

用 Godot 4.7.2 開啟 `GAME/project.godot`。開啟 `prototypes/shoulder_switch.tscn` 後按 F6，可自由操作。從儲存庫根目錄以腳本重播時，`$Godot` 指向 Godot 的 Windows 主控台執行檔。

```powershell
& $Godot --headless --path GAME --editor --import
& $Godot --path GAME --fixed-fps 60 --script res://prototypes/shoulder_switch_probe.gd
```

腳本以 `A`／`D`／空白鍵／`1`／`2`／`Q`／`F`／`E` 對應的 InputMap 動作錄製、啟動和回放。箱子 A 預放在按鈕正下方，場景沿用原本的角色、箱子、槽位、按鈕和限時門，並採用灰盒用的水平距離與錄製時序。

## 實測

基準為 `4d1e607be74981c01dec6fe33023df392d752cc7`。Godot `4.7.2.stable.official.ed1daf0bf` 在 Windows x64 的 Headless、D3D12 Forward+ 視窗模式結果一致。

| 按鈕離地高度 | 操作 | 結果 |
| --- | --- | --- |
| 240 px（v3 原圖） | Echo 1 載 Echo 2 走、跳到箱子 A，Echo 2 從頭上起跳按 E | 載人、落箱、起跳成功。按鈕未觸發。 |
| 220 px | 重跑同一路線 | 按鈕未觸發。 |
| 185 px | 重跑同一路線，Echo 1 已進入停留 | Echo 2 按 E，限時門開始完整 3.00 秒倒數。 |
| 185 px | 本體只踩箱子 A，或 Echo 2 只踩站在地面的 Echo 1，再跳按 E | 兩組都未觸發按鈕。 |

載人路線的水平位移約 118.51 px。185 px 是正式關卡灰盒可採用的起始值。全關走位、門距、完整 v3 時序、動態接力捷徑與通關仍待整關驗收。
