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

`./install.sh` розрізняє встановлену систему й live ISO. На встановленій системі
додає Edots до `configuration.nix`, перевіряє evaluation, і лише потім запускає
`nixos-rebuild switch`. Існуючий сторонній `flake.nix` не перезаписує: показує
інструкції для ручної інтеграції.

Для нового UEFI-інсталу guided mode використовує `nix-community/disko` з GPT,
EFI та ext4. Перед форматуванням показує повний диск і вимагає ввести точний
рядок `ERASE /dev/...`; `--auto` не обирає диск самостійно та вимагає явно
передати `--disk=/dev/... --erase-disk`. Для BIOS, Btrfs, LUKS, dual-boot чи
іншого custom layout вручну розміть і змонтуй розділи в `/mnt`, потім вибери
встановлення на змонтований target.

У свіжому інсталі вибрані програми, компоненти, користувач, пароль-хеш і
`disko.devices` записуються в `/mnt/etc/nixos/configuration.nix`. Пароль
запитується приховано та зберігається окремо як hash у target-системі; він не
потрапляє до Nix store. `/mnt/etc/nixos/flake.nix` лише підключає inputs і
модулі. Конфіги перед оновленням зберігаються з timestamp backup; невдала
evaluation або rebuild на встановленій системі повертає попередній конфіг.

Guided disk mode свідомо обмежений UEFI + ext4. Інші filesystem, шифрування,
swap, BIOS та dual-boot мають пройти через ручне монтування — інсталятор не
вгадує небезпечну або machine-specific розмітку.

Цей потік спирається на стандартну послідовність NixOS `nixos-generate-config`
→ `nixos-install` та на реальні шаблони `disko`:
[NixOS Installation Guide](https://wiki.nixos.org/wiki/NixOS_Installation_Guide),
[disko quickstart](https://github.com/nix-community/disko/blob/master/docs/quickstart.md),
[disko templates](https://github.com/nix-community/disko-templates).

Бар стартує systemd user-сервісом (`edots-bar`) з явним `-p` до вашого
`shell.qml` + `Restart=on-failure` — після сліпу/падіння піднімається саме
ваш конфіг, а не дефолтний.

## Feature flags (module.nix)

`edots.bluetooth.enable` (true) · `edots.virtualization.enable` (true — libvirtd/QEMU/virt-manager,
користувача додано в групу `libvirtd`) · `edots.vmGuest` (`none|virtualbox|vmware` — guest additions,
якщо NixOS ВСЕРЕДИНІ ВМ) · `edots.steam.enable` · `edots.printing.enable` · `edots.flatpak.enable`.

`edots.apps` повторює вибір normal-інсталлера:
`fileManager` (`nautilus|dolphin|yazi|none`) ·
`browser` (`firefox|chromium|brave|none`) ·
`terminal` (`kitty|ghostty|alacritty|none`) ·
`editor` (`neovim|vscode|zed|none`) ·
`media` (`vlc|mpv|none`).

Вибрані програми явно додаються в `environment.systemPackages`. Якщо вибраний
пакет відсутній у nixpkgs, evaluation завершується з поясненням замість тихого
пропуску. Zen Browser, Cursor та Edots Files не пропонуються NixOS UI: для них
ще немає перевіреного package mapping, тож інсталятор не обіцяє їх встановити.

Після першого входу пароль вже заданий під час встановлення; за потреби його
можна змінити командою `passwd`.
