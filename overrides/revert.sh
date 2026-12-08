#!/bin/bash
# Undo everything overrides/apply.sh did. Idempotent.
# Sudo is needed by six steps near the end: removing the keyd config apply.sh
# installed, dropping the CPU power limits back to the firmware's own and
# removing their unit, handing the TV's DSC bit rate back to amdgpu and
# removing its unit, putting /etc/fstab's Btrfs compression level back,
# removing the Chromium managed-policy file, and removing the Chromium theme
# extension's policy, files and sudoers rule. Everything else is user-level.
# Neither keyd nor ryzenadj is ever uninstalled -- this script did not install
# them. Nor are Figma Desktop and brwsr, which two opt-in steps did install;
# brwsr/README.md (4) says how to remove brwsr.
# Only ever restores what this machine had before apply.sh first ran; it never
# picks a font, theme, text size or scale of its own.

set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# lib.sh for say/skip, STATE and the fstab helpers it shares with apply.sh's
# step 11 -- and for its refusal to run as root, which this script lacked until
# 2026-11-12: `sudo ./revert.sh` ran the user half against /root, removed the
# system half for real, and said "Done.".
# shellcheck source=overrides/lib.sh
source "$HERE/lib.sh"

# Delete every fenced overrides block from a file, if present. Matches all three
# comment leaders ("#" for shell, "--" for Lua, "//" for JSONC) and an optional ": <suffix>"
# marker (apply.sh's sync_fenced $3) -- bindings.lua carries six separate
# blocks (the plain one plus ": keybinds" / ": macos-shortcuts" /
# ": window-management-mod" / ": supermenu" / ": flea"), and one pass removes
# all of them, not just the first.
#
# Only a well-formed file is touched: each open line closed by the close line
# of the same name before the next block opens. This was a sed range, which
# deletes from an open line to the END OF THE FILE when its close line is
# missing -- one hand-deleted close in bindings.lua would take every bind below
# it. A file that does not parse is left alone and named, for fixing by hand.
strip_fenced() { # $1 target
  [[ -f $1 ]] || return 0
  grep -q 'cllpse-macos overrides' "$1" || return 0
  local tmp; tmp=$(mktemp)
  if ! awk '
    function name(line) { sub(/^(#|--|\/\/) (>>>|<<<) /, "", line); sub(/ (>>>|<<<)$/, "", line); return line }
    /^(#|--|\/\/) >>> cllpse-macos overrides.* >>>$/ {
      if (open != "") { bad = "line " NR " opens a block inside the one opened at line " at; exit }
      open = name($0); at = NR; next
    }
    /^(#|--|\/\/) <<< cllpse-macos overrides.* <<<$/ {
      if (open == "") { bad = "line " NR " closes a block that never opened"; exit }
      if (name($0) != open) { bad = "line " NR " closes \"" name($0) "\", but line " at " opened \"" open "\""; exit }
      open = ""; next
    }
    open == "" { print }
    END {
      if (bad == "" && open != "") bad = "line " at " opens a block that never closes"
      if (bad != "") { print bad > "/dev/stderr"; exit 1 }
    }
  ' "$1" >"$tmp"; then
    rm -f "$tmp"
    printf 'error: %s: its overrides fence is malformed (above) — left untouched; remove the block by hand\n' "$1" >&2
    return 1
  fi
  # Write through the original file rather than mv, to keep its mode and inode.
  cat "$tmp" >"$1"
  rm -f "$tmp"
  # drop a trailing blank line left behind
  sed -i -e :a -e '/^\n*$/{$d;N;ba}' "$1" 2>/dev/null || true
  say "cleaned overrides block from $1"
}

# Put back what lib.sh's backup() kept: the .pre-cllpse backup if there is one,
# else remove the file if backup() left a no-prior marker for it (nothing was
# there, so the file is apply.sh's own). With neither, apply.sh never wrote it
# -- the step skipped it because the tool was not installed yet, and the tool
# or the user wrote it later -- so it is left alone. This removed every file
# without a backup until 2026-11-12 (found in review): lazydocker installed
# after an apply that skipped it would have lost its own config here.
restore() { # $1 target
  if [[ -e $1.pre-cllpse ]]; then mv -f "$1.pre-cllpse" "$1"; say "restored $1"
  elif [[ -e $STATE/no-prior$1 ]]; then
    if [[ -e $1 ]]; then rm -f "$1"; say "removed $1"; fi
  elif [[ -e $1 ]]; then say "left $1 alone — apply.sh has no record of writing it"; fi
}

say "Removing theme symlinks"
rm -f ~/.config/omarchy/themes/omarchy-cllpse-theme-dark ~/.config/omarchy/themes/omarchy-cllpse-theme-light

say "Removing window-switcher plugin symlink"
# Both names: io.eject.window-switcher is what apply.sh linked before the
# manifest id changed, and a machine applied at that time still has it.
[[ -L ~/.config/omarchy/plugins/cllpse.window-switcher ]] && rm -f ~/.config/omarchy/plugins/cllpse.window-switcher
[[ -L ~/.config/omarchy/plugins/io.eject.window-switcher ]] && rm -f ~/.config/omarchy/plugins/io.eject.window-switcher

say "Removing supermenu plugin symlink"
# Not its usage history, ~/.local/state/omarchy/cllpse.supermenu.json: the
# plugin writes that, not apply.sh, and it is what you taught the menu -- not
# ours to delete, by the same rule as the switcher's icon folder below.
[[ -L ~/.config/omarchy/plugins/cllpse.supermenu ]] && rm -f ~/.config/omarchy/plugins/cllpse.supermenu

say "Removing xkb us-danish-letters symbols file"
rm -f ~/.config/xkb/symbols/us-danish-letters

say "Removing SF + Comic Code fonts + fontconfig drop-ins"
rm -rf ~/.local/share/fonts/SF
rm -rf ~/.local/share/fonts/ComicCode
rm -f ~/.config/fontconfig/conf.d/99-cllpse-macos-ui-font.conf ~/.config/fontconfig/conf.d/99-sf-pro.conf
rm -f ~/.config/fontconfig/conf.d/99-cllpse-macos-autohint.conf
rm -f ~/.config/fontconfig/conf.d/11-cllpse-macos-hinting.conf ~/.config/fontconfig/conf.d/11-hinting-none.conf
# Plain fc-cache: removing the font directories moves their parent's mtime,
# which is all it needs to rescan; `-f` would rebuild every cache.
fc-cache >/dev/null 2>&1

# The monospace hook goes first: `omarchy font set` below runs the font-set
# hooks, and ours would rewrite the fonts.conf it writes (fontconfig/README.md).
[[ -L ~/.config/omarchy/hooks/font-set.d/cllpse-monospace.sh ]] && rm -f ~/.config/omarchy/hooks/font-set.d/cllpse-monospace.sh

# Undo the font, don't pick one. Omarchy has no `font reset`, so there are only
# two honest options: put back the font this machine had before apply.sh ran
# (recorded then, in $STATE/previous-font), or — with nothing recorded — delete
# the fonts.conf that omarchy-font-set generates and let fontconfig fall back to
# the packaged default on its own. ($STATE is lib.sh's.)
if [[ -s $STATE/previous-font ]]; then
  prev_font="$(<"$STATE/previous-font")"
  say "restoring pre-existing font: $prev_font"
  omarchy font set "$prev_font" >/dev/null 2>&1 || true
  rm -f "$STATE/previous-font"
else
  # No record: never invent a font name. Removing the generated fonts.conf
  # un-does the fontconfig half; the terminal configs omarchy-font-set edited
  # in place still name SF Mono, and only the user knows what belongs there.
  if [[ -e $HOME/.config/fontconfig/fonts.conf ]]; then
    rm -f "$HOME/.config/fontconfig/fonts.conf"
    say "removed generated ~/.config/fontconfig/fonts.conf (monospace falls back to the packaged default)"
  fi
  say "no pre-existing font recorded — terminal configs may still name SF Mono;"
  say "  set one yourself with:  omarchy font set \"<font>\"   (omarchy font list)"
fi

say "gsettings: reset GTK/GNOME fonts + hinting + window buttons"
for k in font-name document-font-name monospace-font-name font-hinting cursor-theme cursor-size; do
  gsettings reset org.gnome.desktop.interface "$k" 2>/dev/null || true
done
gsettings reset org.gnome.desktop.wm.preferences button-layout 2>/dev/null || true

# Remove only the drop-ins this repo ships, by name — never the whole directory.
if [[ -d $HERE/environment.d ]]; then
  for f in "$HERE"/environment.d/*.conf; do
    [[ -e $f ]] || continue
    t=~/.config/environment.d/"$(basename "$f")"
    [[ -e $t ]] && { rm -f "$t"; say "removed $(basename "$f")"; }
  done
fi
# Drop-ins this repo shipped once and no longer does. The loop above walks the
# REPO directory, so a file deleted from the repo is invisible to it and the
# installed copy would survive a revert. Keep this list in step with the
# matching one in environment.d/environment.d.sh (apply.sh step 7c).
for f in 10-cllpse-macos-font-rendering.conf; do
  t=~/.config/environment.d/$f
  [[ -e $t ]] && { rm -f "$t"; say "removed retired drop-in $f"; }
done

# Figma Desktop's launcher entry (apply.sh step 7e). Note what is deliberately
# NOT undone: step 7e also removes a wrapper around ~/Applications/figma-desktop/
# AppRun if it finds one, and that is not restored here. The wrapper was never
# this repo's to begin with, and putting one back would re-break the path the
# app derives its own desktop entry from. Nor are figma/figma.sh's two
# launcher-common.sh patches (the argv cap and the UI scale): they live inside
# the app directory, and reinstalling Figma without figma.sh is their undo, since
# an extraction replaces the whole tree. restore() puts back a .pre-cllpse
# backup if one exists, and otherwise removes the file apply.sh wrote (its
# no-prior marker) — which is the honest undo here: the AppImage re-creates it
# on its next launch, with upstream's Name=Figma and StartupWMClass=Figma.
# Removing it means Figma has no launcher entry until then, which is the same
# state a machine that never ran apply.sh and never launched Figma is in.
restore ~/.local/share/applications/figma-desktop-appimage.desktop
# T3 Code's corrected entry (applications/README.md (3)). With the t3code-bin
# package it is ours whole, derived from the package's, so removing it hands
# the package's back. With Omarchy 4.5's AppImage it is Omarchy's own, edited in
# place, and its backup puts Omarchy's back. A package-era no-prior marker
# under Omarchy's entry, with no backup beside it, is stale -- the step has not
# run since the upgrade -- and must not get Omarchy's entry deleted.
_t3_entry=~/.local/share/applications/t3code.desktop
if [[ ! -e $_t3_entry.pre-cllpse ]] && grep -q '^TryExec=.*/T3-Code\.AppImage$' "$_t3_entry" 2>/dev/null; then
  rm -f "$STATE/no-prior$_t3_entry"
fi
restore "$_t3_entry"
update-desktop-database ~/.local/share/applications 2>/dev/null || true

strip_fenced ~/.config/ghostty/config
rm -f ~/.config/ghostty/shaders/cllpse-unfocused-cursor.glsl
rmdir ~/.config/ghostty/shaders 2>/dev/null || true
strip_fenced ~/.config/hypr/hyprland.lua
strip_fenced ~/.config/hypr/looknfeel.lua
strip_fenced ~/.config/hypr/bindings.lua
strip_fenced ~/.config/hypr/input.lua
strip_fenced ~/.bashrc
strip_fenced ~/.config/git/config
# Chromium's flags block (apply.sh step 7d). Omitting this once left the old
# --force-device-scale-factor=1 in place after a full revert, with nothing in
# the repo still pointing at the cause.
strip_fenced ~/.config/chromium-flags.conf
# font-flags/: the same fenced block in each Chrome / Electron app's flags file.
# A file that held nothing else (most did not exist before) goes with it.
for f in chrome code claude-desktop t3code electron; do
  strip_fenced ~/.config/$f-flags.conf
  if [[ -f ~/.config/$f-flags.conf ]] && ! grep -q '[^[:space:]]' ~/.config/$f-flags.conf; then
    rm -f ~/.config/$f-flags.conf
  fi
done

# The other half of that pair: page zoom. Same rule as the font — put back what
# was recorded at first apply, and with nothing recorded clear the key rather
# than inventing a zoom, which hands the setting back to Chromium's own default.
# Skipped entirely if Chromium is running; the script says so, changes
# nothing, since Chromium rewrites Preferences from memory when it exits, and
# exits 75 -- so the record stays for the re-run it asks for. Until 2026-11-12
# it exited 0 and the record was deleted anyway, so the re-run reset the zoom
# to Chromium's default instead of putting the machine's own back.
if [[ -x $HERE/chromium/default-zoom.py ]]; then
  if [[ -s $STATE/previous-chromium-zoom ]]; then
    prev_zoom="$(<"$STATE/previous-chromium-zoom")"
    say "restoring Chromium default page zoom: ${prev_zoom}%"
    "$HERE/chromium/default-zoom.py" "$prev_zoom" && rm -f "$STATE/previous-chromium-zoom"
  else
    say "clearing Chromium default page zoom (its own default applies)"
    # apply.sh leaves it empty to mark its first apply as done.
    "$HERE/chromium/default-zoom.py" --reset && rm -f "$STATE/previous-chromium-zoom"
  fi
fi

# And the third: the two theme keys apply.sh sets so Chromium's UI is neutral
# rather than cyan. Same rule again -- restore what was recorded at first apply
# (`--print`'s own format, which this script hands straight back), and with
# nothing recorded delete both keys so Chromium's own theme applies rather than
# this script asserting one. Also skipped while Chromium is running, for the
# same Preferences-from-memory reason, keeping the record the same way.
if [[ -x $HERE/chromium/neutral-theme.py ]]; then
  if [[ -s $STATE/previous-chromium-theme ]]; then
    prev_browser_theme="$(<"$STATE/previous-chromium-theme")"
    say "restoring Chromium theme keys: $prev_browser_theme"
    "$HERE/chromium/neutral-theme.py" "$prev_browser_theme" && rm -f "$STATE/previous-chromium-theme"
  else
    say "clearing Chromium's theme keys (its own theme applies)"
    "$HERE/chromium/neutral-theme.py" --reset || true
  fi
fi

# The profile avatar (chromium/README.md (8)). Deleted rather than restored:
# Chromium downloads a profile's missing avatar picture at every launch, so its
# own comes back on the next one. Only while the file is still ours.
_avatar=~/.config/chromium/Avatars/avatar_abstract_sandwich.png
if [[ -f $_avatar ]] && cmp -s "$HERE/chromium/avatar.png" "$_avatar"; then
  say "removing the Chromium profile avatar (Chromium downloads its own at next launch)"
  rm -f "$_avatar"
fi

restore ~/.config/bat/config
restore ~/.config/lazygit/config.yml
restore ~/.config/lsd/config.yaml
restore ~/.config/lsd/colors.yaml
restore ~/.config/yazi/theme.toml
restore ~/.config/lazydocker/config.yml
restore ~/.config/gh-dash/config.yml
restore ~/.config/torrenttui/config.toml

say "Removing gh-dash theme-set hook"
[[ -L ~/.config/omarchy/hooks/theme-set.d/gh-dash-colors.sh ]] && rm -f ~/.config/omarchy/hooks/theme-set.d/gh-dash-colors.sh
# config.yml is restored in the block above, but the symlink points into this
# repo -- which revert.sh does not delete -- so leaving it behind means the
# next `omarchy theme set` rewrites theme.colors and silently undoes that.

say "Removing starship theme-set hook"
[[ -L ~/.config/omarchy/hooks/theme-set.d/starship-colors.sh ]] && rm -f ~/.config/omarchy/hooks/theme-set.d/starship-colors.sh
restore ~/.config/starship.toml

# Cursor and VS Code, from the one table cursor.sh and the hook read too. The
# chrome lives in settings.json, which `restore` puts back wholesale.
#
# Only for an editor apply.sh reached, meaning a backup or a no-prior marker:
# an editor whose step never ran -- VS Code on a machine that only ever ran
# `cursor` -- has a settings.json of its own. restore() would leave that file
# alone anyway; the gate only keeps it from saying so for an editor never
# touched. The hook link does not count as reached: the post-update repair
# hook relinked every hook whether or not its step had run, so a link was never
# proof of one.
# shellcheck source=overrides/cursor/editors.sh
source "$HERE/cursor/editors.sh"
for _ed in "${EDITORS[@]}"; do
  editor_spec "$_ed"
  _settings="$EDITOR_USER/settings.json"
  _link=~/.config/omarchy/hooks/theme-set.d/$EDITOR_HOOK
  if [[ -e $_settings.pre-cllpse || -e $STATE/no-prior$_settings ]]; then
    restore "$_settings"
  fi
  if [[ -L $_link ]]; then
    say "Removing $EDITOR_NAME chrome theme-set hook"
    rm -f "$_link"
  fi
done

# Cursor's two layout keys are in state.vscdb, not settings.json, so `restore`
# above does not reach them. Put back only what apply recorded — a recording
# exists only if apply actually found the wrong value and changed it. Nothing
# recorded means the machine was already correct and there is nothing to undo.
# Skipped while Cursor is running, since it rewrites that DB from memory. The
# binary is `electron`, and neither pgrep form is relied on -- `pgrep -x cursor`
# found nothing when this was written (on 3.22.7 the main process's name reads
# `cursor`, every helper's `electron`) and `pgrep -f` matches its own caller --
# so /proc/<pid>/exe and the command line are read instead.
cursor_running() {
  local p exe
  for p in /proc/[0-9]*; do
    exe=$(readlink "$p/exe" 2>/dev/null) || continue
    case "$exe" in */electron*|*/cursor|*/Cursor) ;; *) continue ;; esac
    grep -qa '/share/cursor/' "$p/cmdline" 2>/dev/null && return 0
  done
  return 1
}

# state file | key | the two values this key is allowed to hold
cursor_layout_keys=(
  "previous-cursor-layout|cursor/unifiedAppLayout|agent editor"
  "previous-cursor-titlebar|cursor/noTitlebarLayout.visibility|hide show"
)

cursor_state=~/.config/Cursor/User/globalStorage/state.vscdb
if [[ -s $cursor_state ]]; then
  for _spec in "${cursor_layout_keys[@]}"; do
    IFS='|' read -r _file _key _valid <<<"$_spec"
    [[ -s $STATE/$_file ]] || continue
    _mode="$(cat "$STATE/$_file")"
    if [[ " $_valid " != *" $_mode "* ]]; then
      say "$_file holds an unknown value ($_mode) — left state.vscdb alone"
    elif ! command -v sqlite3 >/dev/null 2>&1; then
      say "sqlite3 missing — $_key left as-is (recorded: $_mode)"
    elif cursor_running; then
      say "Cursor is running — $_key left as-is; close it and re-run to restore $_mode"
    elif sqlite3 "$cursor_state" \
           "update ItemTable set value='$_mode' where key='$_key';" 2>/dev/null; then
      say "Cursor $_key -> $_mode (restored)"
      rm -f "$STATE/$_file"
    else
      say "could not write $_key — left state.vscdb alone"
    fi
  done
fi

say "Removing yazi previewer theme-set hook"
[[ -L ~/.config/omarchy/hooks/theme-set.d/yazi-syntax.sh ]] && rm -f ~/.config/omarchy/hooks/theme-set.d/yazi-syntax.sh
rm -f ~/.config/yazi/cllpse-macos.tmTheme

say "Removing hunk's config (and the theme-set hook it had until 2026-11-13)"
[[ -L ~/.config/omarchy/hooks/theme-set.d/hunk-colors.sh ]] && rm -f ~/.config/omarchy/hooks/theme-set.d/hunk-colors.sh
restore ~/.config/hunk/config.toml

say "Removing ytm-player theme template + hook"
[[ -L ~/.config/omarchy/hooks/theme-set.d/ytm-player.sh ]] && rm -f ~/.config/omarchy/hooks/theme-set.d/ytm-player.sh
[[ -L ~/.config/omarchy/themed/ytm-player.toml.tpl ]] && rm -f ~/.config/omarchy/themed/ytm-player.toml.tpl

# T3 Code's template (t3code/README.md). Only the link: the next theme set
# renders Omarchy's own again, and T3 Code follows it live.
say "Removing T3 Code theme template"
[[ -L ~/.config/omarchy/themed/t3code.json.tpl ]] && rm -f ~/.config/omarchy/themed/t3code.json.tpl
# theme.toml is ours whole, so it goes. config.toml is the USER's file -- the
# hook rewrites its [ui] theme line and config-prefs.py sets nine preference
# keys in it -- so restore a backup if apply.sh made one, but never delete it,
# as restore() would on a no-prior marker.
rm -f ~/.config/ytm-player/theme.toml
rm -f ~/.local/bin/cllpse-ytm-signin
if [[ -e ~/.config/ytm-player/config.toml.pre-cllpse ]]; then
  restore ~/.config/ytm-player/config.toml
elif [[ -e ~/.config/ytm-player/config.toml ]]; then
  say "left ~/.config/ytm-player/config.toml alone — its [ui] theme may still name textual-light/dark"
fi

# Orca's Warp themes (orca/README.md). Only the files: what Orca imported is a
# copy in its own settings, and goes from Orca's theme list, not from here. The
# folders go only if they held nothing else, since a real Warp keeps its own there.
say "Removing Orca's Warp themes"
_warp_themes="${XDG_DATA_HOME:-$HOME/.local/share}/warp-terminal/themes"
rm -f "$_warp_themes"/cllpse-macos-{light,dark}.yaml
rmdir "$_warp_themes" "$(dirname "$_warp_themes")" 2>/dev/null || true

# Superset's icon fix (superset/README.md): the one edit to an app's own files,
# so it is put back byte for byte rather than left. A no-op once Superset is
# gone or was never patched.
say "Undoing the Superset icon fix"
"$HERE/superset/superset.sh" --revert || true

# Superset's two custom themes (superset-theme/README.md). They live in its
# own app state, so the CLI takes them out; a no-op once Superset is gone.
say "Removing Superset's light/dark themes"
"$HERE/superset-theme/superset-theme.sh" --revert || true

# Superset's unassigned shortcuts (superset-hotkeys/README.md): overrides in its
# localStorage, taken out so the defaults return. Skips, and says so, while
# Superset is running; a no-op once it is gone.
say "Giving Superset its shortcuts back"
"$HERE/superset-hotkeys/superset-hotkeys.sh" --revert || true

# Herdr's over9k sidebar and Timeline (herdr/README.md, *over9k*): its mods, the
# main-over9k layout and its chords, and what its Options turned on outside
# Herdr. First: it moves an open window off main-over9k and back to main,
# where the focused pane's border below can be put back.
say "Removing Herdr's over9k sidebar"
"$HERE/herdr/herdr.sh" over9k --revert || true

# Herdr's two theme files (herdr/README.md), and the theme it was on before:
# the key in its settings.json and the main layout's picked pair, through the
# open window when there is one; and the focused pane's accent border. A no-op
# once Herdr is gone.
say "Removing Herdr's light/dark themes"
"$HERE/herdr/herdr.sh" --revert || true
say "Giving Herdr its keys dialog chords back"
"$HERE/herdr/herdr.sh" keys --revert || true

# App icons (apply.sh step 7f). The whole override is one directory we
# created, so removing it hands every app back to its vendor icon; there is no
# backup to restore because nothing pre-existing was replaced.
say "Removing the post-update repair hook"
[[ -L ~/.config/omarchy/hooks/post-boot.d/cllpse-bar-layout.sh ]] && rm -f ~/.config/omarchy/hooks/post-boot.d/cllpse-bar-layout.sh
[[ -L ~/.config/omarchy/hooks/post-update.d/cllpse-macos-repair.sh ]] && rm -f ~/.config/omarchy/hooks/post-update.d/cllpse-macos-repair.sh

say "Removing app icon drop-ins + their theme-set hook"
[[ -L ~/.config/omarchy/hooks/theme-set.d/app-icons.sh ]] && rm -f ~/.config/omarchy/hooks/theme-set.d/app-icons.sh
# BOTH output directories. app-icons.sh writes two -- cllpse-flat (repainted in
# the theme foreground) and cllpse-color (copied verbatim) -- and for a while
# this only knew about the first, because the colour pass was added afterwards
# (89ff73a) and this block was last touched before it (3ee160d). Leaving
# cllpse-color behind is the worst shape a leftover can take here: $HOME/.icons
# is the FIRST directory in the sweeps AppLibrary and the switcher run, so those
# drop-ins go on overriding vendor icons forever, and with the repo reverted
# there is nothing left on the machine to explain why. It also silently defeated
# the rmdir below, which cannot remove a non-empty ~/.icons.
# Not listed here, deliberately: ~/.config/omarchy/cllpse.window-switcher/icons/,
# where the window-switcher plugin lets a user drop marks of their own. apply.sh
# never creates it and nothing here writes to it, so it is not ours to remove --
# the same rule the keyd config below is left alone under.
for d in ~/.icons/cllpse-flat ~/.icons/cllpse-color; do
  [[ -d $d ]] || continue
  rm -rf "$d"
  say "removed $d"
done
rmdir ~/.icons 2>/dev/null || true

# shell.json: undo exactly the keys apply.sh step 7h wrote, rather than restoring
# the .pre-cllpse backup wholesale — the same file carries `idle`, `version` and
# any other plugin's widget config, which move around long after an apply and are
# not ours to roll back.
#
# The switcher's plugins[] entry is always dropped: apply.sh is the only thing
# that puts it there. Everything else goes back only if a pre-apply value was
# recorded — bar.transparent from previous-bar-transparent, and the bar layout /
# centerAnchor / disabledPlugins from previous-bar-layout, which apply.sh writes
# as one blob. Nothing recorded means the machine already matched what we would
# have written, so there is nothing of its own to restore and it is left alone —
# same rule as the font above.
#
# A recorded layout is restored verbatim, tray pins included. That is the state
# the machine was in before the first apply; any pin added since is a casualty,
# and the .pre-cllpse backup is the fallback for recovering one.
shell_json=~/.config/omarchy/shell.json
if [[ -f $shell_json ]]; then
  prev_bar=""
  [[ -s $STATE/previous-bar-transparent ]] && prev_bar="$(<"$STATE/previous-bar-transparent")"
  prev_layout=""
  [[ -s $STATE/previous-bar-layout ]] && prev_layout="$(<"$STATE/previous-bar-layout")"
  _shell=$(mktemp)
  if jq --arg id cllpse.window-switcher --arg old io.eject.window-switcher \
        --arg menu cllpse.supermenu \
        --arg prev "$prev_bar" --arg layout "$prev_layout" '
        # Both switcher ids: the plugin declared io.eject.window-switcher before
        # the rename, and apply.sh is the only thing that ever put either there.
        .plugins = ((.plugins // []) | map(select(.id != $id and .id != $old and .id != $menu)))
        | if $prev == "" then . else .bar.transparent = ($prev == "true") end
        | if $layout == "" then . else
            ($layout | fromjson) as $l
            | .bar.layout = $l.layout
            | if $l.centerAnchor == null then del(.bar.centerAnchor)
              else .bar.centerAnchor = $l.centerAnchor end
            # disabledPlugins is absent, not empty, when nothing is disabled —
            # PluginRegistry.qml deletes the key at length 0.
            | if $l.disabled == null then del(.disabledPlugins)
              else .disabledPlugins = $l.disabled end
          end
      ' "$shell_json" >"$_shell" 2>/dev/null && [[ -s $_shell ]]; then
    cat "$_shell" >"$shell_json"
    say "shell.json: dropped the window-switcher and supermenu plugin entries${prev_bar:+, bar.transparent -> $prev_bar}${prev_layout:+, bar layout + disabledPlugins restored}"
    rm -f "$STATE/previous-bar-transparent" "$STATE/previous-bar-layout"
  else
    say "  could not rewrite $shell_json — left untouched"
  fi
  rm -f "$_shell"
fi

# Omarchy's dock: back to the visibility recorded at first apply, through
# Omarchy's own command, which puts the dock-glassy toggle back with it.
# Nothing recorded means it was off already.
if [[ -s $STATE/previous-dock-visibility ]] && command -v omarchy-dock >/dev/null 2>&1; then
  prev="$(<"$STATE/previous-dock-visibility")"
  if omarchy-dock visibility "$prev" >/dev/null 2>&1; then
    say "dock visibility -> $prev"
    rm -f "$STATE/previous-dock-visibility"
  else
    say "  could not set the dock back to $prev — left as it is"
  fi
fi

# Display scaling + text size: put back only what was recorded at first apply.
# Nothing recorded means the machine already matched display.conf, so there is
# nothing of its own to restore.
if [[ -f $HERE/display/display-lib.sh ]]; then
  # shellcheck source=overrides/display/display-lib.sh
  source "$HERE/display/display-lib.sh"

  if [[ -s $STATE/previous-text-size ]]; then
    prev="$(<"$STATE/previous-text-size")"
    say "restoring text size: $prev"
    omarchy display text size "$prev" >/dev/null 2>&1 || true
    rm -f "$STATE/previous-text-size"
  fi

  for v in monitor-scale:omarchy_monitor_scale gdk-scale:omarchy_gdk_scale; do
    f="$STATE/previous-${v%%:*}"; var="${v#*:}"
    if [[ -s $f ]]; then
      prev="$(<"$f")"
      say "restoring $var: $prev"
      write_scale "$var" "$prev" || say "  could not write $var — left alone"
      rm -f "$f"
    fi
  done
fi

# Same rule for the theme: restore what was active before, or say so and stop.
# Leaving a cllpse-macos theme "active" after its folder is unlinked is not
# broken — `omarchy theme set` copies the theme into
# ~/.local/state/omarchy/current/theme/, so the desktop keeps rendering from
# that copy; the theme is simply no longer listed in the picker.
if [[ -s $STATE/previous-theme ]]; then
  prev_theme="$(<"$STATE/previous-theme")"
  say "restoring pre-existing theme: $prev_theme"
  omarchy theme set "$prev_theme" >/dev/null 2>&1 || true
  rm -f "$STATE/previous-theme"
else
  say "no pre-existing theme recorded — pick one:  omarchy theme set <name>"
fi
# Tailscale SSH (apply.sh step 7i). Turned off again ONLY if it was off before
# this repo touched it. apply.sh records the pref verbatim, so `false` means we
# enabled it and `true` means the machine already had it and it is not ours to
# revoke; nothing recorded (an unreadable prefs blob at apply time) is left alone
# on the same principle. No sudo when the operator bit is held, which is the
# normal case on Omarchy -- omarchy-install-service-tailscale grants it.
if [[ -s $STATE/previous-tailscale-ssh ]] && command -v tailscale >/dev/null 2>&1; then
  prev_ssh="$(<"$STATE/previous-tailscale-ssh")"
  if [[ $prev_ssh != false ]]; then
    say "Tailscale SSH left on — it was already on before apply.sh ran"
    rm -f "$STATE/previous-tailscale-ssh"
  else
    # A revert arriving OVER Tailscale SSH would cut its own connection right
    # here and leave every step below this unrun, so that case is skipped rather
    # than risked -- and the record is KEPT, so running revert.sh again from the
    # machine itself still finishes the job. Detected from SSH_CONNECTION's
    # client address landing in Tailscale's CGNAT range, 100.64.0.0/10, which is
    # the shape of every tailnet IP.
    _ssh_client="${SSH_CONNECTION:-}"; _ssh_client="${_ssh_client%% *}"
    if [[ $_ssh_client =~ ^100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])\. ]]; then
      say "Tailscale SSH left ON: this session arrives over the tailnet ($_ssh_client)"
      say "  turning it off now would cut this connection mid-revert. Afterwards, run:"
      say "    tailscale set --ssh=false"
    else
      say "Tailscale SSH -> off (it was off before apply.sh ran)"
      # --accept-risk=lose-ssh: `tailscale set` raises a confirmation for that
      # risk when it judges the change would drop your own session, and this
      # script has nobody to answer it. From a local session it never prompts at
      # all (measured: 38ms, rc=0); the flag guards the case that cannot be
      # reproduced without a second node on the tailnet.
      tailscale set --ssh=false --accept-risk=lose-ssh >/dev/null 2>&1 \
        || sudo -n tailscale set --ssh=false --accept-risk=lose-ssh >/dev/null 2>&1 \
        || say "  could not turn it off — run: sudo tailscale set --ssh=false"
      rm -f "$STATE/previous-tailscale-ssh"
    fi
  fi
fi

# Flea (apply.sh step 7j). The SUPER+ALT+SPACE block went with strip_fenced
# above. The rest is undone only if apply.sh is what made Flea the default --
# the handler it recorded verbatim at first apply says which. A Flea set up by
# hand before this repo touched it is left as it was, keys block included:
# apply.sh removed that block, so it is put back. flea/README.md has the detail.
flea_desktop=com.thisisgm.flea.desktop
flea_dbus=~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service
if [[ -s $STATE/previous-flea-handler ]]; then
  prev_handler="$(<"$STATE/previous-flea-handler")"
  if [[ $prev_handler == "$flea_desktop" ]]; then
    say "Flea left as the default file manager — it already was before apply.sh ran"
    if [[ -s $STATE/previous-flea-keys ]] && command -v flea >/dev/null 2>&1; then
      say "putting back flea --default's SUPER+SHIFT+F block, which apply.sh removed"
      flea --default >/dev/null 2>&1 || say "  could not — run: flea --default"
    fi
  elif command -v flea >/dev/null 2>&1; then
    say "Flea -> no longer the default for folders, Show in folder or file dialogs"
    flea --default off >/dev/null 2>&1 || say "  flea --default off failed — run it yourself"
    if [[ "$(xdg-mime query default inode/directory 2>/dev/null)" != "$prev_handler" ]]; then
      xdg-mime default "$prev_handler" inode/directory
      say "  folders -> $prev_handler (restored)"
    fi
    # Piped, flea leaves this to the caller. Portal config is read at startup.
    systemctl --user try-restart xdg-desktop-portal.service >/dev/null 2>&1 || true
  else
    # No binary to run the undo with. The D-Bus file is the one leftover that
    # is not inert -- it names a binary pacman took away, and D-Bus does not
    # fall through to the next FileManager1 claimant -- so it goes. The rest
    # do nothing without flea on PATH and are named rather than edited.
    if [[ -f $flea_dbus ]] && head -1 "$flea_dbus" | grep -q 'flea --default'; then
      rm -f "$flea_dbus"
      say "removed Flea's Show-in-folder registration ($flea_dbus)"
    fi
    say "Flea is not installed, so its other leftovers are inert; delete them by hand if you like:"
    say "  the inode/directory line in ~/.config/mimeapps.list, the FileChooser key in"
    say "  ~/.config/xdg-desktop-portal/portals.conf, and the flea --picker block in bindings.lua"
  fi
  if [[ -e $flea_dbus.pre-cllpse ]]; then
    mv -f "$flea_dbus.pre-cllpse" "$flea_dbus"
    say "restored $flea_dbus"
  fi
  rm -f "$STATE/previous-flea-handler" "$STATE/previous-flea-keys"
fi

# brwsr (apply.sh step 7j2, opt-in). Its row comes out of Omarchy's menu, and
# the default browser goes back to the one the step found, while brwsr is
# still the default: one picked since then is left alone. brwsr itself stays
# installed, as Figma does; brwsr/README.md (4) has the uninstall.
strip_fenced ~/.config/omarchy/extensions/omarchy-menu.jsonc
if [[ -s $STATE/previous-browser ]]; then
  prev_browser="$(<"$STATE/previous-browser")"
  if [[ "$(omarchy-cmd-default-browser 2>/dev/null)" == brwsr.desktop ]]; then
    if env -u BROWSER XDG_CURRENT_DESKTOP= xdg-settings set default-web-browser "$prev_browser"; then
      say "default browser -> $prev_browser (restored)"
    else
      say "could not set the default browser back to $prev_browser — pick one in Setup > Defaults > Browser"
    fi
  fi
  rm -f "$STATE/previous-browser"
fi

# Midi Fighter Twister (apply.sh step 7k, opt-in). Every setting goes back as
# the step found it, from the dump it kept before its first change; a unit it
# never changed is left alone. The custom firmware stays on the device, since
# flashing is deliberate either way -- twister/README.md says how.
"$HERE/twister/twister.sh" --revert || true

# Pi agent (apply.sh step `pi`). Only the three keys pi.sh owns go back, from
# the record -- not the .pre-cllpse backup wholesale, since the same file holds
# pi's own settings (theme, TUI mode) that move on after an apply, the shell.json
# rule above. A null in the record means the key was absent. Nothing recorded
# means the file already matched, so there is nothing of its own to restore.
pi_settings=~/.pi/agent/settings.json
if [[ -s $STATE/previous-pi-routing && -s $pi_settings ]] && command -v jq >/dev/null 2>&1; then
  _pi=$(mktemp)
  if jq --argjson p "$(<"$STATE/previous-pi-routing")" '
       reduce ($p | to_entries[]) as $e (.;
         if $e.value == null then del(.[$e.key]) else .[$e.key] = $e.value end)
     ' "$pi_settings" >"$_pi" 2>/dev/null && [[ -s $_pi ]]; then
    cat "$_pi" >"$pi_settings"
    say "pi agent: routing keys put back as they were before apply.sh"
    rm -f "$STATE/previous-pi-routing"
  else
    say "  could not rewrite $pi_settings — left untouched (its .pre-cllpse backup is the fallback)"
  fi
  rm -f "$_pi"
fi

# Every link a step recorded (lib.sh's link_recorded), so one this script does
# not name above still goes: a link still pointing at its recorded target is
# removed, one re-pointed since is left alone. Then the record itself, which the
# post-update repair hook would otherwise use to put them all back.
if [[ -f $STATE/links ]]; then
  while IFS=$'\t' read -r _l _t; do
    if [[ -L $_l && $(readlink "$_l") == "$_t" ]]; then rm -f "$_l"; say "removed $_l"; fi
  done <"$STATE/links"
  rm -f "$STATE/links"
fi

# backup()'s "nothing was here" markers (lib.sh). Every file they name has been
# restored or removed above, so the next apply is a first apply again.
rm -rf "$STATE/no-prior"

# keyd (apply.sh step 8b). Order matters: drop any LIVE remap first, because a
# runtime `keyd bind` outlives both this script and the compositor -- it goes
# only on `keyd bind reset`, a keyd restart or a reboot. Reverting the config
# while leftmeta was still bound to leftcontrol would strand a meta key that
# types Ctrl, with the repo gone and nothing left to explain it.
if command -v keyd >/dev/null 2>&1; then
  keyd bind reset >/dev/null 2>&1 || true
  say "keyd: dropped any live Figma remap"
fi
rm -f ~/.local/bin/cllpse-figma-keyd
# ~/.local/bin is NOT removed even if it ends up empty: it is a standard XDG
# location that predates this repo on this machine, and apply.sh only ever
# mkdir -p'd it. Removing a directory we did not create is the mistake the
# cllpse-color leftover was the mirror image of.

# Only OUR config, identified the same way apply.sh identifies it, and only
# ours: a keyd install that predates this repo keeps whatever it had. The
# service is left enabled on purpose -- this script did not install keyd and
# does not know what else may depend on it now.
keyd_conf=/etc/keyd/default.conf
if [[ -f $keyd_conf ]] && head -1 "$keyd_conf" | grep -q 'installed by overrides/apply.sh'; then
  say "Removing the keyd config this repo installed (needs sudo): $keyd_conf"
  sudo rm -f "$keyd_conf" || say "  could not remove $keyd_conf — remove it yourself"
  # restart, not reload: the unit has no ExecReload (CanReload=no), so a reload
  # request only ever falls through to this. keyd re-reads its config at start
  # and nowhere else.
  sudo systemctl restart keyd >/dev/null 2>&1 || true
  say "  keyd left installed and enabled — remove it yourself if nothing else needs it:"
  say "    sudo systemctl disable --now keyd && sudo pacman -Rs keyd"
fi

# The restart drop-in is ours outright -- the packaged unit carries no restart
# policy at all -- so it goes back with the rest. Removed on its own terms
# rather than inside the block above: that one is gated on OUR default.conf
# still being in place, and a machine whose keyd config was replaced by hand
# would otherwise keep this file forever, which is the shape of the
# cllpse-color leftover. The directory goes too, but only with rmdir, so a
# drop-in somebody else put there survives.
keyd_dropin=/etc/systemd/system/keyd.service.d/restart.conf
if [[ -f $keyd_dropin ]] && grep -q 'installed by overrides/keyd/keyd.sh' "$keyd_dropin"; then
  say "Removing the keyd restart drop-in this repo installed (needs sudo): $keyd_dropin"
  if sudo rm -f "$keyd_dropin"; then
    sudo rmdir /etc/systemd/system/keyd.service.d 2>/dev/null || true
    sudo systemctl daemon-reload >/dev/null 2>&1 || true
    say "  keyd is back to the packaged unit — a segfault will stay down again"
  else
    say "  could not remove $keyd_dropin — remove it yourself"
  fi
fi
# Group membership is deliberately NOT revoked: the user may have joined the
# keyd group for their own reasons, and dropping someone from a group they
# might rely on is not this script's call. To undo it by hand:
#   sudo gpasswd -d "$USER" keyd

# Btrfs compression level (apply.sh step 11). Restores the exact token that was
# recorded at first apply -- usually a bare `compress=zstd`, which is the
# kernel's level 3 -- rather than asserting a level of its own, and does nothing
# at all if nothing was recorded. As on the way in, only lines whose FS type is
# btrfs are touched, and the result is verified before it is left in place.
#
# Note this cannot undo the compression of anything written meanwhile: a mount
# option only decides what happens to new writes, so data written at zstd:1
# stays at zstd:1 until it is rewritten.
if [[ -s $STATE/previous-btrfs-compress ]]; then
  prev_compress="$(<"$STATE/previous-btrfs-compress")"
  if [[ $prev_compress =~ ^compress=zstd(:[0-9]+)?$ ]]; then
    say "restoring Btrfs compression in /etc/fstab: $prev_compress (needs sudo)"
    # Verified before it replaces anything, as on the way in (lib.sh), so there
    # is no backup to roll back to. /etc/fstab.pre-cllpse stays: it is the
    # machine's own fstab from before the first apply, kept for reference.
    if fstab_set_btrfs_compress "$prev_compress"; then
      btrfs_remount_compress "$prev_compress"
      rm -f "$STATE/previous-btrfs-compress"
    else
      say "  /etc/fstab left as it was — the rewrite did not verify or install (above)"
    fi
  else
    say "recorded Btrfs compression $prev_compress is not a compress=zstd value — left alone"
  fi
fi

# CPU power limits (apply.sh step 10). Disabling the unit does not put the
# limits back -- the SMU keeps whatever was last written until something resets
# it -- so this asks ryzenadj for the firmware's own 45W before removing the
# files. A reboot would do the same thing, but revert.sh should not depend on
# one.
if [[ -f /etc/systemd/system/ryzen-tdp.service ]]; then
  say "Removing the CPU power-limit unit (needs sudo)"
  sudo systemctl disable --now ryzen-tdp.service >/dev/null 2>&1 || true
  if command -v ryzenadj >/dev/null 2>&1; then
    say "restoring the firmware's 45W sustained limit"
    sudo ryzenadj --stapm-limit=45000 --slow-limit=45000 --fast-limit=54000 >/dev/null 2>&1 || true
  fi
  sudo rm -f /etc/systemd/system/ryzen-tdp.service /etc/default/ryzen-tdp
  sudo systemctl daemon-reload
fi

# The TV's DSC bit rate (apply.sh step 10b). Disabling the unit does not undo
# it -- amdgpu keeps both debugfs settings until a reboot -- so this hands the
# rate back to amdgpu first, which blanks the TV once while the link
# re-modesets, and only then removes the helper and its settings.
if [[ -f /etc/systemd/system/cllpse-dsc.service || -e /usr/local/bin/cllpse-dsc-bpp ]]; then
  say "Removing the DSC bit-rate unit (needs sudo)"
  sudo systemctl disable --now cllpse-dsc.service >/dev/null 2>&1 || true
  if [[ -x /usr/local/bin/cllpse-dsc-bpp ]]; then
    say "handing the TV's DSC bit rate back to amdgpu"
    sudo /usr/local/bin/cllpse-dsc-bpp off >/dev/null 2>&1 || true
  fi
  sudo rm -f /etc/systemd/system/cllpse-dsc.service /usr/local/bin/cllpse-dsc-bpp /etc/default/cllpse-dsc
  sudo systemctl daemon-reload
fi

# Removing this file also un-forces the two extensions it pins (uBlock Origin
# Lite, Proton Pass): Chromium uninstalls a force-installed extension once it
# leaves the forcelist, so there is nothing else to clean up here. Anything the
# extensions stored in the profile goes with them.
dest=/etc/chromium/policies/managed/cllpse-macos.json
if [[ -f $dest ]]; then
  say "Removing Chromium managed policy + forced extensions (needs sudo): $dest"
  sudo rm -f "$dest" || say "  could not remove $dest — remove it yourself: sudo rm -f $dest"
fi

# The Chromium theme extension (apply.sh step 9b). Policy file first, so the
# themes stop being forced before the files they point at go; then the writer,
# its passwordless rule, the root-owned CRXs, and the theme-set hook. The
# signing keys in $STATE/chromium-theme are left: they fix the extension ids,
# and a later apply.sh would otherwise force-install different ones.
_ct_policy=/etc/chromium/policies/managed/zz-cllpse-macos-theme.json
_ct_files=(/usr/local/bin/cllpse-chromium-theme-policy /etc/sudoers.d/cllpse-chromium-theme
           /usr/local/share/cllpse-macos/chromium-theme)
rm -f ~/.config/omarchy/hooks/theme-set.d/chromium-theme.sh
if [[ -e $_ct_policy || -e ${_ct_files[0]} || -e ${_ct_files[2]} ]]; then
  say "Removing the Chromium theme extension's policy, writer, sudoers rule and CRXs (needs sudo)"
  sudo rm -rf -- "$_ct_policy" "${_ct_files[@]}" ||
    say "  could not remove them — remove yourself: sudo rm -rf $_ct_policy ${_ct_files[*]}"
  sudo rmdir /usr/local/share/cllpse-macos 2>/dev/null || true
  if command -v chromium >/dev/null 2>&1 && pgrep -x chromium >/dev/null; then
    chromium --refresh-platform-policy --no-startup-window &>/dev/null || true
  fi
fi

# $STATE goes last, if nothing is left in it: the Btrfs record above is read
# after the markers go, and the Chromium theme's signing keys are kept on
# purpose.
rmdir "$STATE" 2>/dev/null || true

echo
say "Done."
say "Relogin to clear OMARCHY_MENU_FONT and the font-cache changes."
say "Relaunch Chromium to clear the context-menu policy and uninstall the forced extensions (or it self-refreshes on the next theme set)."
