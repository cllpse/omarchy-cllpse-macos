# macOS — theme specification for Omarchy 4

Reference for building an Omarchy theme named **`macOS`** that reproduces the
macOS system appearance. This document specifies *what* the values are, not how
to apply them.

**Target:** Omarchy **v4.0.4** ("Quattro"), branch **`quattro`**. The `master`
branch is stale at 3.8.5 and describes an incompatible theme format (ANSI
`color0`–`color15`, Waybar/Walker/Mako/SwayOSD). Read `quattro`.

**Colour provenance:** read from Apple's live AppKit palette on macOS 27 via
`NSColor` under `NSAppearance.aqua` and `.darkAqua`, converted to sRGB. macOS 26
(Tahoe) retuned the palette and 27 keeps it: every system hue below matches the
table in Apple's HIG, whose last colour change is dated 9 June 2025, the
macOS 26 announcement. Published tables older than that disagree (`systemRed` was
`#FF3B30`, is now `#FF383C`; `systemBlue` was `#007AFF`, is now `#0088FF`). Use
only the values below. Tahoe is 26's name, not 27's: the theme files once said
"macOS 27 (Tahoe)", a gloss added after this section was written.

**The colours are authoritative.** They are what macOS reports and are not to be
adjusted, substituted, or reconciled against any other theme. Everything else —
window geometry, blur, spacing — is marked **[measured]**, **[reported]**
(third-party) or **[chosen]** (tune freely).

Ship two themes: `macOS` (dark) and `macOS-light`. Each needs at least one image
in `backgrounds/` or it will not apply. In v4 the neovim, VS Code and btop
themes are generated from `colors.toml` — don't hand-author them.

---

## 1. Palette — dark

Every value below is an `NSColor` read from macOS. `↓` = the source colour
carries alpha and has been composited over its own `windowBackgroundColor`.

```toml
mode = "dark"

accent = "#007AFF"                 # controlAccentColor
selection = "#3F638B"              # selectedTextBackgroundColor
muted = "#565656"                  # tertiaryLabelColor ↓

background = "#1E1E1E"             # windowBackgroundColor
dark_background = "#1A1A1A"        # gridColor
darker_background = "#000000"      # shadowColor
lighter_background = "#282828"     # underPageBackgroundColor

foreground = "#DDDDDD"             # labelColor ↓
dark_foreground = "#9A9A9A"        # secondaryLabelColor ↓
light_foreground = "#FFFFFF"       # textColor
bright_foreground = "#FFFFFF"      # textColor

red = "#FF383C"                    # systemRed        aqua
yellow = "#FFCC00"                 # systemYellow     aqua
orange = "#FF8D28"                 # systemOrange     aqua
green = "#34C759"                  # systemGreen      aqua
cyan = "#00C0E8"                   # systemCyan       aqua
blue = "#0088FF"                   # systemBlue       aqua
magenta = "#CB30E0"                # systemPurple     aqua
brown = "#AC7F5E"                  # systemBrown      aqua

bright_red = "#FF4245"             # systemRed        darkAqua
bright_yellow = "#FFD600"          # systemYellow     darkAqua
bright_green = "#30D158"           # systemGreen      darkAqua
bright_cyan = "#3CD3FE"            # systemCyan       darkAqua
bright_blue = "#0091FF"            # systemBlue       darkAqua
bright_magenta = "#DB34F2"         # systemPurple     darkAqua
```

The greys are macOS's own label hierarchy composited over `#1E1E1E`, giving the
ramp `#000000 → #1A1A1A → #1E1E1E → #282828 → #565656 → #9A9A9A → #DDDDDD →
#FFFFFF`. macOS has a single tier above `labelColor`, so `light_foreground` and
`bright_foreground` are both `textColor`.

Hues take the normal row from the light appearance and the bright row from the
dark one.

## 2. Palette — light

