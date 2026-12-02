# Apps: Flathub + apps from files/flatpaks.txt (ONLYOFFICE as default office suite, ProtonUp-Qt, Heroic...)

has flatpak || pkg_install flatpak
# per-user installs: no root needed, and matches how the apps were installed originally
run flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

apps=$(grep -v '^\s*#' "$KIT/files/flatpaks.txt" | xargs)
info "list: $apps"
info "(edit files/flatpaks.txt to change it)"
missing=""; for a in $apps; do flatpak info "$a" >/dev/null 2>&1 || missing="$missing $a"; done
if [ -z "$missing" ]; then ok "all installed"
elif ask "Install:$missing?"; then
    # shellcheck disable=SC2086
    run flatpak install --user -y --noninteractive flathub $missing
fi

if flatpak info org.onlyoffice.desktopeditors >/dev/null 2>&1; then
    d=org.onlyoffice.desktopeditors.desktop
    for t in application/vnd.openxmlformats-officedocument.wordprocessingml.document application/msword \
             application/vnd.oasis.opendocument.text application/rtf \
             application/vnd.openxmlformats-officedocument.spreadsheetml.sheet application/vnd.ms-excel \
             application/vnd.oasis.opendocument.spreadsheet text/csv \
             application/vnd.openxmlformats-officedocument.presentationml.presentation application/vnd.ms-powerpoint \
             application/vnd.oasis.opendocument.presentation; do
        run xdg-mime default "$d" "$t" 2>/dev/null
    done
    ok "ONLYOFFICE is the default for Word/Excel/PowerPoint/ODF files"
fi
