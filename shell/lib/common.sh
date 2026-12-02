# Shared helpers and hardware/distro detection. Sourced by setup.sh.
# shellcheck shell=bash

DRY=${DRY:-0}; ASSUME_YES=${ASSUME_YES:-0}
B=$'\e[1m'; G=$'\e[32m'; Y=$'\e[33m'; N=$'\e[0m'
say()  { printf '\n%s==> %s%s\n' "$B" "$*" "$N"; }
ok()   { printf '  %s✓%s %s\n' "$G" "$N" "$*"; }
warn() { printf '  %s!%s %s\n' "$Y" "$N" "$*" >&2; }
info() { printf '    %s\n' "$*"; }
has()  { command -v "$1" >/dev/null 2>&1; }

# run CMD... : execute, or only print it in --dry-run mode
run()  { if [ "$DRY" = 1 ]; then printf '  [dry] %s\n' "$*"; else "$@"; fi; }
srun() { run sudo "$@"; }

# ask "question" [y|n]  -> returns 0 for yes. --yes accepts the default.
ask() {
    local d=${2:-y} a
    if [ "$ASSUME_YES" = 1 ]; then [ "$d" = y ]; return; fi
    read -r -p "  $1 [$([ "$d" = y ] && echo Y/n || echo y/N)] " a </dev/tty || a=
    a=${a:-$d}; [[ $a =~ ^[Yy] ]]
}

# put_file DEST [MODE] [root]  <content
# Writes only if the content changed; keeps one backup as DEST.pc-setup.bak
put_file() {
    local dest=$1 mode=${2:-644} S=
    [ "${3:-}" = root ] && S=sudo
    local tmp; tmp=$(mktemp); cat >"$tmp"
    if [ -f "$dest" ] && cmp -s "$tmp" "$dest"; then rm -f "$tmp"; ok "unchanged $dest"; return; fi
    if [ "$DRY" = 1 ]; then echo "  [dry] write $dest"; rm -f "$tmp"; return; fi
    $S mkdir -p "$(dirname "$dest")"
    if [ -f "$dest" ] && [ ! -e "$dest.pc-setup.bak" ]; then $S cp -p "$dest" "$dest.pc-setup.bak"; fi
    $S install -m "$mode" "$tmp" "$dest"; rm -f "$tmp"
    if [ -n "$S" ] && has restorecon; then sudo restorecon "$dest" 2>/dev/null || true; fi
    ok "wrote $dest"
}

# ---------- distro / package manager ----------
# shellcheck disable=SC1091
. /etc/os-release
case " $ID ${ID_LIKE:-} " in
    *" fedora "*|*" rhel "*|*" centos "*) PM=dnf ;;
    *" arch "*)                          PM=pacman ;;
    *" debian "*|*" ubuntu "*)           PM=apt ;;
    *suse*)                              PM=zypper ;;
    *)                                   PM=unknown ;;
esac

# Generic package name -> this distro's name. Empty = not packaged here.
pkgname() {
    case "$1:$PM" in
        inter:dnf) echo rsms-inter-fonts ;;      inter:pacman) echo inter-font ;;
        inter:apt) echo fonts-inter ;;           inter:zypper) echo google-inter-fonts ;;
        jbmono:dnf) echo jetbrains-mono-fonts-all ;; jbmono:pacman) echo ttf-jetbrains-mono ;;
        jbmono:apt) echo fonts-jetbrains-mono ;; jbmono:zypper) echo jetbrains-mono-fonts ;;
        steam:apt) echo steam-installer ;;
        ppd:dnf) echo tuned-ppd ;;               ppd:*) echo power-profiles-daemon ;;
        pciutils:*) echo pciutils ;;
        *) echo "$1" ;;
    esac
}

pkg_installed() {
    case $PM in
        dnf|zypper) rpm -q "$1" >/dev/null 2>&1 ;;
        pacman)     pacman -Qq "$1" >/dev/null 2>&1 ;;
        apt)        dpkg -s "$1" 2>/dev/null | grep -q '^Status: install ok installed' ;;
        *)          return 1 ;;
    esac
}

# pkg_install generic-name... : installs what is missing; a package that
# doesn't exist on this distro is reported and skipped, not fatal.
pkg_install() {
    local want=() p n
    for p in "$@"; do n=$(pkgname "$p"); [ -n "$n" ] && ! pkg_installed "$n" && want+=("$n"); done
    [ ${#want[@]} -eq 0 ] && { ok "packages already installed: $*"; return 0; }
    _pm_install "${want[@]}" && return 0
    warn "batch install failed, trying one at a time"
    for n in "${want[@]}"; do _pm_install "$n" || warn "could not install $n (skipped)"; done
}
_pm_install() {
    case $PM in
        dnf)    srun dnf install -y "$@" ;;
        pacman) srun pacman -S --needed --noconfirm "$@" ;;
        apt)    srun apt-get install -y "$@" ;;
        zypper) srun zypper --non-interactive install "$@" ;;
        *)      warn "unknown package manager; install manually: $*"; return 1 ;;
    esac
}
pkg_remove() {
    local have=() p
    for p in "$@"; do pkg_installed "$p" && have+=("$p"); done
    [ ${#have[@]} -eq 0 ] && { ok "nothing to remove"; return 0; }
    case $PM in   # interactive on purpose: you see the full list before anything goes
        dnf)    srun dnf remove "${have[@]}" ;;
        pacman) srun pacman -Rs "${have[@]}" ;;
        apt)    srun apt-get remove "${have[@]}" ;;
        zypper) srun zypper remove "${have[@]}" ;;
    esac
}