```toml
mode = "light"

accent = "#007AFF"                 # controlAccentColor
selection = "#B3D7FF"              # selectedTextBackgroundColor
muted = "#BDBDBD"                  # tertiaryLabelColor ↓

background = "#FFFFFF"             # windowBackgroundColor
dark_background = "#F6F6F6"        # underPageBackgroundColor
darker_background = "#E6E6E6"      # gridColor
lighter_background = "#FFFFFF"     # windowBackgroundColor

foreground = "#272727"             # labelColor ↓
dark_foreground = "#808080"        # secondaryLabelColor ↓
light_foreground = "#000000"       # textColor
bright_foreground = "#000000"      # textColor

red = "#FF383C"                    # systemRed        aqua
yellow = "#FFCC00"                 # systemYellow     aqua
orange = "#FF8D28"                 # systemOrange     aqua
green = "#34C759"                  # systemGreen      aqua
cyan = "#00C0E8"                   # systemCyan       aqua
blue = "#0088FF"                   # systemBlue       aqua
magenta = "#CB30E0"                # systemPurple     aqua
brown = "#AC7F5E"                  # systemBrown      aqua

bright_red = "#FF383C"             # systemRed        aqua
bright_yellow = "#FFCC00"          # systemYellow     aqua
bright_green = "#34C759"           # systemGreen      aqua
bright_cyan = "#00C0E8"            # systemCyan       aqua
bright_blue = "#0088FF"            # systemBlue       aqua
bright_magenta = "#CB30E0"         # systemPurple     aqua
```

In the light appearance macOS uses the `aqua` hues; the `darkAqua` variants are
lighter and belong to dark mode. The bright row therefore carries the same
values as the normal row. White is the lightest surface macOS has, so
`background` and `lighter_background` are both `windowBackgroundColor`, and
`light_foreground` and `bright_foreground` are both `textColor`.

## 3. Reserve hues

macOS ships thirteen system hues; the schema holds eight. These five have no
slot — use them for anything hand-authored. Format: light / dark appearance.

| Colour | light | dark |
|---|---|---|
| systemMint | `#00C8B3` | `#00DAC3` |
| systemTeal | `#00C3D0` | `#00D2E0` |
| systemIndigo | `#6155F5` | `#6D7CFF` |
| systemPink | `#FF2D55` | `#FF375F` |
| systemGray | `#8E8E93` | `#98989D` |

---

## 4. Fonts

