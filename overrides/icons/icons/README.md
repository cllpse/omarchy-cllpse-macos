# icons/

This directory is one of the two sources of app icons for the Omarchy menu —
the **repainted** one. Nothing is generated: each file here is one you placed by
hand, gets recoloured to the active theme on every theme-set, and an app with no
file here simply keeps its own vendor icon, in full colour, unchanged.

The other source is the same idea without the repaint — marks that only read in
their own colours, copied verbatim — and it is the sibling `../verbatim/`, which
`app-icons.sh` copies into `~/.icons/cllpse-color/apps/` for the menu. For a
while it was **not in this repository**, only in
`omarchy-cllpse-plugin-switcher/icons/`, the switcher submodule; that still
carries every mark from both sources for the plugin. A name in either source
takes that app over; do not put the same name in both.

Add a file to take an app over; delete it to hand that app back.

## Naming

The filename must be the desktop entry's `Icon=` value, verbatim, plus `.svg`:

```
Exec line in the .desktop     Icon=com.mitchellh.ghostty
file to drop here             com.mitchellh.ghostty.svg
```

Check the name rather than guessing — it is often not the app's display name, and
often not the window class either:

```bash
grep -h '^Icon=' ~/.local/share/applications/*.desktop /usr/share/applications/*.desktop | sort -u
```

`.svg` only — a raster here is ignored. Qt rasterises a vector at whichever size
is asked for, while a PNG has to be scaled to each and goes soft.

The harder reason is ink. The sync used to accept rasters and normalise them,
trimming to the ink and re-padding onto a 256×256 canvas at 200×200, so every
PNG carried a known 200/256 ink ratio that the switcher undid at draw time. SVGs
got no such padding, so the same compensation drew every vector 28% oversized —
they overflowed their box and clipped, while the rasters beside them looked
small and off-centre. Two conventions, one of them invisible unless you read the
sync script.

So there is one now: every drop-in carries the same margin (edge-to-edge until
2026-12-06, 12.5% a side since), and the switcher draws them all in one box
with no per-asset ratio at all. An app whose icon exists only as a raster keeps
its Nerd Font glyph, which is the flat look regardless, and is what an app with
no drop-in has always fallen back to. `aether`, `cliamp`, `helium` and
`LimineSnapperSync` were the four dropped on that basis; a vector for any of
them can simply be dropped back in.

## What the file should contain

**A silhouette, not a coloured logo.** You supply the shape; the theme supplies
the colour. On every `omarchy theme set` the sync repaints every mark in that
theme's `foreground`, which is what keeps the light and dark themes consistent
without you keeping two copies.

- **SVG** — every `fill` and `stroke` is rewritten to the theme colour.
  `none` is preserved, as an attribute (`fill="none"`) or as CSS
  (`fill:none`, in a `style` attribute or a `<style>` block), so an
  outline-only shape stays an outline. The CSS form was repainted until
  2026-11-13. Gradients and `url(#…)` paints are replaced by the flat colour.
- **SVG with a `<mask>`** — the mask keeps its own paint. A mask is luminance,
  so its white repainted to a dark foreground would show the icon at that
  lightness (about 15%) instead of whole.
- **SVG with a `<style>` block** — CSS class fills (`.st0{fill:#0acf83}`) are
  rewritten too, so a vector exported from a design tool works as-is.
- **SVG with no paint at all** — simple-icons and similar ship a bare
  `<path d="…"/>` with no `fill` anywhere. SVG's default fill is black, which
  would be invisible on a dark theme, so the sync gives the root element a fill.
  It only does this when the root has none, since a duplicate attribute makes
  the document unparseable.

## Preparing a file you sourced

Three things are worth checking before dropping a file in, because none is done
for you.

**Fit the `viewBox` to the ink; it does not have to be square.** Never stretch
the shapes to fill it. This section used to require a square canvas, padded on
the short axis, on the grounds that the official Figma mark
(`viewBox="0 0 288 432"`) dropped in raw "renders visibly taller than every
neighbour, because the box it is drawn into is square and the art is not". The
box is square, but neither consumer stretches into it:

- the menu's app-row `Image` (`Menu.qml:1253`) is `Style.font.iconLarge`
  square with `fillMode: Image.PreserveAspectFit`;
