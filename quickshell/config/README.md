# 🗄 Bar state

Everything the bar persists lives in this folder. It is **per-machine state**,
not part of the rice: the files are ignored by git and the installer creates
them from the detected hardware.

```
~/.config/quickshell/config/
├── general.json      language, terminal, file manager, browser
├── theme.json        design, UI scale, motion, shadows, New Year trim
├── bar.json          bar style, size, modules, OSD, notifications, game mode
├── clock.json        locale/time format
├── monitor.json      process watchdog for the shell
├── widgets.json      desktop widgets (off on laptops and small screens)
├── lockscreen.json   lock screen effects, clock, privacy defaults
├── session.json      idle lock, display-off and suspend timers
├── capture.json      OCR language and screenshot folder
├── nightlight.json   schedule and colour temperature
├── updates.json      update checks
├── dock.json         dock visibility and pinned apps
├── colors.json       generated from the current wallpaper by wallcolors.py
├── dock-colors.json  dock palette written by the same helper
├── current-wallpaper.txt
└── settings.json     legacy Config.qml document (auto-created)
```

Runtime state written by the shell (`plugins.json`, `per-app-audio.json`,
`audio-studio.json`, `presets/`, `active-preset`) lives here too.

## Generate them

```sh
edots config                 # detected profile + which files are missing
edots config explain         # why every value was chosen
edots config generate        # create missing files (never overwrites yours)
edots config generate --update   # add new keys, keep your values
edots config generate --force    # replace generated files (automatic backup)
```

`edots config generate --force` backs up the old files to
`~/.local/state/edots/config-backups/<timestamp>/` and records the profile in
`~/.local/state/edots/config-profile.json`.

The generator reads the same JSON as `edots hardware --json` (CPU, RAM, GPU,
battery, VM, disk), plus the current output from `wlr-randr`, the locale and
the installed terminal/browser/file manager. Nothing leaves the machine.

Settings changed in the UI are written back to these files; the generator is
only a starting point. `--update` is the safe way to pick up new keys after a
repository update.
