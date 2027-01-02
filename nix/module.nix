# module.nix — NixOS-частина Edots (NixOS 26.05-ready): rice + hardware-фічі.
{ config, lib, pkgs, ... }:

let
  rice = import ./rice.nix { inherit pkgs; };
  repo = ../.;
  # Expose edots in the system profile: MangoWM is started by the display
  # manager with a minimal PATH that does not include ~/.local/bin.
  edotsCli = pkgs.writeShellScriptBin "edots" ''
    export EDOTS_REPO_DIR=${lib.escapeShellArg (toString repo)}
    exec ${pkgs.bash}/bin/bash ${repo + "/edots/bin/edots"} "$@"
  '';
  # PATH для user-сервісів: без нього бар і swayidle не знаходять команди
  userPath = "/run/wrappers/bin:/etc/profiles/per-user/%u/bin:/run/current-system/sw/bin:%h/.local/bin";
  cfg = config.edots;
  requiredPackage = name:
    let package = lib.attrByPath (lib.splitString "." name) null pkgs;
    in if package != null then package
    else throw "Edots: the selected NixOS package `${name}` is not available in nixpkgs.";
  selectedPackage = choice: option: name:
    lib.optional (choice == option) (requiredPackage name);
  appPackages =
    selectedPackage cfg.apps.fileManager "nautilus" "nautilus"
    ++ selectedPackage cfg.apps.fileManager "dolphin" "kdePackages.dolphin"
    ++ selectedPackage cfg.apps.fileManager "yazi" "yazi"
    ++ selectedPackage cfg.apps.browser "firefox" "firefox"
    ++ selectedPackage cfg.apps.browser "chromium" "chromium"
    ++ selectedPackage cfg.apps.browser "brave" "brave"
    ++ selectedPackage cfg.apps.terminal "kitty" "kitty"
    ++ selectedPackage cfg.apps.terminal "ghostty" "ghostty"
    ++ selectedPackage cfg.apps.terminal "alacritty" "alacritty"
    ++ selectedPackage cfg.apps.editor "neovim" "neovim"
    ++ selectedPackage cfg.apps.editor "vscode" "vscode"
    ++ selectedPackage cfg.apps.editor "zed" "zed-editor"
    ++ selectedPackage cfg.apps.media "vlc" "vlc"
    ++ selectedPackage cfg.apps.media "mpv" "mpv"
    ++ lib.optionals cfg.components.extraTerminals
      [ (requiredPackage "ghostty") (requiredPackage "alacritty") ]
    ++ lib.optionals cfg.components.shellExtras
      [ (requiredPackage "starship") (requiredPackage "tree") (requiredPackage "figlet") ]
    ++ lib.optionals cfg.components.ai
      [ (requiredPackage "ollama") ];
