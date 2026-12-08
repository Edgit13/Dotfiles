<div align="center">

<img src="newyear/nook-rice/nook-rice-newyear-banner.png" alt="Nook — New Year edition" width="100%">

# Nook brand assets

Source files for the Nook identity — everything as PNG (raster) and SVG (vector).

</div>

## Folders

| Folder | Use |
|---|---|
| `avatar/` | GitHub / social profile picture |
| `extra/` | Logo mark and the `nook` wordmark |
| `nook-rice/` | Banner and icon for the **Edots** dotfiles repo |
| `nook-wallpapers/` | Banner and icon for the **Rice-Wallpapers** repo |
| `newyear/` | Seasonal variants of all of the above (same sub-folders, `-newyear` in the file names) |

**Palette:** black `#000000` · off-white `#F4F1EA` · lavender `#CDBFF0` · purple `#6B4EBA` · red `#E01B24` · warm gold `#E8C9A0`

## New Year set

<table>
  <tr>
    <td align="center" width="25%"><img src="newyear/nook-rice/nook-rice-newyear-icon.png" width="140" alt="Edots icon"><br><sub><code>nook-rice/</code><br>Edots icon</sub></td>
    <td align="center" width="25%"><img src="newyear/nook-wallpapers/nook-wallpapers-newyear-icon.png" width="140" alt="Wallpapers icon"><br><sub><code>nook-wallpapers/</code><br>Wallpapers icon</sub></td>
    <td align="center" width="25%"><img src="newyear/avatar/nook-avatar-newyear.png" width="140" alt="Avatar"><br><sub><code>avatar/</code><br>Avatar</sub></td>
    <td align="center" width="25%"><img src="newyear/extra/nook-logo-newyear.png" width="140" alt="Logo"><br><sub><code>extra/</code><br>Logo</sub></td>
  </tr>
</table>

<img src="newyear/nook-wallpapers/nook-wallpapers-newyear-banner.png" alt="Wallpapers banner" width="100%">

The winter set is used from **1 December to 7 January**, or whenever the `newyear/` artwork is
chosen on purpose. Where it goes:

| Destination | Source |
|---|---|
| `README.md` (banner and icon) | `newyear/nook-rice/nook-rice-newyear-{banner,icon}.png` |
| `quickshell/bar/README.md`, `README.en.md` | `newyear/nook-rice/nook-rice-newyear-{banner,icon}.png` |
| `screenshots/banner.png`, `screenshots/icon.png` | `newyear/nook-rice/nook-rice-newyear-{banner,icon}.png` |
| `docs/assets/img/banner.png`, `docs/assets/img/icon.png` | `newyear/nook-rice/nook-rice-newyear-{banner,icon}.png` |
| `docs/assets/img/logo.svg`, `docs/assets/img/products/edots.svg` | `newyear/extra/nook-logo-newyear.svg` |
| `docs/assets/img/og.png` | a 1200×630 centre crop of the banner |
| `screenshots/…` in the **Rice-Wallpapers** repo | `newyear/nook-wallpapers/` |
| GitHub / social avatar | `newyear/avatar/nook-avatar-newyear.png` |

The base files in `avatar/`, `extra/`, `nook-rice/` and `nook-wallpapers/` are never touched,
so the winter artwork can be swapped back without losing the original identity. After
7 January, point the READMEs back at the base files:

```sh
sed -i 's#brand/newyear/nook-rice/nook-rice-newyear-#brand/nook-rice/nook-rice-#g' \
    README.md quickshell/bar/README.md quickshell/bar/README.en.md
```

(and copy the base banner/icon back over `screenshots/` and `docs/assets/img/`).

The bar follows the same calendar on its own: the string of lights and the clock snowflake
appear and disappear by date (see `quickshell/bar/README.md`).

## Licence

`nook-wallpapers/` carries its own `LICENSE`.
