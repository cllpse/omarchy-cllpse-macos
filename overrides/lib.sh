#!/bin/bash
# Shared scaffolding for the per-override scripts in overrides/*/.
#
# Every override script sources this, so each one is runnable on its own
# (`overrides/cursor/cursor.sh`) as well as from apply.sh, which sources this
# once and then calls them in order. Sourcing twice is harmless.
#
# What a caller gets: OVERRIDES, REPO, MARK, STATE, T3CODE_APPIMAGE, and
# say/skip/backup/fenced_body/sync_fenced/record_prior/link_recorded/
# unlink_recorded/t3code_installed, plus the Btrfs pair fstab_set_btrfs_compress/
# btrfs_remount_compress. The per-folder scripts set
# HERE="$OVERRIDES" -- overrides/, not their own folder -- so their paths read
# as they did when all of this lived in apply.sh; one that needs its OWN
# directory computes it itself.

[[ -n ${_CLLPSE_LIB_LOADED:-} ]] && return 0
_CLLPSE_LIB_LOADED=1

# Never as root. Everything here is USER-level and keyed on $HOME: under sudo
# that becomes /root, so the themes, fonts, fontconfig drop-ins and state all
# land in root's home and the real desktop is left untouched. gsettings fails
# too -- root has no session bus, so dconf cannot commit and every write is a
# warning rather than an error, which makes a sudo run look like it is working.
#
# The six steps that genuinely need root call `sudo` themselves, at the point
# they need it, so the correct invocation is always the unprivileged one.
if (( EUID == 0 )); then
  cat >&2 <<'ROOT'
refusing to run as root.

  These scripts are user-level and keyed on $HOME. As root that is /root, so
  everything installs into root's home and your desktop is untouched; gsettings
  also fails silently, because root has no session bus.

  Run it as yourself:

      ./overrides/apply.sh        (or ./overrides/revert.sh)

  The six steps that need root (keyd, chromium-policy, chromium-theme, ryzen,
  dsc, btrfs) call sudo themselves and will prompt when they get there, and
  revert.sh does the same for their undo.
ROOT
  exit 1
fi

OVERRIDES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(dirname "$OVERRIDES")"
MARK='cllpse-macos overrides'

# Where revert.sh looks for what this machine had BEFORE apply.sh first ran.
# Shared, not step-0-local: the chromium, cursor and omarchy overrides each
# record their own prior value through record_prior below, and each has to be
# runnable on its own, so neither the path nor the helper can live in apply.sh.
STATE="$HOME/.local/state/cllpse-macos"
mkdir -p "$STATE"

# T3 Code is the self-updating AppImage Omarchy 4.5 installs, which is what
# Omarchy's own menu tests for, or the t3code-bin package that the AppImage
# replaced (migration 1792345511). Until 2026-11-13 the steps asked for a `t3code`
# command only, which the AppImage does not put on PATH, so they skipped.
T3CODE_APPIMAGE="$HOME/.local/share/t3code/T3-Code.AppImage"
t3code_installed() { [[ -f $T3CODE_APPIMAGE ]] || command -v t3code >/dev/null 2>&1; }

# Over ssh the session's HYPRLAND_INSTANCE_SIGNATURE is not in the environment,
# and hyprctl then finds no Hyprland: step 8c said "no running Hyprland" and
# the DSC step could not read the mode, with Hyprland up the whole time (until
# 2026-11-13). Take the running instance's, as `hyprctl --instance 0` would.
if [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] && command -v hyprctl >/dev/null 2>&1; then
  _sig=$(hyprctl instances -j 2>/dev/null | jq -r '.[0].instance // empty' 2>/dev/null || true)
  [[ -n $_sig ]] && export HYPRLAND_INSTANCE_SIGNATURE=$_sig
  unset _sig
fi

