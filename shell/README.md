# Shell kit

The same setup as the Ansible playbook, as plain bash: no Ansible needed. It works on these distros:

- Fedora
- Arch-based distros
- Debian and Ubuntu
- openSUSE

It works on any desktop: KDE, GNOME, Hyprland, Sway, XFCE and others. Each module asks before it runs. Hardware fixes are only offered when the matching hardware is found.

```bash
git clone https://github.com/jvikramsrd/pc-ansible.git && cd pc-ansible/shell
./setup.sh --dry-run     # preview: changes nothing
./setup.sh               # asks before each module
./setup.sh --only fonts,browsers
./setup.sh --list
```

| Module | What it does | Desktop |
|---|---|---|
| fonts | Installs Inter and JetBrains Mono, sets grayscale anti-aliasing, slight hinting and stem darkening (macOS-like text) | all: fontconfig; KDE, GNOME and GTK fonts set |
| gaming | Installs Steam, GameMode and MangoHud. GameMode switches to the performance profile while a game runs. Also installs the latest GE-Proton (checksum verified) and sets up ntsync | all |
| power | Laptops only: power-saver on battery, balanced with boost on AC. On non-KDE desktops this uses a udev rule; KDE handles it itself. Also sets GNOME idle rules | all |
| hardware | Intel AX200 Wi-Fi ASPM fix (only if the mismatch is detected). AMD Rembrandt PSR freeze fix (`dcdebugmask=0x410`) | all |
| hibernate | *off by default.* Swapfile sized to RAM on btrfs or ext4, resume kernel arguments, initramfs (dracut, mkinitcpio or initramfs-tools), sleep then hibernate after 2 h | all |
| desktop | **KDE:** Akonadi and Baloo off, 0.5x animations, automatic light/dark, Powerdevil battery rules; optional panel layout and bloat removal. **GNOME:** no hot corner, no search providers, optional indexing off | KDE, GNOME |
| browsers | Firefox `user.js` in every profile (native or Flatpak). Chromium/Chrome VA-API video flags | all |
| services | Turns off crash reporting, the modem service (no modem), Avahi (asks first), always-on CUPS, Stratis, LVM monitoring (only if there's no LVM), iSCSI and live-USB leftovers | all |
| apps | Adds Flathub and installs the apps in `files/flatpaks.txt`. Makes ONLYOFFICE the default office app | all |
| cleanup | *off by default.* Clears package caches, caps logs at 100 MB, removes unused Flatpak runtimes | all |

Every file it replaces is backed up once as `<file>.pc-setup.bak`. You can run it again safely: anything already set up is skipped.

## Things to know

- **Hibernation needs Secure Boot off.** With Secure Boot on, the kernel's lockdown blocks hibernation, and the script detects this and skips the module.
- **Kernel options:** `grubby` (Fedora), GRUB (`update-grub` or `grub-mkconfig`), Pop!_OS `kernelstub` and `/etc/kernel/cmdline` are all handled.
- **Don't remove `dcdebugmask=0x410` on Rembrandt (Radeon 660M/680M).** Panel Self Refresh froze the screen on the original laptop.
- **Edit `files/`** to change what gets applied: `fonts.conf`, `firefox-user.js`, `flatpaks.txt`, and the KDE panel layout in `kde/`.
