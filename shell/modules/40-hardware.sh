# Hardware fixes, applied only when the matching hardware is found (AX200 Wi-Fi, AMD Rembrandt screen freezes)
has lspci || pkg_install pciutils

# --- Intel AX200 Wi-Fi: firmware crashes / random drops from mismatched PCIe ASPM ---
for dev in $(lspci -Dn -d 8086:2723 2>/dev/null | cut -d' ' -f1); do
    if systemctl is-enabled -q ax200-no-aspm.service 2>/dev/null; then ok "AX200 ASPM fix already installed"; continue; fi
    sudo -n true 2>/dev/null || { warn "AX200 found: can't check ASPM without sudo (run without --dry-run)"; continue; }
    port=$(basename "$(readlink -f "/sys/bus/pci/devices/$dev/..")")
    card=$(( 0x$(sudo -n setpci -s "$dev" CAP_EXP+10.w 2>/dev/null || echo 0) & 3 ))
    root=$(( 0x$(sudo -n setpci -s "$port" CAP_EXP+10.w 2>/dev/null || echo 0) & 3 ))
    info "AX200 at $dev: card ASPM=$card, upstream port ASPM=$root"
    if [ "$card" != 0 ] && [ "$root" = 0 ]; then
        warn "mismatch found: this causes the Wi-Fi firmware crashes/drops"
        if ask "Install the AX200 ASPM fix (runs at boot and after sleep)?"; then
            srun install -m 755 "$KIT/files/ax200-no-aspm" /usr/local/sbin/ax200-no-aspm
            put_file /etc/systemd/system/ax200-no-aspm.service 644 root <<'EOF'
[Unit]
Description=Disable mismatched PCIe ASPM on Intel AX200 Wi-Fi (fixes firmware crashes)
After=suspend.target hibernate.target hybrid-sleep.target suspend-then-hibernate.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/ax200-no-aspm

[Install]
WantedBy=multi-user.target suspend.target hibernate.target hybrid-sleep.target suspend-then-hibernate.target
EOF
            has restorecon && srun restorecon /usr/local/sbin/ax200-no-aspm
            srun systemctl daemon-reload; srun systemctl enable --now ax200-no-aspm.service
        fi
    else
        ok "ASPM settings agree: no fix needed"
    fi
done

# --- AMD Rembrandt (Radeon 660M/680M, Ryzen 6000/7035): Panel Self Refresh freezes ---
if [[ " $GPU_IDS " == *" 1002:1681 "* ]]; then
    cur=$(grep -o 'amdgpu.dcdebugmask=[^ ]*' /proc/cmdline)
    if [ "$cur" = "amdgpu.dcdebugmask=0x410" ]; then ok "PSR/Panel Replay already off (0x410)"
    else
        info "Rembrandt GPU found. Panel Self Refresh caused hard screen freezes on the original laptop."
        ask "Disable PSR + Panel Replay (amdgpu.dcdebugmask=0x410)?" && \
            { kargs_remove amdgpu.dcdebugmask; kargs_add amdgpu.dcdebugmask=0x410; ok "takes effect after reboot"; }
    fi
fi