say()  { printf '\033[34m▸\033[0m %s\n' "$*"; }
skip() { printf '  \033[2m– %s\033[0m\n' "$*"; }
# Keeps $1 as it was before apply.sh first changed it, as $1.pre-cllpse, for
# revert.sh to put back. First call wins. When there is nothing to keep then
# (no file, or an empty one), a marker under $STATE/no-prior says so. Without
# it a later run took our own file for the machine's: the first run had
# nothing to back up, the second backed up what the first wrote, and revert.sh
# restored that instead of removing the file (found with TorrentTUI,
# 2026-10-16). revert.sh deletes the markers. $1 must be an absolute path.
backup() { # $1 target
  local none="$STATE/no-prior$1"
  [[ -e $1.pre-cllpse || -e $none ]] && return 0
  if [[ -s $1 ]]; then
    cp "$1" "$1.pre-cllpse"; skip "backed up $1 -> $1.pre-cllpse"
  else
    mkdir -p "${none%/*}"; : >"$none"
  fi
}

# Current contents of the fenced block in $3 — the lines between, but not
# including, the $1/$2 marker lines.
# NB: the awk variables are openm/closem, not open/close — `close` is a gawk
# builtin and `-v close=...` is a fatal error, which silently emptied the target.
fenced_body() { # $1 open-marker  $2 close-marker  $3 target
  awk -v openm="$1" -v closem="$2" '$0 == openm { f = 1; next } $0 == closem { f = 0 } f' "$3"
}

# Sync a snippet into $1 wrapped in fence markers: replace the block in place if
# it's already there, append it if it isn't. Replacing (rather than the older
# append-once) is what makes a re-run pick up edits to the snippet — otherwise an
# already-applied machine silently keeps the version it first installed.
# Comment leader matches the target: "--" for *.lua, "//" for *.jsonc, "#"
# otherwise — a "#" line is a syntax error in Lua and in JSONC. An appended
# block lands after a JSONC file's closing brace, so a caller fencing one puts
# the empty fence inside the object first (brwsr/brwsr.sh).
# $3 (optional) distinguishes a second fenced block in a file that already
# carries one under the plain $MARK — e.g. bindings.lua fences in both
# window-switcher-bindings.lua (no $3) and keybind-unbinds.lua ($3=keybinds).
sync_fenced() { # $1 target  $2 snippet-file  $3 marker-suffix
  local mark="$MARK"; [[ -n ${3:-} ]] && mark="$MARK: $3"
  local c='#'
  case $1 in *.lua) c='--' ;; *.jsonc) c='//' ;; esac
  local open="$c >>> $mark >>>" close="$c <<< $mark <<<"
  # A new file needs its directory: ghostty.sh, for one, syncs into
  # ~/.config/ghostty/config before its own mkdir, which failed on a fresh
  # machine until 2026-11-13.
  [[ -e $1 ]] || { mkdir -p "$(dirname "$1")"; : >"$1"; }

  # Where the markers are, matched as WHOLE LINES, not $mark as a substring.
  # $mark for a plain block ("cllpse-macos overrides") is a prefix of every
  # suffixed one ("cllpse-macos overrides: keybinds"), so a substring test says
  # "the block is already here" when only a SUFFIXED block is, and the block is
  # silently never installed. bindings.lua carries six blocks, so it is the file
  # this reaches. awk compares strings; this used to be `grep -qxF -e`, where
  # the -e was required because a .lua marker starts with "--", which grep reads
  # as an option -- the test then never matched and a duplicate block was
  # appended on every run, to exactly the .lua files.
  local n_open n_close at_open at_close
  read -r n_open n_close at_open at_close < <(awk -v openm="$open" -v closem="$close" '
    $0 == openm  { o++; if (!fo) fo = NR }
    $0 == closem { c++; if (!fc) fc = NR }
    END { print o + 0, c + 0, fo + 0, fc + 0 }' "$1")

  if (( n_open == 0 && n_close == 0 )); then
    { printf '\n%s\n' "$open"; cat "$2"; printf '%s\n' "$close"; } >>"$1"
    say "appended overrides block to $1"
    return
  fi

  # Anything but one open line followed by one close line is a fence edited by
  # hand, and the rewrite below cannot be trusted with it. With the close line
  # gone (or above the open one) it prints nothing after the open line, so every
  # line below -- in bindings.lua, every later block and bind -- is dropped, and
  # the result, being non-empty, passes the empty-file guard. Two copies of a
  # block are both rewritten on every run and never collapse. Found in review
  # 2026-11-12, not on a machine. Refuse and say where; the caller stops.
  if (( n_open != 1 || n_close != 1 || at_close < at_open )); then
    printf 'error: %s has %d "%s" and %d "%s" lines (first at %d and %d); a block is one of each, open first — fix it by hand. Left untouched.\n' \
      "$1" "$n_open" "$open" "$n_close" "$close" "$at_open" "$at_close" >&2
    return 1
  fi

  if diff -q <(fenced_body "$open" "$close" "$1") "$2" >/dev/null 2>&1; then
    skip "$1 overrides block already up to date"
    return
  fi

  local tmp; tmp=$(mktemp)
  if ! awk -v openm="$open" -v closem="$close" -v snip="$2" '
    $0 == openm  { print; while ((getline line < snip) > 0) print line; close(snip); f = 1; next }
    $0 == closem { f = 0; print; next }
    !f           { print }
  ' "$1" >"$tmp"; then
    rm -f "$tmp"; printf 'error: could not rewrite %s — left untouched\n' "$1" >&2; return 1
  fi
  # Never let a failed/empty rewrite clobber a real config file.
  if [[ ! -s $tmp ]]; then
    rm -f "$tmp"; printf 'error: refusing to write empty %s — left untouched\n' "$1" >&2; return 1
  fi
  # Write through the original file rather than mv, to keep its mode and inode.
  cat "$tmp" >"$1"
  rm -f "$tmp"
  say "updated overrides block in $1"
}

