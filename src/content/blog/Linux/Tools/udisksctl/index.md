---
title: "Safely Mount and Unmount LUKS External Drives with udisksctl"
description: "Mount, unmount, lock, and power off a LUKS-encrypted external drive on Linux with udisksctl."
date: 2027-01-02T14:02:05+0800
tag: "Linux, Arch Linux, LUKS, udisksctl, Mounting"
lang: en-US
---

Working with a LUKS-encrypted external drive in a Linux terminal trips people up because the drive has two separate layers: the encrypted partition and the unlocked virtual device. Passing the wrong path to `udisksctl` throws an error.

These notes cover the drive layout and the full mount and safe-removal sequence on Arch Linux.

## Drive Structure

Run `lsblk` on an unlocked encrypted drive and you get three layers (example from a 4.5TB external drive):

```text
sdb                  (physical disk: power-off)
└─sdb1               (encrypted partition: unlock and lock)
  └─luks-<UUID>      (unlocked virtual device: mount and unmount)
```

## Commands

Run `lsblk` first to confirm your drive letter (this example uses `sdb` and `sdb1`). Device letters can shift to `sdc` after you unplug and reconnect, so always check before running commands.

### Unlock and Mount

Run these two commands in order. The first prompts for your LUKS passphrase and prints the `/dev/mapper/luks-<UUID>` path to pass to `mount`:

```bash
udisksctl unlock -b /dev/sdb1
udisksctl mount -b /dev/mapper/luks-<UUID>
```

### Unmount, Lock, and Power Off

Before pulling the USB cable, run these four commands in order to leave the drive directory, unmount the filesystem, lock the encrypted container, and power off the disk:

```bash
cd ~
udisksctl unmount -b /dev/mapper/luks-<UUID>
udisksctl lock -b /dev/sdb1
udisksctl power-off -b /dev/sdb
```

Run `lsblk` once after `power-off` to confirm the drive has disappeared from the list before you unplug it.
