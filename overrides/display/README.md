# Display scaling + text size

Four machine-level values — text size, monitor scale, GDK scale, and whether Omarchy's display panel may override them — captured from a live machine and restored on every apply.

Restore overrides/display/display.conf (written by ./overrides/display/save-display.sh).
key left empty is skipped, and a missing file skips the step entirely.

These are a machine preference, not part of the macOS look -- re-running
apply.sh reasserts them, so if you retune the text size or scale by hand, run
save-display.sh to make that the saved state rather than having the next
apply.sh pull you back.

## The files here

| file | what it is |
|---|---|
| [`display.sh`](display.sh) | the apply step (was `apply.sh` step 7b): restores the saved values |
| [`save-display.sh`](save-display.sh) | capture the live machine's values into `display.conf` |
| [`display-lib.sh`](display-lib.sh) | shared readers/writers for scale + text size — **sourced, never run** |
| [`display.conf`](display.conf) | the saved values: `text-size`, `monitor-scale`, `gdk-scale`, `monitor-panel` |

```bash
./overrides/display/save-display.sh   # capture this machine's values
./overrides/display/display.sh        # restore them (apply.sh does this too)
```

`display-lib.sh` is sourced by all three of `display.sh`, `save-display.sh` and
`../revert.sh`, which is why it is a library rather than a step and has no
executable bit to invite running it.

**Figma's canvas no longer follows `monitor-scale`.** From 2026-10-12 to 16
`../figma/figma.sh` forced Figma's scale to 1 / this value, one screen pixel
per Figma pixel. It now leaves Figma at the GTK text factor and removes that
pin (see `../figma/README.md`).

**These values are hardware-specific.** What ships here is tuned for one
~102 PPI 3840x2160 display (a 43" TV): monitor scale 1 and Omarchy's default
GDK scale of 2 since 2026-10-16 (1.25 and 1 before). `gdk-scale` 1 is right for
standard DPI and 2 for a HiDPI panel; the 2 here is the author's choice, and
it reaches only X11 apps under XWayland, which it draws at twice the size at
monitor scale 1. Re-run `save-display.sh` on your
own machine before the first apply, or `apply.sh` will confidently assert
someone else's sizing.

## Where each value lands, and Omarchy 4.6's display panel

- `monitor-scale` is `local omarchy_monitor_scale` in `~/.config/hypr/monitors.lua`,
  which the `hl.monitor()` lines there name: here only the TV's. Omarchy 4.6
  rewrote that file (2026-12-07) and kept the variable from the old one; a
  fresh 4.6 file has none, and the step then says so and leaves it alone.
- A monitor `monitors.lua` does not name gets Omarchy's defaults: preferred
  mode, automatic position, automatic scale. The step ends the file with a
  fenced `: display` block holding Omarchy's own catch-all rule, copied from
  `default/hypr/monitors.lua` on every run. A rule for output `""` replaces
  any earlier one, so this one is in force, and a named or `desc:` rule (the
  TV's, with its modeline) beats it wherever it sits (`CMonitorRuleManager`,
  Hyprland 0.57.2). Until 2026-12-10 `monitors.lua` had a catch-all of its own
  at `omarchy_monitor_scale`, so a monitor plugged in came up at the TV's
  scale 1; that line is gone from the file here, and the block would beat it
  anywhere else. A monitor to keep settings for gets a `desc:` line of its own
  in `monitors.lua`, like the TV's (`hyprctl monitors all` gives the
  description). `GDK_SCALE` is one value for the whole session, so plugging
  in a monitor leaves it at 2.
- `gdk-scale` was `local omarchy_gdk_scale` beside `omarchy_monitor_scale`, which the 4.6 rewrite
  dropped: from then until 2026-12-10 every run printed "not found — left
  alone". `GDK_SCALE` is now Omarchy's `hl.env` in
  `default/hypr/monitors.lua` (2), and a `hl.env("GDK_SCALE", "<n>")` line in
  `monitors.lua`, which loads after it, replaces it (the template carries one
  commented out). `read_gdk_scale` returns that line's value, or Omarchy's;
  the step writes a line only to change it, so at the 2 here it writes none.
- Both would lose to 4.6's display panel. A choice saved there
  (`~/.local/state/omarchy/monitors/settings`, per physical monitor) loads after
  `monitors.lua` and wins its scale and mode. The panel offers only the modes
  the TV reports, which stop at 4K120, so a mode saved there replaces the
  4K165 modeline for good; and once a saved choice has a scale, `GDK_SCALE`
  follows the lowest monitor scale, rounded, which is 1 at scale 1.
- `monitor-panel = off` (since 2026-12-10) switches those saved choices off:
  the step adds `omarchy_monitor_panel_settings = false` to that same
  `: display` block, the global `default/hypr/monitor-settings.lua`
  checks, so that file alone sets every monitor, `GDK_SCALE` included. The
  panel still applies a change live, and it lasts until the next Hyprland
  reload (every `apply.sh` hypr step, theme set and config edit), so try a
  mode or scale there and write the one to keep into `monitors.lua` or this
  `display.conf`. `revert.sh` strips the block. Empty leaves the panel in
  charge, and the step then warns about each monitor it has a saved choice
  for. `save-display.sh` writes `off` when the line is in `monitors.lua`.

Probe: `hyprctl eval 'error(tostring(_G.omarchy_monitor_panel_settings))'`
ends `false`, and
`tr '\0' '\n' < /proc/$(pgrep -xo quickshell)/environ | grep GDK_SCALE` prints 2.

Script: [`display.sh`](display.sh) — runnable on its own; [`../apply.sh`](../apply.sh) owns the order.
