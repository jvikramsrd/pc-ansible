# pc-ansible

This repo sets up a Linux PC for gaming, battery life and sharp fonts. It's a tested setup from a Ryzen laptop, made reusable for any distro and any desktop.

It comes in two forms that do the same job:

| | When to use it |
|---|---|
| **[Ansible playbook](#ansible-playbook)** (repo root) | You want settings for each machine kept in files, a preview of exactly what will change, or to set up several PCs, including over SSH. |
| **[Shell kit](shell/)** (`shell/`) | You want one script with no extra tools. It asks yes/no before each part. |

Supported distros:
- **Fedora**
- **Arch** and Arch-based distros
- **Debian / Ubuntu**
- **openSUSE**

Nothing depends on the desktop: KDE, GNOME, Hyprland, Sway, XFCE and others all work. Hardware fixes are only applied when the matching hardware is detected.

---

## What it sets up

| Area | What you get |
|---|---|
| **Fonts** | macOS-style sharp text: Inter and JetBrains Mono, grayscale anti-aliasing, slight hinting and FreeType stem darkening. Websites that ask for Apple fonts (`-apple-system`, SF Pro, Menlo) get the closest match. |
| **Gaming** | Steam, GameMode and MangoHud. While a game runs, GameMode switches the power profile to *performance*. Also installs the latest **GE-Proton** (checksum verified), enables **ntsync** (fast Windows sync for Proton) and sets `vm.max_map_count` high enough for demanding games. On Fedora it enables RPM Fusion and swaps in the full-codec VA-API drivers. |
| **Power** (laptops) | *Power-saver* on battery, *balanced* with full CPU boost on AC, switched automatically when you plug in or unplug. Skipped if TLP is installed. |
| **Hardware fixes** | **Intel AX200 Wi-Fi:** stops random disconnects and firmware crashes caused by mismatched PCIe power saving (ASPM). Installed only if the mismatch is detected. **AMD Rembrandt (Radeon 660M/680M):** turns off Panel Self Refresh (`amdgpu.dcdebugmask=0x410`), which caused hard screen freezes. |
| **Hibernation** | *Off by default.* Creates a swapfile the size of RAM on btrfs or ext4/xfs and sets up resume. Hibernates automatically after 2 h of sleep. Skipped when Secure Boot lockdown would block it. |
| **Browsers** | **Firefox:** telemetry, Pocket and the AI features off; the accessibility engine off (it can burn CPU constantly); GPU video decoding on. **Chromium-based browsers:** hardware video decoding and encoding. |
| **Background services** | Turns off services most laptops don't need: crash reporting, the modem service (if there's no modem), Avahi, always-on printing (CUPS then starts on demand), Stratis, LVM monitoring (if there's no LVM), iSCSI and live-USB leftovers. |
| **Apps** | Flathub plus your list of Flatpak apps. ONLYOFFICE becomes the default office app. |
| **Cleanup** | *Off by default.* Clears package caches, caps system logs at 100 MB and removes unused Flatpak runtimes. |

---

## Ansible playbook

### Quick start

```bash
git clone https://github.com/jvikramsrd/pc-ansible.git
```
```bash
cd pc-ansible
```
```bash
./bootstrap.sh --check --diff
```
```bash
./bootstrap.sh
```

`bootstrap.sh` installs `ansible-core` from your distro's packages, plus the two collections it needs (`community.general` and `ansible.posix`). It then runs the playbook and asks for your sudo password once.
- `--check --diff` previews every change as a line-by-line diff and changes nothing.
- A plain `./bootstrap.sh` applies the changes.

Other ways to run it:

```bash
./bootstrap.sh --tags fonts,browsers
```
```bash
./bootstrap.sh --skip-tags gaming
```
```bash
ansible-playbook site.yml -K
```

The last one is for when Ansible is already installed.

To have each PC pull your latest version and apply it:

```bash
ansible-pull -U https://github.com/jvikramsrd/pc-ansible.git site.yml -K
```

### Configuration

| File | Purpose |
|---|---|
| [`group_vars/all.yml`](group_vars/all.yml) | Defaults for every PC: which roles run, the Flatpak list, package names per distro, and options such as `services_disable_avahi` and `flatpak_method`. |
| [`host_vars/localhost.yml`](host_vars/localhost.yml) | Overrides for one machine, for example `hibernate: true` on a laptop. Copy it to `host_vars/<hostname>.yml` for each PC. |
| [`inventory.ini`](inventory.ini) | The machines to set up. By default this is the PC you run it on; add lines to set up others over SSH. |

Turning roles on and off:

```yaml
# host_vars/localhost.yml
enable:
  fonts: true
  gaming: true
  power: true
  hardware: true
  hibernate: true    # off by default
  browsers: true
  services: true
  apps: true
  cleanup: false
```

### Roles

| Tag | Main tasks |
|---|---|
| `fonts` | Installs the fonts, writes `~/.config/fontconfig/fonts.conf`, adds stem darkening in `environment.d`, and sets the GTK 3/4 fonts. |
| `gaming` | Sets up the repos (RPM Fusion, multilib or i386), installs the packages and VA-API drivers, writes `gamemode.ini`, adds you to the gamemode group, sets up ntsync and `vm.max_map_count`, and installs GE-Proton. |
| `power` | Enables power-profiles-daemon or tuned-ppd and adds a udev rule that switches profiles on AC/battery. |
| `hardware` | Detects the AX200 ASPM mismatch and installs a fix that runs at boot and after every sleep. Sets the Rembrandt PSR kernel option. |
| `hibernate` | Creates the swapfile, labels it for SELinux, adds it to fstab, sets the resume kernel options and rebuilds the initramfs (dracut, mkinitcpio or initramfs-tools). Sets `HibernateDelaySec`. |
| `browsers` | Puts Firefox `user.js` in every profile. Sets the Chromium flags for Fedora, Arch, Debian and Flatpak browsers. |
| `services` | Turns off the unneeded services and sockets listed above, each one only if it's present. |
| `apps` | Adds Flathub, installs the missing apps per-user and sets the ONLYOFFICE file associations. |
| `cleanup` | Clears package caches, applies the journal size limit and removes unused runtimes. |

Kernel options are changed by [`scripts/kargs.sh`](scripts/kargs.sh), which is installed as `/usr/local/sbin/pc-kargs`. It handles grubby (Fedora), GRUB (`update-grub` or `grub-mkconfig`), kernelstub (Pop!_OS) and `/etc/kernel/cmdline` (systemd-boot/UKI).

---

## Shell kit

The same setup as plain bash, in [`shell/`](shell/). Each module asks before it runs, and `--dry-run` shows what would change. The shell kit also includes optional KDE tweaks (Powerdevil battery rules, turning off Akonadi and Baloo, bloat removal), which the playbook leaves out.

```bash
cd shell
```
```bash
./setup.sh --dry-run
```
```bash
./setup.sh
```

See [shell/README.md](shell/README.md) for details.

---

## Safety

- **Preview first.** Use `--check --diff` with Ansible or `--dry-run` with the shell kit.
- **Safe to run again.** Anything already set up is skipped, so you can re-run either version at any time.
- **Backups.** Files it replaces are backed up: Ansible's `backup: true` copies, or `<file>.pc-setup.bak` in the shell kit.
- **Undo a service change** with `sudo systemctl enable --now <name>`.
- **Undo a kernel option** with `sudo /usr/local/sbin/pc-kargs remove <name>`, then reboot.

## Repo layout

```
site.yml                 playbook entry point
bootstrap.sh             installs Ansible + collections, runs the playbook
group_vars/ host_vars/   settings
roles/                   fonts, gaming, power, hardware, hibernate, browsers, services, apps, cleanup
scripts/                 kernel-option and hibernation helpers
shell/                   the bash version (setup.sh, lib/, modules/, files/)
```

## Tested on

An HP laptop with a Ryzen 5 7535U (Radeon 660M), 16 GB RAM and Intel AX200 Wi-Fi, running Fedora 45 with KDE Plasma 6 on Wayland and kernel 7.3. The playbook passes `ansible-lint` at the production profile and runs cleanly in check mode on that machine.

The Arch, Debian/Ubuntu and openSUSE code paths follow each distro's documented setup, but haven't been run on real hardware yet. Issues and pull requests are welcome.
