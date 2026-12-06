---
title: "Hyprland 視窗邊框錯位、Google Meet 彈窗干擾與螢幕分享卡頓完整修復指南"
description: "解決 Hyprland 0.57（Lua 設定）下 Proton VPN 與 Zoom 邊框比視窗大、Google Meet 自動子母畫面與分享橫幅干擾、超過兩個視窗自動切換空 Workspace，以及螢幕分享選擇器重複彈出與掉幀問題。"
date: 2026-12-06T12:48:00+08:00
lastmod: 2026-12-07T00:56:00+08:00
draft: false
tag: "Hyprland, Wayland, Lua, Proton VPN, Zoom, Google Meet, Brave, PipeWire, xdg-desktop-portal-hyprland, Vesktop"
lang: zh-TW
---

在日常使用 **Hyprland 0.57（Lua 設定檔 `hyprland.lua`）** 搭配 Proton VPN、Zoom 與 Brave（Google Meet）時，很容易遇到幾個非常影響開會體驗的小問題：

1. **Proton VPN / Zoom 的 Hyprland 邊框比實際視窗還大**，視窗只縮在左上角。
2. **Google Meet 每次切換分頁就自動彈出子母畫面（Auto PiP）**。
3. **螢幕分享時頂部的 `is sharing your screen.` 橫幅擋在畫面上**，還會被一起分享出去。
4. **一個 Workspace 開超過 2 個視窗太擠**，希望第 3 個視窗自動開到新的空白 Workspace。
5. **按分享螢幕時 `Select what to share` 連續彈出好幾次**，且對方看螢幕分享畫面一頓一頓的。
6. **Vesktop 無法在 Wayland 直播 / 一直卡在 `DTLS Connecting` 黑畫面**。
7. **`SUPER + C` 關掉最後一個視窗後留在空 Workspace**，希望能自動跳回上一個有視窗的 Workspace。

這篇文章整理這七個問題的成因與完整解法。

---

## 環境資訊

- **WM / Compositor**：Hyprland `0.57.2`（使用新版 Lua 設定 `~/.config/hypr/hyprland.lua`）
- **Portal**：`xdg-desktop-portal-hyprland` + PipeWire
- **瀏覽器**：Brave（Wayland）

---

## 1. 修復 Proton VPN 與 Zoom 邊框比視窗還大的問題

### 原因

這並不是 Hyprland 邊框壞掉，而是 **Tiling（平鋪）與固定尺寸視窗的衝突**。

像 **Proton VPN**（GTK 固定尺寸視窗）與 **Zoom**（登入視窗、彈出選單、分享工具列）會拒絕被平鋪視窗管理器強行拉大。Hyprland 仍會把整個 Tile 的範圍畫上邊框，但 App 本身只願意在左上角繪製自己的固定大小，導致邊框內出現一大塊空白。

### 解法

先透過 `.desktop` 檔或 `hyprctl clients` 確認實際的 `class` 名稱：

```bash
hyprctl clients | grep -E "class:|title:"
```

接著在 `~/.config/hypr/hyprland/windowrules.lua` 加入規則，讓這類固定尺寸與彈窗型 App 預設以 **浮動（floating）** 開啟，並移除 Zoom 懸浮工具列的邊框與陰影：

```lua
-- ~/.config/hypr/hyprland/windowrules.lua

-- 固定尺寸與多彈窗 App：改為浮動，避免 Hyprland 強制拉出過大的平鋪邊框
hl.window_rule({
    name = "protonvpn-float",
    match = {
        class = "^(protonvpn-app|proton\\.vpn\\.app\\.gtk)$",
    },
    float = true,
    center = true,
})

hl.window_rule({
    name = "zoom-float",
    match = {
        class = "^(zoom|Zoom Workplace)$",
    },
    float = true,
})

hl.window_rule({
    name = "zoom-overlays",
    match = {
        class = "^(zoom|Zoom Workplace)$",
        title = "^(as_toolbar|menu window|cpt_frame_xcb_window)$",
    },
    float = true,
    border_size = 0,
    no_shadow = true,
})
```

並在 `~/.config/hypr/hyprland.lua` 載入這個模組：

```lua
require("hyprland.windowrules")
```

---

## 2. 關掉 Google Meet 切換分頁自動彈出的子母畫面

### 原因

Chromium / Brave 支援 **Document Picture-in-Picture**，Google Meet 預設會在你離開會議分頁時自動彈出一個小視窗。

### 解法 A：在 Brave 徹底關閉（最推薦）

任選以下一種方式即可：

1. **整個瀏覽器永久關閉**：在網址列前往 `brave://settings/content/autoPictureInPicture`，選擇 **「不允許網站自動進入子母畫面」**。
2. **只針對 Google Meet 關閉**：點擊網址列 `meet.google.com` 左側的設定圖示 → **網站設定** → **自動子母畫面** 改為 **封鎖**。
3. **在 Google Meet 會議設定關閉**：點擊會議底部 **`⋮` → 設定 → 一般** → 關閉 **「切換分頁時自動開啟子母畫面」**。

