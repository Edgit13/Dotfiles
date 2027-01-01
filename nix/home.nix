# home.nix — home-manager частина Edots: dotfiles з репозиторію + user-пакети.
#
# ВАЖЛИВО: runtime-файли (~/.config/quickshell/config/*.json,
# config/active-preset, config/presets/) НЕ лінкуємо — їх пише shell/matugen.
# Решта symlink-иться на flake source; на NixOS це immutable /nix/store.
{ config, lib, pkgs, ... }:

let
  rice = import ./rice.nix { inherit pkgs; };
  # Шлях до кореня репозиторію (цей файл лежить у <repo>/nix/)
  repo = ../.;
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
      rice.mango ++ rice.shell ++ rice.capture ++ rice.barDeps ++ rice.cli ++ rice.fonts;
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

    home.activation.edotsPreferences = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      qs_config_home="$HOME/.config/quickshell"
      if [ -L "$qs_config_home" ] && [ ! -e "$qs_config_home" ]; then
        rm -f -- "$qs_config_home"
      fi
      mkdir -p "$qs_config_home/config"
      ${pkgs.jq}/bin/jq -n \
        --arg style "${barStyle.bar}" \
        '{style: $style}' > "$qs_config_home/config/bar.json"
      ${pkgs.jq}/bin/jq -n \
        --arg design "${barStyle.theme}" \
        '{design: $design}' > "$qs_config_home/config/theme.json"
    '';

    # --- Quickshell (бар + Settings/Dashboard/TaskManager) ---
    xdg.configFile."quickshell/bar".source = repo + "/quickshell/bar";
    xdg.configFile."quickshell/scripts".source = repo + "/quickshell/scripts";
    # colors.json / settings.json / tasks.json / config/ — НЕ керуємо (runtime).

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
    xdg.configFile."systemd/user/swayidle.service".source = pkgs.writeText
      "edots-swayidle.service"
      (builtins.replaceStrings
        [ "/usr/bin/swayidle" ]
        [ "${pkgs.swayidle}/bin/swayidle" ]
        (builtins.readFile (repo + "/systemd/swayidle.service")));

    # --- MangoWM (усі conf; blur-рядки дописує CompositorFx — див. README) ---
    xdg.configFile."mango".source = repo + "/mango";

    # --- Решта конфігів rice ---
    xdg.configFile."swaync".source = repo + "/swaync";
    xdg.configFile."rofi".source = repo + "/rofi";
    xdg.configFile."kitty".source = repo + "/kitty";
    xdg.configFile."alacritty".source = repo + "/alacritty";
    xdg.configFile."ghostty".source = repo + "/ghostty";
    xdg.configFile."fish".source = repo + "/fish";
    xdg.configFile."nvim".source = repo + "/nvim";
    xdg.configFile."fastfetch".source = repo + "/fastfetch";
    xdg.configFile."gtk-3.0".source = repo + "/gtk-3.0";
    xdg.configFile."gtk-4.0".source = repo + "/gtk-4.0";
    xdg.configFile."firefox/chrome".source = repo + "/firefox/chrome";

    home.file.".config/kdeglobals".source = repo + "/kdeglobals";
    home.file.".config/dolphinrc".source = repo + "/dolphinrc";
    home.file."edots".source = repo + "/edots";   # CLI-утиліти (utimer/upkg/task-manager)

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