Three families, all Nerd Font-patched. _(In this repo the font files live in
`../overrides/fonts/`, and the working fontconfig is
`../overrides/fontconfig/conf.d/99-cllpse-macos-ui-font.conf` — the `fonts.conf` beside this
document is BUILD's original, superseded on Arch. See `overrides/README.md`.)_

| Family | Use |
|---|---|
| **`SFMono Nerd Font Mono`** | terminals, editors, btop, anything on a character grid |
| **`SFProText Nerd Font Propo`** | all UI below 20pt |
| **`SFProDisplay Nerd Font Propo`** | 20pt and above |

macOS selects between the two proportional faces by optical size — **Text below
20pt, Display at 20pt and up**. Reproduce that crossover in fontconfig rather
than per-application; it works on both `size` and `pixelsize` and composes
correctly with weight (verified with `fc-match`).

### Generic and alias targets

| Requested | Resolves to |
|---|---|
| `monospace`, `ui-monospace` | SF Mono |
| `sans-serif` | SF Pro Text |
| `system-ui`, `-apple-system`, `BlinkMacSystemFont` | SF Pro Text |
| `serif` | leave as Omarchy has it — macOS has no system serif |

Omarchy's shipped `fonts.conf` already points those three Apple aliases at
`Liberation Sans` — the families every web page and Electron app names when it
wants the Apple system font. Repointing them is the single highest-leverage
change in the theme.

A working, verified `fonts.conf` is included beside this document.

### Weights available

Verified with `fc-scan` against the 28 files in `fonts/` — a selection, not
the full extent of Apple's families. Grouping is correct: every weight reports
the base family name, so weight selection resolves within one family.

| Family | Weights | Italics |
|---|---|---|
| SF Mono | Light, Regular, Medium, SemiBold, Bold, Heavy | all six |
| SF Pro Text | Regular, Medium, SemiBold, Bold | all four |
| SF Pro Display | Light, Regular, SemiBold, Bold | all four |

Every face has a real italic, so nothing is synthesised. Until 2026-10-24 SF
Pro shipped without its italics and fontconfig slanted the uprights; the SF Pro
faces, and since the same day the SF Mono ones, are built from Apple's DMGs
(`overrides/fonts/README.md`).

### Surface → face → weight

| Surface | Face | Size | Weight |
|---|---|---|---|
| Terminals | SF Mono | 9 (Omarchy default) | 400 / 700 |
| btop, Helix | SF Mono | — | 400 |
| Bar labels | SF Pro Text | 13 (`NSFont.menuBarFont`) | 400 |
| Bar clock, active workspace | SF Pro Text | 13 | 500 |
| Notification title | SF Pro Text | 13 | 600 |
| Notification body | SF Pro Text | 13 | 400 |
| OSD label | SF Pro Text | 13 | 500 |
| Launcher results | SF Pro Text | < 20 | 400 |
| Launcher input | SF Pro Display | ≥ 20 | 400 |
| Lock-screen clock | SF Pro Display | large | 300 |
| Lock prompt, labels | SF Pro Text | < 20 | 400 |
| GTK apps, dialogs | SF Pro Text | 13 | 400 / 700 |
| Web, Electron | SF Pro Text | — | 400–700 |

### Type scale [measured]

`NSFont.systemFontSize` is **13.0** on macOS 27, not 12. The shell's `base-size`
should be 13. `overrides/display/display.conf` ships 18 since 2026-10-17 (17 late on 2026-10-16, 18 earlier that day, 14 from 2026-10-13), a
machine preference rather than this spec. Sizes below are macOS's own text
styles, read from `NSFont.preferredFont(forTextStyle:)`:

```
caption 10   (caption1 / caption2 / footnote)
body-small 11 (subheadline)          callout 12
body 13      (body / headline)       title 15  (title3)
heading 17   (title2)                display 22 (title1)
display-large 26 (largeTitle)
```

Note `headline` is 13pt Bold and `body` 13pt Regular — macOS separates them by
weight, not size.

### Line height

**The shell does not expose it.** `Style.font.*` carries sizes only — there is no
line-height, leading or vertical-spacing key in `shell.toml`. Vertical rhythm in
the bar, menus, launcher and notifications is set by the box around the text
instead: `control-height`, `popup-row-height`, `row-gap`, `label-gap` and
`control-padding-y` in `[spacing]`. Treat those as the line-height equivalent.

**Terminals don't need it.** The supplied fonts carry hhea `ascender 1950`,
`descender -494`, `lineGap 0` at `unitsPerEm 2048` — a line box of **1.193 em**,
identical across all three families. macOS's own ink height is 1.178 em, so the
patching did not inflate the metrics: a terminal using these fonts untouched
lands within ~1% of macOS. At 9pt both give exactly 11px. Leave cell height
alone unless something looks visibly wrong; the lever, if ever needed, is the
emulator's own setting (Ghostty `adjust-cell-height`, foot `line-height`, kitty
`modify_font cell_height`) — not a theme file, and terminal configs are stripped
from git-cloned themes anyway.

**Nothing else is reachable.** GTK apps take line height from font metrics, and
web content from page CSS; neither is themeable.

macOS line heights, measured with `NSLayoutManager.defaultLineHeight` — note it
rounds to whole points rather than applying a constant ratio, so the effective
ratio drifts between 1.15 and 1.25:

| size | 10 | 11 | 12 | 13 | 15 | 17 | 22 | 26 |
|---|---|---|---|---|---|---|---|---|
| line height | 12 | 13 | 15 | 16 | 18 | 20 | 26 | 30 |

SF Pro and SF Mono share these metrics, so mixed text and code align vertically.

---

## 5. Window treatment

Omarchy 4 defaults: `gaps_in 5`, `gaps_out 10`, `border_size 2`, `rounding 0`,
shadow off, blur off. Omarchy 4.0.x windows were **not** opaque — `windows.lua`
tagged every window `default-opacity` and applied `opacity = "0.985 0.96"`.
Omarchy 4.5 (2026-11-06) inverted that: windows are opaque unless opted in, and
only terminals, a few named apps and the `transparent` hotkey tag get
`o.transparent_window()` (`0.985 0.96`, tagged `+transparent-window`). Either
way the default is not what this spec wants and has to be set explicitly.

Three facts drive the mapping:

1. **macOS app windows are opaque.** Translucency is reserved for shell
   surfaces — menu bar, Spotlight, notifications, popovers. Set the window
   opacity rule to `1.0 1.0`. (Shipped: `1.0 0.875`, focused opaque and
   unfocused glass; see `overrides/hypr/looknfeel-decoration.lua`.)
2. **Blur belongs on layer surfaces**, not windows — the shell's layers, via
   Hyprland layer rules.
3. **Focus is signalled by shadow depth**, not a coloured border: a hairline
   edge plus a large soft shadow.