### 解法 B：Hyprland 端的防禦規則

即使其他網站手動開了子母畫面，也可以讓它在 Hyprland 裡安靜浮動、不搶鍵盤焦點也不破壞平鋪排版：

```lua
hl.window_rule({
    name = "browser-pip",
    match = {
        title = "^(Picture-in-Picture|Picture in picture)$",
    },
    float = true,
    pin = true,
    no_initial_focus = true,
})

hl.window_rule({
    name = "google-meet-pip",
    match = {
        class = "^(brave-browser|chromium|google-chrome)$",
        title = "^Meet [-–] [a-z]{3}-[a-z]{4}-[a-z]{3}$",
    },
    float = true,
    pin = true,
    no_initial_focus = true,
})
```

> 正則 `^Meet [-–] [a-z]{3}-[a-z]{4}-[a-z]{3}$` 只會比對彈出的獨立 PiP 視窗，不會誤傷結尾帶有 ` - Brave` 的主瀏覽器視窗。

---

## 3. 自動隱藏 `is sharing your screen.` 分享提示橫幅

### 原因

Brave 分享螢幕時會建立一個沒有 `class`、標題為 `<domain> is sharing your screen.` 的浮動視窗。在 Hyprland 下不僅會套上圓角與背景模糊，還會一直浮在畫面上方並被錄進分享畫面裡。

### 解法

直接用 `window_rule` 把它靜音送到隱藏的 Special Workspace（`special:sharing silent`）。這樣視窗仍保持開啟、**不會中斷螢幕分享**，但畫面上完全看不到它：

```lua
hl.window_rule({
    name = "browser-sharing-bar",
    match = {
        title = ".* is sharing (your screen|a window|a tab)\\.$",
    },
    workspace = "special:sharing silent",
    float = true,
    no_initial_focus = true,
    no_blur = true,
    border_size = 0,
    no_shadow = true,
})
```

要停止分享時，直接在 Google Meet 頁面點「停止分享螢幕畫面」即可。

---

## 4. Workspace 超過 2 個視窗時，自動切換到未使用的 Workspace

### 做法

Hyprland 的 Lua API 原生提供 `hl.on("window.open", ...)` 事件，不需要另外寫 `socat` 或外部背景腳本。

在 `~/.config/hypr/hyprland/windowrules.lua` 底部加上以下程式碼：

```lua
-- 單一 Workspace 已經有 2 個平鋪視窗時，第 3 個平鋪視窗自動移到第一個空白 Workspace 並切換過去
hl.on("window.open", function(w)
    if not w or w.floating or not w.workspace or w.workspace.special then
        return
    end

    local tiled = 0
    for _, win in ipairs(hl.get_workspace_windows(w.workspace.id)) do
        if not win.floating then
            tiled = tiled + 1
        end
    end

    if tiled > 2 then
        hl.dispatch(hl.dsp.window.move({ workspace = "empty", follow = true }))
    end
end)
```

重點設計：

- **只計算平鋪視窗（`not win.floating`）**：浮動視窗（Proton VPN、Zoom 彈窗、檔案選擇器、PiP）不會被算進去，也不會被亂丟到別的 Workspace。
- **忽略 Special Workspace**：避免干擾 scratchpad 或隱藏工作區。
- 如果希望「移過去但畫面留在原本的 Workspace」，把 `follow = true` 改成 `follow = false` 即可。

改完後重載 Hyprland 並確認沒有設定錯誤：

```bash
hyprctl reload && hyprctl configerrors
```

---

## 5. 修復螢幕分享選擇器連續彈出與分享畫面卡頓

### 5.1 為什麼 `Select what to share` 會連續彈 2～3 次？

查看 `xdg-desktop-portal-hyprland` 日誌可以看到：

```bash
journalctl --user -n 30 --no-pager -u xdg-desktop-portal-hyprland
```

Brave 的 WebRTC 在啟動螢幕分享時，會連續建立多個 `webrtc_session` 並請求 `persist_mode = 1`（沿用本次授權）。但 `xdg-desktop-portal-hyprland` 預設沒有自動啟用 restore token，導致出現 `restore data invalid / missing, prompting`，於是同一次分享就會連續跳出好幾次選擇視窗。

### 5.2 為什麼別人看螢幕分享會「卡卡的」？

常見有兩個本機瓶頸：

1. `xdg-desktop-portal-hyprland` 預設 `max_fps = 120`，如果編碼器負荷過重就會持續掉幀。
2. Linux Wayland 上的 Brave 若未啟用硬體編碼（VA-API），會退回 CPU 軟體編碼，分享高解析度畫面時容易卡頓。

### 解法

#### 1. 設定 `~/.config/hypr/xdph.conf`

建立或編輯 `~/.config/hypr/xdph.conf`：

```ini
screencopy {
    allow_token_by_default = true
    max_fps = 30
    force_shm = false
}
```

- `allow_token_by_default = true`：預設勾選記住選擇（restore token），解決選擇器重複彈出。
- `max_fps = 30`：簡報與寫程式最穩定、最省資源；若常分享影片可改為 `60`。
- `force_shm = false`：維持 GPU DMA-BUF 零拷貝，避免改走 CPU 造成卡頓。

