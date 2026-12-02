#!/usr/bin/env bash
# Kernel command-line editor for grubby (Fedora), GRUB (Debian/Arch/openSUSE),
# kernelstub (Pop!_OS) and /etc/kernel/cmdline (systemd-boot/UKI).
#   kargs.sh set name=value [name=value...]   (replaces any old value of that name)
#   kargs.sh remove name [name...]
# Prints "changed" when it changed something.
set -euo pipefail
cmd=$1; shift
names=(); for a in "$@"; do names+=("${a%%=*}"); done

regen_grub() {
    if command -v update-grub >/dev/null; then update-grub
    elif command -v grub2-mkconfig >/dev/null; then grub2-mkconfig -o /boot/grub2/grub.cfg
    elif command -v grub-mkconfig >/dev/null; then grub-mkconfig -o /boot/grub/grub.cfg; fi >/dev/null 2>&1
}
strip() { local s=$1 n; for n in "${names[@]}"; do s=$(sed -E "s/(^| )$n(=[^ \"]*)?//g" <<<"$s"); done; echo "$s"; }

done_any=0
if command -v grubby >/dev/null; then
    grubby --update-kernel=ALL --remove-args="${names[*]}" >/dev/null 2>&1 || true
    [ "$cmd" = set ] && grubby --update-kernel=ALL --args="$*"
    done_any=1
elif [ -f /etc/default/grub ]; then
    cur=$(sed -n 's/^GRUB_CMDLINE_LINUX_DEFAULT="\(.*\)"/\1/p' /etc/default/grub)
    new=$(strip "$cur"); [ "$cmd" = set ] && new="$new $*"
    new=$(echo "$new" | sed 's/  */ /g;s/^ //;s/ $//')
    sed -i "s|^GRUB_CMDLINE_LINUX_DEFAULT=.*|GRUB_CMDLINE_LINUX_DEFAULT=\"$new\"|" /etc/default/grub
    regen_grub; done_any=1
elif command -v kernelstub >/dev/null; then
    for n in "${names[@]}"; do kernelstub -d "$n" >/dev/null 2>&1 || true; done
    [ "$cmd" = set ] && for a in "$@"; do kernelstub -a "$a"; done
    done_any=1
fi
if [ -f /etc/kernel/cmdline ]; then
    new=$(strip "$(cat /etc/kernel/cmdline)"); [ "$cmd" = set ] && new="$new $*"
    echo "$new" | sed 's/  */ /g;s/^ //;s/ $//' > /etc/kernel/cmdline
    done_any=1
fi
[ $done_any = 1 ] && echo changed || { echo "unknown bootloader: add '$*' to the kernel command line by hand" >&2; exit 1; }