# Record a pre-existing value for revert.sh, once.
#   $1 state-file  $2 value  $3 value-to-refuse
# Written once and never overwritten, so re-running cannot clobber the original
# with our own values; and a value that is already ours is refused outright,
# since recording it would quietly turn revert into a no-op.
record_prior() {
  [[ -e $1 ]] && return 0                      # first apply wins, never overwrite
  [[ -z $2 || $2 == "$3" ]] && return 0         # nothing to record, or it's ours
  printf '%s\n' "$2" >"$1"
  skip "recorded pre-existing $(basename "$1"): $2"
}

# Symlink $2 -> $1 inside one of Omarchy's own directories (~/.config/omarchy/
# hooks, themed, themes, plugins) and record the pair in $STATE/links, one
# "link<TAB>target" line each. The post-update repair hook puts back exactly
# what is recorded, so an update that repopulates one of those directories
# cannot take a link away, and a step that never ran on this machine never
# gets one. Until 2026-11-12 the repair hook relinked every hook it knew of
# whether or not its step had run, so an update could switch on a hook
# (starship's, Cursor's) that then rewrote a config no backup had been taken
# of. A real directory at $2 is refused rather than linked into: `ln -sfn`
# onto one creates the link INSIDE it and reports success -- what a plugin
# installed from the marketplace under the same id would get.
link_recorded() { # $1 target  $2 link-path
  if [[ -d $2 && ! -L $2 ]]; then
    printf 'error: %s is a real directory — not linking %s into it; move it aside and re-run\n' "$2" "$1" >&2
    return 1
  fi
  mkdir -p "$(dirname "$2")"
  ln -sfn "$1" "$2"
  local rec="$STATE/links" tmp
  tmp=$(mktemp "$rec.XXXXXX")
  { if [[ -f $rec ]]; then awk -F'\t' -v l="$2" '$1 != l' "$rec"; fi
    printf '%s\t%s\n' "$2" "$1"; } | sort >"$tmp"
  mv -f "$tmp" "$rec"
}

