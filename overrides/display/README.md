# Display scaling + text size

Three machine-level values — text size, monitor scale, GDK scale — captured from a live machine and restored on every apply.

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
| [`display.conf`](display.conf) | the saved values: `text-size`, `monitor-scale`, `gdk-scale` |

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
  which the `hl.monitor()` lines there name. Omarchy 4.6 rewrote that file
  (2026-12-07) and kept the variable from the old one; a fresh 4.6 file has
  none, and the step then says so and leaves it alone.
- `gdk-scale` was `local omarchy_gdk_scale` beside it, which the 4.6 rewrite
  dropped: from then until 2026-12-10 every run printed "not found — left
  alone". `GDK_SCALE` is now Omarchy's `hl.env` in
  `default/hypr/monitors.lua` (2), and a `hl.env("GDK_SCALE", "<n>")` line in
  `monitors.lua`, which loads after it, replaces it (the template carries one
  commented out). `read_gdk_scale` returns that line's value, or Omarchy's;
  the step writes a line only to change it, so at the 2 here it writes none.
- Both lose to 4.6's display panel. A choice saved there
  (`~/.local/state/omarchy/monitors/settings`, per physical monitor) loads after
  `monitors.lua` and wins its scale and mode, which here would replace the TV's
  4K165 modeline with a panel mode. Once a saved choice has a scale, `GDK_SCALE`
  follows the lowest monitor scale, rounded, which is 1 at scale 1. None is
  saved on this machine, and the step warns when one is.
  `omarchy_monitor_panel_settings = false` in `monitors.lua` leaves that file
  in charge of everything, `GDK_SCALE` included; the panel's changes then last
  only until the next reload. It is not set here.

Probe: `ls ~/.local/state/omarchy/monitors/` lists no `settings`, and
`tr '\0' '\n' < /proc/$(pgrep -xo quickshell)/environ | grep GDK_SCALE` prints 2.

Script: [`display.sh`](display.sh) — runnable on its own; [`../apply.sh`](../apply.sh) owns the order.
