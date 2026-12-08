# Plan: remove Windows and give the space to Linux

Disk: `/dev/nvme0n1`, 476.9 GiB, GPT.

## Current layout (physical order)

| #   | Name (PARTLABEL) | Size     | Content                         | Mount / mapper                                   | Fate                     |
|-----|------------------|----------|---------------------------------|--------------------------------------------------|--------------------------|
| p1  | EFI              | 260 MiB  | vfat "SYSTEM"                   | `/efi` (GRUB, kernel, initramfs)                 | **KEEP** (optionally grow) |
| p2  | MSR              | 16 MiB   | Microsoft reserved              | –                                                | delete                   |
| p3  | Basic data (C:)  | 87.2 GiB | BitLocker, Windows 11           | –                                                | delete                   |
| p5  | Root             | 43.7 GiB | ext4 (84% used)                 | `/`                                              | move left + grow         |
| p6  | Var              | 25 GiB   | LUKS → ext4 (22%)               | `cvar` → `/var`                                  | untouched                |
| p7  | Home             | 39 GiB   | LUKS → ext4 (94%)               | `chome` → `/home`                                | grow                     |
| p8  | Opt              | 10 GiB   | ext4 (34%)                      | `/opt`                                           | move right               |
| p9  | LData            | 50 GiB   | LUKS → ext4 (63%)               | `cLData` → `/mnt/internal/LinuxData`             | move right + grow        |
| p10 | WData (D:)       | 212.4 GiB| BitLocker → NTFS, **122 GiB of data** | `bSharedData` → `/mnt/internal/SharedData` | back up, then delete     |
| p11 | LSwap            | 8.1 GiB  | swap                            | `[SWAP]`                                         | untouched (optionally grow) |
| p4  | WinRE            | 1.4 GiB  | Windows recovery                | –                                                | delete (can't reinstall Windows, see the end) |

```
EFI | MSR | Win C: 87G | Root 44G | Var 25G | Home 39G | Opt 10G | LData 50G | Win D: 212G | Swap 8G | WinRE 1.4G
      \_____ gap A ____/                                           \__ gap B __/                \_ gap C _/
```

- **Gap A (~87 GiB)** is in front of Root. Root can only use it by moving its start left, so this step has to be done offline in GParted.
- **Gap B (~212 GiB)** comes after LData. Home only gets part of it if Opt and LData are first moved right by that amount.
- **Gap C (1.4 GiB)** comes after Swap. Leave it empty, or grow Swap into it.

## Target layout (example: adjust the sizes as you like)

| Partition | Before   | After       | Notes                                                   |
|-----------|----------|-------------|---------------------------------------------------------|
| EFI       | 260 MiB  | 1 GiB       | optional, leaves room for kernels and initramfs         |
| Root      | 43.7 GiB | ~130 GiB    | takes all of gap A                                      |
| Var       | 25 GiB   | 25 GiB      |                                                         |
| Home      | 39 GiB   | ~99 GiB     | **H = 60 GiB** taken from gap B                         |
| Opt       | 10 GiB   | 10 GiB      | shifted right by H                                      |
| LData     | 50 GiB   | ~202 GiB    | shifted right by H, then grown up to Swap; also receives SharedData |
| Swap      | 8.1 GiB  | 8.1 / 9.5 GiB | optional grow into gap C                              |

## Things in the current config that affect this plan

1. **Home and Var unlock with a keyfile stored on LData** (`/mnt/internal/LinuxData/tada/keyfile`), and this plan moves LData. If LData gets damaged, `/home` and `/var` can't be unlocked either. Before you start, check that both also accept a passphrase, back up the keyfile, and back up the LUKS headers (Phase 0).
2. **crypttab and the swap entry in fstab refer to devices by `/dev/nvme0n1pN`.** GParted doesn't renumber partitions when you delete others, so these entries keep working. Still, don't use fdisk's "fix partition order", and don't create new partitions, because a new one would take a freed number such as p2.
3. **The `# /dev/nvme0n1pN` comments in fstab are out of date.** For example, the line with `# /dev/nvme0n1p9` above it is really `/opt` on p8. Identify partitions by the GParted **Name** column (Root, Var, Home, Opt, LData, WData, LSwap), not by those comments.
4. **`bSharedData` is in both crypttab and fstab**, unlocked with `/mnt/internal/LinuxData/tada/bitlocker_d.txt`. Remove both entries before deleting p10. Otherwise every boot waits about 90 s for a device that no longer exists.
5. **Your XDG folders and the `MDIR_*` variables point into SharedData** (`MDIR_GLOBAL_DATA=/mnt/internal/SharedData`), and so do paths saved by Kdenlive, Krita, Okular, OBS, K3b and the Samba share `[vmshare]`. The restored data has to show up at exactly `/mnt/internal/SharedData` again, which is why Phase 2 uses a bind mount rather than a symlink. While the folders are missing, `xdg-user-dirs-update` may reset `user-dirs.dirs` to `$HOME` at login. That's harmless: once the data is back, run `~/bin/generate_config.sh` to regenerate it.

Checked, no action needed:
- No hibernation (no `resume=` on the kernel command line, no `resume` hook), so recreating swap is safe.
- Root isn't encrypted and the initramfs has no `encrypt`/`sd-encrypt` hook. `/etc/crypttab` is handled by systemd after root is mounted, so neither the initramfs nor GRUB needs any change. Root keeps its UUID when moved, and `root=UUID=50c901b6-…` stays valid.
- Secure Boot is off, so copying `grubx64.efi` over the fallback loader works.
- Moving a LUKS partition doesn't change its UUID or its partition number, so `cLData`/`chome`/`cvar` and the paths under `/mnt/internal/LinuxData` (Mathematica, spicetify) keep working.

---

## Phase 0: preparation (in Arch, booted normally)

You need an external drive with at least ~200 GiB free, preferably formatted ext4.

```sh
BK=/run/media/simone/BACKUP        # adjust to wherever the external drive is mounted
```

- [ ] **Back up D: (this is the only copy of that data once p10 is deleted)**
  ```sh
  rsync -a --info=progress2 /mnt/internal/SharedData/ "$BK/SharedData/"
  ```
- [ ] **Back up LData** (it includes `tada/keyfile` and the BitLocker key) **and Home**
  ```sh
  sudo rsync -aHAX --info=progress2 /mnt/internal/LinuxData/ "$BK/LinuxData/"
  sudo rsync -aHAX --info=progress2 /home/ "$BK/home/"
  ```
- [ ] **Back up the LUKS headers**
  ```sh
  for p in 6 7 9; do
    sudo cryptsetup luksHeaderBackup /dev/nvme0n1p$p --header-backup-file "$BK/luks-header-p$p.img"
  done
  ```
- [x] **Check that Home and Var accept a passphrase** (so a broken keyfile can't lock you out). *Done 2026-12-08: both OK.*
  ```sh
  sudo cryptsetup open --test-passphrase /dev/nvme0n1p7 && echo home-ok
  sudo cryptsetup open --test-passphrase /dev/nvme0n1p6 && echo var-ok
  # If one of them has no passphrase, add one using the keyfile:
  sudo cryptsetup luksAddKey /dev/nvme0n1p7 --key-file /mnt/internal/LinuxData/tada/keyfile
  sudo cryptsetup luksAddKey /dev/nvme0n1p6 --key-file /mnt/internal/LinuxData/tada/keyfile
  ```
- [x] **Check the LUKS headers** (version, keyslots, data segment). *Done 2026-12-08: all three are LUKS2 with `(whole device)` segments. Var has 2 keyslots, Home 3, LData 1.*
  ```sh
  for p in 6 7 9; do echo "== p$p"; sudo cryptsetup luksDump /dev/nvme0n1p$p \
    | grep -E '^Version|^Data segments|^\s+length|^\s+[0-9]+: luks2|^Key Slot [0-7]: ENABLED'; done
  ```
  The data segment `length` should be `(whole device)`. Otherwise `cryptsetup resize` in Phase 2 needs an explicit `--size`.
- [ ] *(Optional)* **Add a second passphrase to LData.** It has only one keyslot, and it holds the keyfile for Home and Var. The header backup covers a damaged header but not a forgotten passphrase:
  `sudo cryptsetup luksAddKey /dev/nvme0n1p9` (keep the new passphrase in your password manager).
- [ ] **Spot-check the backup** (open a few files and compare sizes with `du -sh`).
- [ ] **Remove D: from the boot config**
  - `/etc/crypttab`: delete or comment out
    `bSharedData    /dev/nvme0n1p10    /mnt/internal/LinuxData/tada/bitlocker_d.txt bitlk`
  - `/etc/fstab`: delete or comment out the `/dev/mapper/bSharedData ... /mnt/internal/SharedData ntfs3 ...` line
- [ ] *(Optional, extra safety)* Switch the crypttab entries to `UUID=`. The LUKS UUID is stored in the LUKS header, so it doesn't change when a partition moves.
  These are the current UUIDs (from `lsblk -o NAME,UUID`):
  ```
  cLData  UUID=d550f7dd-a8b1-4b17-bc10-0c509f53259d  none                                   luks,timeout=30
  chome   UUID=436912ff-ad50-49ed-ad2f-6d5bd4ce381e  /mnt/internal/LinuxData/tada/keyfile   luks,timeout=30
  cvar    UUID=91b703c2-cb63-4b06-8867-575724ec9204  /mnt/internal/LinuxData/tada/keyfile   luks,timeout=30
  ```
  `/etc/crypttab.pacnew` is only the package's stock template, so you can delete it.
- [ ] Write GParted Live to a USB stick.
- [ ] Copy this file to your phone, or print it, so you can follow it from the live session.

## Phase 1: GParted Live (offline)

Keep the laptop plugged in and leave "Align to: MiB" on (the default). GParted queues all operations and runs them only when you click Apply.

- [ ] **Delete** MSR (p2), Basic data C: (p3), WinRE (p4) and WData D: (p10).
  **Do not touch p1 (EFI / "SYSTEM").**
- [ ] *(Optional)* **Grow EFI (p1)** to 1 GiB into the start of gap A.
- [ ] **Root (p5)** → Resize/Move: drag the left edge all the way left, so that "Free space preceding" is 0.
      Root (ext4, unencrypted) moves and grows in a single operation.
- [ ] **LData (p9)** → Resize/Move: keep the size the same and set "Free space preceding" = **H** (e.g. 60 GiB).
      Move it while it's still **locked**. GParted moves a locked LUKS partition as a raw copy and doesn't need to unlock it.
- [ ] **Opt (p8)** → Resize/Move: keep the size the same and set "Free space preceding" = **H**.
- [ ] **Apply**, and don't interrupt it. Most of the time goes into copying Root (~34 GiB) and LData (50 GiB).
- [ ] When it finishes you should have: a gap of H after Home, ~152 GiB free after LData, and 1.4 GiB free after Swap.

Home and LData get grown in Phase 2 rather than here. GParted can only resize a LUKS partition when it's unlocked, and Home unlocks with a keyfile that lives on LData. Once Arch is running, both are already unlocked and can be grown while mounted.

## Phase 2: back in Arch (grow while mounted, then clean up)

- [ ] Boot normally and check that everything mounted: `lsblk -f`, `findmnt`, `df -h`.
      If you grew EFI, check that its UUID is still `58AA-446F`. If it changed, update fstab.
- [ ] **Grow Home** into the H gap:
  ```sh
  sudo pacman -S --needed cloud-guest-utils         # provides growpart
  sudo growpart /dev/nvme0n1 7                      # grows p7 up to the start of Opt
  sudo cryptsetup resize chome --key-file /mnt/internal/LinuxData/tada/keyfile
  sudo resize2fs /dev/mapper/chome
  ```
- [ ] **Grow LData** up to Swap:
  ```sh
  sudo growpart /dev/nvme0n1 9
  sudo cryptsetup resize cLData                     # asks for the LData passphrase
  sudo resize2fs /dev/mapper/cLData
  ```
  (If you'd rather not use growpart: run `sudo parted /dev/nvme0n1 unit s print free`, then
  `sudo parted /dev/nvme0n1 resizepart 7 <OptStart-1>s` and `... resizepart 9 <SwapStart-1>s`.)
- [ ] **Remove what Windows left in the boot setup**
  ```sh
  efibootmgr                                         # check the number of the "Windows Boot Manager" entry (was 0002)
  sudo efibootmgr -b 0002 -B
  sudo rm -rf /efi/EFI/Microsoft "/efi/System Volume Information"
  # The fallback loader /efi/EFI/Boot/bootx64.efi is currently the Microsoft one; replace it with GRUB:
  sudo cp /efi/EFI/GRUB/grubx64.efi /efi/EFI/Boot/bootx64.efi
  ```
  os-prober is disabled in `/etc/default/grub`, so there is probably no Windows entry in GRUB to remove. Only if you added one by hand: `sudo grub-mkconfig -o /boot/grub/grub.cfg`.
- [ ] **Restore the D: data into LData and make it appear at exactly the old path** with a bind mount. A symlink would change the real path that apps record (`realpath`).
  ```sh
  sudo install -d -o simone -g simone /mnt/internal/LinuxData/SharedData
  rsync -a --info=progress2 "$BK/SharedData/" /mnt/internal/LinuxData/SharedData/
  ```
  Add this to `/etc/fstab`, and keep the empty `/mnt/internal/SharedData` directory as the mount point:
  ```
  /mnt/internal/LinuxData/SharedData  /mnt/internal/SharedData  none  bind,x-systemd.requires-mounts-for=/mnt/internal/LinuxData  0 0
  ```
  ```sh
  sudo systemctl daemon-reload && sudo mount /mnt/internal/SharedData
  ls /mnt/internal/SharedData/{Downloads,Documents,Pictures}          # must exist
  ~/bin/generate_config.sh                                            # regenerates user-dirs.dirs in case it was reset
  ```
- [ ] Delete the BitLocker key file, which is no longer needed: `rm /mnt/internal/LinuxData/tada/bitlocker_d.txt`
- [ ] *(Optional)* Grow Swap into gap C:
  ```sh
  sudo swapoff /dev/nvme0n1p11
  sudo growpart /dev/nvme0n1 11
  sudo mkswap /dev/nvme0n1p11                        # new UUID; fstab uses the device path, so nothing else to change
  sudo swapon /dev/nvme0n1p11
  ```
- [ ] Fix the outdated `# /dev/nvme0n1pN` comments in `/etc/fstab`.
- [ ] If you used to get BIOS or firmware updates through Windows Update, check whether your laptop is supported by `fwupdmgr` (LVFS).
- [ ] Reboot once more and confirm everything comes up with no delays (`systemd-analyze blame | head`).

## If something goes wrong

- **`/home` or `/var` won't unlock at boot:** unlock them with the passphrase you checked in Phase 0. If LData is damaged, restore it from `$BK/LinuxData`. That includes `tada/keyfile`.
- **A LUKS header is damaged:** `sudo cryptsetup luksHeaderRestore /dev/nvme0n1pN --header-backup-file "$BK/luks-header-pN.img"`
- **The machine doesn't boot at all:** boot the Arch ISO, unlock and mount the partitions, `arch-chroot`, then run `grub-install --target=x86_64-efi --efi-directory=/efi --bootloader-id=GRUB` and `grub-mkconfig -o /boot/grub/grub.cfg`.

## Getting Windows back later

The WinRE partition (p4) can't do this. It only holds repair tools (Startup Repair, System Restore, Reset) for a Windows that is still installed, and it is started through Windows' own boot manager on the EFI partition. Once C: and `EFI\Microsoft` are gone, nothing can boot it. It's also not a factory image: those are 10–20 GiB, and this one is 1.4 GiB.

If you ever need Windows again:
- Make an installer USB from Microsoft's official Windows 11 ISO (e.g. with Ventoy or WoeUSB-ng).
- Free some space for it, or install it on a second or external drive.
- Activation: the firmware has an OEM license table (`/sys/firmware/acpi/tables/MSDM` exists), so Windows 11 should find the key and activate on its own.
- Afterwards, check with `efibootmgr` that GRUB is still first in the boot order, because the Windows installer puts its own boot manager first.
