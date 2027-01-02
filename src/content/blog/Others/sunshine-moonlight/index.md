---
title: "LAN-Only Encrypted Remote Control with Sunshine and Moonlight on Arch Linux"
description: "Replacing NetBird, Tailscale, and RustDesk with Sunshine and Moonlight for encrypted LAN-only remote control on Arch Linux and phones, including the official pacman repo setup, encryption settings, and pairing."
date: 2027-01-02
draft: false
tag: "Arch Linux, Sunshine, Moonlight, Remote Desktop, Self-Hosted, LAN, Security"
lang: en-US
---

I started looking for an alternative to Tailscale, NetBird, and RustDesk with one basic requirement: secure remote control with end-to-end encryption (E2EE).

After narrowing it down, the real requirements were short:

- LAN only (internal to internal), no external traffic
- No VNC
- Forced encryption
- Screen viewing with keyboard and mouse control across multiple Arch Linux machines and a phone

With those constraints, the setup stays much simpler. These notes explain why I skipped VPN control planes and RustDesk, walk through the Arch Linux setup for Sunshine and Moonlight, and flag two encryption settings that are easy to misread.

![Overview of Sunshine host and Moonlight client roles](./images/01-sunshine-moonlight-overview.png)

## Why Sunshine and Moonlight?

| Option | Verdict | Reason |
| --- | --- | --- |
| NetBird / Tailscale / Headscale | Not needed | All built on WireGuard. Maintaining a control plane or external relay for LAN-only access adds unnecessary overhead. |
| RustDesk (Direct IP) | Rejected | Direct IP mode sends traffic unencrypted by default. Encrypted LAN-only use requires self-hosting `hbbs`/`hbbr` with `-k _`. |
| VNC over SSH | Skipped | SSH tunneling encrypts the traffic, but the goal is to avoid running VNC at all. |
| Sunshine + Moonlight | **Chosen** | No central server, certificate-based pairing with AES-GCM stream encryption, low latency, and support for Arch Linux and phones. |

### Role Split

You do not need both packages on every machine. Split them by role:

| Device | Role | Packages |
| --- | --- | --- |
| Main Arch PC (PC1) | Client + Host | `sunshine` + `moonlight-qt` |
| Other Arch machines | Host only | `sunshine` |
| Phone (iOS / Android) | Client only | Official Moonlight app |

> If you plan to reinstall PC1, you only need to back up `~/.ssh/`. Re-pairing Moonlight and Sunshine with a new PIN takes under a minute, so there is no need to migrate old certificates. Remember to unpair the old device entry in each host's web UI.

## Step 1: Install and Start Sunshine on Arch Linux

Per LizardByte's official documentation, Arch Linux should use the official `pacman-repo`. The prebuilt package already includes CUDA support, so NVIDIA users do not need to install the CUDA Toolkit separately.

### 1. Add the `[lizardbyte]` repo

