# module.nix — NixOS-частина Edots (NixOS 26.05-ready): rice + hardware-фічі.
{ config, lib, pkgs, ... }:

let
  rice = import ./rice.nix { inherit pkgs; };
  edotsCli = pkgs.writeShellScriptBin "edots" ''
    exec ${pkgs.bash}/bin/bash ${../edots/bin/edots} "$@"
  '';
  mangoSession = (pkgs.runCommand "mango-session" { } ''
    mkdir -p "$out/share/wayland-sessions"
    printf '%s\n' \
      '[Desktop Entry]' \
      'Name=Mango' \
      'Comment=Mango Wayland Compositor' \
      'Exec=${pkgs.mangowc}/bin/mango' \
      'Type=Application' \
      'DesktopNames=Mango' \
      > "$out/share/wayland-sessions/mango.desktop"
  '') // {
    providedSessions = [ "mango" ];
  };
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
      [ (requiredPackage "starship") (requiredPackage "tree") ]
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
        rice.mango ++ rice.shell ++ rice.capture ++ rice.barDeps ++ rice.cli ++ appPackages
        ++ [ edotsCli ];

      fonts.packages = rice.fonts;

      networking.networkmanager.enable = lib.mkDefault true;

      services.pipewire = {
        enable = lib.mkDefault true;
        alsa.enable = lib.mkDefault true;
        alsa.support32Bit = lib.mkDefault true;
        pulse.enable = lib.mkDefault true;
        jack.enable = lib.mkDefault true;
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
      services.displayManager.sessionPackages = [ mangoSession ];

      # Бар: systemd user-сервіс із явним -p (фікс «дефолтний конф після сліпу»).
      systemd.user.services.edots-bar = {
        description = "Edots Quickshell bar (explicit -p, survives resume)";
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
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
