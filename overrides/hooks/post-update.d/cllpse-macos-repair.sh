#!/bin/bash
# Re-establish the links this repo puts inside Omarchy-owned directories, after
# an `omarchy update`.
#
# omarchy-update runs `omarchy-hook post-update` (omarchy-update:121), so this
# fires once per update with no scheduling of our own.
#
# What it is defending against: everything apply.sh installs lives in one of two
# places. Files under ~/.icons/, ~/.local/ and ~/.config/hypr/ are ours alone and
# no Omarchy command touches them. But the *symlinks* live in directories Omarchy
# ships and manages -- ~/.config/omarchy/{hooks,themed,themes,plugins}/ -- and
# Omarchy ships its own content into those (config/omarchy/hooks/theme-set.d/
# carries .sample files, for instance). A refresh, a migration, or a future
# install step that repopulates one of those directories would take our symlink
# with it, and nothing would report the loss: the icons would just quietly
# revert to vendor logos on the next theme change.
#
# What it puts back is what the steps RECORDED, not a list kept here: every
# link into those directories goes through lib.sh's link_recorded, which notes
# it in ~/.local/state/cllpse-macos/links. Until 2026-11-12 this hook linked a
# fixed list of fifteen unconditionally, which was wrong both ways. It switched
# on hooks whose step had never run here -- starship's or Cursor's, which then
# rewrote a config no backup had been taken of, and a Cursor link revert.sh
# took as proof the step ran -- and it missed two links the steps had added
# since (VS Code's chrome hook, T3 Code's template).
#
# Deliberately NOT rewritten here: ~/.config/omarchy/shell.json (the plugins[]
# entry, bar.transparent, disabledPlugins). That file is machine-level, and
# rewriting it from a hook that fires during an UPDATE is a worse failure mode
# than the one it prevents. Re-run apply.sh if the switcher or the supermenu
# stops loading.
#
# Bar widget order used to be on that list and no longer is, which is a
# decision reversed on purpose rather than an oversight. The bar is
# drag-reorderable with no setting to disable it (the gate is a capability
# test, not a config key -- see hooks/post-boot.d/cllpse-bar-layout.sh), so an
# accidental drag was permanent. It is now declared in omarchy/shell-bar.json
# and restored at SESSION START by that hook, which is a different moment and a
# narrower write: bar.layout and bar.centerAnchor only, tray pinned/hidden
# carried over. This hook still only re-LINKS it, and rewrites nothing itself.
set -euo pipefail

HERE="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"   # overrides/hooks/post-update.d
OVERRIDES="$(cd "$HERE/../.." && pwd)"                                   # overrides/
REPO="$(cd "$OVERRIDES/.." && pwd)"
STATE="$HOME/.local/state/cllpse-macos"
REC="$STATE/links"

# A machine applied before the record existed has its links and no record, so
# every symlink in Omarchy's directories that points into this repo is added
# first: nothing but a step links into the repo, so what is there now is what
# the steps installed. Merged by link path, the live target winning.
mkdir -p "$STATE"
tmp=$(mktemp "$REC.XXXXXX")
{
  if [[ -f $REC ]]; then cat "$REC"; fi
  for dir in hooks/theme-set.d hooks/post-boot.d hooks/post-update.d themed themes plugins; do
    for l in "$HOME/.config/omarchy/$dir"/*; do
      if [[ -L $l && $(readlink "$l") == "$REPO"/* ]]; then
        printf '%s\t%s\n' "$l" "$(readlink "$l")"
      fi
    done
  done
} | awk -F'\t' 'NF == 2 { target[$1] = $2 } END { for (l in target) print l "\t" target[l] }' | sort >"$tmp"
mv -f "$tmp" "$REC"

# Put back what is missing, and only that. A link that is there, pointing
# anywhere, is left alone: one re-pointed by hand is a decision, and a real file
# or directory in its place is not ours to replace. A target the repo no longer
# has is skipped.
#
# No icon re-sync after this any more: app-icons.sh reads only the repo's marks
# and the theme's palette, neither of which an update changes, and the shell
# restart it ends with would land in the middle of the update.
while IFS=$'\t' read -r link target; do
  [[ -e $target ]] || continue
  [[ -e $link || -L $link ]] && continue
  mkdir -p "$(dirname "$link")"
  ln -s "$target" "$link"
  echo "cllpse-macos: relinked $link"
done <"$REC"