Verify the source at [LizardByte/pacman-repo](https://github.com/LizardByte/pacman-repo), then open `/etc/pacman.conf` with `sudo nano /etc/pacman.conf` and append:

```ini
[lizardbyte]
SigLevel = Optional
Server = https://github.com/LizardByte/pacman-repo/releases/latest/download
```

> Security note: `SigLevel = Optional` means packages from this repo are not signed by official Arch keys. If your policy forbids unsigned third-party repos, review the `PKGBUILD` on the AUR and build it yourself (NVIDIA users must install `cuda` first).

### 2. Install Sunshine (host) and Moonlight (client)

```bash
# Host (every Arch machine you want to control)
sudo pacman -Syu
sudo pacman -S lizardbyte/sunshine

# Client (only Arch machines used to control others)
sudo pacman -S moonlight-qt
```

### 3. Start the systemd user service

Recent versions renamed the service from `sunshine.service` to `app-dev.lizardbyte.app.Sunshine` for better XDG Desktop Portal compatibility:

```bash
systemctl --user --now enable app-dev.lizardbyte.app.Sunshine
systemctl --user status app-dev.lizardbyte.app.Sunshine
```

> Do not run `systemctl --user` with `sudo`. In testing, the current official package works right after startup without manually adding `60-sunshine.rules` or running `setcap` like older guides suggest. Only troubleshoot those if input or capture fails (see the end of this post).

## Step 2: Set Up the Web UI and Enforce Encryption

Open `https://localhost:47990`. If you are configuring the host from another machine, forward the port over SSH first: `ssh -L 47990:127.0.0.1:47990 <user>@<host-ip>`.

On first launch, create an admin username and a strong password, then log in:

![Sunshine first-run welcome screen](./images/02-sunshine-welcome.jpg)

Go to **Configuration → Network** and check two settings.

### 1. Enable LAN encryption (`LAN Encryption Mode`)

The default is `Disabled (default)`, which sends LAN streams unencrypted. Current builds renamed the old `Mandatory` option to `Required for all clients`. Select that option:

![LAN Encryption Mode dropdown; select Required for all clients](./images/03-lan-encryption-mode.png)

### 2. Do not set `WAN Encryption Mode` to `Disabled`

If you only use a LAN, it is tempting to set `WAN Encryption Mode` to `Disabled` thinking it turns off external access. It does not.

`Disabled` means external connections are allowed without encryption. Keep this option set to `Required for all clients` as well:

![WAN Encryption Mode dropdown; keep Required for all clients](./images/04-wan-encryption-mode.png)

Scroll to the bottom and click **Save**, then **Apply**.

### How to Actually Restrict Access to the LAN

Check these four items to block external connections:

1. Configuration → Network → `UPnP`: Confirm it is Disabled (off by default, so Sunshine will not ask your router to open ports).
2. `Address Family`: Keep `ipv4` so a public IPv6 address cannot accept direct external connections unless your firewall already blocks IPv6.
3. `Origin Web UI Allowed`: Keep `pc` so the web UI stays closed even to other LAN devices.
4. Router: Do not add any port forwarding rules for `47984-48010`.

If you run a host firewall or share your LAN with untrusted devices, allow only the static LAN IPs of your clients. Never open port `47990`:

```bash
# Example using ufw; run once for PC1 and once for your phone's IP
sudo ufw allow from <trusted-ip> to any port 47984,47989,48010 proto tcp
sudo ufw allow from <trusted-ip> to any port 47998:48000 proto udp
```

## Step 3: Pair Your Phone and PC

### Add the Host by IP

Moonlight auto-discovery relies on LAN broadcasts and often misses hosts. Check the host's LAN IP first (use a `192.168.x.x` or `10.x.x.x` address, not a `docker` or VPN interface):

```bash
ip -br a
```

1. Open **Moonlight** (make sure the phone and host are on the same home Wi-Fi; turn off any VPN or allow LAN access).
2. Tap `+` in the top-right corner and enter the host's LAN IP.
3. Tap the host icon and note the 4-digit PIN.
4. In the host's Sunshine web UI, open the **PIN** tab, enter the PIN and a device name, and click **Send**.
5. Back in Moonlight, tap **Desktop** to connect.

### Prevent Future Disconnects

- Turn off private Wi-Fi address / randomized MAC on your phone for your home Wi-Fi network.
- Assign static DHCP leases in your router for every host, PC1, and your phone.
- If you lose or replace your phone, click **Unpair** for the old entry on each host.

## Controls and Hotkeys

- Mobile Moonlight: Switch input to **Trackpad** mode in settings. Tap the screen with three fingers at once to toggle the on-screen keyboard.
- Desktop Moonlight hotkeys:
  - `Ctrl + Alt + Shift + Z`: release or grab mouse and keyboard
  - `Ctrl + Alt + Shift + X`: toggle windowed and fullscreen
  - `Ctrl + Alt + Shift + N`: show or hide the remote cursor
  - `Ctrl + Alt + Shift + F1~F12`: switch monitors
  - `Ctrl + Alt + Shift + Q`: disconnect without closing the host desktop

## Troubleshooting (Only If Needed)

- **Three-finger tap does not open the keyboard on Android**: It often conflicts with the system three-finger screenshot gesture. Turn that gesture off in Android settings.
- **Video works, mouse or keyboard does not**: Check the logs first:
  ```bash
  journalctl --user -u app-dev.lizardbyte.app.Sunshine -n 50 | grep -iE 'input|uinput|keyboard|permission'
  ```
  If you see a permission error, run `sudo usermod -aG input "$USER"`, then log out and back in.
- **Black screen on a headless host**: Plug in an HDMI or DisplayPort dummy plug, or create a virtual display from your compositor (for example on Hyprland: `hyprctl output create headless`).
- **Wayland DRM/KMS permission error**: Run `getcap "$(readlink -f "$(command -v sunshine)")"`. Only if `cap_sys_admin` is missing, run `sudo setcap cap_sys_admin+p "$(readlink -f "$(command -v sunshine)")"`.
- **Host still shows offline after adding its IP**: Confirm neither device is on a guest Wi-Fi network (client isolation), no VPN is blocking LAN traffic, and your firewall rules match the client IP.
