# home.nix — home-manager частина Edots: dotfiles з репозиторію + user-пакети.
#
# ВАЖЛИВО: runtime-файли (~/.config/quickshell/config/*.json,
# config/active-preset, config/presets/) НЕ лінкуємо — їх пише shell/matugen.
# Все інше — symlink на робочу копію репо: правки одразу живі.
{ config, lib, pkgs, ... }:

let
  rice = import ./rice.nix { inherit pkgs; };
  # Шлях до кореня репозиторію (цей файл лежить у <repo>/nix/)
  repo = ../.;
  # Бінарник pam-auth з репо зібраний під Arch — на NixOS збираємо свій
  pamAuth = pkgs.runCommandCC "edots-pam-auth" { buildInputs = [ pkgs.pam ]; } ''
    mkdir -p $out/bin
    $CC -O2 -o $out/bin/pam-auth ${../quickshell/bar/lockscreen/pam-auth.c} -lpam
  '';
  configDirs = [
    "mango" "quickshell/bar" "quickshell/scripts" "swaync" "rofi" "kitty" "alacritty"
    "ghostty" "fish" "nvim" "fastfetch" "gtk-3.0" "gtk-4.0" "firefox/chrome"
  ];
  barStyle = {
    full = { bar = "full"; theme = "material"; };
    pill = { bar = "pill"; theme = "material"; };
    islands = { bar = "islands"; theme = "material"; };
    nothing = { bar = "pill"; theme = "nothing"; };
    punktum = { bar = "islands"; theme = "punktum"; };
  }.${config.edots.home.barStyle};
  desktopFor = app:
    lib.attrByPath [ app ] null {
      nautilus = "org.gnome.Nautilus.desktop";
      dolphin = "org.kde.dolphin.desktop";
      yazi = "yazi.desktop";
      firefox = "firefox.desktop";
      chromium = "chromium.desktop";
      brave = "brave-browser.desktop";
      kitty = "kitty.desktop";
      ghostty = "com.mitchellh.ghostty.desktop";
      alacritty = "Alacritty.desktop";
      neovim = "nvim.desktop";
      vscode = "code.desktop";
      zed = "dev.zed.Zed.desktop";
      vlc = "vlc.desktop";
      mpv = "mpv.desktop";
    };
