# pc-ansible

An Ansible playbook that recreates this laptop's tuning on any Linux PC.

- **Distros:** Fedora, Arch, Debian/Ubuntu and openSUSE.
- **Desktops:** any. Nothing here depends on a particular desktop.
- **Hardware fixes:** only applied when the matching hardware is found.

## Run it

On a fresh PC, `bootstrap.sh` installs Ansible and the required collections, then runs the playbook:
```bash
git clone https://github.com/jvikramsrd/pc-ansible.git && cd pc-ansible
```
```bash
./bootstrap.sh --check --diff
```
```bash
./bootstrap.sh
```

- `--check --diff` previews the changes without applying them.
- The plain run applies everything enabled for this PC.
- Use `--tags fonts,browsers` to run only some roles.

If Ansible is already installed:
```bash
ansible-playbook site.yml -K --check --diff
```

To make each PC pull and apply your latest version from Git:
```bash
ansible-pull -U https://github.com/jvikramsrd/pc-ansible.git site.yml -K
```

## Configure

- `group_vars/all.yml` holds the defaults for every PC: which roles run, the Flatpak list, and package names per distro.
- `host_vars/<host>.yml` holds per-machine overrides. For example, `host_vars/localhost.yml` turns hibernation on for this laptop.
- To set up other PCs over SSH, add them to `inventory.ini`.

## Roles

| Tag | What it does |
|---|---|
| fonts | Installs Inter and JetBrains Mono. Sets fontconfig to grayscale anti-aliasing with slight hinting, adds stem darkening, and sets the GTK 3/4 fonts. |
| gaming | Enables RPM Fusion (Fedora), multilib (Arch) or i386 (Debian). Installs Steam, GameMode and MangoHud, and on Fedora swaps in the full-codec VA drivers. Adds a GameMode config that switches power profiles, sets up ntsync, raises `vm.max_map_count`, and installs the latest GE-Proton with its checksum verified. |
| power | Laptops only, and skipped if TLP is running. Installs a power-profiles daemon and switches to power-saver on battery and balanced on AC, using a udev rule. |
| hardware | Installs the Intel AX200 ASPM fix only if the mismatch is detected. Sets `amdgpu.dcdebugmask=0x410` on Rembrandt (Radeon 660M/680M) to stop PSR screen freezes. |
| hibernate | Off by default. Creates a swapfile the size of RAM (btrfs or ext4/xfs), adds the resume kernel options and rebuilds the initramfs. Hibernates after 2 h of sleep. Skipped when Secure Boot lockdown is on. |
| browsers | Puts the Firefox `user.js` in every profile, native or Flatpak. Adds Chromium/Chrome/Brave/Edge VA-API flags, using the Fedora conf, Arch flag files, Debian `chromium.d` or Flatpak flag files. |
| services | Turns off the crash reporter and ModemManager (when there's no modem). Also turns off Avahi (optional) and always-on CUPS, which then starts on demand. Turns off Stratis, LVM monitoring (when there's no LVM), iSCSI, live-USB leftovers, switcheroo (single GPU) and rsyslog. |
| apps | Adds Flathub, installs the `flatpaks` list and makes ONLYOFFICE the default office app. |
| cleanup | Off by default. Clears package caches, caps the journal at 100 MB and removes unused Flatpak runtimes. |

Kernel options are changed by `scripts/kargs.sh`, which is installed as `/usr/local/sbin/pc-kargs`. It works with grubby, GRUB, kernelstub and `/etc/kernel/cmdline`.
