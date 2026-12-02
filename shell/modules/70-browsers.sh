# Browsers: Firefox (no telemetry/AI/a11y-engine CPU drain, GPU video), Chromium (VA-API video)

# --- Firefox: user.js in every profile (native, ~/.config, Flatpak) ---
n=0
for root in "$HOME/.mozilla/firefox" "$HOME/.config/mozilla/firefox" \
            "$HOME/.var/app/org.mozilla.firefox/.mozilla/firefox" "$HOME/.var/app/org.mozilla.firefox/config/mozilla/firefox"; do
    for p in "$root"/*/; do
        [ -f "$p/prefs.js" ] || continue
        put_file "${p}user.js" < "$KIT/files/firefox-user.js"; n=$((n+1))
    done
done
[ $n = 0 ] && warn "no Firefox profile yet: open Firefox once, then rerun with --only browsers" \
           || ok "Firefox: $n profile(s); restart Firefox to apply"

# --- Chromium / Chrome: hardware video decode + encode ---
FEAT="AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL,AcceleratedVideoEncoder,VaapiOnNvidiaGPUs"
[ "$GPU_VENDOR" = nvidia ] || FEAT=${FEAT%,VaapiOnNvidiaGPUs}
if [ -f /etc/chromium/chromium.conf ] && grep -q GRAPHIC_DRIVER /etc/chromium/chromium.conf; then
    # Fedora's packaged Chromium has GPU profiles built in
    case $GPU_VENDOR in amd|intel|nvidia) drv=$GPU_VENDOR ;; *) drv="" ;; esac
    if [ -n "$drv" ]; then
        [ -f /etc/chromium/chromium.conf.orig ] || srun cp /etc/chromium/chromium.conf /etc/chromium/chromium.conf.orig
        srun sed -i "s/^GRAPHIC_DRIVER=.*/GRAPHIC_DRIVER=$drv/" /etc/chromium/chromium.conf
        grep -q '^ENABLE_FEATURES+=",AcceleratedVideoEncoder" #' /etc/chromium/chromium.conf || \
            srun sed -i '/^esac$/a ENABLE_FEATURES+=",AcceleratedVideoEncoder" # pc-setup-encode' /etc/chromium/chromium.conf
        ok "Chromium (Fedora): GRAPHIC_DRIVER=$drv"
    fi
fi
if has chromium || has chromium-browser || has google-chrome-stable; then
    flags="--enable-features=$FEAT --ozone-platform-hint=auto"
    case $PM in
      pacman)
        for f in chromium-flags.conf chrome-flags.conf; do printf '%s\n' $flags | put_file "$HOME/.config/$f"; done ;;
      apt)
        [ -d /etc/chromium.d ] && put_file /etc/chromium.d/90-pc-setup-vaapi 644 root <<<"export CHROMIUM_FLAGS=\"\$CHROMIUM_FLAGS $flags\"" ;;
    esac
    info "Check it worked: chrome://gpu → 'Video Decode: Hardware accelerated'"
fi
for app in com.google.Chrome org.chromium.Chromium com.brave.Browser com.microsoft.Edge; do
    if flatpak info "$app" >/dev/null 2>&1; then
        case $app in com.google.Chrome) f=chrome-flags.conf;; com.brave.Browser) f=brave-flags.conf;; com.microsoft.Edge) f=edge-flags.conf;; *) f=chromium-flags.conf;; esac
        printf '%s\n' "--enable-features=$FEAT" | put_file "$HOME/.var/app/$app/config/$f"
    fi
done
