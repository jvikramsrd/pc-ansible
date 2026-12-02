# Hibernation + sleep-then-hibernate after 2 h (swapfile sized to RAM; btrfs or ext4)
# default: no

if grep -q '\[\(integrity\|confidentiality\)\]' /sys/kernel/security/lockdown 2>/dev/null; then
    warn "kernel lockdown is on (Secure Boot): the kernel refuses to hibernate. Skipping."; return 0
fi
if grep -q 'resume_offset=' /proc/cmdline && swapon --show=NAME --noheadings | grep -qv zram; then
    ok "hibernation already set up"; return 0
fi

FS=$(findmnt -no FSTYPE /)
SIZE=$RAM_GB
FREE=$(df -BG --output=avail / | tail -1 | tr -dc 0-9)
[ "$FREE" -gt $((SIZE + 10)) ] || { warn "need ${SIZE} GB + 10 GB free on /, have ${FREE} GB"; return 0; }

case $FS in
  btrfs)
    SWAPFILE=/swap/swapfile
    [ -e /swap ] || srun btrfs subvolume create /swap
    [ -e $SWAPFILE ] || srun btrfs filesystem mkswapfile --size "${SIZE}g" $SWAPFILE ;;
  ext4|xfs)
    SWAPFILE=/swapfile
    if [ ! -e $SWAPFILE ]; then
        srun dd if=/dev/zero of=$SWAPFILE bs=1M count=$((SIZE * 1024)) status=progress
        srun chmod 600 $SWAPFILE; srun mkswap $SWAPFILE
    fi ;;
  *) warn "root filesystem $FS isn't supported by this script"; return 0 ;;
esac

if has semanage; then   # SELinux (Fedora)
    srun semanage fcontext -a -t swapfile_t "$SWAPFILE" 2>/dev/null || srun semanage fcontext -m -t swapfile_t "$SWAPFILE"
    srun restorecon -F "$SWAPFILE"
fi
grep -q "^$SWAPFILE " /etc/fstab || echo "$SWAPFILE none swap defaults,nofail,pri=0 0 0" | run sudo tee -a /etc/fstab >/dev/null
srun swapon -p 0 "$SWAPFILE" 2>/dev/null || true    # pri 0: zram (if any) is still used first

UUID=$(findmnt -no UUID -T "$SWAPFILE")
if [ "$FS" = btrfs ]; then OFFSET=$(sudo btrfs inspect-internal map-swapfile -r "$SWAPFILE")
else OFFSET=$(sudo filefrag -v "$SWAPFILE" | awk '$1=="0:"{sub(/\.\./,"",$4); print $4}'); fi
[ -n "$OFFSET" ] || { warn "couldn't find the swapfile offset"; return 1; }
kargs_remove "resume resume_offset"
kargs_add "resume=UUID=$UUID resume_offset=$OFFSET"

# resume support in the initramfs
if has dracut; then
    put_file /etc/dracut.conf.d/resume.conf 644 root <<<'add_dracutmodules+=" resume "'
elif has mkinitcpio; then
    grep -q '^HOOKS=.*systemd' /etc/mkinitcpio.conf || grep -q '^HOOKS=.*resume' /etc/mkinitcpio.conf \
        || srun sed -i -E '/^HOOKS=/s/filesystems/resume filesystems/' /etc/mkinitcpio.conf
elif has update-initramfs; then
    put_file /etc/initramfs-tools/conf.d/resume 644 root <<<"RESUME=UUID=$UUID RESUME_OFFSET=$OFFSET"
fi
info "rebuilding initramfs (takes a minute)"
rebuild_initramfs

put_file /etc/systemd/sleep.conf.d/10-hibernate-delay.conf 644 root <<'EOF'
[Sleep]
HibernateDelaySec=2h
EOF
ok "reboot, then test with: systemctl hibernate"
[ "$DE" = gnome ] && info "GNOME has no hibernate button; 'systemctl suspend-then-hibernate' or the Hibernate Status extension"