儲存後重啟 portal 立即生效：

```bash
systemctl --user restart xdg-desktop-portal-hyprland
```

#### 2. 啟用 Brave 硬體影像編碼（`~/.config/brave-flags.conf`）

編輯 `~/.config/brave-flags.conf`：

```text
--enable-features=AcceleratedVideoEncoder,VaapiIgnoreDriverChecks
```

重開 Brave 後，可前往 `brave://gpu` 確認 **Video Encode** 顯示為 `Hardware accelerated`。

#### 3. 其他網路與會議檢查

- **Google Meet**：點 **`⋮` → 設定 → 視訊 → 傳送解析度（最大）**，確認設為 `720p` 或 `1080p`。
- **VPN**：WebRTC（UDP）走遠端 VPN 節點容易掉封包導致畫面一頓一頓，開會時建議切換到延遲最低的節點或將瀏覽器排除在 VPN 之外。

---

## 6. 修復 Vesktop 在 Wayland 無法直播 / `DTLS Connecting` 黑畫面

### 原因

1. `/usr/bin/vesktop` 預設沒有帶 Wayland flag，Electron 會退回 **XWayland**，導致抓不到 Wayland 視窗或螢幕。
2. 若直播時左下角一直卡在橘色的 **`DTLS Connecting`**，代表 **VPN 干擾了 Discord 的 UDP（DTLS）連線**，握手沒過畫面就會全黑。

### 解法

1. `/usr/bin/vesktop` 啟動腳本會自動讀取 `~/.config/vesktop-flags.conf`，建立該檔案讓 Vesktop 走原生 Wayland + PipeWire：

```text
--ozone-platform-hint=auto
--enable-features=WebRTCPipeWireCapturer
```

2. 若有開啟 `minimizeToTray`，從系統匣右鍵完全結束 Vesktop 再重開。
3. 若仍卡在 `DTLS Connecting`，暫時關閉 VPN（或改用 WireGuard / Split Tunneling 排除 Vesktop）直到左下角變成綠色的 `Voice Connected`。

---

## 7. `SUPER + C` 關閉最後一個視窗後，自動跳回上一個有視窗的 Workspace

### 做法

在 `~/.config/hypr/hyprland/keybinds.lua` 攔截 `SUPER + C`：
- 若當前 Workspace 已經沒有視窗，或關閉最後 1 個視窗後變空，優先切回 `hl.get_last_workspace()`（若仍有視窗），否則切到前一個有視窗的一般 Workspace。
- 若整個系統沒有其他有視窗的 Workspace（只剩這一個），則維持原地不動。

```lua
-- ~/.config/hypr/hyprland/keybinds.lua

local pending_close_ws = nil

local function focus_prev_nonempty(cur_id)
    local last = hl.get_last_workspace()
    if last and last.id ~= cur_id and not last.special and last.windows > 0 then
        hl.dispatch(hl.dsp.focus({ workspace = last.id }))
        return
    end
    local target = nil
    for _, ws in ipairs(hl.get_workspaces()) do
        if ws.id ~= cur_id and not ws.special and ws.windows > 0 then
            if not target or (ws.id < cur_id and (target >= cur_id or ws.id > target)) then
                target = ws.id
            end
        end
    end
    if target then
        hl.dispatch(hl.dsp.focus({ workspace = target }))
    end
end

hl.on("window.close", function(w)
    if pending_close_ws and w and w.workspace and w.workspace.id == pending_close_ws then
        local id = pending_close_ws
        pending_close_ws = nil
        focus_prev_nonempty(id)
    end
end)

bind("Window", mainMod .. " + C", function()
    local ws = hl.get_active_workspace()
    if not ws or ws.special then
        hl.dispatch(hl.dsp.window.close())
        return
    end
    local count = #hl.get_workspace_windows(ws.id)
    if count == 0 then
        focus_prev_nonempty(ws.id)
        return
    end
    pending_close_ws = (count == 1) and ws.id or nil
    hl.dispatch(hl.dsp.window.close())
end, "Close active window")
```

---

## 總結：修改檔案清單

| 檔案路徑 | 用途 |
| :--- | :--- |
| `~/.config/hypr/hyprland.lua` | 載入 `require("hyprland.windowrules")` |
| `~/.config/hypr/hyprland/windowrules.lua` | Proton VPN / Zoom / PiP / 分享橫幅規則 + 超過 2 視窗自動換空 Workspace |
| `~/.config/hypr/hyprland/keybinds.lua` | `SUPER + C` 清空 Workspace 時自動跳回上一個有視窗的 Workspace |
| `~/.config/hypr/xdph.conf` | 啟用 restore token 解決重複彈窗，設定 `max_fps = 30` 與 DMA-BUF |
| `~/.config/brave-flags.conf` | 啟用 Brave VA-API 硬體影像編碼 |
| `~/.config/vesktop-flags.conf` | 強制 Vesktop 走原生 Wayland + PipeWire 螢幕擷取 |