in
{
  options.edots.home.enable = lib.mkEnableOption "Edots home (dotfiles + user packages)";
  options.edots.home.barStyle = lib.mkOption {
    type = lib.types.enum [ "full" "pill" "islands" "nothing" "punktum" ];
    default = "full";
  };
  options.edots.home.applications = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    default = {};
  };

  config = lib.mkIf config.edots.home.enable {
    home.packages =
      rice.shell ++ rice.capture ++ rice.barDeps ++ rice.cli ++ rice.fonts;
    fonts.fontconfig.enable = true;

    xdg.mimeApps.enable = true;
    xdg.mimeApps.defaultApplications =
      lib.optionalAttrs (
        (config.edots.home.applications ? fileManager)
        && (desktopFor config.edots.home.applications.fileManager != null)
      )
        { "inode/directory" = [ (desktopFor config.edots.home.applications.fileManager) ]; }
      // lib.optionalAttrs (
        (config.edots.home.applications ? browser)
        && (desktopFor config.edots.home.applications.browser != null)
      )
        {
          "text/html" = [ (desktopFor config.edots.home.applications.browser) ];
          "application/xhtml+xml" = [ (desktopFor config.edots.home.applications.browser) ];
          "x-scheme-handler/http" = [ (desktopFor config.edots.home.applications.browser) ];
          "x-scheme-handler/https" = [ (desktopFor config.edots.home.applications.browser) ];
        }
      // lib.optionalAttrs (
        (config.edots.home.applications ? terminal)
        && (desktopFor config.edots.home.applications.terminal != null)
      )
        { "x-terminal-emulator" = [ (desktopFor config.edots.home.applications.terminal) ]; }
      // lib.optionalAttrs (
        (config.edots.home.applications ? editor)
        && (desktopFor config.edots.home.applications.editor != null)
      )
        {
          "text/plain" = [ (desktopFor config.edots.home.applications.editor) ];
          "text/markdown" = [ (desktopFor config.edots.home.applications.editor) ];
        }
      // lib.optionalAttrs (
        (config.edots.home.applications ? media)
        && (desktopFor config.edots.home.applications.media != null)
      )
        {
          "video/mp4" = [ (desktopFor config.edots.home.applications.media) ];
          "video/x-matroska" = [ (desktopFor config.edots.home.applications.media) ];
          "audio/mpeg" = [ (desktopFor config.edots.home.applications.media) ];
        };

    # Конфіги КОПІЮЮТЬСЯ, а не лінкуються з read-only /nix/store: shell,
    # wallcolors.py та fish пишуть у ці теки. Згенеровані файли переживають rebuild.
    home.activation.edotsConfigs = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      cfg="$HOME/.config"
      copy() { # copy <src> <dst> [rsync-флаги]
        src="$1"; dst="$2"; shift 2
        if [ -L "$dst" ]; then run rm -f -- "$dst"; fi
        run mkdir -p "$dst"
        # 1) усе, крім згенерованих кольорів; 2) кольори — тільки якщо їх ще нема
        gen=""
        for g in colors.rasi colors.css gtk-colors.css fish-colors.fish kitty-colors.conf \
                 ghostty-colors.conf colors.toml colors.conf colors-wallpaper.json \
                 colors-wallpaper-light.json fish_variables; do
          gen="$gen --exclude=$g"
        done
        run ${pkgs.rsync}/bin/rsync -rE --chmod=u+rwX "$@" $gen "$src/" "$dst/"
        run ${pkgs.rsync}/bin/rsync -rE --chmod=u+rwX "$@" --ignore-existing "$src/" "$dst/"
      }

      if [ -L "$cfg/quickshell" ]; then run rm -f -- "$cfg/quickshell"; fi

      # перший запуск: бекап наявних конфігів
      if [ ! -e "$HOME/.local/state/edots/nix-installed" ]; then
        bak="$HOME/.config-backup-$(date +%Y%m%d-%H%M%S)"
        for d in ${lib.concatStringsSep " " configDirs}; do
          if [ -e "$cfg/$d" ]; then
            run mkdir -p "$bak/$(dirname "$d")"
            run cp -a "$cfg/$d" "$bak/$d"
          fi
        done
        run mkdir -p "$HOME/.local/state/edots"
        run touch "$HOME/.local/state/edots/nix-installed"
      fi

      # ці файли змінює користувач / Settings — не перетираємо
      keep="monitors.conf layout.conf swayidle.conf wallcolors-mode"
      excludes=""
      for f in $keep; do excludes="$excludes --exclude=/$f"; done
      copy ${repo + "/mango"} "$cfg/mango" $excludes
      for f in $keep; do
        if [ ! -e "$cfg/mango/$f" ]; then run install -m644 ${repo + "/mango"}/$f "$cfg/mango/$f"; fi
      done

      copy ${repo + "/quickshell/bar"} "$cfg/quickshell/bar" --exclude=/lockscreen/pam-auth
      copy ${repo + "/quickshell/scripts"} "$cfg/quickshell/scripts"
      run install -m755 ${pamAuth}/bin/pam-auth "$cfg/quickshell/bar/lockscreen/pam-auth"

      for d in swaync rofi kitty alacritty ghostty fish nvim fastfetch gtk-3.0 gtk-4.0; do
        copy ${repo}/$d "$cfg/$d"
      done
      copy ${repo + "/firefox/chrome"} "$cfg/firefox/chrome"
      copy ${repo + "/edots"} "$HOME/edots"
      for f in kdeglobals dolphinrc; do
        if [ ! -e "$cfg/$f" ]; then run install -m644 ${repo}/$f "$cfg/$f"; fi
      done

      # стиль бару — лише при першому встановленні, далі керує Settings
      run mkdir -p "$cfg/quickshell/config"
      if [ ! -e "$cfg/quickshell/config/bar.json" ]; then
        run install -m644 ${pkgs.writeText "bar.json" (builtins.toJSON { style = barStyle.bar; })} "$cfg/quickshell/config/bar.json"
      fi
      if [ ! -e "$cfg/quickshell/config/theme.json" ]; then
        run install -m644 ${pkgs.writeText "theme.json" (builtins.toJSON { design = barStyle.theme; })} "$cfg/quickshell/config/theme.json"
      fi
      run ${pkgs.python3}/bin/python3 ${repo + "/edots/bin/genconfig.py"} generate --quiet || true
    '';

    # Mirror sync.sh's portal configuration while keeping the files in the repo.
    xdg.configFile."xdg-desktop-portal/portals.conf".source =
      repo + "/xdg-desktop-portal/portals.conf";
    xdg.configFile."xdg-desktop-portal/mango-portals.conf".source =
      repo + "/xdg-desktop-portal/portals.conf";
    xdg.configFile."xdg-desktop-portal/Mango-portals.conf".source =
      repo + "/xdg-desktop-portal/portals.conf";
    xdg.configFile."xdg-desktop-portal/MangoWM-portals.conf".source =
      repo + "/xdg-desktop-portal/portals.conf";
    xdg.configFile."xdg-desktop-portal-wlr/config".source =
      repo + "/xdg-desktop-portal-wlr/config";
    # --- edots-portal (FileChooser) + CLI bin links ---
    xdg.dataFile."xdg-desktop-portal/portals/edots.portal".source = repo + "/xdg-desktop-portal/edots.portal";
    xdg.dataFile."dbus-1/services/org.freedesktop.impl.portal.desktop.edots.service".source = repo + "/xdg-desktop-portal/edots-portal.service";
    xdg.dataFile."applications/edots-picker.desktop".source = repo + "/edots/edots-picker.desktop";
    xdg.dataFile."icons/hicolor/scalable/apps/edots.svg".source = repo + "/docs/assets/img/products/edots.svg";

    home.file.".local/bin/edots" = { source = repo + "/edots/bin/edots"; executable = true; };
    home.file.".local/bin/edots-portal" = { source = repo + "/quickshell/bar/portal/edots-portal"; executable = true; };
    home.file.".local/bin/edots-portal-chooser" = { source = repo + "/quickshell/bar/portal/edots-portal-chooser"; executable = true; };
    home.file.".local/bin/upkg" = { source = repo + "/edots/tool-manager/upkg"; executable = true; };
    home.file.".local/bin/utimer" = { source = repo + "/edots/tool-manager/utimer"; executable = true; };
    home.file.".local/bin/gtk-reload" = { source = repo + "/edots/gtk-reload/gtk-reload"; executable = true; };
    home.sessionPath = [ "$HOME/.local/bin" ];

    # Сесійні змінні Wayland (еквівалент mango/env.conf)
    home.sessionVariables = {
      MOZ_ENABLE_WAYLAND = "1";
      QT_QPA_PLATFORM = "wayland";
      XDG_SESSION_TYPE = "wayland";
    };
  };
}
