#!/bin/bash
# brwsr as the desktop's browser: installed or updated from its latest GitHub
# release, made the default the way `omarchy default browser` makes the
# browsers it lists, and given the row Omarchy's menu lacks under
# Setup > Defaults > Browser.
#
# See README.md in this directory for what this does and why.
# Runnable on its own, and called by ../apply.sh as an opt-in step: it reaches
# the network and installs an application. No sudo; nothing outside $HOME.
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib.sh"
HERE="$OVERRIDES"

RELEASES=cllpse/brwsr
# Where the release's own install.sh puts it.
APP=~/.local/lib/brwsr
BIN=~/.local/bin/brwsr
ENTRY=${XDG_DATA_HOME:-$HOME/.local/share}/applications/brwsr.desktop
DESKTOP=brwsr.desktop
MENU=~/.config/omarchy/extensions/omarchy-menu.jsonc

die() { printf '\033[31m✗\033[0m %s\n' "$*" >&2; exit 1; }

for tool in curl jq tar zstd sha256sum xdg-settings omarchy-cmd-default-browser; do
  command -v "$tool" >/dev/null || die "$tool is required and not installed"
done

# ── See README.md (1): install or update ────────────────────────────────────
installed=$(cat "$APP/VERSION" 2>/dev/null || true)

# By the executable, not the command line (`pgrep -f` matches its caller).
running() {
  local p want
  want=$(readlink -m "$APP/brwsr")
  for p in /proc/[0-9]*; do
    [[ $(readlink "$p/exe" 2>/dev/null) == "$want" ]] && return 0
  done
  return 1
}

target='' asset='' url='' sum_url=''
if json=$(curl -fsSL --max-time 30 "https://api.github.com/repos/$RELEASES/releases/latest"); then
  target=$(jq -r '.tag_name // empty | ltrimstr("v")' <<<"$json")
  asset="brwsr-$target-x86_64.tar.zst"
  url=$(jq -r --arg n "$asset" '.assets[]? | select(.name == $n) | .browser_download_url' <<<"$json")
  sum_url=$(jq -r --arg n "$asset.sha256" '.assets[]? | select(.name == $n) | .browser_download_url' <<<"$json")
  [[ -n $target && -n $url && -n $sum_url ]] || target=''
fi

if [[ -z $target ]]; then
  [[ -n $installed ]] || die "could not read brwsr's latest release from github.com/$RELEASES, and it is not installed"
  skip "could not read brwsr's latest release — $installed left as it is"
elif [[ $installed == "$target" ]]; then
  skip "brwsr $installed already installed, the latest release"
elif [[ -n $installed && $(printf '%s\n' "$installed" "$target" | sort -V | tail -1) == "$installed" ]]; then
  skip "brwsr $installed is newer than the latest release ($target) — left as it is"
elif running; then
  # The release's install.sh swaps the whole directory, and a running brwsr
  # starts its page processes from that path: they would be the new version.
  skip "brwsr is running — quit it and re-run to update $installed -> $target"
else
  say "brwsr ${installed:+$installed -> }$target, from github.com/$RELEASES"
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  progress=(-sS); [[ -t 2 ]] && progress=(--progress-bar)
  curl -fL "${progress[@]}" --max-time 900 -o "$tmp/$asset" "$url"
  curl -fsSL --max-time 30 -o "$tmp/$asset.sha256" "$sum_url"
  (cd "$tmp" && sha256sum --quiet -c "$asset.sha256") || die "$asset does not match its published checksum — nothing installed"
  tar -C "$tmp" -xf "$tmp/$asset"
  dir=$tmp/${asset%.tar.zst}
  [[ -x $dir/install.sh && -x $dir/app/brwsr ]] || die "$asset does not hold install.sh and app/brwsr — nothing installed"
  "$dir/install.sh" >/dev/null
  installed=$(cat "$APP/VERSION")
  skip "installed brwsr $installed: $APP, $BIN, $ENTRY"
fi

[[ -x $BIN && -f $ENTRY ]] || die "brwsr is not installed where its release puts it ($BIN, $ENTRY)"

# ── See README.md (2): the default browser ──────────────────────────────────
current=$(omarchy-cmd-default-browser 2>/dev/null || true)
record_prior "$STATE/previous-browser" "$current" "$DESKTOP"

if [[ $current == "$DESKTOP" ]]; then
  skip "brwsr already the default browser"
else
  say "default browser -> brwsr, was ${current:-nothing}"
  # Exactly as omarchy-default-browser runs it: xdg-settings checks its write by
  # reading the handler back, and the desktop-specific list would answer
  # omarchy-browser.desktop, so it must see only mimeapps.list.
  env -u BROWSER XDG_CURRENT_DESKTOP= xdg-settings set default-web-browser "$DESKTOP"
  now=$(omarchy-cmd-default-browser 2>/dev/null || true)
  [[ $now == "$DESKTOP" ]] ||
    skip "Omarchy still reads '${now:-nothing}' as the default — check ~/.config/mimeapps.list"
fi

# The hidden browser Omarchy kept for the old default (README.md (2)). With
# brwsr the default the service starts nothing, so one still active is left
# over: restarted, it ends that browser and exits. Not under an open window.
if [[ $(omarchy-cmd-default-browser 2>/dev/null) == "$DESKTOP" ]] &&
   systemctl --user -q is-active omarchy-browser-prewarm.service 2>/dev/null; then
  if omarchy-runs-browser; then
    skip "the old default browser still runs hidden for Omarchy's prewarm; close its windows, then: omarchy-restart-browser"
  elif omarchy-restart-browser --quiet; then
    say "stopped the hidden browser Omarchy's prewarm kept for the old default"
  else
    skip "the hidden browser did not quit within 10 s — try: omarchy-restart-browser"
  fi
fi

# ── See README.md (3): the menu row ─────────────────────────────────────────
open="// >>> $MARK: brwsr >>>" close="// <<< $MARK: brwsr <<<"
mkdir -p "$(dirname "$MENU")"
[[ -s $MENU ]] || printf '{\n}\n' >"$MENU"

# sync_fenced appends a new block at the end of the file, which in JSONC is
# after the object's closing brace. So the first run puts the empty fence just
# inside the opening one, where no comma is owed to the row before it.
if ! awk -v o="$open" '$0 == o { f = 1 } END { exit !f }' "$MENU"; then
  if ! grep -qE '^[[:space:]]*\{[[:space:]]*$' "$MENU"; then
    die "$MENU has no line that is just its opening '{' — add overrides/brwsr/omarchy-menu.jsonc to it by hand"
  fi
  tmp_menu=$(mktemp)
  awk -v o="$open" -v c="$close" '
    !done && /^[[:space:]]*\{[[:space:]]*$/ { print; print o; print c; done = 1; next }
    { print }
  ' "$MENU" >"$tmp_menu"
  # Through the original file, not mv, to keep its mode and inode.
  cat "$tmp_menu" >"$MENU"
  rm -f "$tmp_menu"
fi
sync_fenced "$MENU" "$HERE/brwsr/omarchy-menu.jsonc" brwsr

# Read back the way the menu reads it (MenuModel.js stripJsonc: whole-line
# comments out, trailing commas dropped, then JSON). A file that fails that
# shows none of its rows, and the menu says nothing about it.
if ! sed -E '/^[[:space:]]*\/\//d' "$MENU" | sed -E -z 's/,([[:space:]]*[]}])/\1/g' |
     jq -e 'type == "object" and has("setup.default.browser.brwsr")' >/dev/null 2>&1; then
  skip "$MENU does not parse as Omarchy's menu reads it — none of its rows will show; check the file"
fi