| Setting | Value | Basis |
|---|---|---|
| rounding | `20` | macOS window corner radius [chosen] — macOS 27 (Golden Gate) is reported at 20pt (third-party; one source says 16), down from Tahoe's reported 26 for toolbar windows. 18 shipped until 2026-12-12 (16 and 14 earlier), above the 12 fallback. Hyprland draws it at `rounding × rounding_power / 2` ("perceived roundness", `WindowPresentation.cpp:290`, 0.57.2): 28 px at power 2.8, 31 to the border's outer edge, measured off a screenshot on 2026-12-12. Stock shell surfaces use a plain 20 px arc. The switcher and supermenu use the 31 px outer radius |
| rounding_power | `2.8` | a squircle [chosen 2026-12-12, with `rounding` 20] — as far as Hyprland's border holds: the stroke is 3.31 px at the 45° point against 3 on the edges, and a stronger squircle (`3`–`3.4`, tried earlier) fattened visibly; see the table below. Before 2.8: `2.2`, the spec's original figure, which read as an inconsistency against the shell rather than as a curve, then a plain `2.0`, `2.1` and `2.05` (until 2026-12-12). The switcher and supermenu use the same power; stock shell surfaces stay circular |
| border_part_of_window | `false` | asked for on 2026-10-30 — border drawn as its own decoration *outside* the window rather than inside its tile. `true` (the Hyprland default) shipped until then; `false` was also used earlier, while `rounding_power` was high, because it curved a thin stroke's corner better |
| border_size | `3` | asked for on 2026-10-16, one over Omarchy's default `2`, which shipped until then; the macOS hairline (`1`) is a weak focus cue in a tiling WM [chosen] |
| gaps_in | `12` | Apple 8pt grid, `md` step [chosen] — widened from the `sm` step (`8`) for more breathing room between tiled windows |
| gaps_out | `24` | 2× inner step, the grid's `xxl` step [chosen] — widened from `lg` (`16`) |
| shadow range | `40` | large and soft [chosen]. *Not applied: no window draws a shadow. Omarchy's `shadow.enabled = false` until its 4.6 floating workspaces turn it on for their windows; since 2026-12-12 `hyprland-env.lua` keeps it enabled (so that runtime path skips) and sets `no_shadow` on every window. This row and the two below are the values to use if shadows are wanted* |
| shadow offset | `0 8` | macOS shadows sit below the window [chosen] |
| shadow colour | `rgba(00000040)` | [chosen] |
| blur size / passes | `3` / `5` | effective spread ≈ size × 2^(passes−1), so ≈48 against ≈32 for section 5's own 8/3 [chosen]. Picked live on 2026-10-11 from `7` / `4` (≈56), via 8/4, 6/4 and 4/5 (≈64): a touch less blur, with the 5th pass's smoother falloff. The earlier walk found 12/4 (≈96), 10/4 and 8/4 washed the backdrop into a flat field, and 6/3 (≈24) lost the glass altogether. More passes rather than a larger size because for a given spread more passes at smaller size renders smoother — dual-Kawase widens by pushing sampling offsets apart, and large offsets artifact first |
| blur vibrancy / vibrancy_darkness | `0.50` / `0.50` | macOS boosts saturation behind glass [chosen]; 0.30 until 2026-10-11, raised live for more colour from the backdrop — Hyprland leaves vibrancy_darkness at 0, which barely touches dark backdrops and left the dark theme's glass flat next to the light one; matched so both saturate alike |
| blur brightness / contrast | `1.0` / `1.0` | macOS does not darken [chosen] — Hyprland defaults to 0.8172 / 0.8916 |
| blur popups | `true` | blur behind an app's right-click menus and dropdowns [chosen] — Hyprland defaults to off, as this desktop was until Omarchy 4.6's `glass.lua` (the glassy toggles, dock-glassy on by default) turned it on on 2026-12-07; kept on request, and set in the table re-applied after the toggles so it holds without one. The shell's own menus are popups of layer surfaces, which only a layer rule's `blur_popups` reaches, and that rule is commented out since 2026-12-08 |
| blur noise | `0.02` | frosted grain, just above Hyprland's 0.0117 [chosen] — largely academic at these alphas: only 8–12% of the noisy backdrop shows through the menu (0.92) or a window (0.875) |
| active / inactive opacity | `1.0` / `0.875` | macOS windows are opaque when focused [chosen]; unfocused stays translucent so the blur pass renders through — overrides Omarchy's 0.985/0.96. Focused went 1.0 → 0.97 → 0.98 → `0.99`, which shipped for a long while to give the focused window a hair of the same glass rather than a flat cutout, at ~60% of the blur cost (15.1% vs 13.0% `drm-engine-gfx`); returned to `1.0` on request. Ghostty and Cursor alone had `0.98` focused on 2026-10-11, removed on request. A window showing a playing video stays `1.0` unfocused too [chosen] |
| dim_inactive | `false` | [chosen] — tried at 0.10 and removed; a darkening pass stacked on the unfocused opacity muddied it and worked against the blur-through the opacity is there for |

The 26pt (Tahoe) and 20pt (macOS 27) figures come from third-party reporting,
not from a measurement of a Mac — treat them as approximate. Tahoe radii are not
uniform: windows without a toolbar are less rounded, and pre-Tahoe macOS used
~10–12pt. 26 is also dramatic on tiled windows.

**Shipped: 20** since 2026-12-12, macOS 27's reported figure; 18 before that,
above the 12 fallback (16 and 14 were earlier picks). Tahoe's 26 is kept for
comparison.

`rounding_power` and the border interact. Hyprland 0.57.2's border shader
(`border.glsl`, set up in `CHyprBorderDecoration::draw` and
`CHyprOpenGLImpl::renderBorder`, read 2026-12-12) draws the stroke as the band
between two concentric superellipses of the same power, radius `rounding` and
`rounding + border_size` (the `CORRECTIONOFFSET` there only acts below 2). Two
superellipses of one power at different sizes are not parallel curves: the band
is `border_size` thick along the straight edges and thickest at 45°, where it is
`border_size × 2^(1/2 − 1/p)`, independent of the radius. At `border_size = 3`:

