# Background screen corners

A lightweight Omarchy shell service plugin (`cllpse.background-corners`) that
rounds the four corners of the desktop background at native display resolution
so they visually match Hyprland's window corners (`decoration:rounding` and
`decoration:rounding_power`) without aliasing.

## Why a live shell service instead of editing the wallpapers

1. **Resolution-independent and artifact-free.** Several shipped wallpapers
   (`Instant_Fun_*` at `2048×910`) are smaller than the `3840×2160` display;
   `Background.qml` decodes them at native size and stretches them `2.37×` with
   `PreserveAspectCrop`, and larger `5K`/`6K` wallpapers are downscaled at
   decode time via `sourceSize`. Any black corner baked into a `.webp` file
   suffers scaling blur or stair-stepping, hardcodes a 16:9 crop, and marks
   the image picker thumbnails.
2. **Matches Hyprland's live window geometry.** `Service.qml` queries
   `decoration:rounding`, `decoration:rounding_power`, `general:border_size`,
   and `decoration:border_part_of_window` from Hyprland on startup and on every
   `configreloaded`, computing the exact outer corner radius Hyprland draws in
   `WindowPresentation.cpp` (`rounding * rounding_power / 2`) + `border_size`
   when `border_part_of_window` is `false`.
3. **Anti-aliased at native physical pixels.** `corner.frag` (`corner.frag.qsb`,
   baked with `/usr/lib/qt6/bin/qsb --qt6`) evaluates the superellipse signed
   distance divided by its analytic gradient length and smoothsteps across the
   pixel-projected half-width `0.5 * (|n.x| + |n.y|)`, then converts coverage to
   linear-light sRGB alpha so both dark (`#181A1D`) and light (`#FFFFFF` /
   `#F0EFEF`) themes composite smoothly without stair-stepping or dark fringing.

## Layering and input

Each screen (`Variants` over `Quickshell.screens`) gets four `ceil(radius) + 4`
pixel `PanelWindow`s on `WlrLayer.Bottom`, namespace `cllpse-background-corners`:

- **Above** `omarchy-background` (`WlrLayer.Background`) and `owe-background`
  (video wallpapers), so it rounds stills, videos, and theme switches alike.
- **Below** all windows (including fullscreen video/games), `omarchy-bar`, and
  `omarchy-window-switcher-corner` (`WlrLayer.Top`).
- **`mask: Region {}`** — completely click-through so desktop double-clicks and
  the window switcher's corner triggers continue to work.
- **`no_anim = true, animation = "none"`** in
  [`../hypr/looknfeel-decoration.lua`](../hypr/looknfeel-decoration.lua) so the
  corners never fade on modesets or shell restarts.

## Rebuilding the shader

`corner.frag.qsb` is committed alongside `corner.frag` so `apply.sh` needs no
shader compiler at install time. After editing `corner.frag`, rebuild with:

```bash
./overrides/background-corners/build-shader.sh
```
