# fontconfig

Two drop-ins: point the UI font at SF Pro, and hint the SF faces with FreeType's
autohinter. And a `font-set` hook that keeps the monospace font off the mono
fonts an app names ([The monospace rule](#the-monospace-rule)).

Hinting is the system's `hintslight`, from `/etc/fonts/conf.d/10-hinting-slight.conf`.
Until 2026-10-12 a third drop-in here, `11-cllpse-macos-hinting.conf`, forced
`hintnone` on the reasoning that SF is drawn to render unhinted and that slight
hinting snaps its stems hard under the greyscale antialiasing fractional scaling
forces. Side by side on this ~102 PPI TV, slight read sharper, and the drop-in
went. [`fontconfig.sh`](fontconfig.sh) deletes it where an earlier run installed
it. GTK and Ghostty read their own hinting knobs: apply.sh step 5 resets GTK's
to its default, also slight, and [`../ghostty/`](../ghostty/README.md) no longer
sets Ghostty's.

**SF has no hints, so slight did nothing to it** (found 2026-10-20). Apple ships
SF Pro and SF Mono unhinted: 0 of 35,683 glyphs in SF Pro Text, 0 of 1,628 in SF
Mono, no instructions in the variable TTFs, checked against Apple's own DMGs. The
Nerd Font patcher adds none. For a CFF font, slight hinting runs the font's own
hints, so `hintslight` and `hintnone` rendered SF identically, and the 2026-10-12
comparison could only have changed hinted fonts (Comic Code in Ghostty).
Apple's alignment data is broken too (a duplicated cap zone, the baseline zone
in `OtherBlues`, `BlueScale` 0), but nothing reads it while the glyphs carry no
stem hints.

[`99-cllpse-macos-autohint.conf`](conf.d/99-cllpse-macos-autohint.conf) forces
the autohinter for `SFProText`, `SFProDisplay` and `SFMono Nerd Font`, still at
slight: horizontal edges (baseline, x-height, cap height, crossbars) land on
whole pixel rows, while vertical stems and spacing stay where they were. At
18.67 px the top row of an H goes from 35/255 coverage to 255. Picked by eye on
2026-10-23 from a Qt Quick render of the switcher's and supermenu's text, against
unhinted and against Adobe's `otfautohint` baked into a rebuilt font. The baked
hints came within a level or two of the autohinter, with slightly firmer
crossbars, but needed the alignment data repaired first and a font rebuild to
ship. Hinting a TrueType copy with `ttfautohint` is no route: at slight, FreeType
ignores TrueType hints and autohints any TTF anyway.

**It did not load from 2026-10-23 to 24.** 48a2062 quoted the Chromium flag in
the drop-in's comment, and XML allows no double hyphen inside a comment, so
fontconfig skipped the whole file: `autohint` read False and SF went unhinted
everywhere. `fontconfig.sh` now checks `fc-match -v` after `fc-cache`, which
it silences, and says so when SF is not autohinted. Apps started before the
fix keep the config they loaded until they restart.

What the autohinter reaches, and what it doesn't:

- **GTK 3 and 4**: yes, through cairo, which reads the drop-in's `autohint`.
  GTK 4's default `automatic` font rendering ignores `gsettings font-hinting`
  and hardcodes slight with greyscale antialiasing (`gtk_widget_update_pango_context`, 4.22).
- **The Omarchy shell, the switcher and the supermenu**: only because
  `QML_DISABLE_DISTANCEFIELD=1` ([`../hypr/hyprland-env.lua`](../hypr/hyprland-env.lua))
  switches Qt Quick from distance-field text, which takes no hinting, to native FreeType glyphs.
- **Chromium, Chrome and the Electron apps**: yes, through a flag. Above a
  device scale of 1 they turn on subpixel positioning and with it set hinting to
  none (`font_render_params_linux.cc`), and every one of them runs above 1 here.
  `--disable-font-subpixel-positioning` hands it back: [`../chromium/`](../chromium/chromium-flags.conf)
  for Chromium, [`../font-flags/`](../font-flags/README.md) for Chrome and the
  Electron apps, [`../figma/`](../figma/README.md) for Figma's panels. Checked
  in headless Chromium at 23/17 (2026-10-23): the top row of an H at 12 CSS px
  went from 110 to 216, solid ink.
- **Not at all**: Figma's canvas (its own glyphs), Ghostty (its own load flags,
  and Comic Code is hinted), Kitty (hardcoded).

Scripts: [`fontconfig.sh`](fontconfig.sh) — runnable on its own; [`../apply.sh`](../apply.sh) owns the order.

## The monospace rule

`omarchy font set` (Style ▸ Font) writes `~/.config/fontconfig/fonts.conf` with
one rule: the chosen family, `prepend_first`, on any request whose family list
holds `monospace`. `48-guessfamily.conf` appends `monospace` to every request
whose family name contains "mono", so that rule put the chosen font at the head
of those lists too. Atkinson Hyperlegible Mono, a JetBrainsMono named outright,
any "…Mono" an app asked for, all rendered as SF Mono (found 2026-10-27).

The fix was a hand edit of `fonts.conf` until 2026-11-13, which the next font
set, or a fresh machine's first apply, wrote back to the stock rule. Now
[`../hooks/font-set.d/cllpse-monospace.sh`](../hooks/font-set.d/cllpse-monospace.sh)
writes it after every font set (`omarchy-font-set` ends with
`omarchy-hook font-set`), and `fontconfig.sh` links it and runs it once. A
`conf.d` drop-in could not do this: `50-user.conf` loads `conf.d` before
`fonts.conf`, so `fonts.conf` would still win.

The hook's two rules, both `prepend`, which never inserts at the head:
`50-omarchy.conf` has already assigned `monospace` to Omarchy's default
(JetBrainsMono Nerd Font in 4.5; the hook reads it from that file) by the
time `fonts.conf` loads, so the chosen font goes just before that family, and
before any `monospace` left in the list. An app that names another installed
mono font keeps it. Checked against fc-match with the hook's output:
`monospace` and `JetBrainsMono Nerd Font` give SF Mono, Atkinson Hyperlegible
Mono gives itself, the same as the hand edit, whose rules the hook writes
unchanged for SF Mono.

revert.sh removes the hook's link before it resets the font, so the reset
writes Omarchy's own rule.

