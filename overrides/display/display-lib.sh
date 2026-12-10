# Shared readers/writers for display scaling + text size.
# Sourced by save-display.sh (capture), display.sh (restore) and revert.sh (undo)
# so the three can't drift apart. Not executable on its own.

DISPLAY_MONITORS="${DISPLAY_MONITORS:-$HOME/.config/hypr/monitors.lua}"
DISPLAY_SHELL_TOML="${DISPLAY_SHELL_TOML:-$HOME/.config/omarchy/shell.toml}"

# `local omarchy_<name> = <value>` -> <value>, trailing comment/space stripped.
read_scale() { # $1 variable-name
  [[ -f $DISPLAY_MONITORS ]] || return 0
  sed -n "s/^[[:space:]]*local[[:space:]]\+$1[[:space:]]*=[[:space:]]*\(.*\)/\1/p" "$DISPLAY_MONITORS" \
    | head -1 | sed 's/[[:space:]]*--.*$//; s/[[:space:]]*$//'
}

# Replace that variable's value in place. Only the one `local` line is touched;
# the hl.monitor() lines that reference it are left alone, so monitor topology
# (outputs, modes, positions) is never rewritten.
write_scale() { # $1 variable-name  $2 value
  [[ -f $DISPLAY_MONITORS ]] || return 1
  grep -qE "^[[:space:]]*local[[:space:]]+$1[[:space:]]*=" "$DISPLAY_MONITORS" || return 1
  local tmp; tmp=$(mktemp)
  sed "s|^\([[:space:]]*local[[:space:]]\+$1[[:space:]]*=[[:space:]]*\).*|\1$2|" \
    "$DISPLAY_MONITORS" >"$tmp" || { rm -f "$tmp"; return 1; }
  # Never let a failed rewrite empty a real config.
  [[ -s $tmp ]] || { rm -f "$tmp"; return 1; }
  cat "$tmp" >"$DISPLAY_MONITORS"
  rm -f "$tmp"
}

# GDK_SCALE. Until Omarchy 4.6 it was a `local omarchy_gdk_scale` like the
# monitor scale above; 4.6 rewrote monitors.lua without it (2026-12-07), and
# GDK_SCALE is now Omarchy's hl.env in default/hypr/monitors.lua (2) unless
# monitors.lua, which loads after it, sets its own: the line its template
# carries commented out. A scale saved in the display panel replaces both
# (README.md). Empty when neither file names one.
read_gdk_scale() {
  local f v
  for f in "$DISPLAY_MONITORS" "${OMARCHY_PATH:-/usr/share/omarchy}/default/hypr/monitors.lua"; do
    [[ -f $f ]] || continue
    v=$(sed -n 's/^[[:space:]]*hl\.env([[:space:]]*"GDK_SCALE",[[:space:]]*"\([^"]*\)".*/\1/p' "$f" | tail -1)
    [[ -n $v ]] && { printf '%s\n' "$v"; return 0; }
  done
}

# Set monitors.lua's own GDK_SCALE: its last uncommented hl.env line rewritten
# in place, or one appended.
write_gdk_scale() { # $1 value
  [[ -f $DISPLAY_MONITORS && -n $1 ]] || return 1
  local tmp n; tmp=$(mktemp)
  n=$(grep -n '^[[:space:]]*hl\.env([[:space:]]*"GDK_SCALE",' "$DISPLAY_MONITORS" | tail -1 | cut -d: -f1)
  if [[ -n $n ]]; then
    sed "${n}s|^\([[:space:]]*hl\.env([[:space:]]*\"GDK_SCALE\",[[:space:]]*\"\)[^\"]*\"|\1$1\"|" \
      "$DISPLAY_MONITORS" >"$tmp" || { rm -f "$tmp"; return 1; }
  else
    { cat "$DISPLAY_MONITORS"
      printf '\n-- GDK_SCALE, from omarchy-cllpse-macos overrides/display/display.conf.\n'
      printf 'hl.env("GDK_SCALE", "%s")\n' "$1"; } >"$tmp"
  fi
  [[ -s $tmp ]] || { rm -f "$tmp"; return 1; }
  cat "$tmp" >"$DISPLAY_MONITORS"
  rm -f "$tmp"
}

# "off" when monitors.lua sets omarchy_monitor_panel_settings = false, which
# makes Omarchy 4.6's monitor-settings.lua ignore the display panel's saved
# choices; empty when it does not.
read_monitor_panel() {
  [[ -f $DISPLAY_MONITORS ]] || return 0
  grep -qE '^[[:space:]]*omarchy_monitor_panel_settings[[:space:]]*=[[:space:]]*false' "$DISPLAY_MONITORS" &&
    echo off
  return 0
}

# The display panel's saved choices (Omarchy 4.6), one line per monitor, when
# they apply: they load after monitors.lua and win its scale and mode, and once
# one has a scale GDK_SCALE follows the lowest monitor scale, rounded.
# `omarchy_monitor_panel_settings = false` in monitors.lua turns them off.
# Prints each saved monitor's identity, the last field.
panel_saved_monitors() {
  local f="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/monitors/settings"
  [[ -s $f ]] || return 0
  [[ $(read_monitor_panel) == off ]] && return 0
  awk -F'\t' 'NF >= 4 { print $NF }' "$f"
}

# [font] base-size from the machine shell.toml; empty = Omarchy's default.
read_text_size() {
  [[ -f $DISPLAY_SHELL_TOML ]] || return 0
  awk '
    /^[[:space:]]*\[/ { in_font = ($0 ~ /^[[:space:]]*\[font\]([[:space:]]|$)/); next }
    in_font && /^[[:space:]]*base-size[[:space:]]*=/ {
      v = $0; sub(/^[^=]*=[[:space:]]*/, "", v); sub(/[[:space:]]*(#.*)?$/, "", v); print v; exit
    }
  ' "$DISPLAY_SHELL_TOML"
}

# Is the GTK text-scaling-factor the one `omarchy display text size $1` would
# set for the CURRENT GTK UI font? Omarchy derives it from that font's point
# size (round(pt * px / 12) / pt), so a factor computed before apply.sh's
# gtk-fonts step changed the font is stale even though the text size matches.
gtk_factor_current() { # $1 text size (px)
  local pt have
  pt="$(gsettings get org.gnome.desktop.interface font-name 2>/dev/null)"
  pt="${pt%\'}"; pt="${pt##* }"
  have="$(gsettings get org.gnome.desktop.interface text-scaling-factor 2>/dev/null)"
  [[ $pt =~ ^[0-9]+(\.[0-9]+)?$ && -n $have ]] || return 0
  awk -v s="$1" -v f="$pt" -v h="$have" \
    'BEGIN { want = int(f * s / 12 + 0.5) / f; d = want - h; exit !(d < 0.0001 && d > -0.0001) }'
}

# `key = value` from a display.conf, ignoring comments and blank lines.
conf_get() { # $1 key  $2 conf-file
  [[ -f $2 ]] || return 0
  sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*\(.*\)/\1/p" "$2" \
    | head -1 | sed 's/[[:space:]]*#.*$//; s/[[:space:]]*$//'
}
