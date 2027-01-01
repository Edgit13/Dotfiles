# Edots — Nix adaptation

Адаптація rice **MangoWM + Quickshell** для NixOS/home-manager.
База — Arch-система користувача ( EndeavourOS ), повний список пакетів
див. у `../docs` або у вихідному інвентарі; тут — тільки rice-ядро.

## Структура

| Файл | Призначення |
|---|---|
| `flake.nix` | inputs (nixpkgs-unstable, home-manager) + модулі |
| `rice.nix` | пакетне ядро rice (shell/capture/barDeps/cli/terms/fonts) |
| `module.nix` | NixOS: пакети, шрифти, pipewire/bluetooth/NetworkManager, портали |
| `home.nix` | home-manager: dotfiles із `sync.sh`, Nix-сумісна user-служба, user-пакети + session vars |
| `mango.nix` | опційний повністю декларативний MangoWM (HM `wayland.windowManager.mango.settings`) |

## Підключення

```nix
# flake.nix користувача
{
  inputs.edots.url = "github:Edgit13/Dotfiles";   # або path:./Dotfiles
  inputs.edots.inputs.nixpkgs.follows = "nixpkgs";
  outputs = inputs@{ self, nixpkgs, home-manager, edots, ... }: {
    nixosConfigurations.HOST = nixpkgs.lib.nixosSystem {
      modules = [
        ./hardware-configuration.nix
        home-manager.nixosModules.home-manager
        edots.nixosModules.edots          # edots.enable = true
      ];
    };
  };
}
```

```nix
# home.nix користувача
{ inputs, ... }: {
  imports = [ inputs.edots.homeManagerModules.edots ];
  edots.home.enable = true;
}
```

## Відомі прогалини (чесно)

1. **AUR-only пакети** — у nixpkgs немає або лише сторонні flake:
   `anydesk-bin`, `viber`, `curseforge`, `handy-bin`, `quicksnip-git`,
   `virtualbox-bin` (→ `pkgs.virtualbox`), `zed` (→ `pkgs.zed-editor`).
   Flatpak-застосунки залишаються flatpak: `services.flatpak.enable = true`.
   `snapd` на NixOS — не існує; що було через snap — встановлювати інакше.
2. **Шрифти Apple**: SF Pro Display / SF Mono — вручну у `~/.local/share/fonts/`
   (ліцензійно не поширюються nixpkgs). Без них бар впаде на fallback —
   у Defaults зміни `appearance.uiFont/monoFont`.
3. **Runtime-файли** `quickshell/{colors.json,settings.json,tasks.json,active-preset,presets/}`
   свідомо НЕ в store: їх пишуть matugen/Config/TasksStore. Вони з'являться самі.
   У репо їх варто додати в `.gitignore`.
   Home Manager також підключає всі symlink-конфіги та helper-команди з
   `sync.sh`; оригінальні dotfiles залишаються в репозиторії. Для `swayidle`
   Nix генерує еквівалентний unit із виконуваним файлом із nixpkgs. Fish
   знаходить браузер у `PATH`, не покладаючись на `/usr/bin`. `edots` також
   доступний у системному `PATH`, щоб його викликали Mango keybinds поза
   інтерактивним shell.
   Flake-конфіги в `~/.config` посилаються на immutable `/nix/store`: змінюй
   їх у checkout репозиторію й перебудовуй систему, а не редагуй посилання напряму.
4. **CompositorFx** дописує `blur_layer` рядки в `mango/config.conf` — symlink
   пропускає запис у робочу копію репо (git diff після зміни blur — норма;
   альтернатива: тримати mango-config окремою копією, не symlink).
5. **Сесія MangoWM**: інсталятор використовує звичайний nixpkgs-пакет
   `pkgs.mangowc` і генерує `mango.desktop`; окремий Mango flake input не потрібен.
6. **Драйвери/GPU, hostname, luks, swap** — machine-specific, поза scope rice.

## Перевірка

```sh
nix flake check          # у теці nix/ репо (потребує flake-репо як git)
nix eval .#nixosModules.edots --apply 'x: x ? config'   # швидкий sanity
```

## Інсталятор NixOS

`./install.sh` встановлює власний Edots desktop: MangoWM із nixpkgs і Quickshell
для панелі та shell-компонентів. На встановленій системі інсталятор зберігає
чинні параметри `configuration.nix` і створює окремий `edots-installer.nix` модуль;
flake підключає обидва файли та inputs. Так чинні налаштування користувача не
перезаписуються й не блокують установку через дублювання атрибутів. Старий
позначений блок інсталятора переноситься в новий файл із резервною копією.
Інсталятор перевіряє evaluation до `nixos-rebuild switch` і не перезаписує сторонній flake.

Вибрані програми й компоненти задаються опціями `edots.*` у
`edots-installer.nix`; Edots-модуль перевіряє package mappings і додає програми
до системного профілю. Інсталятор запитує пароль приховано й зберігає лише hash
у target-системі; відкритий пароль не потрапляє до конфігурації чи Nix store.
Перед змінами створюється backup; невдала evaluation або rebuild на
встановленій системі відновлює попередній конфіг.

Guided disk mode обмежений UEFI + GPT + EFI + ext4 через `nix-community/disko`.
Інсталятор показує вибраний диск і вимагає точне підтвердження `ERASE /dev/...`.
`--auto` не вгадує диск: потрібні явні `--disk=/dev/... --erase-disk`. Для BIOS,
Btrfs, LUKS, swap, dual-boot чи іншої розмітки вручну змонтуй систему в `/mnt`
і вибери встановлення на вже змонтований target.

Джерела: [NixOS Installation Guide](https://wiki.nixos.org/wiki/NixOS_Installation_Guide),
[disko quickstart](https://github.com/nix-community/disko/blob/master/docs/quickstart.md).

## Edots options

`nix/module.nix` і `nix/home.nix` — системний та Home Manager модулі,
які використовує інсталятор. `edots.apps` підтримує
`fileManager` (`nautilus|dolphin|yazi|none`), `browser`
(`firefox|chromium|brave|none`), `terminal` (`kitty|ghostty|alacritty|none`),
`editor` (`neovim|vscode|zed|none`) і `media` (`vlc|mpv|none`). Вибраний пакет,
якщо відсутній у nixpkgs, завершує evaluation з явною помилкою.

Модуль також надає `edots.bluetooth.enable`,
`edots.virtualization.enable` (libvirt/QEMU/virt-manager),
`edots.vmGuest` (`none|virtualbox|vmware`), `edots.steam.enable`,
`edots.printing.enable` і `edots.flatpak.enable`.
