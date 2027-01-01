# module.nix — NixOS-частина Edots (NixOS 26.05-ready): rice + hardware-фічі.
{ config, lib, pkgs, ... }:

let
  rice = import ./rice.nix { inherit pkgs; };
  cfg = config.edots;
  optionalPackage = name:
    lib.optional (lib.hasAttr name pkgs) pkgs.${name};
  optionalPackages = names:
    lib.concatLists (map optionalPackage names);
  appPackages =
    (lib.optionals (cfg.apps.fileManager == "nautilus") [ pkgs.nautilus ])
    ++ (lib.optionals (cfg.apps.fileManager == "dolphin") [ pkgs.dolphin ])
    ++ (lib.optionals (cfg.apps.fileManager == "yazi") [ pkgs.yazi ])
    ++ (lib.optionals (cfg.apps.browser == "firefox") [ pkgs.firefox ])
    ++ (lib.optionals (cfg.apps.browser == "chromium") [ pkgs.chromium ])
    ++ (lib.optionals (cfg.apps.browser == "zen") (optionalPackages [ "zen-browser" ]))
    ++ (lib.optionals (cfg.apps.browser == "brave") (optionalPackages [ "brave" ]))
    ++ (lib.optionals (cfg.apps.terminal == "ghostty") (optionalPackages [ "ghostty" ]))
    ++ (lib.optionals (cfg.apps.terminal == "alacritty") [ pkgs.alacritty ])
    ++ (lib.optionals (cfg.apps.editor == "vscode") (optionalPackages [ "vscode" ]))
    ++ (lib.optionals (cfg.apps.editor == "zed") (optionalPackages [ "zed-editor" ]))
    ++ (lib.optionals (cfg.apps.editor == "cursor") (optionalPackages [ "cursor" ]))
    ++ (lib.optionals (cfg.apps.media == "vlc") [ pkgs.vlc ])
    ++ (lib.optionals (cfg.apps.media == "mpv") [ pkgs.mpv ])
    ++ lib.optionals cfg.components.extraTerminals
      (optionalPackages [ "ghostty" "alacritty" ])
    ++ lib.optionals cfg.components.shellExtras
      (optionalPackages [ "starship" "tree" ])
    ++ lib.optionals cfg.components.ai
      (optionalPackages [ "ollama"]);
in
{
  options.edots = {
    enable = lib.mkEnableOption "Edots rice (MangoWM + Quickshell)";
    apps = {
      fileManager = lib.mkOption {
        type = lib.types.enum [ "nautilus" "dolphin" "yazi" "edots-files" "none" ];
        default = "nautilus";
      };
      browser = lib.mkOption {
        type = lib.types.enum [ "firefox" "chromium" "zen" "brave" "none" ];
        default = "firefox";
      };
      terminal = lib.mkOption {
        type = lib.types.enum [ "kitty" "ghostty" "alacritty" "none" ];
        default = "kitty";
      };
      editor = lib.mkOption {
        type = lib.types.enum [ "neovim" "vscode" "zed" "cursor" "none" ];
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
        rice.mango ++ rice.shell ++ rice.capture ++ rice.barDeps ++ rice.cli ++ rice.terms ++ appPackages;

      fonts.packages = rice.fonts;

      networking.networkmanager.enable = true;
      services.openssh.enable = lib.mkDefault true;
      networking.firewall.allowedTCPPorts = lib.mkDefault [ 22 ];

      services.pipewire = {
        enable = true;
        alsa.enable = true;
        alsa.support32Bit = true;
        pulse.enable = true;
        jack.enable = true;
      };
      security.rtkit.enable = true;

      services.power-profiles-daemon.enable = lib.mkDefault true;
      services.upower.enable = lib.mkDefault true;

      xdg.portal = {
        enable = true;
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
        serviceConfig = {
          ExecStart = "${pkgs.quickshell}/bin/qs -p %h/.config/quickshell/bar/shell.qml";
          Restart = "on-failure";
          RestartSec = 2;
        };
      };
    }

    # ── Фічі (кожна вимкнена — просто не оголошується) ──
    (lib.mkIf cfg.bluetooth.enable {
      hardware.bluetooth.enable = true;
    })

    (lib.mkIf cfg.virtualization.enable {
      virtualisation.libvirtd.enable = true;
      virtualisation.spiceUSBRedirection.enable = true;
      environment.systemPackages = [ pkgs.virt-manager pkgs.qemu_kvm ];
    })

    (lib.mkIf (cfg.vmGuest == "virtualbox") {
      virtualisation.virtualbox.guest.enable = true;
    })
    (lib.mkIf (cfg.vmGuest == "vmware") {
      virtualisation.vmware.guest.enable = true;
    })

    (lib.mkIf cfg.steam.enable {
      programs.steam.enable = true;
    })

    (lib.mkIf cfg.printing.enable {
      services.printing.enable = true;
    })

    (lib.mkIf cfg.flatpak.enable {
      services.flatpak.enable = true;
    })
  ]);
}
