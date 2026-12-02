# macOS-like sharp fonts: Inter + JetBrains Mono, grayscale AA, slight hinting, stem darkening
# Works on every desktop (fontconfig is read by GTK, Qt, Electron, browsers).

pkg_install inter jbmono
put_file "$HOME/.config/fontconfig/fonts.conf" < "$KIT/files/fonts.conf"
put_file "$HOME/.config/environment.d/90-font-rendering.conf" <<'EOF'
# Slightly bolder, mac-like glyph stems (FreeType stem darkening)
FREETYPE_PROPERTIES="cff:no-stem-darkening=0 autofitter:no-stem-darkening=0"
EOF
run fc-cache -f >/dev/null && ok "font cache refreshed"
[ "$(fc-list ':family=Inter' | wc -l)" -gt 0 ] || warn "Inter isn't installed (not packaged here?) — get it from rsms.me/inter"

case $DE in
  kde)
    [ -n "$KWRITE" ] || { warn "kwriteconfig not found"; return 0; }
    k() { run "$KWRITE" --file kdeglobals "$@"; }
    k --group General --key font            "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    k --group General --key menuFont        "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    k --group General --key toolBarFont     "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    k --group General --key smallestReadableFont "Inter,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    k --group General --key fixed           "JetBrains Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    k --group WM      --key activeFont      "Inter,10,-1,5,600,0,0,0,0,0,0,0,0,0,0,1"
    k --group General --key XftAntialias true
    k --group General --key XftSubPixel none
    k --group General --key XftHintStyle hintslight
    ok "KDE fonts set" ;;
  gnome)
    g() { run gsettings set org.gnome.desktop.interface "$@"; }
    g font-name 'Inter 10'; g document-font-name 'Inter 10'; g monospace-font-name 'JetBrains Mono 10'
    g font-antialiasing 'grayscale'; g font-hinting 'slight'
    run gsettings set org.gnome.desktop.wm.preferences titlebar-font 'Inter Semi-Bold 10' 2>/dev/null
    ok "GNOME fonts set" ;;
  *)
    for v in 3.0 4.0; do
      f="$HOME/.config/gtk-$v/settings.ini"
      ini_set "$f" Settings gtk-font-name "Inter 10"
      ini_set "$f" Settings gtk-xft-antialias 1
      ini_set "$f" Settings gtk-xft-hinting 1
      ini_set "$f" Settings gtk-xft-hintstyle hintslight
      ini_set "$f" Settings gtk-xft-rgba none
    done
    ok "GTK fonts set"
    has gsettings && run gsettings set org.gnome.desktop.interface font-name 'Inter 10' 2>/dev/null
    info "Qt apps outside KDE: qt6ct → Fonts → Inter 10 (set QT_QPA_PLATFORMTHEME=qt6ct)" ;;
esac