| power | stroke at 45° |
|---|---|
| 2.05 | 3.03 px (+0.8%) |
| 2.5 | 3.22 px (+7%) |
| 2.8 (shipped) | 3.31 px (+10%) |
| 3 | 3.37 px (+12%) |
| 3.6 | 3.50 px (+17%) |
| 4 | 3.57 px (+19%) |

The earlier squircle trial found it visibly fattening from about 3 with the
border inside the window, and about 3.5–4 with `border_part_of_window = false`;
that is the +0.4–0.5 px band of this table. No config changes the shape of the
band. 2.8 is kept, under that band; it was `2.05` until 2026-12-12. `border_part_of_window` is `false`
now (the border outside the window), on request rather than for the corner.

Window decoration belongs in the user Hyprland config, not the theme: v4 strips
`.lua` files from git-cloned themes, so a theme-shipped decoration file would
silently stop working if the theme is ever shared.

---

## 6. Shell surfaces

Omarchy 4's shell reads surface roles, control states, spacing, typography and
bar sizing from `shell.toml`. Sections can be overridden individually.

### Opacity

The Omarchy column is [measured] from `shell.toml`; the macOS column is
[chosen] — tune against a real screenshot:

| Surface | Omarchy | macOS |
|---|---|---|
| bar | 1.0 | **1.0** [chosen] — opaque. 0.72 shipped first (the macOS menu bar is translucent over the wallpaper) and was taken to full opacity on request |
| launcher | 0.95 | **1.0** [chosen] — opaque, tracking the menu below (0.85, matching Spotlight's translucency, was the original figure). *Inert on 4.0.4 either way: nothing reads `launcher.*`; the launcher is the menu plugin on `Color.menu.*`* |
| launcher scrim | 0.5 | **0.25** [chosen] — matched to the menu scrim below. 0.35 shipped first (macOS dims the desktop only lightly, and a switcher was thought to want more separation than a menu); measured against the menu at 0.37 vs 0.22, the mismatch was visible and the two were aligned. *Inert either way: the switcher now binds `Color.menu.scrim` directly, so this section drives nothing* |
| menu scrim | 0.5 | **0.25** — the menu and the window switcher share this value literally: the switcher binds `Color.menu.scrim`, so retuning here moves both. It has to stay readable enough to pick the window you are switching to. *The switcher's scrim is switched off for now (`showScrim` in its `Hud.qml`), so this currently reaches only the menu; the binding is kept and applies again the moment it is turned back on* |
| menu | 1.0 | **1.0** [chosen] — opaque. 0.92 ("near-opaque glass") shipped first and was taken to full opacity on request: SUPER+SPACE and the window switcher are read-at-a-glance surfaces, and at 0.92 whatever sits behind them reads through the text. Consequence: blur drew nothing on this surface, since an opaque pixel has nothing to blur through — and it was taken out of the blur rule, along with the window switcher and the supermenu that share its colours, because blurring a full-screen layer halved its animation frame rate (120 → 60 fps, measured on the switcher) |
| tooltip | 0.97 | **1.0** [chosen] — opaque, via a `shell.tooltip.toml` added for this (0.97 was Omarchy's generated value, previously left alone as "already correct") |
| notifications | 1.0 | **1.0** [chosen] — opaque, same reasoning as the menu (0.92 was the original figure). Blur drew nothing on it as a result, and it left the blur rule on 2026-12-07: Omarchy keeps its layer mapped while idle, an invisible 873×2160 strip, and blurring that cost the open window switcher 28–29% late frames against 7–12% (measured with a stand-in strip) |
| lock | 0.8 | **1.0** [chosen] — opaque, via a `shell.lock.toml` added for this (0.8 was Omarchy's generated value, previously left alone as "already correct"). `selection-alpha` stays 0.45: a text-selection tint, not a surface |

Scrims are deliberately excluded from blur. A card and the scrim behind it are
one layer surface, so Hyprland cannot blur them separately — the only per-layer
controls are blur on/off and `ignore_alpha`, which leaves pixels below a given
alpha unblurred. Setting that threshold at 0.6 puts it between the scrims (0.25)
and every card (1.0), so cards would stay frosted while the backdrop stays
sharp. If a card's alpha is ever taken below 0.6 it will silently lose its blur.
Every card now sits at the other end. Bar, menu, notifications, tooltip and lock
are all at 1.0, so none of them has anything to blur *through*, and the layer
blur rule drew nothing on any of them. It is commented out since 2026-12-08,
kept in `looknfeel-decoration.lua` as what brings the effect back the moment
any `background-alpha` is taken below 1.0. Inert was not free: Hyprland blurs a
layer afresh on every frame that touches it, and every surface in the rule but
the bar is a full-screen layer. Measured on the window switcher with Qt's
render-loop timing, being in the rule held its animations to 60 fps on the
120Hz output against 120 fps without it; the menu, the switcher and the
supermenu were taken out for that, and on 2026-12-07 notifications, whose layer
stays mapped while idle (see its row). On 2026-12-08 the volume OSD, stepped
every 100 ms at 165Hz, ran at 82 fps with every frame late in the rule against
165 fps out of it, and the rest of the rule went. The scrims were deliberately
left translucent, and they sit under `ignore_alpha` (0.6), so they were never
blurred in the first place.

**All of these depend on layer blur reaching the shell's surfaces**, which
takes uncommenting that rule first.
Translucency without blur looks washed out, not like macOS. If blur can't be
applied to those layers, set every value back to 1.0 and say so — don't ship
half the effect.

### Bar

macOS menu bar is **22pt** tall — `NSStatusBar.system.thickness` on macOS 27
[measured]. Omarchy's bar size default is 26.

### Spacing — Apple 8pt grid [chosen]

```
xxs 2 · xs 4 · sm 8 · md 12 · lg 16 · xl 20 · xxl 24 · xxxl 28 · huge 32
```

Omarchy's defaults are tighter (2/3/4/6/8/10/12/14/18). The 8pt grid is more
generous — that is the macOS feel, but check it doesn't overflow a 22pt bar.
Prefer scaling over hand-editing individual tokens.

### Corner radius

Shell surfaces (menus, popovers) want ~12 — distinct from the window `rounding`
of 20. Superseded on 4.0.4 [chosen]: the shell does not expose a corner-radius
config key at all. `Style.qml` reads `hyprctl getoption decoration:rounding` and
slaves every surface to it, so shell and window radius are one value — the
shipped 20 — and cannot be set apart.

---

## 7. Notes

1. **macOS has no bright colour tier.** The two appearance variants sit close
   together: orange +3.9%, red +4.8%, yellow +7.6%, blue +10.6%, green +11.0%,
   magenta +18.5%, cyan +25.7% luminance. Terminal convention expects 25–40%, so
   `bright_red` will read much like `red`. That is what the system palette is —
   ship it as given.
2. **Light-appearance hues are low-contrast on white**: yellow 1.51:1, cyan
   2.16:1, green 2.22:1, orange 2.31:1. macOS uses them as fills behind dark
   text rather than as text itself. Use them the same way; do not darken them.
3. **`omarchy-font-set` destroys this typography.** It is monospace-only and
   rewrites `fonts.conf` wholesale. Style ▸ Font in the Omarchy menu runs it.
4. **SF Pro Text has no Light; SF Pro Display has no Medium.** fontconfig falls
   to the nearest weight silently — Display@500 rounds *down* to Regular, not up
   to SemiBold. Adding SF Pro Text Light and SF Pro Display Medium would close
   the ladder across 300–700.
5. **`conf.d` differs between distributions.** Font resolution was verified
   against Homebrew's fontconfig; Arch ships a different set. Confirm
   `ui-monospace` resolves to SF Mono and not SF Pro on the target box.
