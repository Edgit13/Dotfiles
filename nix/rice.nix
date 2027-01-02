# rice.nix — ядро пакетів Edots (Wayland-стек rice, без десктопних додатків).
# Відібрано з install.sh + реальних runtime-залежностей бару/скриптів.
{ pkgs }:

{
  # --- Композитор та shell ---
  mango = [ pkgs.mango ];             # mangowc — застарілий аліас
  shell = [ pkgs.quickshell ];              # nixpkgs-unstable; для git-версії — flake input

  # --- Capture / OCR / Lens / запис (screentool у bar shell) ---
  capture = [
    pkgs.grim
    pkgs.slurp
    pkgs.imagemagick            # `magick`
    pkgs.wl-clipboard           # wl-copy / wl-paste
    pkgs.wf-recorder
    (pkgs.tesseract.override { enableLanguages = [ "eng" "ukr" "rus" ]; })
    pkgs.libnotify              # notify-send
    pkgs.ffmpeg                 # конвертація, запис, прев'ю
    pkgs.pulseaudio             # pactl, paplay (сервер — pipewire)
    pkgs.zenity                 # діалоги edots-portal
    pkgs.glib                   # gsettings, gio
    pkgs.gsettings-desktop-schemas
    pkgs.gtk3                   # gtk-launch
    pkgs.pciutils               # lspci (hardware.py)
    pkgs.lm_sensors             # sensors (genconfig.py)
    pkgs.file
    pkgs.zip
    pkgs.kdePackages.breeze     # QT_STYLE_OVERRIDE=breeze з mango/env.conf
    pkgs.kdePackages.plasma-integration # QT_QPA_PLATFORMTHEME=kde
    pkgs.wlrctl                 # optional browser sidebar actions
    pkgs.wtype
  ];

  # --- Поверхні пігулки ---
  barDeps = [
    pkgs.awww                   # wallpaper
    pkgs.matugen                # colors.json
    pkgs.cliphist
    pkgs.brightnessctl
    pkgs.playerctl
    pkgs.wlr-randr              # DisplayService / gamemode
    pkgs.wlopm                  # swayidle / sessionidle DPMS
    pkgs.networkmanagerapplet   # nm-applet (tray)
    pkgs.blueman
    pkgs.swaynotificationcenter
    pkgs.swayidle
    pkgs.swaylock-effects
    pkgs.rofi
    pkgs.kitty                  # upkg / термінал у Task Manager
    pkgs.gammastep              # нічний режим (Night light)
    pkgs.easyeffects            # Audio Studio (EQ / RNNoise)
  ];

  # --- CLI/стиль rice ---
  cli = [
    pkgs.fish pkgs.btop pkgs.fastfetch pkgs.cava
    pkgs.eza pkgs.bat pkgs.fzf pkgs.ripgrep pkgs.jq
    pkgs.git pkgs.gh pkgs.curl pkgs.wget pkgs.bc pkgs.unzip
    pkgs.xdg-utils
    (pkgs.python3.withPackages (ps: [ ps.pillow ps.pygobject3 ps.numpy ps.opencv4 ]))
  ];

  # --- Шрифти ---
  fonts = [
    pkgs.nerd-fonts.jetbrains-mono
    pkgs.fira-code
    pkgs.material-symbols        # Material Symbols (іконки бару)
    pkgs.noto-fonts
    pkgs.noto-fonts-color-emoji
    pkgs.noto-fonts-cjk-sans
    pkgs.dejavu_fonts
    # SF Pro Display / SF Mono — НЕ у вільних репозиторіях (Apple).
    # Покласти вручну: ~/.local/share/fonts/  (див. README «Відомі прогалини»)
  ];
}
