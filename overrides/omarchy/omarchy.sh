#!/bin/bash
# Omarchy shell.json: switcher + supermenu, bar, disabled plugins
#
# See README.md in this directory for what this does and why.
# Runnable on its own, and called by ../apply.sh. $HERE is bound to overrides/
# (not this folder), so every path below reads exactly as it did when this
# lived in apply.sh.
#
# --bar-only narrows the write to bar.layout + bar.centerAnchor and installs
# nothing. It exists for hooks/post-boot.d/cllpse-bar-layout.sh, which restores the
# declared widget order once per session; see README.md (5). A boot hook has no
# business re-asserting plugins[], bar.transparent or disabledPlugins behind the
# user's back -- those stay apply.sh's job -- and it deliberately records no
# prior state either, because establishing what revert.sh puts back is the first
# apply's job, not a hook's.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"
HERE="$OVERRIDES"

bar_only=false
[[ ${1:-} == --bar-only ]] && bar_only=true

# See README.md (1)
shell_json=~/.config/omarchy/shell.json
switcher_id=cllpse.window-switcher
supermenu_id=cllpse.supermenu
corners_id=cllpse.background-corners
# See README.md (2)
switcher_id_legacy=io.eject.window-switcher
bar_json="$HERE/omarchy/shell-bar.json"
if [[ ! -f $shell_json ]]; then
  skip "no $shell_json — skipped the plugin enables, bar transparency and layout"
elif [[ ! -f $bar_json ]]; then
  skip "no $bar_json — skipped the shell.json writes"
else
  _want=$(mktemp)
  if jq --arg id "$switcher_id" --arg old "$switcher_id_legacy" --arg menu "$supermenu_id" \
        --arg corners "$corners_id" \
        --argjson baronly "$bar_only" --slurpfile bar "$bar_json" '
        $bar[0] as $b
        # The live tray entry, wherever it currently sits, for its pinned/hidden.
        | ([ (.bar.layout // {}) | .[]? | .[]? ]
           | map(select(.id == "omarchy.tray")) | first) as $tray
        | (if $baronly then . else .plugins = ((.plugins // [])
            | map(select(.id != $old))
            | if any(.id == $id) then . else . + [{ id: $id }] end
            | if any(.id == $menu) then . else . + [{ id: $menu }] end
            | if any(.id == $corners) then . else . + [{ id: $corners }] end) end)
        | (if $baronly then . else .bar.transparent = true end)
        | .bar.centerAnchor = $b.bar.centerAnchor
        | .bar.layout = ($b.bar.layout | with_entries(.value |= map(
            if .id == "omarchy.tray" and $tray != null
            then . + ($tray | { pinned, hidden } | with_entries(select(.value != null)))
            else . end)))
        | (if $baronly then . else .disabledPlugins = $b.disabledPlugins end)
      ' "$shell_json" >"$_want" 2>/dev/null && [[ -s $_want ]]; then

# See README.md (3). Skipped under --bar-only: recording what revert.sh puts
# back is the first apply's job, and a hook that fires every session must never
# be what establishes it -- on a machine where apply.sh had not run yet, the
# boot hook would record OUR layout as the "pre-existing" one and revert would
# have nothing real to restore.
    if [[ $bar_only == false ]]; then
    _subset='{ layout: .bar.layout, centerAnchor: .bar.centerAnchor, disabled: .disabledPlugins }'
    record_prior "$STATE/previous-bar-layout" \
      "$(jq -cS "$_subset" "$shell_json" 2>/dev/null || true)" \
      "$(jq -cS "$_subset" "$_want" 2>/dev/null || true)"
# See README.md (4)
    record_prior "$STATE/previous-bar-transparent" \
      "$(jq -r '.bar.transparent | if . == null then empty else tostring end' "$shell_json" 2>/dev/null || true)" "true"
    fi

    if jq -e --slurpfile want "$_want" '. == $want[0]' "$shell_json" >/dev/null 2>&1; then
      if [[ $bar_only == true ]]; then
        skip "shell.json: bar layout already as declared"
      else
        skip "shell.json already has the switcher, supermenu, transparent bar, layout and disabled plugins"
      fi
    else
      backup "$shell_json"
      # cat, not mv: keeps shell.json's own inode and 0600 mode.
      cat "$_want" >"$shell_json"
      if [[ $bar_only == true ]]; then
        say "shell.json -> bar layout restored from shell-bar.json"
      else
        say "shell.json -> $switcher_id + $supermenu_id + $corners_id enabled, bar.transparent = true, bar layout + disabledPlugins applied"
      fi
    fi
  else
    skip "shell.json isn't parseable JSON — left untouched, enable the switcher and supermenu by hand"
  fi
  rm -f "$_want"
fi

# See README.md (7). Omarchy 4.6's dock, off. Set to auto-hide it stays mapped
# as an invisible, blurred 3840x311 strip, so every full-screen redraw (the
# switcher's) re-blurred it: 27% of frames late with the switcher open, 2%
# with the dock off (2026-12-07). Through Omarchy's own command rather than
# jq: it also brings minimized windows back and drops the dock-glassy toggle.
# Skipped under --bar-only, like every key but the layout.
if [[ $bar_only == false ]]; then
  if ! command -v omarchy-dock >/dev/null 2>&1; then
    skip "no omarchy-dock (Omarchy before 4.6) — no dock to turn off"
  else
    _dock=$(omarchy-dock visibility 2>/dev/null || true)
    record_prior "$STATE/previous-dock-visibility" "$_dock" "off"
    if [[ $_dock == off ]]; then
      skip "dock already off"
    elif omarchy-dock visibility off >/dev/null 2>&1; then
      say "dock -> off (its layer unmapped, dock-glassy dropped)"
    else
      skip "omarchy dock visibility off failed — dock left as it was"
    fi
  fi
fi

# See README.md (5). The bar's widget order is drag-reorderable with no setting
# to turn that off, so it is restored once per session instead of defended.
if [[ $bar_only == false ]]; then
  say "bar layout -> ~/.config/omarchy/hooks/post-boot.d/cllpse-bar-layout.sh"
  mkdir -p ~/.config/omarchy/hooks/post-boot.d
  link_recorded "$HERE/hooks/post-boot.d/cllpse-bar-layout.sh" \
    ~/.config/omarchy/hooks/post-boot.d/cllpse-bar-layout.sh
fi

# See README.md (6). The declared layout may name a THIRD-PARTY widget, and an
# id the shell cannot resolve is inert rather than an error -- Bar.qml's slot
# resolves an unknown id to a null component and loads nothing -- so a missing
# plugin presents as a widget that simply isn't there, with nothing on the
# machine to say why. apply.sh installs no plugin and carries no source URL for
# one, the same terms keyd gets, so this only names what is absent and points at
# the table that has the command. Mechanical rather than a list: a first-party
# id is `omarchy.`-prefixed, so anything else in the layout is third-party.
# Skipped under --bar-only -- a boot hook has no terminal to print this to.
if [[ $bar_only == false && -f $bar_json ]]; then
  while read -r id; do
    [[ -z $id || -d ~/.config/omarchy/plugins/$id ]] && continue
    skip "$id isn't installed -- its widget won't render; overrides/README.md, 'Before running apply.sh', has the command"
  done < <(jq -r '[.bar.layout[]?[]?.id] | map(select(startswith("omarchy.") | not)) | .[]' "$bar_json" 2>/dev/null || true)
fi
