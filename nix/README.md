# Edots — Nix adaptation

Adaptation of the **MangoWM + Quickshell** rice for NixOS/home-manager.
The base is the user's Arch system (EndeavourOS); see `../docs` or the original
inventory for the full package list — only the rice core lives here.

## Structure

| File | Purpose |
|---|---|
| `flake.nix` | inputs (nixpkgs-unstable, home-manager) + modules |
| `rice.nix` | rice package core (shell/capture/barDeps/cli/terms/fonts) |
| `module.nix` | NixOS: packages, fonts, pipewire/bluetooth/NetworkManager, portals |
| `home.nix` | home-manager: dotfiles from `sync.sh`, Nix-compatible user service, user packages + session vars |
| `mango.nix` | optional fully declarative MangoWM (HM `wayland.windowManager.mango.settings`) |

## Connecting it

```nix
# your flake.nix
{
  inputs.edots.url = "github:Edgit13/Dotfiles?dir=nix";   # locally: path:./Dotfiles/nix
  inputs.edots.inputs.nixpkgs.follows = "nixpkgs";
  inputs.edots.inputs.home-manager.follows = "home-manager";
  inputs.home-manager.url = "github:nix-community/home-manager";
  inputs.home-manager.inputs.nixpkgs.follows = "nixpkgs";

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
# user home.nix
{ inputs, ... }: {
  imports = [ inputs.edots.homeManagerModules.edots ];
  edots.home.enable = true;
}
```

## Known gaps (honest)

1. **AUR-only packages** — not in nixpkgs, or only via third-party flakes:
   `anydesk-bin`, `viber`, `curseforge`, `handy-bin`, `quicksnip-git`,
   `virtualbox-bin` (→ `pkgs.virtualbox`), `zed` (→ `pkgs.zed-editor`).
   Flatpak apps stay on Flatpak: `services.flatpak.enable = true`.
   `snapd` does not exist on NixOS; anything installed via snap needs another route.
2. **Apple fonts**: SF Pro Display / SF Mono — install manually into
   `~/.local/share/fonts/` (not redistributable in nixpkgs). Without them the bar
   falls back; adjust `appearance.uiFont/monoFont` in Defaults.
3. **Runtime files** `quickshell/{colors.json,settings.json,tasks.json,active-preset,presets/}`
   are intentionally NOT in the store: matugen/Config/TasksStore write them. They
   appear on their own. They should be added to `.gitignore` in the repo.
   Home Manager also wires all symlink configs and helper commands from
   `sync.sh`; the original dotfiles stay in the repository. For `swayidle`,
   Nix generates an equivalent unit using an executable file from nixpkgs. Fish
   finds the browser in `PATH` instead of relying on `/usr/bin`.
4. **CompositorFx** appends `blur_layer` lines to `mango/config.conf` — the symlink
   lets writes reach the working copy in the repo (a git diff after changing blur
   is normal; alternative: keep mango-config as a separate copy, not a symlink).
5. **MangoWM session**: the installer uses the regular nixpkgs package
   `pkgs.mango` through the `programs.mango` module; no separate Mango flake
   input is needed.
6. **Drivers/GPU, hostname, LUKS, swap** — machine-specific, outside rice scope.

## Checks

```sh
nix flake check          # in the repo's nix/ directory (needs a flake repo with git)
nix eval .#nixosModules.edots --apply 'x: x ? config'   # quick sanity check
```

## NixOS installer

The interactive installer is an English, arrow-key TUI. It needs only one
command to start; everything after that is menu selection, with no manual
commands, partitioning, or config editing:

```sh
curl -fsSL https://raw.githubusercontent.com/Edgit13/Dotfiles/master/install.sh | bash
```

On NixOS, `install.sh` opens this TUI automatically. You can also launch it
directly:

```sh
curl -fsSL https://raw.githubusercontent.com/Edgit13/Dotfiles/master/nix/tui.sh | bash
```

- **Live ISO / clean system:** choose the disk (UEFI or BIOS), username and
  password, applications, optional components, review the summary and confirm.
  The installer partitions GPT + ext4 with `nix-community/disko`, generates
  `/mnt/etc/nixos/flake.nix`, and runs
  `nixos-install --flake path:/mnt/etc/nixos#edots`. UEFI enables systemd-boot;
  BIOS enables GRUB.
- **Installed NixOS:** the TUI adds Edots to the current configuration, keeps
  `configuration.nix`, creates a separate `edots-installer.nix`, and runs
  `nixos-rebuild switch --flake path:/etc/nixos#edots`. If
  `/etc/nixos/flake.nix` belongs to another configuration it is not overwritten —
  the installer prints a ready-to-use snippet for manual integration.

Nix fetches flake inputs itself and local directories are passed as `path:...`,
so no system `git` is required and there are no `executing 'git'` or dirty-git-tree
errors. The old password is never stored in the config or Nix store; only a hash
is written to the target. Changes are backed up first, and a failed evaluation or
rebuild on an installed system restores the previous config.

Automation flags: `--auto` (on live media installs to disk; on an installed
system rebuilds), `--disk=/dev/... --erase-disk` (required for `--auto` on live
media), `--user=`, `--password=`, `--fm=`, `--browser=`, `--term=`, `--ide=`,
`--media=`, `--bar-style=`, `--with=`, `--without=`. Override the flake URL with
`EDOTS_FLAKE_URL=path:/path/to/Dotfiles/nix`. For VM tests: `EDOTS_NO_REBOOT=1`.

Sources: [NixOS Installation Guide](https://wiki.nixos.org/wiki/NixOS_Installation_Guide),
[disko quickstart](https://github.com/nix-community/disko/blob/master/docs/quickstart.md).

## Edots options

`nix/module.nix` and `nix/home.nix` are the system and Home Manager modules used
by the installer. `edots.apps` supports
`fileManager` (`nautilus|dolphin|yazi|none`), `browser`
(`firefox|chromium|brave|none`), `terminal` (`kitty|ghostty|alacritty|none`),
`editor` (`neovim|vscode|zed|none`), and `media` (`vlc|mpv|none`). If a selected
package is missing from nixpkgs, evaluation fails with an explicit error.

The module also provides `edots.bluetooth.enable`,
`edots.virtualization.enable` (libvirt/QEMU/virt-manager),
`edots.vmGuest` (`none|virtualbox|vmware`), `edots.steam.enable`,
`edots.printing.enable`, and `edots.flatpak.enable`.
