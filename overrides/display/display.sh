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

  # The fenced `: display` block at the end of monitors.lua (README.md).
  #
  # First, every monitor the file does not name gets Omarchy's defaults: its own
  # catch-all rule, copied from default/hypr/monitors.lua on every run. A rule
  # for output "" replaces any earlier one, so the one here, last, is the one in
  # force, and a named or desc: rule like the TV's beats it wherever it sits
  # (CMonitorRuleManager, Hyprland 0.57.2). monitors.lua's own catch-all scaled
  # every monitor by monitor-scale until 2026-12-10, a monitor plugged in
  # included.
  _default=$(grep -m1 -E '^hl\.monitor\(\{ *output = "",' \
    "${OMARCHY_PATH:-/usr/share/omarchy}/default/hypr/monitors.lua" 2>/dev/null || true)
  if [[ -z $_default ]]; then
    _default='hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })'
    skip "no catch-all monitor rule in Omarchy's default/hypr/monitors.lua — using its 4.6 one"
  fi
  _snip=$(mktemp)
  printf '%s\n' \
    "-- From omarchy-cllpse-macos's overrides/display/display.sh; revert.sh removes it." \
    "-- A monitor not named above gets Omarchy's defaults, its catch-all rule from" \
    "-- default/hypr/monitors.lua: this one, last, replaces any earlier one." \
    "$_default" >"$_snip"

  # Then, with monitor-panel = off, the display panel's saved choices off, so
  # this file stays in charge of the TV's 4K165 modeline, which the panel does
  # not offer, and of GDK_SCALE. A global: monitor-settings.lua reads _G after
  # this file has loaded.
  case $want_panel in
    off)
      printf '%s\n' \
        "" \
        "-- The display panel's saved choices are ignored: this file alone sets every" \
        "-- monitor, GDK_SCALE included. A change made in the panel lasts until the" \
        "-- next Hyprland reload (display.conf: monitor-panel = off)." \
        "omarchy_monitor_panel_settings = false" >>"$_snip"
      ;;
    "") ;;
    *) skip "monitor-panel = $want_panel in display.conf: only \"off\" or empty — left out" ;;
  esac
  sync_fenced "$DISPLAY_MONITORS" "$_snip" display
  rm -f "$_snip"

  # Neither value holds against a choice saved in the display panel (README.md).
  while IFS= read -r _mon; do
    skip "the display panel has a saved choice for $_mon: it beats monitors.lua's scale and mode, and sets GDK_SCALE to the lowest scale — see display/README.md"
  done < <(panel_saved_monitors)
fi
