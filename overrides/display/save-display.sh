#!/bin/bash
# Capture the machine's current display scaling + text size into display.conf,
# which apply.sh restores. Run this after tuning either by hand (or through
# `omarchy display text size`) to make the change the new saved state.
#
# Only the two scales are captured, never monitor topology: output names,
# modes and positions stay whatever each machine's monitors.lua says.
# `omarchy_monitor_scale` is a variable the per-monitor hl.monitor() lines
# reference, so setting it scales those monitors without pinning this
# machine's hardware into the repo; any monitor the file does not name takes
# Omarchy's defaults (display.sh). GDK_SCALE is the effective hl.env value: monitors.lua's
# own line, else Omarchy's default (display-lib.sh).

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONF="$HERE/display.conf"

# shellcheck source=overrides/display/display-lib.sh
source "$HERE/display-lib.sh"

say() { printf '\033[34m▸\033[0m %s\n' "$*"; }

monitor_scale="$(read_scale omarchy_monitor_scale)"
gdk_scale="$(read_gdk_scale)"
text_size="$(read_text_size)"
monitor_panel="$(read_monitor_panel)"   # "off", or empty: the panel in charge

[[ -n $monitor_scale ]] || monitor_scale='"auto"'   # the stock default
[[ -n $gdk_scale ]]     || gdk_scale=2              # the stock default
[[ -n $text_size ]]     || text_size=12             # the stock default

cat >"$CONF" <<EOF
# Saved display scaling + text size, restored by apply.sh.
# Regenerate from the live machine with: ./overrides/display/save-display.sh
#
# These are the AUTHOR'S values, tuned for a 43" 3840x2160 TV (~102 PPI). They are a
# preference, not part of the macOS look -- if you are not on similar hardware,
# edit this file (or re-run save-display.sh on your own machine) before
# applying. apply.sh skips any key left empty.
#
#   text-size      px, 9-20. The shell's rem root; 'omarchy display text size'
#                  drives it together with the GTK text-scaling-factor and the
#                  terminal point size, all anchored to 12px.
#   monitor-scale  Hyprland output scale -- a number, or "auto" -- for the
#                  monitors monitors.lua names through omarchy_monitor_scale
#                  (here the TV). Any other monitor takes Omarchy's defaults.
#   gdk-scale      integer GDK_SCALE for XWayland/GTK apps; Omarchy's own
#                  is 2, and a line in monitors.lua is written only to
#                  change it.
#   monitor-panel  "off": monitors.lua alone sets every monitor, and the
#                  choices saved in Omarchy 4.6's display panel are ignored
#                  (omarchy_monitor_panel_settings = false, in a fenced
#                  block); a change made in the panel then lasts until the
#                  next Hyprland reload. Empty leaves the panel in charge.

text-size = $text_size
monitor-scale = $monitor_scale
gdk-scale = $gdk_scale
monitor-panel = $monitor_panel
EOF

say "saved -> overrides/display/display.conf"
printf '    text-size     %s\n    monitor-scale %s\n    gdk-scale     %s\n    monitor-panel %s\n' \
  "$text_size" "$monitor_scale" "$gdk_scale" "${monitor_panel:-(panel in charge)}"
