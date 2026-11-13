#!/bin/bash
# hunk: its terminal theme, and the view settings
#
# See README.md in this directory for what this does and why.
# Runnable on its own, and called by ../apply.sh. $HERE is bound to overrides/
# (not this folder), so every path below reads exactly as it did when this
# lived in apply.sh.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"
HERE="$OVERRIDES"

# See README.md
if command -v hunk >/dev/null 2>&1; then
  # The theme-set hook that baked colors.toml into this config until
  # 2026-11-13. Its file left the repo with it; the link and its record go too.
  unlink_recorded "$HERE/hooks/theme-set.d/hunk-colors.sh" ~/.config/omarchy/hooks/theme-set.d/hunk-colors.sh
  mkdir -p ~/.config/hunk
  if [[ -f ~/.config/hunk/config.toml ]] && cmp -s "$HERE/hunk/config.toml" ~/.config/hunk/config.toml; then
    skip "~/.config/hunk/config.toml already current"
  else
    say "hunk -> ~/.config/hunk/config.toml (its terminal theme, the view settings)"
    backup ~/.config/hunk/config.toml
    cat "$HERE/hunk/config.toml" >~/.config/hunk/config.toml
  fi
else
  skip "hunk not installed — skipped its config (mise use -g hunk)"
fi
