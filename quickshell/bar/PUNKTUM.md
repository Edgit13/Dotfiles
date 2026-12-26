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
* Lock screen `lockscreen/LockPunktum.qml`: halftone field whose peak follows the cursor, 60-dot seconds ring, dot password capsule, Face ID dots, round power buttons. Also used by the Settings live preview.
  The halftone is painted **once** by `DotParallax` and moved with a GPU transform (the same trick LockNothing uses for its parallax). Repainting a full-screen Canvas on every mouse move blocked the GUI thread and made the first version stutter; that is why `DotField` (repaints continuously) is only used for small areas: the loader, the `dot-field` widget.
* Desktop widgets: 11 bundled dot widgets and the widget registry (see `widgets/README.md`).

## Components (`punktum/`)

`DotField` (halftone, repainted live: keep it small), `DotParallax` (halftone painted once, moved by the GPU: for full-screen backgrounds), `DotMeter` (value → lit dots), `DotLoader` (3 loaders), `DotBackdrop` (dot grid texture), `DotText` (Doto text).

## Not covered yet

Surfaces that branch explicitly on `Theme.linear` / `Theme.settings.nothing` and have no Punktum branch fall back to the Material look in Punktum colours
(dashboard weather/calendar panels, some pickers). They remain usable; add `Theme.punktum` branches there as needed.
The external wallpaper sync (`~/.config/mango/scripts/wallcolors.py`) is not part of this folder and is unchanged.

## Power (for weak PCs)

*Settings → Appearance → Punktum power*, or `qs -c bar ipc call theme setPower full|balanced|light` / `togglePower`.
Shell relief mode (`ReliefState`) always forces `light` while it is active.

| | full | balanced | light |
|---|---|---|---|
| Halftone field | live, 2 layers, 30 fps | 1 layer, 40 % coarser, 20 fps | static, 1 layer, 80 % coarser |
| Dot textures on panels | yes | yes | no |
| Shadows | yes | yes | no |
| Animations (`ThemePunktum.ms`) | calm | calm | none |
| Lock screen wallpaper | blurred, full size | no blur, scaled to 1280×720, stronger scrim | not loaded at all, plain background |
| Lock screen seconds ring and intro | yes | yes | no |
| Loaders (`DotLoader`) | field → wave → bounce | same | wave → bounce (they stay animated: they signal loading) |

Measured in a headless render: balanced changes about a third of the pixels per frame that full does, light changes none.

## Progressive dots

*Settings → Appearance → Progressive dots* (`theme.punktumProgressive`, on by default), or `qs -c bar ipc call theme setProgressive true|false`.

Painting thousands of dots in one go freezes the GUI thread for a moment, which is what a weak PC feels as stutter.
With progressive dots on, every dot canvas (`DotParallax` on the lock screen, `DotBackdrop` panel textures, and a static `DotField`)
paints only as many rows per frame as fit a time budget and continues in the next frames, **from the centre outwards**, so the dots
appear little by little instead of in one block. Budget per frame: full 6 ms, balanced 4 ms, light 2.5 ms.
A field that is animating live always completes its frame (it must), so keep `DotField` small and use `DotParallax` for full-screen backgrounds.

Measured in a headless render of a 1920×1080 lock background: one-shot painting is a single 39 ms stall, progressive painting is
10 slices of at most 7 ms, and the final picture is the same (0.2 % of pixels differ by anti-aliasing at the seams).

## Settings page and lock styles

*Settings → Punktum* is the design's own page: variant cards (Punktum / Punktum (extended)), lock style cards, a live lock preview,
power and progressive dots. It writes the same keys as *Appearance*, so both places always agree.

Two lock styles, chosen with `theme.punktumLock` or `qs -c bar ipc call theme setLockStyle field|band`:

| | field (default) | band |
|---|---|---|
| Look | halftone dots that follow the cursor over the blurred wallpaper, Doto clock, 60 dot-seconds | no dots: two parallel diagonal ticker bands (date and greeting / EDOTS · PUNKTUM · enter password), big Unbounded clock with minutes in the accent colour, a line that fills with the seconds |
| Wallpaper | yes (blurred in `full`) | not loaded |
| Canvas / blur | `DotParallax` (painted once, moved by the GPU), optional blur | none |
| Moving parts | the field's peak | two scrolling `Text` rows (stopped in `light`) |
| Cost | light to medium | the lightest of all Punktum screens |

Only the chosen style is instantiated (a `Loader` per style), so the other one costs nothing. Everything else on the lock screen
(password capsule, Face ID, power buttons, status line) is shared between the styles.