- the switcher's mark `Image` (`Hud.qml`, `iconDrawn` square) is
  `PreserveAspectFit` too.

So a tall mark's long axis fills the box exactly as a square mark's does, and
padding the short axis to square changes nothing on screen. Rendered through Qt
with those properties to check: `figma-desktop` as shipped
(`133.76 × 200.32`, tight) and padded to `200.32` square both drew 64×96 in a
96px box, 93 of 9216 pixels apart, all antialiasing; `co.anysphere.cursor`
(tight) and `cursor` (the same art padded square) drew the same 84×96. What
does change the drawn size is ink that stops short of the canvas on its long
axis, which is the next point. [`../AGENTS.md`](../AGENTS.md) has the script
that measures it and prints the padded `viewBox`.

`width` and `height` have to agree with the `viewBox`, or rsvg reintroduces the
original aspect and the change is undone.

**Pad the mark: 12.5% a side, so its ink fills 80% of the long axis.** Every
mark's `viewBox` is its ink's own box grown 1.25× about the centre, since
2026-12-06. The menu, its dock and the supermenu draw these files as they are
and show the margin; `Hud.qml` draws them at `iconDrawn = display + xs`, 1.25×
its old `iconSize * 0.9`, so in the switcher a padded mark is as large as an
edge-to-edge one was. A file padded more or less than its neighbours renders a
different size, with no per-asset compensation anywhere. Every file in this
directory and in the switcher's `icons/` is padded so, bar `pi` (inset further,
on purpose) and `brwsr` (the user's own, left unpadded).

Before that the contract was edge-to-edge on the long axis (and "inside a
square canvas" until that was checked against the code), and before that a
200px mark on a 256px canvas, from when `app-icons.sh` trimmed each raster and
re-padded it to that ratio and the switcher undid the 200/256 at draw time.
The canvases are not all square: 6 of the 19 here (7 of 26 until
`org.gnome.DiskUtility` moved to `verbatim/` on 2026-11-13) and 25 of the
switcher's 103 follow their ink's own aspect (measured 2026-12-10, after the
tall Nautilus and Evince marks left with Omarchy 4.6's Files and Papers), `superset` the seventh and
twenty-eighth since 2026-10-29, `com.t3tools.T3Code` the sixth and
twenty-seventh since 2026-10-16, `grok` the fifth and twenty-sixth since
2026-10-09 (it was 4 and 25).

**Strip export artefacts.** Design tools emit invisible bounding rectangles —
`<rect … fill-opacity="0">` spanning the canvas. They draw nothing today, but
the sync rewrites `fill` attributes, and that rect is one attribute away from
becoming a solid block.

**No background, visible or not.** A visible one is that block already: the
repaint gives it and the mark one colour. `grok` carried a full-canvas
`<rect style="fill:#0a0a0a">` behind a white slash and synced as a filled
square until 2026-10-09; the fix was deleting the rect and fitting the
`viewBox` to the slash. A mark that only reads against its own background
belongs in `../verbatim/` with that background kept.

Check the result before trusting it:

```bash
overrides/hooks/theme-set.d/app-icons.sh
rsvg-convert -w 96 -h 96 ~/.icons/cllpse-flat/apps/<name>.svg -o /tmp/check.png
```

A file that fails to parse is silently skipped, so an icon that simply does not
appear is the symptom of a malformed drop-in, not a naming mistake.

## Where it ends up

`overrides/hooks/theme-set.d/app-icons.sh` syncs this directory into
`~/.icons/cllpse-flat/apps/` on every theme change, and the `post-update` hook
re-runs it after an `omarchy update`. Delete a file and the next sync removes it
from `~/.icons/` too.

The window switcher reads the same files, but keys on the **window class**
rather than `Icon=`. Those differ for a handful of apps. Where a desktop entry
names the class — its `StartupWMClass` or its file name, either case — the
switcher follows that entry to its `Icon=` and finds the drop-in anyway (class
`cursor` reaches `co.anysphere.cursor` that way). Only where no entry names the
class does a drop-in whose name does not match it reach the menu only; drop a
second copy named for the class then. Check a running window's class with:

```bash
hyprctl clients -j | grep '"class"'
```

One `.svg` per app. A `.png` of the same name is not a conflict any more, just
ignored — the sync no longer reads rasters at all.
