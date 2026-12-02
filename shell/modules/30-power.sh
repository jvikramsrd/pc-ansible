# Battery: power profiles (power-saver on battery, balanced+boost on AC), idle dim/sleep
[ "$IS_LAPTOP" = 1 ] || { info "not a laptop: skipping"; return 0; }

if systemctl is-active -q tlp 2>/dev/null; then
    warn "TLP is running: it manages power itself, so profiles are left alone"; return 0
fi
if ! busctl status org.freedesktop.UPower.PowerProfiles >/dev/null 2>&1; then
    pkg_install ppd
    for s in $([ "$PM" = dnf ] && echo "tuned tuned-ppd" || echo power-profiles-daemon); do
        systemctl list-unit-files "$s.service" --no-legend 2>/dev/null | grep -q . && srun systemctl enable --now "$s.service"
    done
fi

ok "power profiles: $(busctl --system get-property org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles ActiveProfile 2>/dev/null | cut -d'"' -f2) now"

# Switch on plug/unplug. KDE does this itself (configured in the desktop module); everyone else gets a udev rule.
if [ "$DE" != kde ]; then
    PP="org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles ActiveProfile"
    put_file /etc/udev/rules.d/70-power-profile-on-ac.rules 644 root <<EOF
# Battery -> power-saver, AC -> balanced (keeps CPU boost while charging)
SUBSYSTEM=="power_supply", ATTR{type}=="Mains", ATTR{online}=="0", RUN+="/usr/bin/busctl --system set-property $PP s power-saver"
SUBSYSTEM=="power_supply", ATTR{type}=="Mains", ATTR{online}=="1", RUN+="/usr/bin/busctl --system set-property $PP s balanced"
EOF
    srun udevadm control --reload
fi

if [ "$DE" = gnome ]; then
    s() { run gsettings set org.gnome.settings-daemon.plugins.power "$@"; }
    s idle-dim true; s sleep-inactive-battery-type 'suspend'; s sleep-inactive-battery-timeout 600
    run gsettings set org.gnome.desktop.session idle-delay 180
    ok "GNOME: dim when idle, screen off 3 min, sleep after 10 min on battery"
elif [ "$DE" = other ]; then
    info "Set idle screen-off/sleep in your compositor's idle tool (hypridle, swayidle, xfce4-power-manager)."
fi
