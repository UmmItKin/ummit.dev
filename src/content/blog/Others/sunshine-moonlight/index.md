---
title: "純內網、零 VNC、強制加密：用 Sunshine + Moonlight 取代 NetBird / RustDesk 遠端控 Arch Linux 與手機"
description: "從評估 NetBird、Tailscale、RustDesk 到改用 Sunshine + Moonlight 的完整紀錄，包含 Arch Linux 最新官方 repo 安裝、強制內網加密設定（避開 WAN Encryption 陷阱）與手機配對教學。"
date: 2027-01-02
draft: false
tag: "Arch Linux, Sunshine, Moonlight, Remote Desktop, Self-Hosted, LAN, Security"
lang: zh-TW
---

原本想找一個 Tailscale / NetBird / RustDesk 的替代方案來做遠端控制，需求很單純：安全、有端對端加密（E2EE）。

把需求收斂後，實際要做的只有這幾件事：

- 純內網（Internal to Internal），不經外網
- 不要 VNC
- 強制加密
- 看畫面與控制滑鼠鍵盤（多台 Arch Linux 與手機控制）

在這個前提下，架構可以簡單很多。這篇記錄為什麼放棄 VPN 控制面與 RustDesk，以及在 Arch Linux 上用 Sunshine + Moonlight 實測的步驟，還有兩個容易踩到的加密設定陷阱。

![Sunshine 與 Moonlight 基本分工](./images/01-sunshine-moonlight-overview.png)

---

## 為什麼最後選 Sunshine + Moonlight？

| 方案 | 結論 | 原因 |
| --- | --- | --- |
| NetBird / Tailscale / Headscale | 不需要 | 底層都是 WireGuard，純內網互控還要多維護控制面或外部中繼，過度設計 |
| RustDesk（Direct IP） | 不符合 | Direct IP 模式預設不加密（明文）；純內網要 E2EE 得另外自架 `hbbs`/`hbbr`（加 `-k _`） |
| VNC over SSH | 跳過 | 雖然有 SSH 隧道加密，但目標是不開任何 VNC 協定 |
| Sunshine + Moonlight | **採用** | 零中央伺服器、原生憑證配對與 AES-GCM 串流加密、低延遲，支援 Arch 與手機 |

### 角色分工

不需要每台機器都裝整套，按用途分開最乾淨：

| 裝置 | 角色 | 需要安裝 |
| --- | --- | --- |
| 主力 Arch（PC1） | 控制 + 被控 | `sunshine` + `moonlight-qt` |
| 其他 Arch 機 | 只做被控 | `sunshine` |
| 手機（iOS / Android） | 只做控制 | 官方 Moonlight App |

> 如果 PC1 預計重裝系統，重裝前只要備份 `~/.ssh/`。Moonlight / Sunshine 重裝後重新配一次 PIN 只需幾十秒，不用特地搬舊憑證；記得在被控機後台 Unpair 舊紀錄就好。

---

## 步驟一：在 Arch Linux 安裝並啟動 Sunshine

對照 LizardByte 最新官方文件，Arch Linux 優先使用官方 `pacman-repo`，預編譯包已內建 CUDA 支援（NVIDIA 用戶不必另裝 CUDA Toolkit）。

### 1. 加入 `[lizardbyte]` repo