# The undo, for a link a step no longer makes: removes it while it still points
# at $1 (a link the user re-pointed, or a real file there, is left alone) and
# drops it from the record, so the repair hook stops putting it back.
unlink_recorded() { # $1 target  $2 link-path
  if [[ -L $2 && $(readlink "$2") == "$1" ]]; then
    rm -f "$2"
    skip "removed $2, which this step no longer installs"
  fi
  local rec="$STATE/links" tmp
  [[ -f $rec ]] || return 0
  tmp=$(mktemp "$rec.XXXXXX")
  awk -F'\t' -v l="$2" '$1 != l' "$rec" >"$tmp"
  mv -f "$tmp" "$rec"
}

# Set every btrfs line's compress=zstd token in /etc/fstab to $1 (sudo), for
# apply.sh's step 11 and its undo in revert.sh. fstab is the one file here whose
# corruption stops the machine booting, so the rewrite goes to a temp file, is
# verified THERE with `findmnt --verify --tab-file`, and is installed only when
# it has no more errors than the live file: an error the file already had (a
# disk that is unplugged right now, say) is not this edit's to refuse over. The
# install is a rename within /etc, so a crash leaves the old file or the new
# one. Until 2026-11-12 the edit was made in place and, on a failed verify,
# rolled back to /etc/fstab.pre-cllpse -- the copy from the FIRST apply, so
# every fstab change made since was silently undone, by a verify that could
# fail over an error the edit had not made. Returns 1, changing nothing, when
# the rewrite verifies worse.
fstab_set_btrfs_compress() { # $1 token: compress=zstd or compress=zstd:N
  local new rc
  new=$(mktemp)
  sed -E "/^[^#]*[[:space:]]btrfs[[:space:]]/ s/compress=zstd(:[0-9]+)?/$1/g" /etc/fstab >"$new"
  if (( $(_fstab_errors "$new") > $(_fstab_errors /etc/fstab) )); then
    LC_ALL=C findmnt --verify --tab-file "$new" 2>&1 | sed 's/^/    /' >&2
    rm -f "$new"
    return 1
  fi
  sudo install -m 644 -o root -g root "$new" /etc/fstab.cllpse-new &&
    sudo mv -f /etc/fstab.cllpse-new /etc/fstab
  rc=$?
  rm -f "$new"
  return "$rc"
}

# Parse errors plus errors, from the summary line `findmnt --verify` ends with
# ("0 parse errors, 0 errors, 2 warnings"). No summary line counts as 999.
_fstab_errors() { # $1 fstab-format file
  LC_ALL=C findmnt --verify --tab-file "$1" 2>&1 |
    awk '/parse errors?, .* errors?, / { n = $1 + $4; found = 1 } END { print found ? n : 999 }'
}

# Remount each btrfs filesystem /etc/fstab gives a compress= option, once, with
# $1. Compression belongs to the filesystem, not to the subvolume mount: btrfs(5)
# takes most options from the first mount of a filesystem and applies them to
# all of it, so /, /home and /var/log on one disk are one remount, not three --
# which is what this did until 2026-11-12, and from `findmnt -no TARGET`, whose
# tree drawing ("├─/home") made every remount but /'s fail.
btrfs_remount_compress() { # $1 token
  local mp type rest uuid
  local -A done_uuid=()
  while read -r _ mp type rest; do
    [[ $type == btrfs && $rest == *compress=* ]] || continue
    uuid=$(findmnt -lno UUID --mountpoint "$mp" 2>/dev/null) || continue
    [[ -n $uuid && -z ${done_uuid[$uuid]:-} ]] || continue
    done_uuid[$uuid]=1
    if sudo mount -o "remount,$1" "$mp" 2>/dev/null; then
      skip "remounted $mp at ${1#compress=}, for its whole filesystem"
    else
      skip "$mp needs a reboot to pick up ${1#compress=}"
    fi
  done < <(grep -E '^[^#]*[[:space:]]btrfs[[:space:]]' /etc/fstab)
}
