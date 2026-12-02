# Desktop snappiness + look (KDE: Akonadi/Baloo off, faster animations, battery idle rules; GNOME: same idea)

case $DE in
kde)
  [ -n "$KWRITE" ] || { warn "kwriteconfig not found"; return 0; }
  kw() { run "$KWRITE" "$@"; }
  # snappier
  kw --file kdeglobals --group KDE --key AnimationDurationFactor 0.5
  kw --file kwinrc --group Plugins --key shakecursorEnabled false
  # look: auto light/dark (Breeze), accent colour from wallpaper, night light by location
  kw --file kdeglobals --group KDE --key AutomaticLookAndFeel true
  kw --file kdeglobals --group KDE --key DefaultLightLookAndFeel org.kde.breeze.desktop
  kw --file kdeglobals --group KDE --key DefaultDarkLookAndFeel org.kde.breezedark.desktop
  kw --file kdeglobals --group General --key accentColorFromWallpaper true
  kw --file knighttimerc --group General --key Source Location
  ok "animations 0.5x, auto light/dark, wallpaper accent"

  # background services you don't use (mail/calendar indexer, file indexer, push notifications)
  if ask "Turn off Akonadi (KMail/calendar backend) and Baloo file indexing?"; then
      run systemctl --user mask --now akonadi_control.service kunifiedpush-distributor.service kde-baloo-idle-monitor.service 2>/dev/null
      has akonadictl && run akonadictl stop >/dev/null 2>&1
      (has balooctl6 && run balooctl6 disable) || (has balooctl && run balooctl disable)
      for a in org.kde.kalendarac geoclue-demo-agent org.kde.problems.applet org.kde.kunifiedpush-distributor; do
          f=$(ls /etc/xdg/autostart/$a*.desktop 2>/dev/null | head -1); [ -n "$f" ] || continue
          printf '[Desktop Entry]\nHidden=true\n' | put_file "$HOME/.config/autostart/$(basename "$f")"
      done
      if ask "Also delete Akonadi's stored data (~/.local/share/akonadi)?" n; then
          has gio && run gio trash "$HOME/.local/share/akonadi" "$HOME/.config/akonadi" 2>/dev/null; ok "moved to Trash"
      fi
  fi

  # battery behaviour (Powerdevil)
  if [ "$IS_LAPTOP" = 1 ]; then
    pd() { run "$KWRITE" --file powerdevilrc "$@"; }
    pd --group AC --group Performance --key PowerProfile balanced
    pd --group Battery --group Performance --key PowerProfile power-saver
    pd --group LowBattery --group Performance --key PowerProfile power-saver
    pd --group Battery --group Display --key DimDisplayWhenIdle true
    pd --group Battery --group Display --key DimDisplayIdleTimeoutSec 60
    pd --group Battery --group Display --key TurnOffDisplayWhenIdle true
    pd --group Battery --group Display --key TurnOffDisplayIdleTimeoutSec 180
    pd --group Battery --group Display --key UseProfileSpecificDisplayBrightness true
    pd --group Battery --group Display --key DisplayBrightness 30
    pd --group Battery --group Keyboard --key KeyboardBrightness 0
    pd --group Battery --group SuspendAndShutdown --key AutoSuspendAction 1
    pd --group Battery --group SuspendAndShutdown --key AutoSuspendIdleTimeoutSec 600
    if grep -q 'resume_offset=' /proc/cmdline; then   # sleep, then hibernate (only if hibernation works)
        pd --group Battery --group SuspendAndShutdown --key SleepMode 3
        pd --group LowBattery --group SuspendAndShutdown --key SleepMode 3
    fi
    ok "Powerdevil: balanced on AC, power-saver on battery, dim 1 min / screen off 3 min / sleep 10 min"
  fi

  if ask "Copy the saved panel layout (bottom floating panel) from the original laptop?" n; then
      run systemctl --user stop plasma-plasmashell.service 2>/dev/null || run kquitapp6 plasmashell 2>/dev/null
      for f in plasma-org.kde.plasma.desktop-appletsrc plasmashellrc; do
          [ -f "$HOME/.config/$f" ] && run cp -n "$HOME/.config/$f" "$HOME/.config/$f.pc-setup.bak"
          run cp "$KIT/files/kde/$f" "$HOME/.config/$f"
      done
      run systemctl --user start plasma-plasmashell.service 2>/dev/null || (run kstart plasmashell >/dev/null 2>&1 &)
  fi

  if ask "Remove KDE bloat (KMail/Kontact/PIM suite, small games, LibreOffice)?" n; then
      pkg_remove kmail kontact korganizer kaddressbook akregator kleopatra ktnef kdepim-addons kdepim-runtime \
          akonadi-server akonadi-import-wizard pim-data-exporter pim-sieve-editor kmahjongg kmines kpat kamoso \
          kmouth qrca neochat kolourpaint kcharselect dragon elisa-player skanpage plasma-welcome khelpcenter \
          kdebugsettings kjournald $(case $PM in dnf|zypper) rpm -qa 'libreoffice*' --qf '%{NAME} ';; \
              pacman) pacman -Qq libreoffice-fresh libreoffice-still 2>/dev/null;; apt) echo libreoffice-core libreoffice-common;; esac)
  fi
  run qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
  ;;

gnome)
  run gsettings set org.gnome.desktop.interface enable-hot-corners false
  run gsettings set org.gnome.desktop.search-providers disable-external true
  if has tracker3 || has localsearch; then
      ask "Turn off file indexing (Tracker/LocalSearch)?" && \
        run gsettings set org.freedesktop.Tracker3.Miner.Files index-recursive-directories "[]" && \
        run gsettings set org.freedesktop.Tracker3.Miner.Files index-single-directories "[]"
  fi
  run gsettings set org.gnome.mutter center-new-windows true
  ok "GNOME: no hot corner, no background search providers, centred windows"
  info "Animations: Settings → Accessibility keeps them; for faster ones install the 'Impatience' extension." ;;

*)
  info "Desktop '$DE' has no specific tweaks here; fonts, power, browsers and fixes still apply." ;;
esac