先到 [LizardByte/pacman-repo](https://github.com/LizardByte/pacman-repo) 核對來源，再用 `sudo nano /etc/pacman.conf` 在檔案最底加入：

```ini
[lizardbyte]
SigLevel = Optional
Server = https://github.com/LizardByte/pacman-repo/releases/latest/download
```

> 安全提醒：`SigLevel = Optional` 代表該 repo 套件未經 Arch 官方金鑰簽署。如果你的安全策略不接受未簽署第三方 repo，可改由 AUR 審閱 `PKGBUILD` 自行編譯（NVIDIA 用戶自編前須先裝 `cuda`）。

### 2. 安裝 Sunshine（被控端）與 Moonlight（控制端）

```bash
# 被控端（所有要被遠端控制的 Arch 機）
sudo pacman -Syu
sudo pacman -S lizardbyte/sunshine

# 控制端（只有需要主動控制別台機器的 Arch 才裝）
sudo pacman -S moonlight-qt
```

### 3. 啟動 systemd user service

最新版的 systemd 服務名稱已從 `sunshine.service` 改為 `app-dev.lizardbyte.app.Sunshine`（官方文件說明是為了提升 XDG Desktop Portal 相容性）：

```bash
systemctl --user --now enable app-dev.lizardbyte.app.Sunshine
systemctl --user status app-dev.lizardbyte.app.Sunshine
```

> 不要用 `sudo` 執行 `systemctl --user`。另外，實測新版官方套件啟動後可直接連線使用，不需要像舊教學那樣一開始就手動寫 `60-sunshine.rules` 或跑 `setcap`；真的遇到輸入沒反應或擷取失敗，再看文末排錯就好。

---

## 步驟二：初始化後台與開啟強制加密

啟動成功後，打開 `https://localhost:47990`（如果從另一台機器設定，先開 SSH 隧道：`ssh -L 47990:127.0.0.1:47990 <user>@<host-ip>`）。

首次進入會看到歡迎頁面，建立管理員帳號與強密碼後登入：

![Sunshine 首次啟動初始化畫面](./images/02-sunshine-welcome.jpg)

登入後到 **Configuration → Network**，有兩個設定要注意：

### 1. 開啟強制內網加密：`LAN Encryption Mode`

預設是 `Disabled (default)`（完全不加密）。新版 UI 把舊稱的 `Mandatory` 改名為 `Required for all clients`，改選這一項：

![LAN Encryption Mode 下拉選單，應選擇 Required for all clients](./images/03-lan-encryption-mode.png)

### 2. 別被 `WAN Encryption Mode` 的 `Disabled` 騙了

很多人只用內網，會直覺把 `WAN Encryption Mode` 調成 `Disabled`，以為這樣是「關閉外網」。其實不是。

`Disabled` 的意思是「有人從外網連入時不使用加密」，不是關閉外網連線。這項也應該維持 `Required for all clients`：

![WAN Encryption Mode 下拉選單，保持 Required for all clients](./images/04-wan-encryption-mode.png)

改完拉到最底按 **Save** → **Apply**，設定才會生效。

### 真正做到「只限區網（Disable WAN）」的方法

要讓外網連不進來，檢查這 4 件事：

1. Configuration → Network → `UPnP`：確認為 Disabled（預設已關，不會自動向路由器要求開埠）。
2. `Address Family`：維持 `ipv4`（避免機器有公網 IPv6 時被外部直接連入，除非防火牆已擋掉 IPv6）。
3. `Origin Web UI Allowed`：維持 `pc`（管理後台連區網其他裝置都不開放）。
4. Router 不做任何 Port Forwarding（不轉發 `47984–48010`）。

如果有啟用主機防火牆（或同區網有不信任設備），只放行自己控制端的固定內網 IP（不要開放 `47990`）：

```bash
# 以 ufw 為例，PC1 與手機 IP 各執行一次
sudo ufw allow from <信任IP> to any port 47984,47989,48010 proto tcp
sudo ufw allow from <信任IP> to any port 47998:48000 proto udp
```

---

## 步驟三：手機與 PC 配對連線

### 找不到主機時：直接手動加 IP

Moonlight 自動搜尋依賴區網廣播，常會搜不到。先在被控機查內網 IP（挑 `192.168.x.x` 或 `10.x.x.x`，別拿 `docker` 或 VPN 介面的 IP）：

```bash
ip -br a
```

1. 打開 **Moonlight**（確保手機與被控機連到同一個家裡的 Wi-Fi；如果任何一邊有開 VPN，先關掉或確認允許區網直連）。
2. 點右上角 `+` 手動輸入被控機內網 IP。
3. 點擊出現的主機圖示，記下 4 位數 PIN。
4. 回到被控機 Sunshine 後台 → 上方 **PIN** 分頁 → 輸入 PIN 與裝置名稱 → **Send**。
5. 回到 Moonlight 點 **Desktop** 就能看到畫面與操作滑鼠鍵盤。

### 防止日後斷線

- 手機連家裡 Wi-Fi 時，關閉「私密 Wi-Fi 位址／隨機 MAC」。
- 在 Router 幫所有被控機、PC1 與手機設定 DHCP 固定內網 IP。
- 手機日後若遺失或換機，記得到每台被控機的 Sunshine 後台把舊裝置 **Unpair**。

---

## 常用操作與熱鍵

- 手機 Moonlight：建議到設定把操控改成 **Trackpad（觸控板模式）**；三隻手指同時點一下螢幕可叫出或隱藏虛擬鍵盤。
- 桌面 Moonlight / Sunshine 熱鍵：
  - `Ctrl + Alt + Shift + Z`：釋放／鎖回滑鼠鍵盤
  - `Ctrl + Alt + Shift + X`：視窗／全螢幕切換
  - `Ctrl + Alt + Shift + N`：顯示／隱藏遠端游標
  - `Ctrl + Alt + Shift + F1~F12`：切換多螢幕
  - `Ctrl + Alt + Shift + Q`：斷線（不關閉被控端桌面）

---

## 出問題才需要補做（排錯速查）

- Android 三指點螢幕叫不出鍵盤：常與系統「三指截圖」手勢衝突，到手機系統設定關閉三指截圖即可。
- 有畫面但滑鼠／鍵盤沒反應：先查 log：
  ```bash
  journalctl --user -u app-dev.lizardbyte.app.Sunshine -n 50 | grep -iE 'input|uinput|keyboard|permission'
  ```
  如果出現權限錯誤，執行 `sudo usermod -aG input "$USER"` 後登出再登入。
- 無實體螢幕（headless）黑畫面：插一顆 HDMI/DP 虛擬螢幕欺騙器，或用桌面環境指令建立虛擬輸出（例如 Hyprland：`hyprctl output create headless`）。
- Wayland 擷取報 DRM/KMS 權限錯誤：先用 `getcap "$(readlink -f "$(command -v sunshine)")"` 檢查；缺少 `cap_sys_admin` 才補跑 `sudo setcap cap_sys_admin+p "$(readlink -f "$(command -v sunshine)")"`。
- 手動加 IP 仍顯示離線：確認沒有連到 Guest Wi-Fi（隔離裝置互連）、沒有 VPN 擋區網，並檢查主機防火牆規則。
