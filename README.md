# omarchy-cllpse-macos

[Omarchy](https://omarchy.org) themes reproducing the macOS system appearance,
built against [`reference/BUILD.md`](reference/BUILD.md). Seeded from the stock
**Last Horizon** theme.

Two themes — Omarchy has no runtime light/dark toggle, each theme is one mode.
Both are **their own repositories**, added here as submodules at the repo root
— each installs on its own with `omarchy theme install`:

| Folder | Omarchy name | `mode` | Palette |
|---|---|---|---|
| [`omarchy-cllpse-theme-dark`](https://github.com/cllpse/omarchy-cllpse-theme-dark)  | **omarchy-cllpse-theme-dark**  | `dark`  | BUILD.md §1 (macOS 27 `NSColor` → sRGB) |
| [`omarchy-cllpse-theme-light`](https://github.com/cllpse/omarchy-cllpse-theme-light) | **omarchy-cllpse-theme-light** | `light` | BUILD.md §2 |

## Before you run this

Built against **Omarchy 4.0.4** (`quattro`). The `master` branch is stale at
3.8.5 and uses an incompatible theme format — this will not work there.

`apply.sh` is idempotent and installs no packages. It makes two decisions about
your hardware — the CPU power limits in step 10 and the TV's DSC bit rate in
step 10b — and gates each on the exact hardware it was measured on (the CPU and
chassis; the TV and its USB-C adapter), so both are inert anywhere else. Both
steps are also opt-in: `--all` skips them, and `apply.sh ryzen` / `apply.sh dsc`
runs them. Five steps need sudo (keyd, the Chromium managed policy, the
Chromium theme extension, those power limits and that bit rate) and everything
else is user-level. The theme extension's step also installs a passwordless sudo
rule, scoped to one root-owned script and three exact arguments, so that
`omarchy theme set` can swap Chromium between light and dark without a prompt. Six things to settle first; everything after
them can be handed to an agent.

**1. Clone it where it will live — with submodules.** The two themes and the
two plugins (the window switcher and the supermenu) are each their own
repository, added here as submodules, so each installs on its own the way
Omarchy expects — `omarchy theme install` for a theme, `omarchy plugin add` for
a plugin:

```bash
git clone --recurse-submodules git@github.com:cllpse/omarchy-cllpse-macos.git
# already cloned without it:
git submodule update --init --recursive
```

A plain clone leaves all four empty, and `apply.sh` stops with that instruction
rather than symlinking a registered plugin id — or a theme name — at nothing.

`apply.sh` symlinks the two theme folders into `~/.config/omarchy/themes/` and
the plugins into `~/.config/omarchy/plugins/`, all pointing at this checkout.
Moving or deleting the clone later breaks the themes and both plugins.

**2. Install what `apply.sh` can't.** It installs nothing at all — no packages,
no `gh` extensions, no `mise` tools. These are the ones a stock Omarchy box does
*not* already have:

```bash
sudo pacman -S lsd ghostty yazi keyd python-secretstorage msedit
sudo pacman -S cursor-bin                        # the `omarchy` repo, not `extra`
omarchy-install-editor-vscode                    # optional, for the vscode step; first: it overwrites VS Code's settings.json
yay -S bibata-cursor-theme-bin ytm-player        # AUR — pacman -S will NOT find these two
omarchy-install-service-tailscale                # step 7i: the daemon, the login, the operator bit
yay -S ryzenadj                                  # step 10 — only on the Ryzen box it is gated on
sudo pacman -S avr-gcc avr-libc dfu-programmer   # step 7k — only to build and flash the Twister's firmware
mise use -g hunk gh
gh extension install dlvhdr/gh-dash
# TorrentTUI is a release binary, verified with gh: overrides/torrenttui/README.md
# T3 Code, if you use it: Omarchy menu > Install > AI > T3 Code
# Orca, if you use it: the AppImage from github.com/stablyai/orca's releases
# Superset, if you use it: the unpacked Linux build in ~/Applications/superset/
# Herdr, if you use it: the desktop app (herdr-app, self-updating, under ~/.local/share/herdr-app); the herdr core is Omarchy's package
```

Plus two marketplace extensions, `beardedbear.beardedtheme` and
`beardedbear.beardedicons`, in Cursor (and in VS Code, if you use it). The table at the top of
[`overrides/README.md`](overrides/README.md) is the authoritative list and says
what each one is for and **how it fails if you skip it** — worth reading, because
only some are guarded and the failures do not look alike.

`bibata-cursor-theme-bin` is the one that matters most: the cursor theme is set
in `gsettings` and `hl.env` **whether or not the package is present**, so without
it you get a fallback cursor and only a warning in the output. `lsd` degrades
quietly — missing, it just skips the `ls` alias and its theme files.

What genuinely *is* already there on an Omarchy box: `bat`, `lazygit`, `fzf`,
`starship`, `lazydocker`, `jq` and `imagemagick` are in `omarchy-base.packages`;
`lua` (the keybind scan, step 6b) and `python3` (the Chromium preferences, step 7d)
arrive as dependencies of `hyprland` and of much of the rest of the system.
`lua` is the only one called unguarded — without it `apply.sh` aborts mid-run
rather than skipping the step. Note that **`ghostty` and `yazi` are not** on that
list, despite Omarchy shipping config files for both: its package lists ship
`foot` as the terminal, and nothing on this machine depends on either, so both
are here because they were installed by hand.

**3. Set the display values for *your* hardware.** `overrides/display/display.conf` ships
values tuned for one ~102 PPI 3840x2160 display (a 43" TV) and applies them confidently:

```bash
./overrides/display/save-display.sh   # capture this machine's current values instead
```

Or edit the file. `gdk-scale` is the one to get right — `1` for standard DPI,
`2` for a HiDPI panel (Omarchy's own default). A wrong value here is actively
wrong, not merely unfamiliar. The shipped file has `2` on a standard-DPI TV
since 2026-10-16, the author's choice of Omarchy's default: it reaches only X11
apps under XWayland, which it draws at twice the size at monitor scale 1.

**4. The keyboard layout is replaced — edit it out if it isn't yours.** Step 5c
installs `overrides/xkb/symbols/us-danish-letters` into `~/.config/xkb/symbols/`,
and `overrides/hypr/hyprland-env.lua` pins `kb_layout` to it: a plain US layout
plus ae/oe/aa on six otherwise-unused function keys, for one specific keyboard's
firmware. No second group, no toggle, no `kb_variant`. That block is appended at
the *end* of `~/.config/hypr/hyprland.lua`, after it has required
`hypr/input.lua`, so it also wins over a layout set there — setting your own in
the user files is not enough. Change the `kb_layout` line in `hyprland-env.lua`
before you apply.

**5. Check `~/.config/ghostty/config` exists** and contains Omarchy's
`config-file = ?"…/current/theme/ghostty.conf"` line. If the file is absent,
`apply.sh` creates one holding only its own block, and the terminal loses theme
colours with no error.

**6. Decide about third-party plugins.** `apply.sh` installs none — it has no
source URLs to fetch them from. Worth knowing before you add one: a settings
plugin that writes its own region into `looknfeel.lua` or `input.lua` (Omaland
did) beats this repo's blocks whenever its region lands later in the file, and a
layout plugin (`nomarkoo.keyboard-layout`) takes over the keyboard layout from
step 5c. A plugin's block also outlives the plugin — uninstalling leaves it
behind, still overriding. See *Also on the author's machine* below.

## Install

```bash
./overrides/apply.sh      # pick what to run (menu); --all for everything, --list for the ids
./overrides/revert.sh     # undo it
```

**Then log out and back in.** The `environment.d` drop-in (Figma → native
Wayland) and `OMARCHY_MENU_FONT` are read at session
start, so the desktop is not in its final state until you do.

`overrides/README.md` has the full list of what is and isn't guaranteed under
*What `apply.sh` does and does not guarantee* — worth reading before assuming a
fresh machine came out identical to this one.

Switch themes with `omarchy theme set omarchy-cllpse-theme-dark` / `… -light`.
`mode` drives `gsettings` on apply: light → `color-scheme prefer-light` +
`gtk-theme Adwaita`; dark → `prefer-dark` + `Adwaita-dark` (flips GTK / libadwaita
apps and `prefers-color-scheme` in Chromium/Electron).

## Per-theme contents

Either can be installed without this repo:

```bash
omarchy theme install https://github.com/cllpse/omarchy-cllpse-theme-dark
```

Omarchy strips a leading `omarchy-` from the name, so that lands as
**`cllpse-theme-dark`**. What arrives is colours, shell surfaces, icon theme,
Chromium frame and wallpapers — not the macOS window decoration, which Omarchy
will not stage from an installed theme and which lives in `overrides/` here.

Each `omarchy-cllpse-theme-{dark,light}/` folder is a
self-contained Omarchy theme:

| File | Role |
|---|---|
| `colors.toml` | The palette + `mode`. Drives every generated config, including the shell bar/menus/notifications. |
| `shell.{bar,menu,launcher,notifications,tooltip,lock}.toml` | Per-section overrides spliced into the generated `shell.toml` — surface `background-alpha` (BUILD.md §6) for the blur set up in `overrides/`. |
| `icons.theme` | dark → `Yaru-blue-dark`, light → `Yaru-blue` (dark was Yaru's orange `Yaru-dark` until 2026-11-13). Fed to `gsettings icon-theme` by `omarchy-theme-set-gnome`. |
| `backgrounds/` | Wallpapers — macOS stock (Big Sur → Sequoia) plus macOS-styled community art; 33 dark / 34 light, **all lossless WebP**. Converted from PNG/JPG/HEIC with pixel-identical output (verified per file), which cut the set from 302 MB to 271 MB and made the six former `.heic` files usable — Omarchy's picker enumerates `jpg/jpeg/png/gif/bmp/webp` and never saw them. The `00` prefix on `00_HongdaeiMac.webp` is what makes it each theme's default (it was `00-umeda_wallpaper_desktop*.webp`, now `01-`): Omarchy has no default-background key and takes the sort-first file. Since 4.5 that is only the first time a theme is set on a machine: Omarchy then remembers each theme's last wallpaper (`~/.local/state/omarchy/theme-backgrounds/<theme>`) and returns to it, and setting the theme that is already active moves to the next file instead. The light theme's Hongdae is the dark one moved onto `#F0EFEF` (opacity from how much lighter each pixel is than its flat `#181A1D`, lossless), not a conversion. |
| `unlock.png`, `preview-unlock.png` | Boot-splash (Plymouth) / SDDM login-screen logo, and its `omarchy plymouth switcher` picker thumbnail — a fixed multi-colour "OMARCHY" wordmark, hand-tuned per theme (close but not pixel-identical between dark/light). Applied separately from `omarchy theme set`: `omarchy plymouth set by theme <name>` (needs sudo). |
| `unlock.svg` | Vector source for `unlock.png` — not read by Omarchy itself (Plymouth/SDDM only take the PNG), kept for editing/rescaling. Exact rect-per-pixel trace, not a smoothed vectorisation — see below. Regenerate after editing `unlock.png`; it does not stay in sync on its own. |
| `preview.png` | Desktop-screenshot thumbnail for Omarchy's *main* theme picker — now distinct per theme. |
| `README.md` | Each theme carries its own — they are built to be extracted into standalone repos and installed on their own, the way the window-switcher plugin is. |
| `colors.svg` | Not read by Omarchy or anything else — a generated reference sheet of every named colour in that theme's `colors.toml` (swatch + key + hex, grouped Core/Backgrounds/Foregrounds/System Hues/Hyprland Borders), for visually checking or comparing the two palettes. Regenerate after editing `colors.toml`; it does not stay in sync on its own. |

`btop.theme`, `hyprland.lua`, `vscode-theme.json`, `neovim.lua`
and the terminal color files are **generated** from `colors.toml` by Omarchy on
`theme set` — intentionally not committed (BUILD.md: "don't hand-author").

`chromium.theme` **is** committed, by exception: Omarchy's template is just
`{{ background_rgb }}`, so the light theme's generated seed would be pure white.
Each theme folder ships an explicit value instead — light `236,236,236`
(`#ECECEC`, macOS `windowBackgroundColor`), dark `30,30,30` (`#1E1E1E`) — and
Omarchy uses the shipped file and skips generation. Note that neither value
makes Chromium's own UI neutral: that seed goes to Chromium as the
`BrowserThemeColor` policy, which runs it through Material's tonal-spot scheme
and forces chroma onto the result, so a grey seed comes back as a faintly cyan
browser, separators included. Step 7d fixes that from the profile side instead, with the
system (GTK) theme and grayscale.

## Layout

```
omarchy-cllpse-theme-{dark,light}/  the two themes, each a SUBMODULE — their own repos, installable on their own
overrides/                everything that lives outside a theme folder + apply.sh / revert.sh / lib.sh
overrides/<name>/         one directory per override, each owning BOTH its script and its docs:
                          <name>.sh (runnable on its own) and README.md (why). apply.sh is an
                          orchestrator that sources lib.sh and calls them in order; the order,
                          and the system-level steps with no folder, stay in apply.sh.
overrides/icons/          all 105 app/CLI marks: icons/icons/ repainted to the theme, icons/verbatim/ untouched.
                          AGENTS.md is how to add one, icons/README.md is what a
                          file must look like
omarchy-cllpse-plugin-switcher/  SUBMODULE -> cllpse/omarchy-cllpse-plugin-switcher. The macOS-style
                          window-switcher HUD plugin (id cllpse.window-switcher),
                          opened by SUPER+TAB or by throwing the pointer at any
                          screen corner; published to the Omarchy plugin marketplace on
                          its own. apply.sh symlinks it into ~/.config/omarchy/plugins/
omarchy-cllpse-plugin-supermenu/ SUBMODULE -> cllpse/omarchy-cllpse-plugin-supermenu. The
                          Raycast-style launcher on SUPER+SPACE (id cllpse.supermenu):
                          apps and every Omarchy menu entry in one search, ranked by
                          what you pick. Its own repo, symlinked the same way
reference/                BUILD.md (the spec) + window-switcher-notes.md (the plugin's
                          design log) + fonts.conf (BUILD's original, superseded) +
                          cpu-tuning-claude-transcript.txt (where step 10's numbers came from) +
                          samsung-qn90f-service-menu.md (the TV's factory menu, every item)
KEYBINDS-PARITY.md        the macOS keyboard gap: Apple's own shortcut list diffed against
                          the live bind set — what is free and unwired, what the keyboard's
                          firmware blocks, and what was ruled out. Nothing in it is
                          implemented; it exists so the next pass is a decision
CLAUDE.md                 Omarchy's own mechanics and the traps already hit — written for
                          an agent working in here, but it is the densest reference in the
                          repo and worth reading before changing anything
```

`apply.sh` symlinks each theme folder into `~/.config/omarchy/themes/` under the
same name (`omarchy-cllpse-theme-dark` / `-light`).

## Notes / limitations found on Omarchy 4.0.4

- **Fonts are machine-level, never in a theme.** `overrides/` handles: SF fonts →
  `~/.local/share/fonts/SF/`; `monospace` → SF Mono via `omarchy font set`;
  `sans-serif`/`system-ui` → SF Pro via `~/.config/fontconfig/conf.d/99-cllpse-macos-ui-font.conf`
  (also remaps the *resolved* `Liberation Sans`, since `50-omarchy.conf` claims
  the generics before user config loads); GTK apps via `gsettings font-name`;
  shell popups via `OMARCHY_MENU_FONT` in `hyprland.lua`.
- **The bar font can't be changed.** `Style.qml` hardcodes `fontFamily =
  "monospace"` and exposes only sizes — so the bar stays SF Mono, and BUILD.md
  §4's "bar in SF Pro Text" is unreachable without patching the shell package.
- **`ui-monospace`** resolves to SF Pro Text (Omarchy alias ordering) — negligible.
- **Shell font size** is not set by the theme — it's governed by
  `~/.config/omarchy/shell.toml` (`omarchy display text size`), a machine
  setting. Bar text and icons both scale from `base-size`; there is no bar-only
  size knob. (An earlier `shell.font.toml` pinning the BUILD.md §4 scale was
  removed — pinning text while icons scaled with `base-size` made the bar icons
  look oversized.)
- **Window rounding/gaps/borders/blur** (BUILD.md §5) belong in `~/.config/hypr/`,
  not a theme (v4 strips `.lua` from git-cloned themes; `rounding` has no
  `colors.toml` key). `overrides/apply.sh` syncs a fenced block into
  `~/.config/hypr/looknfeel.lua` (`overrides/hypr/looknfeel-decoration.lua`)
  setting `decoration.rounding = 18` — above the BUILD.md §5 fallback of 12
  (26 is faithful but dramatic on tiled windows); this radius drives the shell
  surface corners too. `decoration.rounding_power = 2.05` (a hair off a circular
  arc — a stronger squircle pinches the border at the corner) with
  `decoration.border_part_of_window = false` (border drawn outside each window,
  since 2026-10-30), enables `decoration.blur` (size 3,
  passes 5, vibrancy 0.50, vibrancy_darkness 0.50, noise 0.02, brightness/contrast
  1.0, popups on; re-applied after Omarchy 4.6's glassy toggles), sets `general.border_size = 3` (one over Omarchy's default 2, since 2026-10-16) with `gaps_in = 12` / `gaps_out = 24` (§5's Apple 8pt grid, `md`/`xxl` steps),
  overrides window opacity to `1.0 0.875` (re-matched onto browsers directly too,
  since Omarchy pins those to their own `1.0 0.985` otherwise, and lifted back to
  `1 1` on a window showing a playing video), and divides every `hl.animation` leaf's
  stock speed by 4 for 4× faster animations (was 3.5×, then 3×), rounded to a
  whole number of frames at the TV's 165Hz (speeds in 16.5ths: 248ms global,
  103ms in, 60.6ms fades), floored at 10 frames, 60.6ms (was 7 frames, 58ms at
  120Hz, then 0.6, then 1), so the
  fastest leaves don't read as a hard cut. The one exception is the focus fade
  (`fadeSwitch`): Omarchy leaves it off, so the opacity and blur snap on focus
  change; here it runs at the 60.6ms floor on `default`, the plugins' timing. It sets no border *colour*: both borders come from
  the active theme's `colors.toml` via the generated `hyprland.lua`.
  No Omarchy shell surface is blurred. `looknfeel-decoration.lua` carries the
  `hl.layer_rule` that opted them in (`omarchy-bar|osd|polkit|clipboard|`
  `emojis|reminders|image-selector|network-qr|keyboard-panel|lock-preview`,
  `blur_popups` on, `ignore_alpha = 0.6` between the scrims at 0.25 and a
  card) commented out since 2026-12-08. Every card is opaque, so it drew
  nothing, but Hyprland blurs a layer afresh on every frame that touches it,
  and all of those but the bar are full-screen layers: the volume OSD,
  stepped every 100 ms, ran at 82 fps with every frame late in the rule
  against 165 fps out of it. The menu, the window switcher and the supermenu
  had left it earlier for the same reason (120 → 60 fps on the switcher), and
  notifications on 2026-12-07 (its layer stays mapped while idle, an invisible
  strip down the right edge). Uncomment it if an alpha is lowered again; the
  file says what to change for the bar.
- **The window switcher opens from any screen corner as well as `SUPER+TAB`.**
  The plugin maps four one-pixel layer surfaces
  (`omarchy-window-switcher-corner`), one per corner of each output and bound
  to it, for the whole session; crossing into one opens
  the strip with no key held, and a click chooses. Opened that way nothing is
  pre-selected — the strip opens on the window you are already in, because a
  `TAB`'s step is the gesture while a pointer's is the click that follows.
  Nothing polls: the compositor sends one `wl_pointer.enter` per crossing, and
  **a mouse polling rate is not an event rate** — 8000Hz is reports *while the
  mouse moves*, so a cursor parked on the trigger produced ~0 events over 32s,
  and sliding along it ~500/s at under 4µs of client CPU each. One pixel is
  enough only because Hyprland clamps the cursor to the output, in a corner on
  both axes at once (a warp to `99999,99999` lands at `2879,1619` on the
  2880×1620 logical output at scale 4/3, as it did at `3071,1279` on the
  earlier 3072×1280; at scale 1, since 2026-10-16, it is the output's last pixel),
  so a fast throw cannot overshoot it; the same pixel
  anywhere else on screen would be missed by exactly that gesture. This was the
  whole left edge first, and the corners are the same gesture with the accidents
  taken out — an edge is crossed by anything that overshoots a window's left
  side, a scrollbar or a tab strip. Two costs, both deliberate: the four corner
  pixels no longer pass clicks through — with `gaps_out = 24` plus a 3px border
  the nearest window corner is at `27,27`, so what is behind them is the
  wallpaper — and the trigger stands down while a window on the focused
  workspace is fullscreen, so a video or a game cannot be interrupted by a
  pointer thrown into a corner. The HUD's own input region subtracts those four
  pixels, which is what lets this work with no re-arm latch. Binding each set to
  its output is what keeps the corners alive across a modeset that drops the
  link: unbound, they landed on Hyprland's temporary `FALLBACK` output and died
  with it. The mechanism is in
  [`reference/window-switcher-notes.md`](reference/window-switcher-notes.md).
- **`SUPER+SPACE` is the supermenu, a Raycast-style launcher, not Omarchy's
  menu.** macOS puts Spotlight on Cmd+Space; Omarchy puts its menu there, a tree
  you walk. The supermenu (`omarchy-cllpse-plugin-supermenu/`) is one search
  over every app and every entry of that same tree, ranked by what you pick:
  the exact name first, then what you chose for this exact query before, then
  fuzzy match quality plus a small usage term, with every count halving every
  two weeks. Its data is Omarchy's own — both menu JSONC files parsed by
  Omarchy's `MenuModel.js`, the batched `when:`/`checked:` guards, and the
  `AppLibrary` with its icon index, so the `~/.icons` drop-ins apply — and the
  card is drawn in the menu's theme tokens. The key arrives as a Hyprland global
  shortcut (`overrides/hypr/supermenu-bindings.lua`), not an IPC call, so it
  starts no process: the card is on screen in under 20ms, and a keystroke ranks
  ~310 entries in under 0.2ms. What you type before the card has the keyboard
  is held by a 1x1 surface that takes it ~1ms after the shortcut, and replayed
  into the search field, so a fast first letter no longer lands in the window
  behind. Omarchy's own menu is not removed —
  `omarchy menu` and every script that uses it as a picker still open it — it is
  only moved off the chord. Its plugin README has the ranking in full and one
  Omarchy 4.0.4 bug it works around: a third-party `menu` plugin is never
  handed the shell's app library, so it runs its own.
- **Chromium's UI scale is 23/17, held to whole pixels.** At monitor scale 1,
  with Wayland's fractional scaling on, `overrides/chromium/chromium-flags.conf`
  passes `--force-device-scale-factor=1.3529411765`, which replaces Chromium's
  UI scale (otherwise the GTK text factor, 100/64 at text size 18), and
  `enable-pixel-canvas-recording`, ChromeOS's default, which records every
  view in whole pixels. Together they keep menu separators one pixel row
  tall: a separator is a 1-DIP rectangle drawn without anti-aliasing, and at
  the plain factor 2 of the 5 in the three-dot menu came out 2 px (measured
  2026-10-16). Any odd 17th does that. 23/17 is two under the one nearest the
  factor (27/17), picked by eye beside Nautilus: the scale grows Chromium's
  whole UI where libadwaita scales only its text, and at 27/17 its toolbar was
  70px against a 46px header bar. It moves by hand with the text size (19/17
  at 16, 21/17 at 17) and `chromium.sh` says when.
  Tab titles are 16.2px, menus 17.6px, address bar text 18.9px in a 46px bar,
  and pages have a default zoom of 150 / the scale, 110.87%, which puts them
  at 1.5 device px per CSS px: a 3:2 ratio, so a resampled image or a 1px
  line repeats every 3px instead of beating against the pixel grid as at the
  scale's own 1.35 (test pattern, 2026-10-17), with web body text at 24px.
  From 2026-10-12 to 16 Chromium drew at 2× with fractional scaling off and
  Hyprland shrank it by 1.6 at the monitor's 1.25, so pages loaded their
  sharp images (at 1.5 they are at Google's 1.5× threshold again), with a
  default zoom of 12 × the GTK factor / 13 (133.329% at text size 17);
  before that the flag was 0.95, a UI scale undone for pages by a 105.263%
  zoom.
  `overrides/chromium/README.md` §2 and §4 have the measurements and source
  trail. There is no command-line flag for default zoom — it is the profile
  preference `partition.default_zoom_level`, stored as `ln(factor)/ln(1.2)` —
  and Chromium must be closed when it is written, since it rewrites
  `Preferences` from memory on exit.
- **Four more Chromium settings, same step.** The flags file carries
  `--enable-features=…,OverlayScrollbar` — the thin, auto-hiding scrollbar
  macOS has, where Chromium otherwise draws a permanent gutter. It restates
  Omarchy's own features deliberately (the touchpad back-swipe and, since 4.6,
  hardware video decode and encode): a repeated `--enable-features` is
  last-wins rather than merged, and our block is always last. It also carries
  `--disable-features=MediaSessionService`, which is the only way to be rid of
  the global-media-controls button — the music-note icon beside the profile
  avatar while a tab is playing. Chromium exposes no pref, policy or flag for
  that view (it is created unconditionally on Linux and shown by its
  controller; its context menu has no hide item), so the lever is the media
  session behind it. The cost is that the same service exports MPRIS, so
  hardware media keys and any now-playing widget lose sight of Chromium; page
  playback controls are untouched.
  `overrides/chromium/neutral-theme.py` then sets the two profile keys that
  get a neutral UI out of a browser whose theme colour is fixed by managed
  policy: the system (GTK) theme, which covers the frame and the menus and
  still follows light/dark (GTK tracks `gsettings color-scheme` like
  everything else the `mode` key flips), and grayscale, which covers the accent
  the first one leaves tinted. Closed-Chromium rule applies to both.
  The profile avatar is `overrides/chromium/avatar.png`, copied over built-in
  avatar 55's picture in `~/.config/chromium/Avatars/`: nothing else can set
  one, and Chromium only downloads that file when it is missing. It shows after
  a Chromium restart.
- **Cursor is Bearded inside the editor and Omarchy everywhere else.** The
  colour theme is Bearded (picked for its syntax colours), but a theme also
  paints the frame, the inputs, the lists and every hover state, and Bearded's
  versions of those are a grey frame, blue-tinted text fields and cyan accents
  against a desktop that is flat neutral with a `#007AFF` accent.
  `overrides/hooks/theme-set.d/cursor-chrome.sh` runs on every `omarchy theme
  set` and copies everything *except* the editor canvas out of Omarchy's own
  generated VS Code theme into `workbench.colorCustomizations`, which outranks
  the active theme — 487 of 624 keys. It also gives every hover and active
  state one wash (the same 25% `muted` the selected tab uses, since Omarchy
  paints some of them the window colour and others opaque `muted`), and
  re-tints the three colour families Cursor registers that Omarchy has no key
  for. Both light and dark follow, because the values are rendered from the
  theme's own `colors.toml` tokens. VS Code gets all of it from the same files,
  as its own step, `apply.sh vscode`.
- **App rows in the menu are the one thing Omarchy does not tint.** Every other
  row is a Nerd Font glyph in `foreground`; an app row is a plain image of the
  vendor's logo, so 48 of the 52 visible entries here were full colour. The fix
  is a file, not a setting: `$HOME/.icons` is the first directory Omarchy's icon
  index scans and carries no `index.theme`, so a drop-in reaches the shell
  without touching GTK or Qt, and an app with no file keeps its vendor icon.
  `overrides/icons/icons/` holds the marks repainted to the theme and
  `overrides/icons/verbatim/` the full-colour ones, which `app-icons.sh` copies
  untouched into `~/.icons/cllpse-color/apps/` for the menu. The switcher
  submodule carries the same 105 marks for its own tiles, so a new one is added
  in both repos.
  The menu is the consumer that can only be served this way, because it draws a
  plain image and cannot recolour anything. **Adding or updating one:
  [`overrides/icons/AGENTS.md`](overrides/icons/AGENTS.md)** for the workflow,
  [`overrides/icons/icons/README.md`](overrides/icons/icons/README.md)
  for what a file must contain.
- **Shell-surface translucency lives in the theme, per section.** A theme-shipped
  `shell.<section>.toml` is spliced into the generated `shell.toml` by
  `omarchy-theme-set-templates`, *replacing that whole `[section]`*. Each theme
  folder ships `shell.bar.toml`, `shell.menu.toml`, `shell.notifications.toml`,
  `shell.tooltip.toml`, `shell.lock.toml` and `shell.launcher.toml` (**inert on
  4.0.4**, see below). **Every card is α 1.0 — opaque.** The scrims are the
  exception and stay translucent at 0.25, kept low and unblurred so the window
  switcher stays usable. The switcher binds `Color.menu.scrim` rather than
  composing its own, so its dim is the menu's dim in both light and dark —
  when it draws one: it is switched off for now (`showScrim` in its `Hud.qml`),
  with the code kept for turning back on.
  Nothing reads `launcher.*`: `Color.qml` has no launcher surface, there is no
  launcher plugin, and what Omarchy calls the launcher is the menu plugin drawing
  on `Color.menu.*`. The `[launcher]` section is spliced into the generated
  `shell.toml` and then ignored — edit `[menu]` to change it.
  — BUILD.md §6 values. Colours are role-name tokens (`"background"`,
  `"foreground"`, `"accent"`) that `Color.qml` resolves against the live palette,
  so nothing hardcodes hex, except where `Color.qml` reads a key with a plain
  `pick()` (`text`, `active`, `selected-text`, `countdown`, `text-error`), which
  never unwraps a role name and so must be literal hex or it renders black.
  `tooltip` and `lock` are shipped only to take Omarchy's generated 0.97 and 0.8
  to 1.0. Whole-section replace means any key omitted falls back to the
  `Color.qml` default, not the generated value — that's why each file restates
  its full section, and it matters most for `lock`, whose `background-alpha`
  default (0.8) is exactly what we are overriding.
  Because every card is opaque, the layer blur rule drew nothing on any of
  them, and it is commented out since 2026-12-08: inert is not free on a
  full-screen layer, and it halved the frame rate of every one measured.
  Uncomment it if any alpha is lowered again. The dark/light copies are currently identical
  (same α over each mode's own `background` colour); tune light up if it reads
  washed out.
- **Focused windows fully opaque, unfocused at 0.875 so the blur renders through.**
  Omarchy 4.5 (here since 2026-11-06) makes transparency opt-in: `windows.lua`
  gives only terminals, a few named apps and the `transparent` hotkey tag
  `o.transparent_window()`, which sets `0.985 0.96` and tags the window
  `+transparent-window`; everything else is opaque. `looknfeel-decoration.lua`
  rebuilds 4.0's every-window shape under that tag: `.*` is tagged, the
  windows that must stay opaque are untagged again, and `1.0 0.875` goes on
  whatever keeps the tag, later in load order than Omarchy's own `0.985 0.96`
  on the same tag, and with a `class = ".*"` term: Hyprland re-runs only the
  class- and title-matched rules on a title change, and Omarchy gives Files,
  Nautilus, 1Password and Omawrite their `0.985 0.96` by class, so until
  2026-12-10 those four went back to it from their first title change. (4.0.x tagged every window `+default-opacity` itself and
  this file re-matched that tag; the upgrade left it matching nothing until
  2026-11-09.) Focused shipped at `0.99` for a long while — a hair of the
  same glass so it read as the same material as the unfocused windows rather
  than a flat cutout — and was kept knowing it was the most expensive thing on
  this desktop: `blur.ignore_opacity` is true, so it made Hyprland render a full
  blur pass under the largest, most-damaged surface on screen. Measured on
  Hyprland's own `drm-engine-gfx` on this machine's integrated Radeon 780M — blur off 10.8%, focused opaque 13.0%,
  focused `0.99` 15.1% — so it was ~60% of the blur bill for a difference two
  full-screen captures put at 1.3% of pixels. It went back to `1.0` on request:
  no translucency on the focused window at all, which drops that cost too.
  The blur *parameters* are not an alternative lever: `size 28 / passes 2`
  measured 16.61% against `size 7 / passes 4`'s 16.60%, because
  `new_optimizations` caches the static background and the cost is the damaged
  area, not the kernel. Omarchy's tag rather than one of ours, and never a bare
  `.*` opacity rule: Settings ▸ Appearance ▸ Window Opacity's "opaque" pins
  `transparent-window` to `1 1` after this file loads, so it keeps reaching
  every window. Its third choice, Omarchy 4.6's Glassy, is such a bare rule
  (`.*` at `0.75 0.75`, loading after this file) and blurs eleven shell layers
  besides, so `hyprland-env.lua`, after it, pins every untagged window and
  playing video back to `1 1` and turns blur off again on the ten that are not
  the bar. The exclusions 4.0.x used to untag — DaVinci Resolve, PiP and
  webcam overlays, Steam, QEMU, RetroArch, YouTube/Zoom web apps — are untagged
  here now, with every window Omarchy 4.6 tags `game` since 2026-12-10,
  matched by the classes and tags Omarchy's per-app files still set;
  4.5 ships none of its own, since nothing is transparent by default. Browsers
  need no rule anymore: 4.0.x pinned them to `1.0 0.985` outside the tag and
  this file re-matched the browser tags to `1.0 0.875`; 4.5's `browser.lua`
  sets no opacity, so the blanket tag covers them.
  Figma Desktop isn't one of Omarchy's stock colour-critical exclusions, so
  `looknfeel-decoration.lua` adds its own: `.*[Ff]igma.*` matched loosely
  against the class (the live window class is the lowercase `figma-desktop`,
  not the `Figma` the AppImage's own `.desktop` declares as `StartupWMClass`),
  untagged and
  pinned to `1 1` — same reasoning and idiom as Omarchy's own
  `davinci-resolve.lua`.
  A window showing a playing video stays at `1 1` too, focused or not; paused,
  or with another tab in front, it dims as usual. The signal is the idle
  inhibitor a player holds while it plays, which Hyprland ties to a window
  (`inhibitingIdle` in `hyprctl clients -j`). In Chromium it is Blink's video
  wake lock, which a background tab gives up (`VideoWakeLock::ShouldBeActive`
  asks for a visible page; read in the source, not measured), so the flag
  already follows the tab in view. Until 2026-12-05 the checker assumed the
  opposite and matched the site in the window title against the one recorded
  when the flag rose; the record went stale whenever the flag stayed up across
  a switch between two playing tabs. A checker in `looknfeel-decoration.lua` sets a
  `video-playing` tag that a `1 1` rule matches. Hyprland has no event for the
  flag, so focus, title and workspace changes re-check, and a 500ms timer runs
  only while a visible window has the tag (a video pausing or ending while you
  are elsewhere is the one case no event catches). One check is ~10µs with four
  windows. Known gaps: a picture-in-picture video keeps its lock with its tab
  in the background, so the window behind it stays opaque, and a video
  Chromium starts while none of its windows has focus (autoplay while you are
  elsewhere) may raise no flag.
  Because `blur.ignore_opacity` is true, a semi-transparent window has the full
  blur pass rendered behind it, so unfocused windows read as glass over whatever
  is beneath. That is the intended effect, which is why `dim_inactive` is
  explicitly `false` — it was tried at 0.10 and stacking a darkening pass on top
  muddied the result and worked against the blur.
- **The Omarchy shell slaves its surface radius to `decoration:rounding`.**
  `Style.qml` runs `hyprctl getoption decoration:rounding` on startup and after
  `omarchy theme set`, so bar/menu/launcher/notification/OSD corners follow the
  same 18 — but as a **plain circular arc**: `rounding_power` and `border_size`
  don't reach the shell (its border widths come from generated `shell.toml`
  tokens). At `rounding_power = 2.05` the windows curve only a hair tighter than
  the bar and menu that mirror their radius. A live
  `hyprctl reload` alone won't update a running shell — `omarchy-restart-shell`
  or `omarchy theme set` does.
- **`omarchy font set`** (Style ▸ Font) rewrites `~/.config/fontconfig/fonts.conf`
  wholesale — re-run `overrides/apply.sh` if you ever use it. It leaves
  `conf.d/99-cllpse-macos-ui-font.conf` alone.
- **Tailscale SSH is one preference, and a node cannot SSH to itself.** Step 7i
  turns on `RunSSH` so the rest of the tailnet can reach this machine's shell —
  no `sshd`, no host keys, no `authorized_keys`, and `ufw` stays default-deny
  with port 22 shut on every interface, because `tailscaled` answers 22 for its
  own tailnet address inside its netstack, on tunnelled traffic only. That same
  mechanism makes every *local* probe look broken: connecting to your own tailnet
  IP on port 22 is refused and `ss` shows nothing listening. Neither is a fault
  and neither can be made to work — confirming it needs a second node on the
  tailnet. The step needs no sudo, since `omarchy-install-service-tailscale`
  already granted this user Tailscale's operator bit. One gotcha it creates:
  `tailscale up` demands the complete set of non-default flags, so
  `sudo tailscale up --accept-routes` — what that installer runs — fails until
  `--ssh` is added to it. It refuses rather than silently turning SSH back off.
  Full detail in [`overrides/tailscale/README.md`](overrides/tailscale/README.md).
- **Files is the file manager, opened on SUPER+ALT+SPACE.** Omarchy 4.6
  ships Files (`folio`) and points folders, "Show in folder" and Open/Save
  dialogs at it; nothing here changes that. Omarchy opens it on SUPER+SHIFT+F,
  which here is the Cmd+Shift+F → Ctrl+Shift+F forward (find in files in
  Cursor), so `macos-shortcuts.lua` opens it on SUPER+ALT+SPACE instead,
  macOS's Cmd+Option+Space, through the same `omarchy-launch-files`. Until
  2026-12-09 that chord and all three roles were Flea's, set by a step 7j that
  is gone.
- **brwsr is the browser, set from a step `--all` skips.** `apply.sh brwsr`
  installs [brwsr](https://github.com/cllpse/brwsr) from its latest release,
  or updates it when it is not running, makes it the default browser, and
  adds its row under the Omarchy menu's Setup ▸ Defaults ▸ Browser, after
  Ladybird. Omarchy's own `omarchy default browser` takes only the browsers
  it lists, so the step and the row set it with the same `xdg-settings` call
  that command makes for those. Every run makes brwsr the default again,
  which is why it is opt-in. Full detail in
  [`overrides/brwsr/README.md`](overrides/brwsr/README.md).
- **The Midi Fighter Twister's top-left push cycles its LED colour, in the
  firmware.** Step 7k (opt-in) builds DJ TechTools' open-source firmware with
  two switch actions and a per-encoder flag and flashes it over the DFU
  bootloader. On bank 4 every knob's turn sets its LED's hue from the value
  and every push plays a two-second animation, every third one a colour
  shift across all sixteen LEDs; the other action, a twelve-colour palette
  per press kept in EEPROM, is there for any switch. It also runs on a
  power bank, where stock firmware stays dark until a USB host configures
  it, boots into the bank last selected, and ignores its side buttons. The
  stock firmware cannot: its nine switch actions have no colour cycle, and a
  host daemon was the alternative. The unit has run the build since
  2026-11-02; it also moved it from the 2019-10-02 firmware to the 2026
  source, which factory-reset the settings once (the step backs up and
  replays them). Full detail in
  [`overrides/twister/README.md`](overrides/twister/README.md).

## Also on the author's machine (not installed by `apply.sh`)

Settings this machine carries that the repo deliberately leaves alone, recorded
so a rebuild isn't guesswork:

| Setting | Where | Why it isn't installed |
|---|---|---|
| `gtk-enable-primary-paste = true` | `gsettings org.gnome.desktop.interface` | Middle-click paste — a personal habit, unrelated to the macOS look |
| `SSH_AUTH_SOCK` → `${XDG_RUNTIME_DIR}/gcr/ssh` | `~/.config/environment.d/ssh-agent.conf` | Points ssh at the GNOME keyring; would break ssh on a machine without it running. No longer on this machine: the file, the `gcr/` socket directory and the session's `SSH_AUTH_SOCK` are all gone |
| Nautilus / GTK file-chooser window state | `dconf` | Incidental UI state, not configuration |

Third-party shell plugins are not installed either — `apply.sh` has no source
URL for any of them. The bar layout it writes names exactly one,
`io.github.thisisgm.omapods` (an AirPods battery readout, which hides itself
when nothing is connected); on a machine without that plugin the entry is inert,
since `Bar.qml` resolves an unknown widget id to a null component and loads
nothing. `apply.sh` says so rather than leaving it silent, and the two commands
that install it — `omarchy plugin add`, then the plugin's own `setup`, which
builds the `librepods` daemon the widget reads — are in
[`overrides/README.md`](overrides/README.md) under *Before running `apply.sh`*.
Leaving every other one out is enough to disable it: a third-party plugin is
enabled iff its id appears somewhere in `shell.json`, so a layout without its
widget is the uninstall as far as the shell is concerned, though the directory
under `~/.config/omarchy/plugins/` still has to be deleted by hand.

A settings plugin that writes its own region into `looknfeel.lua` or `input.lua`
wins over ours if its block lands later in the file — and a plugin's block
outlives the plugin, since uninstalling it leaves the block behind. OmaSettings
is the version of this worth watching: rather than a fenced block it writes a
separate `~/.config/hypr/omasettings.lua` and appends `require("hypr.omasettings")`
to the *end* of `hyprland.lua`, after every user file, so it wins every key it
sets for as long as that file exists. Anything of its it makes sense to keep
belongs in the overrides here, with the line deleted there. The keyboard layout
in `hyprland-env.lua` is the same story from the other side: it sits after
`require("default.hypr.toggles")`, so it applies on a machine with no layout
plugin, and a plugin that owns the layout (`nomarkoo.keyboard-layout`) would take
it back. These blocks exist for self-sufficiency, not to fight a plugin. The
window blur is there too, for a different reason: Omarchy 4.6's glassy
toggles (the dock's is on by default, gone here with the dock, which step 7h
turns off) load after every user file and run
`default/hypr/glass.lua`, which sets a blur of its own. So the block applies
`looknfeel-decoration.lua`'s `cllpse_macos_blur` table once more, and keeps
the opaque windows and the full-screen shell layers out of the Glassy window
toggle's reach (the window-opacity item above).

### Everything else installed here

The complete set, so a rebuild isn't guesswork and so the *Before you run this*
list stays honest about what it leaves out. Regenerate it with:

```bash
comm -23 <(pacman -Qqe | sort -u) \
         <(cat /usr/share/omarchy/install/*.packages | sed 's/#.*//' \
           | tr -s ' \t' '\n' | sed '/^$/d' | sort -u)
```

That prints every explicitly-installed package Omarchy's own lists do not
contain — 34 here. Fourteen of them are this repo's dependencies and are covered in
[`overrides/README.md`](overrides/README.md) (`avr-gcc`, `avr-libc`, `bibata-cursor-theme-bin`,
`cursor-bin`, `dfu-programmer`, `ghostty`, `keyd`, `lsd`, `msedit`,
`python-secretstorage`, `ryzenadj`, `tailscale`, `yazi`, `ytm-player`). Four more — `cmake`, `ninja`,
`qt6-connectivity`, `qt6-tools` — are build dependencies, not runtime ones:
the `io.github.thisisgm.omapods` `setup` script pulls them in to compile the
`librepods` daemon, which is how that table covers them — its omapods row names
the `setup` script, not the four packages. They can be removed
once it is built; the daemon in `~/.local/bin/` is what the widget needs. The
other fifteen are the groups below, and `geekbench` (installed by hand from the
AUR on 2026-10-02) is the one not yet placed in any of them.
Anything that turns up in the command's output and not in this section is
either new or was never wanted.

**Measurement tools for step 10** — `pacman -S stress-ng dmidecode`. `stress-ng`
is what the CPU power limits were measured with (a 90s all-core `matrixprod`
run: 11379 bogo ops/s at 52W sustained, 4474 MHz, 88.5 °C peak), and what
`overrides/ryzen/burst-bench.py` times the burst limit with; `dmidecode` is how
the machine was identified while writing the step's guard.
The limit ships at 50W. It went there on 2026-10-02, after a longer all-core
load, caught by a temperature logger rather than a benchmark, held the CPU
pinned at its 92 °C setpoint for ~40 minutes while drawing only 51.3W of the
52W, so the extra two watts were buying heat rather than clock. It was tried
at 52W again on 2026-10-07, after `hwgraph.py` showed 50W leaving the CPU
power-limited ~3 °C under the setpoint, and pinned at 92 °C within 6.5
minutes of the same load, so it came straight back; see `ryzen-tdp.env`.
The 58W burst limit was measured rather than carried over: `burst-bench.py`
found 62W 1.1% faster than 58W on a ~5s all-core burst and no faster on a ~12s
one, where its shorter burst window gives the lead back.
Neither is needed to *run* the step — `apply.sh` reads `/sys/class/dmi/id/`
directly and never shells out to `dmidecode`, and the live limits are read back
from `ryzen_smu`'s world-readable `pm_table`. They are provenance for the
numbers in step 10, not dependencies of it.

**Unrelated to this repo** — `mongodb-compass-bin`, `ngrok`,
`capitaine-cursors`, `google-chrome` and `crush-bin`. The first two are the
author's own tools; the third is a second cursor theme that nothing here selects
(`apply.sh` sets Bibata). `google-chrome` is a second browser — nothing here
themes or launches it, and the Chromium work in `overrides/chromium/` does not
reach it. `crush-bin` is the odd one: `crush` is *also* one of the
self-installing `~/.local/bin/` wrappers below, and that wrapper wins on `PATH`
(`command -v crush` resolves into `~/.local/share/mise/`), so the package is
installed and shadowed. Listed only so the command's output reconciles.

**Keyboard firmware toolchain — no longer installed.** `qmk`, `avrdude`,
`avr-gcc` and `avr-libc` were here and have since been removed, so they no
longer appear in the command's output. The provenance survives them, because
two features exist *because* of the keyboard they flashed: step 5c's
`us-danish-letters` xkb layout, and `window-management-mod.lua` moving window
navigation from `SUPER` to `CTRL+ALT`, since the Preonic's firmware intercepts
`SUPER` on the keys those binds used. The keyboard is also what `keyd`'s
`[ids]` line is pinned to. Read that as provenance for otherwise-arbitrary
decisions. The firmware source is the `cllpse/preonic-rev3_drop` repo (its
`omarchy/` variant, cloned to `~/Sites/preonic-rev3_drop` on 2026-11-06, the
day its underglow was turned off with `RGBLIGHT_ENABLE = no`); it builds
without any of that toolchain in QMK's own container, `ghcr.io/qmk/qmk_cli`,
over a shallow `qmk_firmware` clone with the `lib/chibios`,
`lib/chibios-contrib`, `lib/printf` and `lib/lufa` submodules. Only flashing
needs a local tool, `dfu-util`.

**Helium — not currently installed.** It was an AppImage in `~/Applications/`
(a Chromium fork, never a package, so it never appeared in the command's output
either), and that directory now holds only `figma-desktop/`. `Hud.qml` still
buckets it with the browser family for its switcher glyph and names it, which
costs nothing and means the switcher recognises the window if it comes back.
Nothing here installs or requires it.

**Audio workaround — also gone.** `~/.local/bin/force-analog-sink` and
`~/.config/systemd/user/force-analog-sink.service` are both absent now. What
they were for is worth keeping: the onboard Realtek ALC897 rear line-out does
not report jack presence, so WirePlumber marks the analog route unavailable and
refuses to restore the analog sink on login. If that returns after a login, it
is the thing to rebuild. Neither was ever in this repo — hardware-specific, and
nothing here touches audio.

**CLI tools that install themselves** — `~/.local/bin/` holds a set of one-line
wrappers (`claude`, `codex`, `copilot`, `crush`, `cursor-agent`, `gemini`, `gh`,
`ghui`, `grok`, `hermes`, `hunk`, `muse`, `omp`, `opencode`, `pi`, `playwright`)
that each `mise use -g` their own tool on first run and then exec it. They need
no install step and appear in no package list. All but `ghui` and `hermes` are
*also* pinned in `~/.config/mise/config.toml` (with `node`, `go` and `uv`) —
was four, `claude`, `codex`, `gh`, `hunk`; a wrapper's `mise use -g` writes its
pin on first run — so they are installed whether or not their wrapper ever runs
again; only `hunk` and `gh` matter to this repo. The two `cllpse-*` entries
beside them (`cllpse-figma-keyd`, `cllpse-ytm-signin`) are this repo's,
installed by `apply.sh`. A third, `cllpse-cursor-text-size`, was retired on
2026-10-10, and `apply.sh cursor` deletes it.

**Arch and Omarchy base** — `amd-ucode`, `efibootmgr`, `fwupd`, `mkinitcpio`,
`sudo`, `omarchy`, `omarchy-keyring`, `omarchy-settings`. Listed only so that
running the command above and diffing it against this section comes out empty.
Note `amd-ucode`, not `intel-ucode`: this is the Ryzen box step 10 is gated on.

### Figma Desktop — installing and updating it

`apply.sh` installs no applications, and Figma has no self-updater, so the app
itself is yours to keep current. What the repo *does* own is its launcher entry
(step 7e), because the app writes its own on every launch and gets two fields
wrong for this desktop — `Name=Figma` where the product is *Figma Desktop*, and
`StartupWMClass=Figma` against a live Hyprland class of `figma-desktop`, which
joins to no window and costs the window switcher its tile label.

The app is [`IliyaBrook/figma-linux`](https://github.com/IliyaBrook/figma-linux),
which extracts the official Figma Desktop *Windows* installer, patches it for
Linux and repacks it as an AppImage — the real Electron client, with the tray
icon, the `figma://` handler and native `.fig` opening. It is **not**
[`Figma-Linux/figma-linux`](https://github.com/Figma-Linux/figma-linux), a
community Electron wrapper around the web app that happens to share the name and
has a different settings schema. It is run **extracted**, not as a mounted
AppImage.

`overrides/figma/figma.sh` does all of that. Installing and updating are the
same command:

```bash
./overrides/figma/figma.sh             # latest release, then apply.sh
./overrides/figma/figma.sh --check     # installed vs. latest; changes nothing
```

| flag | |
|---|---|
| `--check` | report installed vs. latest and exit |
| `--version X.Y.Z` | pin a release instead of taking the latest |
| `--appimage PATH` | extract a file you already have, no download |
| `--force` | re-extract even when the version already matches |
| `--keep-appimage` | keep the `.AppImage` (default: delete it after extracting) |
| `--no-apply` | skip the `apply.sh` run at the end |

It reads the installed version out of the app's own bundled desktop entry, won't
extract over a running Figma, keeps the old directory until the new one is in
place, and finishes by running `apply.sh` so step 7e puts the launcher entry
back. No sudo; nothing is written outside `$HOME`.

By hand, it is:

```bash
cd ~/Applications
./figma-desktop-<version>-amd64.AppImage --appimage-extract   # -> squashfs-root/
rm -rf figma-desktop && mv squashfs-root figma-desktop

cd ~/Sites/omarchy-cllpse-macos && ./overrides/apply.sh
```

**Nothing inside `~/Applications/figma-desktop/` belongs to this repo**, so an
extraction has nothing of ours to destroy and the third step only rewrites the
launcher entry. That is a deliberate property, not luck. The app's launcher
regenerates the entry whenever `Exec` differs from `Exec="${appimage_path}" %u`,
and with no `APPIMAGE` in the environment that path is `readlink -f "$0"` —
`~/Applications/figma-desktop/AppRun`, which carries no version number. So the
entry the repo writes matches what the app would write, on every release, and is
never taken back.

A wrapper script around `AppRun` breaks exactly that. It has to displace the
launcher to `AppRun.real`, which changes the computed path, which then needs an
`APPIMAGE` export to repair — and it lives inside the app directory, where the
next extraction deletes it and hands `Name` and `StartupWMClass` back silently.
This machine ran one for a while. Step 7e removes it if it finds it. The only
thing it did that is still wanted, `FIGMA_USE_WAYLAND=1`, is an `environment.d`
drop-in instead (step 7c), which no update can reach.

Two things worth knowing after an update: the entry change needs no relogin, but
`environment.d` does, so a *first* install wants a logout before Figma runs as a
native Wayland client at the right scale. And `keyd` — one of the three packages
this repo depends on and installs none of, for Figma's `Cmd`+click and
`Cmd`+scroll — is configured by step 8b and not installed by it. Step 8b also installs a `keyd.service` drop-in that
restarts the daemon after a segfault, because keyd 2.6.0-5 dumped core twice in
four days here and the packaged unit carries no restart policy at all. That
matters more than it sounds: this repo's keyd config is identity-only, so a dead
keyd is simply a stock keyboard, and the only thing lost is `Cmd`+click and
`Cmd`+scroll inside Figma — nothing says so until you next reach for one.
