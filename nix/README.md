# Edots — Nix adaptation

Адаптація rice **MangoWM + Quickshell** для NixOS/home-manager.
База — Arch-система користувача ( EndeavourOS ), повний список пакетів
див. у `../docs` або у вихідному інвентарі; тут — тільки rice-ядро.

## Структура

| Файл | Призначення |
|---|---|
| `flake.nix` | inputs (nixpkgs-unstable, home-manager, офіційний `github:mangowm/mango`) + модулі |
| `rice.nix` | пакетне ядро rice (shell/capture/barDeps/cli/terms/fonts) |
| `module.nix` | NixOS: пакети, шрифти, pipewire/bluetooth/NetworkManager, портали |
| `home.nix` | home-manager: symlink-конфіги з репо + user-пакети + session vars |
| `mango.nix` | опційний повністю декларативний MangoWM (HM `wayland.windowManager.mango.settings`) |

## Підключення

```nix
# flake.nix користувача
{
  inputs.edots.url = "github:Edgit13/Dotfiles";   # або path:./Dotfiles
  inputs.edots.inputs.nixpkgs.follows = "nixpkgs";
  inputs.mango.url = "github:mangowm/mango";
  inputs.mango.inputs.nixpkgs.follows = "nixpkgs";

  outputs = inputs@{ self, nixpkgs, home-manager, edots, mango, ... }: {
    nixosConfigurations.HOST = nixpkgs.lib.nixosSystem {
      modules = [
        ./hardware-configuration.nix
        home-manager.nixosModules.home-manager
        mango.nixosModules.mango          # programs.mango.enable = true
        edots.nixosModules.edots          # edots.enable = true
        { programs.mango.enable = true;
          services.displayManager.defaultSession = "mango"; }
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
4. **CompositorFx** дописує `blur_layer` рядки в `mango/config.conf` — symlink
   пропускає запис у робочу копію репо (git diff після зміни blur — норма;
   альтернатива: тримати mango-config окремою копією, не symlink).
5. **Сесія MangoWM**: з `mango.nixosModules.mango` — `programs.mango.enable` +
   `services.displayManager.defaultSession = "mango"`. Без flake: nixpkgs
   `pkgs.mangowc` + власний `share/wayland-sessions/mango.desktop`.
6. **Драйвери/GPU, hostname, luks, swap** — machine-specific, поза scope rice.

## Перевірка

```sh
nix flake check          # у теці nix/ репо (потребує flake-репо як git)
nix eval .#nixosModules.edots --apply 'x: x ? config'   # швидкий sanity
```

## Інсталятор NixOS

`./install.sh` використовує Dux Modular Shell як NixOS desktop shell. На
встановленій системі він додає налаштування до `configuration.nix`, генерує
flake лише для inputs/modules, перевіряє evaluation і тільки тоді запускає
`nixos-rebuild switch`. Сторонній `flake.nix` не перезаписує.

У свіжому встановленні вибрані програми додаються до профілю користувача через
`home.packages` у `configuration.nix`. Інсталятор запитує пароль приховано й
зберігає лише hash у target-системі; відкритий пароль не потрапляє до
конфігурації чи Nix store. Перед змінами створюється backup; невдала evaluation
або rebuild на встановленій системі відновлює попередній конфіг.

Guided disk mode обмежений UEFI + GPT + EFI + ext4 через `nix-community/disko`.
Інсталятор показує вибраний диск і вимагає точне підтвердження `ERASE /dev/...`.
`--auto` не вгадує диск: потрібні явні `--disk=/dev/... --erase-disk`. Для BIOS,
Btrfs, LUKS, swap, dual-boot чи іншої розмітки вручну змонтуй систему в `/mnt`
і вибери встановлення на вже змонтований target.

Джерела: [NixOS Installation Guide](https://wiki.nixos.org/wiki/NixOS_Installation_Guide),
[disko quickstart](https://github.com/nix-community/disko/blob/master/docs/quickstart.md),
[Dux Modular Shell for NixOS](https://duxlabs.dev/docs/2.0/dms/nixos-flake).

## Опційні Edots-модулі

`nix/module.nix` і `nix/home.nix` залишаються окремою інтеграцією MangoWM +
Quickshell для тих, хто хоче саме Edots rice замість DMS. `edots.apps` підтримує
`fileManager` (`nautilus|dolphin|yazi|none`), `browser`
(`firefox|chromium|brave|none`), `terminal` (`kitty|ghostty|alacritty|none`),
`editor` (`neovim|vscode|zed|none`) і `media` (`vlc|mpv|none`). Вибраний пакет,
якщо відсутній у nixpkgs, завершує evaluation з явною помилкою.

Модуль також надає `edots.bluetooth.enable`,
`edots.virtualization.enable` (libvirt/QEMU/virt-manager),
`edots.vmGuest` (`none|virtualbox|vmware`), `edots.steam.enable`,
`edots.printing.enable` і `edots.flatpak.enable`.
