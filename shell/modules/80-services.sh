# Background services: turn off ones a typical laptop doesn't use (each checked first)

off() {   # off "why" unit...
    local why=$1; shift; local u
    for u in "$@"; do
        systemctl list-unit-files "$u" --no-legend 2>/dev/null | grep -q . || continue
        systemctl is-enabled -q "$u" 2>/dev/null || systemctl is-active -q "$u" 2>/dev/null || continue
        srun systemctl disable --now -q "$u" 2>/dev/null && [ "$DRY" != 1 ] && ok "off: $u ($why)"
    done
}
off "crash reporter" abrtd.service abrt-journal-core.service abrt-oops.service abrt-xorg.service abrt-vmcore.service
[ -d /sys/class/wwan ] && ls /sys/class/wwan | grep -q . || off "no mobile modem" ModemManager.service
ask "Turn off network discovery (Avahi)? Keep it if you print/cast to devices found on the network" && \
    off "network discovery" avahi-daemon.service avahi-daemon.socket
if systemctl list-unit-files cups.socket --no-legend 2>/dev/null | grep -q .; then
    off "printing starts on demand instead" cups.service; srun systemctl enable --now -q cups.socket 2>/dev/null
fi
off "not using Stratis" stratisd.service
{ has lvs && [ -n "$(sudo -n lvs --noheadings 2>/dev/null)" ]; } || off "no LVM volumes" lvm2-monitor.service
off "no iSCSI disks" iscsi-onboot.service iscsi-starter.service iscsid.socket iscsiuio.socket
off "live-USB leftover" livesys.service livesys-late.service
[ "$(echo "$GPU_IDS" | wc -w)" -le 1 ] && off "single GPU" switcheroo-control.service
[ -d /var/log/journal ] && off "journald already keeps logs" rsyslog.service
info "undo any of these with: sudo systemctl enable --now <name>"
