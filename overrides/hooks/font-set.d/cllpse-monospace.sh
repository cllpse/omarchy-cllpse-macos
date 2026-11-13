#!/bin/bash
# Rewrites ~/.config/fontconfig/fonts.conf after `omarchy font set` (Style >
# Font), which writes it with a single rule: the chosen family, prepend_first,
# on any request whose family list contains "monospace". 48-guessfamily.conf
# appends "monospace" to every request whose family name contains "mono", so
# prepend_first put the chosen font at the head of those lists too: Atkinson
# Hyperlegible Mono, a JetBrainsMono asked for by name, every "...Mono" an app
# named rendered as the chosen font instead (found 2026-10-27, and fixed by
# hand in fonts.conf until this hook, 2026-11-13).
#
# Here the chosen font takes the generic path only. 50-omarchy.conf has already
# assigned "monospace" to its own default (JetBrainsMono Nerd Font in 4.5) by
# the time fonts.conf loads, so the first rule puts the chosen font just before
# that family, wherever it sits, and the second covers any "monospace" left.
# `prepend` never inserts at the head, so an app that names another installed
# mono font keeps it; one that names Omarchy's default gets the chosen font, as
# with Omarchy's own rule. The default is read from 50-omarchy.conf, so a later
# Omarchy that changes it is followed.
#
# $1 is the font omarchy-font-set was given. fontconfig.sh links this and runs
# it once at apply, with no argument, so it reads the current font then.
# revert.sh removes the link before it resets the font, or this would rewrite
# Omarchy's file again on the way out.
set -euo pipefail

font=${1:-$(omarchy-font-current 2>/dev/null || true)}
[[ -n $font ]] || exit 0

# The family 50-omarchy.conf's monospace match assigns.
default=$(awk '
  /<match/ { m = 0; a = 0 }
  /<string>monospace<\/string>/ { m = 1 }
  m && /<edit name="family" mode="assign"/ { a = 1 }
  a && /<string>/ && !/<string>monospace<\/string>/ {
    sub(/.*<string>/, ""); sub(/<\/string>.*/, ""); print; exit
  }' /etc/fonts/conf.d/50-omarchy.conf 2>/dev/null || true)
default=${default:-JetBrainsMono Nerd Font}

# A bare & in a ${var//...} replacement is the matched text (bash 5.2's
# patsub_replacement), hence \&.
xml() { local s=${1//&/\&amp;}; s=${s//</\&lt;}; printf '%s' "${s//>/\&gt;}"; }
f=$(xml "$font") d=$(xml "$default")

conf="$HOME/.config/fontconfig/fonts.conf"
mkdir -p "${conf%/*}"
new=$(cat <<XML
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <!-- Written by cllpse-macos's font-set hook after omarchy font set. The
       chosen family goes just before Omarchy's default monospace family rather
       than at the head of every list, so a mono font asked for by name stays
       first. Why: overrides/hooks/font-set.d/cllpse-monospace.sh -->
  <match target="pattern">
    <test name="family" qual="any">
      <string>$d</string>
    </test>
    <edit name="family" mode="prepend" binding="strong">
      <string>$f</string>
    </edit>
  </match>
  <match target="pattern">
    <test name="family" qual="any">
      <string>monospace</string>
    </test>
    <edit name="family" mode="prepend" binding="strong">
      <string>$f</string>
    </edit>
  </match>
</fontconfig>
XML
)
[[ -f $conf && $(cat "$conf") == "$new" ]] && exit 0
printf '%s\n' "$new" >"$conf"
