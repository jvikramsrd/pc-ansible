#!/usr/bin/env bash
# pc-setup: recreate this laptop's tuning on any Linux PC (Fedora, Arch, Debian/Ubuntu, openSUSE;
# KDE, GNOME or anything else). Hardware-specific fixes only apply when the matching hardware exists.
#
#   ./setup.sh               ask before each module
#   ./setup.sh --dry-run     show what would change, change nothing
#   ./setup.sh --yes         accept every default answer
#   ./setup.sh --only fonts,firefox     run just these modules
#   ./setup.sh --list        list modules
set -uo pipefail
cd "$(dirname "$(readlink -f "$0")")"
KIT=$PWD

ONLY=""; LIST=0
while [ $# -gt 0 ]; do
    case $1 in
        --dry-run|-n) export DRY=1 ;;
        --yes|-y)     export ASSUME_YES=1 ;;
        --only)       ONLY=",$2,"; shift ;;
        --list)       LIST=1 ;;
        -h|--help)    sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "unknown option $1"; exit 1 ;;
    esac; shift
done

[ "$(id -u)" = 0 ] && { echo "Run as your normal user (it uses sudo when needed)."; exit 1; }
# shellcheck source=lib/common.sh
. "$KIT/lib/common.sh"

if [ $LIST = 1 ]; then
    for m in modules/*.sh; do n=$(basename "$m" .sh); printf '  %-14s %s\n' "${n#*-}" "$(sed -n 1p "$m" | sed 's/^# //')"; done
    exit 0
fi

say "Detected"
info "distro: ${PRETTY_NAME:-$ID} (package manager: $PM)"
info "desktop: $DE   laptop: $([ $IS_LAPTOP = 1 ] && echo yes || echo no)   GPU: $GPU_VENDOR ($GPU_IDS)   RAM: ${RAM_GB} GB"
[ "${DRY:-0}" = 1 ] && warn "dry run: nothing will be changed"
[ "$PM" = unknown ] && warn "unsupported package manager: package steps will be skipped"

if [ "${DRY:-0}" != 1 ]; then sudo -v || exit 1; fi

for m in modules/*.sh; do
    name=$(basename "$m" .sh); name=${name#*-}
    [ -n "$ONLY" ] && [[ $ONLY != *",$name,"* ]] && continue
    desc=$(sed -n 1p "$m" | sed 's/^# //')
    default=$(sed -n 2p "$m" | grep -q "default: no" && echo n || echo y)
    say "$name — $desc"
    if [ -n "$ONLY" ] || ask "Run this module?" "$default"; then
        # each module runs in a subshell so one failure doesn't stop the rest
        ( . "$m" ) || warn "module $name finished with errors"
    else
        info "skipped"
    fi
done

say "Done. Log out and back in (or reboot if kernel options changed) to apply everything."