in
{
  options.edots = {
    enable = lib.mkEnableOption "Edots rice (MangoWM + Quickshell)";
    apps = {
      fileManager = lib.mkOption {
        type = lib.types.enum [ "nautilus" "dolphin" "yazi" "none" ];
        default = "nautilus";
      };
      browser = lib.mkOption {
        type = lib.types.enum [ "firefox" "chromium" "brave" "none" ];
        default = "firefox";
      };
      terminal = lib.mkOption {
        type = lib.types.enum [ "kitty" "ghostty" "alacritty" "none" ];
        default = "kitty";
      };
      editor = lib.mkOption {
        type = lib.types.enum [ "neovim" "vscode" "zed" "none" ];
        default = "neovim";
      };
      media = lib.mkOption {
        type = lib.types.enum [ "vlc" "mpv" "none" ];
        default = "vlc";
      };
    };
    components = {
      extraTerminals = lib.mkOption { type = lib.types.bool; default = true; };
      shellExtras = lib.mkOption { type = lib.types.bool; default = true; };
      ai = lib.mkOption { type = lib.types.bool; default = false; };
      gaming = lib.mkOption { type = lib.types.bool; default = true; };
    };
    bluetooth.enable = lib.mkOption {
      type = lib.types.bool; default = true;
      description = "Bluetooth (hardware.bluetooth).";
    };
    virtualization.enable = lib.mkOption {
      type = lib.types.bool; default = true;
      description = "Libvirt/QEMU/KVM + virt-manager (хост для віртуалок).";
    };
    vmGuest = lib.mkOption {
      type = lib.types.enum [ "none" "virtualbox" "vmware" ];
      default = "none";
      description = "Guest additions, якщо NixOS ставиться ВСЕРЕДИНУ ВМ.";
    };
    steam.enable = lib.mkOption {
      type = lib.types.bool; default = true;
    };
    printing.enable = lib.mkOption {
      type = lib.types.bool; default = true;
    };
    flatpak.enable = lib.mkOption {
      type = lib.types.bool; default = true;
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    # ── Ядро rice ──
    {
      nixpkgs.config.allowUnfree = lib.mkDefault true;

      environment.systemPackages =
        rice.shell ++ rice.capture ++ rice.barDeps ++ rice.cli ++ appPackages
        ++ [ edotsCli ];

      fonts.packages = rice.fonts;

      # Пакет, сесія для DM, xwayland/портали — офіційний модуль nixpkgs
      programs.mango.enable = lib.mkDefault true;
      security.polkit.enable = lib.mkDefault true;
      hardware.graphics.enable = lib.mkDefault true;
      programs.dconf.enable = lib.mkDefault true;

      # Lock screen: без цих PAM-сервісів пароль не приймається
      security.pam.services.quickshell-lock = { };
      security.pam.services.swaylock = { };

      # typelib-и для python-gobject (edots-portal)
      environment.pathsToLink = [ "/lib/girepository-1.0" ];
      environment.sessionVariables.GI_TYPELIB_PATH = [ "/run/current-system/sw/lib/girepository-1.0" ];

      systemd.user.services.edots-swayidle = {
        description = "Edots idle manager";
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        environment.PATH = lib.mkForce userPath;
        serviceConfig = {
          ExecStart = "${pkgs.swayidle}/bin/swayidle -w -C %h/.config/mango/swayidle.conf";
          Restart = "on-failure";
          RestartSec = 2;
        };
      };

      networking.networkmanager.enable = lib.mkDefault true;

      services.pipewire = {
        enable = lib.mkDefault true;
        alsa.enable = lib.mkDefault true;
        alsa.support32Bit = lib.mkDefault true;
        pulse.enable = lib.mkDefault true;
      };
      security.rtkit.enable = lib.mkDefault true;

      services.power-profiles-daemon.enable = lib.mkDefault true;
      services.upower.enable = lib.mkDefault true;

      xdg.portal = {
        enable = lib.mkDefault true;
        extraPortals = [
          pkgs.xdg-desktop-portal-wlr
          pkgs.xdg-desktop-portal-gtk
        ];
      };

      # Display manager: mkDefault — якщо у вашій configuration.nix вже є DM,
      # він переможе; інакше sddm(wayland) + сесія mango за замовчуванням.
      services.displayManager.sddm.enable = lib.mkDefault true;
      services.displayManager.sddm.wayland.enable = lib.mkDefault true;
      services.displayManager.defaultSession = lib.mkDefault "mango";

      # Бар: systemd user-сервіс із явним -p (фікс «дефолтний конф після сліпу»).
      systemd.user.services.edots-bar = {
        description = "Edots Quickshell bar (explicit -p, survives resume)";
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        environment.PATH = lib.mkForce userPath;
        serviceConfig = {
          ExecStart = "${pkgs.quickshell}/bin/qs -p %h/.config/quickshell/bar/shell.qml";
          Restart = "on-failure";
          RestartSec = 2;
        };
      };
    }

    # ── Фічі (кожна вимкнена — просто не оголошується) ──
    (lib.mkIf cfg.bluetooth.enable {
      hardware.bluetooth.enable = lib.mkDefault true;
    })

    (lib.mkIf cfg.virtualization.enable {
      virtualisation.libvirtd.enable = lib.mkDefault true;
      virtualisation.spiceUSBRedirection.enable = lib.mkDefault true;
      environment.systemPackages = [ pkgs.virt-manager pkgs.qemu_kvm ];
    })

    (lib.mkIf (cfg.vmGuest == "virtualbox") {
      virtualisation.virtualbox.guest.enable = true;
    })
    (lib.mkIf (cfg.vmGuest == "vmware") {
      virtualisation.vmware.guest.enable = true;
    })

    (lib.mkIf cfg.components.gaming {
      programs.gamemode.enable = lib.mkDefault true;
    })

    (lib.mkIf cfg.steam.enable {
      programs.steam.enable = lib.mkDefault true;
    })

    (lib.mkIf cfg.printing.enable {
      services.printing.enable = lib.mkDefault true;
    })

    (lib.mkIf cfg.flatpak.enable {
      services.flatpak.enable = lib.mkDefault true;
    })
  ]);
}
