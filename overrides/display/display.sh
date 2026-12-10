#!/bin/bash
# Display scaling + text size
#
# See README.md in this directory for what this does and why.
# Runnable on its own, and called by ../apply.sh. $HERE is bound to overrides/
# (not this folder), so paths below read as they did in apply.sh.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"
HERE="$OVERRIDES"

# See README.md
if [[ -f "$HERE/display/display.conf" ]]; then
  # shellcheck source=overrides/display/display-lib.sh
  source "$HERE/display/display-lib.sh"

  want_text="$(conf_get text-size "$HERE/display/display.conf")"
  want_mon="$(conf_get monitor-scale "$HERE/display/display.conf")"
  want_gdk="$(conf_get gdk-scale "$HERE/display/display.conf")"
  want_panel="$(conf_get monitor-panel "$HERE/display/display.conf")"

  # Record the machine's own values once, so revert.sh can put them back.
  record_prior "$STATE/previous-text-size"     "$(read_text_size)"                  "$want_text"
  record_prior "$STATE/previous-monitor-scale" "$(read_scale omarchy_monitor_scale)" "$want_mon"
  record_prior "$STATE/previous-gdk-scale"     "$(read_gdk_scale)"                   "$want_gdk"

  if [[ -n $want_text && "$(read_text_size)" != "$want_text" ]]; then
    say "omarchy display text size $want_text  (shell + GTK factor + terminals)"
    omarchy display text size "$want_text" >/dev/null 2>&1 || true
  elif [[ -n $want_text ]] && ! gtk_factor_current "$want_text"; then
    say "omarchy display text size $want_text  (GTK factor was computed for another GTK font size)"
    omarchy display text size "$want_text" >/dev/null 2>&1 || true
  else
    skip "text size already $want_text"
  fi

  if [[ -n $want_mon ]]; then
    if [[ "$(read_scale omarchy_monitor_scale)" == "$want_mon" ]]; then
      skip "omarchy_monitor_scale already $want_mon"
    elif write_scale omarchy_monitor_scale "$want_mon"; then
      say "omarchy_monitor_scale -> $want_mon  (monitors.lua; takes effect on the next Hyprland reload)"
    else
      skip "omarchy_monitor_scale not found in ~/.config/hypr/monitors.lua — left alone"
    fi
  fi

  # Omarchy's own 2 counts: a line is written only to change it.
  if [[ -n $want_gdk ]]; then
    if [[ "$(read_gdk_scale)" == "$want_gdk" ]]; then
      skip "GDK_SCALE already $want_gdk"
    elif write_gdk_scale "$want_gdk"; then
      say "GDK_SCALE -> $want_gdk  (monitors.lua; Hyprland's children after the next reload)"
    else
      skip "could not write GDK_SCALE into ~/.config/hypr/monitors.lua — left alone"
    fi
  fi

  # The display panel's saved choices off, so monitors.lua stays in charge of
  # the TV's 4K165 modeline, which the panel does not offer, and of GDK_SCALE
  # (README.md). A fenced global: monitor-settings.lua reads _G after this file
  # has loaded, so where it sits in monitors.lua does not matter.
  case $want_panel in
    off)
      _snip=$(mktemp)
      printf '%s\n' \
        "-- The display panel's saved choices are ignored: this file alone sets every" \
        "-- monitor, GDK_SCALE included. A change made in the panel lasts until the" \
        "-- next Hyprland reload. From omarchy-cllpse-macos's overrides/display/" \
        "-- display.conf (monitor-panel = off); revert.sh removes it." \
        "omarchy_monitor_panel_settings = false" >"$_snip"
      sync_fenced "$DISPLAY_MONITORS" "$_snip" display
      rm -f "$_snip"
      ;;
    "") ;;
    *) skip "monitor-panel = $want_panel in display.conf: only \"off\" or empty — left alone" ;;
  esac

  # Neither value holds against a choice saved in the display panel (README.md).
  while IFS= read -r _mon; do
    skip "the display panel has a saved choice for $_mon: it beats monitors.lua's scale and mode, and sets GDK_SCALE to the lowest scale — see display/README.md"
  done < <(panel_saved_monitors)
fi
