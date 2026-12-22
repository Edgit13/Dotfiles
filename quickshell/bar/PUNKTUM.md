# Punktum — design language

Everything is made of dots. Punktum is the fourth design of the shell next to Material, Nothing and
Linear (now **Legacy · Linear**). It comes in two variants, chosen in *Settings → Appearance → Design*
or with `qs -c bar ipc call theme setDesign punktum` / `punktum-extended` (`toggleDesign` cycles all five):

| design value | name | colour |
|---|---|---|
| `punktum` | Punktum | monochrome: black, graphite, light grey. Never any colour |
| `punktum-extended` | Punktum (extended) | same shapes, neutrals tinted and accents taken from the wallpaper |
| `linear` | Legacy · Linear | unchanged hairline design |

## Tokens (theme/ThemePunktum.qml)

* Fonts: Unbounded (display), Onest (text), IBM Plex Mono (labels), Doto (dot-matrix digits). Missing fonts fall back automatically.
* Shapes: `none 0, xs 8, sm 14, md 20, lg 24, xl 32, xxl 48`. Buttons, chips and the bar islands are full pills.
* Colour: `ThemePunktum.makeScheme()` builds a full tonal scheme in CIE LCH. Standard keeps chroma ≈ 0;
  extended uses `ThemeColors` wallpaper seeds (`colors.json` / `colors-linear.json`), keeps grey wallpapers grey,
  and falls back to the accent setting when dynamic colour is off.
* Motion: calm, no overshoot (`ThemePunktum.ms(role)`), 15 % slower than Material.
* Elevation: very quiet shadows; depth is mostly tonal.

## Where it shows up

* Theme singletons (`ThemeSettings`, `ThemeColors`, `ThemeShapes`/`BarShapes`, `ThemeComponents`, `ThemeTypography`/`BarTypography`, `ThemeMotion`, `ThemeElevation`) — so every surface that uses tokens follows automatically.
* Dot texture (`DotBackdrop`) on the main overlay panel, the dashboard, the settings window, dashboard cards and desktop widgets.
* Bar clock in Doto; separator dot in the accent colour.
* Dotted slider track in Settings; `DotLoader` replaces the shape spinner (field → wave → bounce while something loads).
* Lock screen `lockscreen/LockPunktum.qml`: halftone field that follows the cursor, 60-dot seconds ring, dot password capsule, Face ID dots, round power buttons. Also used by the Settings live preview.
* Desktop widgets: 11 bundled dot widgets and the widget registry (see `widgets/README.md`).

## Components (`punktum/`)

`DotField` (halftone, pointer-driven or drifting), `DotMeter` (value → lit dots), `DotLoader` (3 loaders), `DotBackdrop` (dot grid texture), `DotText` (Doto text).

## Not covered yet

Surfaces that branch explicitly on `Theme.linear` / `Theme.settings.nothing` and have no Punktum branch fall back to the Material look in Punktum colours
(dashboard weather/calendar panels, some pickers). They remain usable; add `Theme.punktum` branches there as needed.
The external wallpaper sync (`~/.config/mango/scripts/wallcolors.py`) is not part of this folder and is unchanged.
