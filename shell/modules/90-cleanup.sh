# Cleanup: package caches, old logs (100 MB cap), unused Flatpak runtimes — nothing of yours is touched
# default: no

before=$(df -h / | awk 'NR==2{print $3}')
case $PM in
    dnf)    srun dnf clean packages >/dev/null ;;
    pacman) if has paccache; then srun paccache -rk1; else srun pacman -Sc --noconfirm; fi ;;
    apt)    srun apt-get clean; srun apt-get autoremove --dry-run | grep '^Remv' | head -20 ;;
    zypper) srun zypper clean -a ;;
esac
put_file /etc/systemd/journald.conf.d/50-size.conf 644 root <<'EOF'
[Journal]
SystemMaxUse=100M
EOF
srun journalctl --vacuum-size=100M >/dev/null 2>&1
has flatpak && run flatpak uninstall --unused -y >/dev/null 2>&1
ok "used before: $before  after: $(df -h / | awk 'NR==2{print $3}')"
