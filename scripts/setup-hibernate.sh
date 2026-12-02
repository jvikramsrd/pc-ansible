#!/usr/bin/env bash
# Creates a RAM-sized swapfile (btrfs or ext4/xfs), adds resume= options to the
# kernel command line and resume support to the initramfs. Prints "changed".
set -euo pipefail
SIZE=$(awk '/MemTotal/{printf "%d", ($2/1048576)+0.999}' /proc/meminfo)
FS=$(findmnt -no FSTYPE /)
FREE=$(df -BG --output=avail / | tail -1 | tr -dc 0-9)
[ "$FREE" -gt $((SIZE + 10)) ] || { echo "need ${SIZE} GB + 10 GB free on /, have ${FREE} GB" >&2; exit 1; }

case $FS in
  btrfs) SWAPFILE=/swap/swapfile
         [ -e /swap ] || btrfs subvolume create /swap >/dev/null
         [ -e $SWAPFILE ] || btrfs filesystem mkswapfile --size "${SIZE}g" $SWAPFILE >/dev/null ;;
  ext4|xfs) SWAPFILE=/swapfile
         if [ ! -e $SWAPFILE ]; then
             dd if=/dev/zero of=$SWAPFILE bs=1M count=$((SIZE * 1024)) status=none
             chmod 600 $SWAPFILE; mkswap $SWAPFILE >/dev/null
         fi ;;
  *) echo "root filesystem $FS not supported" >&2; exit 1 ;;
esac

if command -v semanage >/dev/null; then   # SELinux
    semanage fcontext -a -t swapfile_t "$SWAPFILE" 2>/dev/null || semanage fcontext -m -t swapfile_t "$SWAPFILE"
    restorecon -F "$SWAPFILE"
fi
grep -q "^$SWAPFILE " /etc/fstab || echo "$SWAPFILE none swap defaults,nofail,pri=0 0 0" >> /etc/fstab
swapon --show=NAME --noheadings | grep -qx "$SWAPFILE" || swapon -p 0 "$SWAPFILE"   # zram stays first

UUID=$(findmnt -no UUID -T "$SWAPFILE")
if [ "$FS" = btrfs ]; then OFFSET=$(btrfs inspect-internal map-swapfile -r "$SWAPFILE")
else OFFSET=$(filefrag -v "$SWAPFILE" | awk '$1=="0:"{sub(/\.\./,"",$4); print $4}'); fi

/usr/local/sbin/pc-kargs set "resume=UUID=$UUID" "resume_offset=$OFFSET" >/dev/null

if command -v dracut >/dev/null; then
    echo 'add_dracutmodules+=" resume "' > /etc/dracut.conf.d/resume.conf
    dracut -f --regenerate-all
elif command -v mkinitcpio >/dev/null; then
    grep -Eq '^HOOKS=.*(systemd|resume)' /etc/mkinitcpio.conf || sed -i -E '/^HOOKS=/s/filesystems/resume filesystems/' /etc/mkinitcpio.conf
    mkinitcpio -P >/dev/null
elif command -v update-initramfs >/dev/null; then
    echo "RESUME=UUID=$UUID RESUME_OFFSET=$OFFSET" > /etc/initramfs-tools/conf.d/resume
    update-initramfs -u -k all >/dev/null
fi
echo changed
