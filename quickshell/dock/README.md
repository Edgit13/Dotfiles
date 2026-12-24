# 🧷 Dock

A Material 3 dock for the Edots shell, based on
[ml4w-dock](https://github.com/mylinuxforwork/ml4w-dock). It recolours live with the wallpaper
(it shares the bar's `Theme`) and uses plain Wayland layer-shell +
foreign-toplevel, so it has no compositor-specific code.

> **Where the code is.** The dock used to be a separate Quickshell process. It now lives
> **inside the bar shell**, in [`../bar/dock/`](../bar/dock). This folder only keeps the
> visibility `state` file and the `toggle-dock.sh` helper.

```
quickshell/
├── bar/dock/
│   ├── DockLoader.qml          # lifecycle, the `dock` IPC target, the state file
│   ├── DockWindow.qml          # layer-shell panel, pill, input mask, context menu
│   ├── DockItem.qml            # app icon + active indicator + tooltip
│   ├── DockLauncherButton.qml  # opens the launcher
│   ├── DockMenu.qml            # context menu
│   ├── DockClickCatcher.qml    # dismisses open menus on outside clicks (one per monitor)
│   ├── DockSettings.qml        # config singleton
│   ├── DockSettingsWindow.qml  # settings dialog
│   ├── DockSwitch.qml
│   ├── DockTheme.qml           # colour roles, watches the colours file
│   └── config.json             # documented defaults
└── dock/
    ├── state                   # 1 = show, 0 = hide
    ├── toggle-dock.sh          # flips the state file
    └── README.md
```

## Use

The dock starts with the bar. Toggle it with <kbd>Super</kbd>+<kbd>Shift</kbd>+<kbd>D</kbd>
(see `mango/binds.conf`), with `toggle-dock.sh`, or through IPC:

```sh
qs -p ~/.config/quickshell/bar/shell.qml ipc call dock <function>
```

| Function | What it does |
|---|---|
| `toggle` / `enable` / `disable` | Show or hide the dock |
| `autohideToggle` / `autohideOn` / `autohideOff` | Autohide |
| `reload` | Re-read the config and the colours file |
| `settings` | Open the settings dialog |
| `edit` | Open the config in the configured editor |

The dock is drawn on the main monitor (`BarConfig.mainMonitor`, first screen as a fallback);
a click-catcher runs on every monitor. Right-click an icon to pin or unpin it.

> `toggle-dock.sh` and `DockLoader.qml` both expect the repository at
> `~/Dotfiles` (`~/Dotfiles/quickshell/dock/state`).

## Config

`~/.config/quickshell/config/dock.json` is created on first start and merged over the
built-in defaults (`bar/dock/config.json` documents every key), so only the values you
change need to be there. The dock writes `enabled`, `autohide` and the pinned list back into it.

| Key | Default | Meaning |
|---|---|---|
| `dock.enabled` | `true` | Master switch |
| `dock.autohide` | `false` | Hide when the pointer leaves (`hideDelay` ms) |
| `dock.iconSize` | `28` | Icon size |
| `dock.spacing` · `dock.marginBottom` | `8` · `8` | Gap between icons · distance from the screen edge |
| `dock.reserveSpace` | `true` | Keep windows clear of the dock |
| `dock.launcherButton` | `true` | Show the launcher button; `launcherCommand` runs on click |
| `pill.radius` · `pill.padding` | `26` · `8` | Shape of the background pill |
| `opacity.normal` | `0.92` | Pill opacity |
| `apps.pinned` | `["firefox", "kitty"]` | Pinned applications |

## Colours

The dock shares the bar's `Theme`. `DockTheme.qml` is only a compatibility shim that keeps the
old Material 3 role names, so the dock follows the active design (Material, Nothing, Punktum or Linear)
and repaints live whenever `wallcolors.py` rewrites `colors.json`.