# ---------- desktop / hardware ----------
DE=$(echo "${XDG_CURRENT_DESKTOP:-}" | tr '[:upper:]' '[:lower:]')
case $DE in
    *kde*|*plasma*) DE=kde ;;
    *gnome*|*unity*|*budgie*|*cinnamon*|*pantheon*) DE=gnome ;;   # all read GNOME's gsettings fonts
    "") if has plasmashell; then DE=kde; elif has gnome-shell; then DE=gnome; else DE=other; fi ;;
    *) DE=other ;;   # xfce, hyprland, sway, niri, cosmic, lxqt, ...
esac
KWRITE=$(command -v kwriteconfig6 || command -v kwriteconfig5 || true)

IS_LAPTOP=0; ls /sys/class/power_supply/BAT* >/dev/null 2>&1 && IS_LAPTOP=1
GPU_IDS=$(lspci -nn 2>/dev/null | grep -Ei 'vga|3d|display' | grep -o '\[[0-9a-f]\{4\}:[0-9a-f]\{4\}\]' | tr -d '[]')
GPU_VENDOR=other
case $GPU_IDS in *1002:*) GPU_VENDOR=amd ;; *10de:*) GPU_VENDOR=nvidia ;; *8086:*) GPU_VENDOR=intel ;; esac
RAM_GB=$(awk '/MemTotal/{printf "%d", ($2/1048576)+0.999}' /proc/meminfo)

# ---------- kernel command line (grubby / GRUB / systemd-boot) ----------
# kargs_add "a=1 b=2"  /  kargs_remove "a b"   (names only for remove)
kargs_add() {
    if has grubby; then
        srun grubby --update-kernel=ALL --args="$1"
    elif [ -f /etc/default/grub ]; then
        local a; for a in $1; do
            grep -q "GRUB_CMDLINE_LINUX_DEFAULT=.*${a%%=*}=" /etc/default/grub && kargs_remove "${a%%=*}"
            srun sed -i "s|^GRUB_CMDLINE_LINUX_DEFAULT=\"\(.*\)\"|GRUB_CMDLINE_LINUX_DEFAULT=\"\1 $a\"|" /etc/default/grub
        done
        _grub_regen
    elif has kernelstub; then
        local a; for a in $1; do srun kernelstub -a "$a"; done
    fi
    if [ -f /etc/kernel/cmdline ]; then   # systemd-boot / UKI / future Fedora kernels
        local cur; cur=$(cat /etc/kernel/cmdline); local a
        for a in $1; do cur=$(echo "$cur" | sed -E "s/(^| )${a%%=*}=[^ ]*//g"); cur="$cur $a"; done
        echo "$cur" | sed 's/  */ /g;s/^ //' | run sudo tee /etc/kernel/cmdline >/dev/null
        if ! has grubby && ! [ -f /etc/default/grub ]; then
            warn "systemd-boot: reinstall the kernel (e.g. 'sudo kernel-install add ...' / 'sudo mkinitcpio -P') to apply"
        fi
    fi
    [ -f /etc/default/grub ] || has grubby || has kernelstub || [ -f /etc/kernel/cmdline ] \
        || warn "unknown bootloader: add '$1' to your kernel command line by hand"
}
kargs_remove() {
    local n
    if has grubby; then srun grubby --update-kernel=ALL --remove-args="$1" 2>/dev/null || true; fi
    for n in $1; do
        [ -f /etc/default/grub ] && srun sed -i -E "/^GRUB_CMDLINE_LINUX/s/ ?$n=[^ \"]*//g" /etc/default/grub
        [ -f /etc/kernel/cmdline ] && srun sed -i -E "s/ ?$n=[^ ]*//g" /etc/kernel/cmdline
    done
}
_grub_regen() {
    if has update-grub; then srun update-grub
    elif has grub2-mkconfig; then srun grub2-mkconfig -o /boot/grub2/grub.cfg
    elif has grub-mkconfig; then srun grub-mkconfig -o /boot/grub/grub.cfg; fi
}

rebuild_initramfs() {
    if has dracut; then srun dracut -f --regenerate-all
    elif has mkinitcpio; then srun mkinitcpio -P
    elif has update-initramfs; then srun update-initramfs -u -k all; fi
}

# ini_set FILE SECTION KEY VALUE : set key=value inside [SECTION] (creates file/section)
ini_set() {
    local f=$1 s=$2 k=$3 v=$4
    if [ "$DRY" = 1 ]; then echo "  [dry] $f [$s] $k=$v"; return; fi
    mkdir -p "$(dirname "$f")"; touch "$f"
    awk -v s="[$s]" -v k="$k" -v v="$v" '
        function emit(){ if (!done) { print k "=" v; done=1 } }
        $0==s { insec=1; print; next }
        /^\[/ { if (insec) emit(); insec=0 }
        insec && index($0, k"=")==1 { emit(); next }
        { print }
        END { if (!done) { if (!insec) print s; print k "=" v } }' "$f" >"$f.tmp" && mv "$f.tmp" "$f"
}
