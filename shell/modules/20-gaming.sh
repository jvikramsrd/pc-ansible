# Gaming: Steam, GameMode (switches to performance profile), MangoHud, GE-Proton, ntsync

# --- Steam needs extra repos on some distros ---
if ! has steam; then
    case $PM in
      dnf)
        if ! rpm -q rpmfusion-nonfree-release >/dev/null 2>&1 && ask "Enable RPM Fusion (needed for Steam and full video codecs)?"; then
            v=$(rpm -E %fedora)
            srun dnf install -y "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$v.noarch.rpm" \
                                "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$v.noarch.rpm"
        fi ;;
      pacman)
        grep -q '^\[multilib\]' /etc/pacman.conf || {
            warn "enable [multilib] in /etc/pacman.conf first (uncomment the two lines), then rerun"; }
        ;;
      apt)
        [ "$ID" = debian ] && { srun dpkg --add-architecture i386; srun apt-get update; } ;;
    esac
fi
pkg_install steam gamemode mangohud

# Fedora: full AMD/Intel video decode (H.264/HEVC) for games' cutscenes and browsers
if [ "$PM" = dnf ] && [ "$GPU_VENDOR" = amd ] && rpm -q rpmfusion-free-release >/dev/null 2>&1 \
   && ! rpm -q mesa-va-drivers-freeworld >/dev/null 2>&1; then
    ask "Swap Mesa VA drivers for the full-codec RPM Fusion build?" && \
        srun dnf swap -y mesa-va-drivers mesa-va-drivers-freeworld
fi

# GameMode: no CPU governor fights; switch the power profile instead
if busctl status org.freedesktop.UPower.PowerProfiles >/dev/null 2>&1 || has powerprofilesctl; then
    P='busctl --system'
    PP="org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles ActiveProfile"
    START="sh -c '$P get-property $PP | cut -d\\\" -f2 > \"\$XDG_RUNTIME_DIR/gamemode-prev-profile\"; $P set-property $PP s performance'"
    END="sh -c '$P set-property $PP s \"\$(cat \"\$XDG_RUNTIME_DIR/gamemode-prev-profile\" 2>/dev/null || echo balanced)\"'"
elif has tuned-adm; then
    START="sh -c 'tuned-adm active | sed \"s/.*: //\" > \"\$XDG_RUNTIME_DIR/gamemode-prev-profile\"; tuned-adm profile throughput-performance'"
    END="sh -c 'tuned-adm profile \"\$(cat \"\$XDG_RUNTIME_DIR/gamemode-prev-profile\" 2>/dev/null || echo balanced)\"'"
else
    START=""; END=""
fi
put_file "$HOME/.config/gamemode.ini" <<EOF
; GameMode: Steam launch options ->  gamemoderun %command%
[general]
; leave the CPU governor alone (amd-pstate/intel_pstate + power profiles handle it)
desiredgov=
defaultgov=
renice=0
softrealtime=auto
inhibit_screensaver=1

[custom]
start=$START
      notify-send -a GameMode "GameMode on" "Performance profile active"
end=$END
    notify-send -a GameMode "GameMode off" "Power profile restored"
script_timeout=15
EOF
getent group gamemode >/dev/null && ! id -nG | grep -qw gamemode && srun usermod -aG gamemode "$USER"

# --- ntsync (fast Windows sync primitives for Wine/Proton, kernel 6.14+) ---
if modinfo ntsync >/dev/null 2>&1; then
    [ -e /dev/ntsync ] || srun modprobe ntsync
    put_file /etc/modules-load.d/ntsync.conf 644 root <<<"ntsync"
    if [ -e /dev/ntsync ] && [ "$(stat -c %a /dev/ntsync)" != 666 ]; then
        put_file /etc/udev/rules.d/70-ntsync.rules 644 root <<<'KERNEL=="ntsync", MODE="0666"'
        srun udevadm control --reload; srun udevadm trigger --name-match=ntsync
    fi
    ok "ntsync available (GE-Proton 10+/Proton 11 use it automatically)"
else
    warn "kernel has no ntsync module (needs 6.14+): Proton falls back to fsync"
fi

# Games like DayZ/Hogwarts/CS2 need a high mmap limit (most distros already default to 1048576+)
[ "$(sysctl -n vm.max_map_count)" -lt 1048576 ] && \
    put_file /etc/sysctl.d/80-gaming.conf 644 root <<<"vm.max_map_count = 1048576" && srun sysctl -p /etc/sysctl.d/80-gaming.conf

# --- GE-Proton (latest) ---
if ask "Install/update the latest GE-Proton for Steam?"; then
    D="$HOME/.steam/root/compatibilitytools.d"; [ -d "$HOME/.steam/root" ] || D="$HOME/.local/share/Steam/compatibilitytools.d"
    api=$(curl -fsSL https://api.github.com/repos/GloriousEggroll/proton-ge-custom/releases/latest) || api=
    tag=$(echo "$api" | grep -m1 '"tag_name"' | cut -d'"' -f4)
    arch=$(uname -m)
    tarball=$(echo "$api" | grep -o '"name": *"[^"]*\.tar\.gz"' | cut -d'"' -f4 | grep -E -- "-$arch\.tar\.gz$|^GE-Proton[0-9-]+\.tar\.gz$" | sort -r | head -1)
    name=${tarball%.tar.gz}
    if [ -z "$tag" ] || [ -z "$tarball" ]; then warn "couldn't reach GitHub"; elif [ -d "$D/$name" ]; then ok "$name already installed"
    elif [ "$DRY" = 1 ]; then echo "  [dry] download $tarball to $D"
    else
        tmp=$(mktemp -d); base="https://github.com/GloriousEggroll/proton-ge-custom/releases/download/$tag"
        curl -fL --progress-bar -o "$tmp/$tarball" "$base/$tarball" && curl -fsSL -o "$tmp/$name.sha512sum" "$base/$name.sha512sum" \
          && (cd "$tmp" && sha512sum -c "$name.sha512sum" >/dev/null) \
          && mkdir -p "$D" && tar -xzf "$tmp/$tarball" -C "$D" && ok "installed $name (pick it in Steam → game → Properties → Compatibility)" \
          || warn "GE-Proton download/verify failed"
        rm -rf "$tmp"
    fi
fi

info "Steam launch options: gamemoderun %command%     (add  mangohud  before %command% for an FPS overlay)"
