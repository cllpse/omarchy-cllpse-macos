#!/bin/bash
# Apply the cllpse-macos theme + every system-level override it needs.
# Idempotent. Re-run any time. See revert.sh to undo.
#
#   apply.sh            pick what to run; everything when there is no terminal
#   apply.sh bar        reset the top bar to the declared layout, and nothing else
#   apply.sh --all      everything, no prompt
#   apply.sh --look     only the steps that change how it looks
#   apply.sh <id>...    only these, always in the order below
#   apply.sh --list     every id, and which six need sudo
#
# This script is now an ORCHESTRATOR. Each override owns a script and a README
# in its own directory -- overrides/cursor/cursor.sh and overrides/cursor/
# README.md, and so on -- and this file calls them in the order below. Two
# things are deliberately NOT in a folder:
#
#   * steps that configure the system rather than an app (gsettings, the theme
#     apply, hyprctl reload, the Btrfs mount option). They have no folder to
#     live in and stay inline here.
#   * the ORDER itself, which is the one thing a per-folder script cannot own.
#     Sudo is needed by exactly six steps and they are all late on purpose:
#     8b (keyd), 9 (the Chromium managed policy), 9b (the Chromium theme
#     extension), 10 (CPU power limits), 10b (the TV's DSC bit rate) and
#     11 (Btrfs). chromium/chromium.sh
#     takes a `user`/`policy` argument for precisely this reason -- its two
#     halves run at opposite ends of a run.
#
# Every per-folder script is also runnable on its own. They source lib.sh for
# say/skip/backup/sync_fenced/record_prior, STATE and MARK.
#
# keyd, ryzenadj, tailscale and flea are the four packages this depends on and
# it installs NONE of them -- each step configures its tool if present and says
# so if it is not. keyd's and ryzenadj's steps need sudo; tailscale's is
# passwordless, since Omarchy's own installer already grants this user
# Tailscale's operator bit, and flea's writes nothing outside $HOME.
#
# What each step does, and where to read about it:
#
#   0.   record the pre-existing font and theme, for revert.sh        [inline]
#   1.   symlink both themes + both plugins (switcher, supermenu)      [inline]
#   2.   SF + Comic Code fonts                                         fonts/
#        fontconfig drop-ins (UI font, SF autohint)                    fontconfig/
#   3.   point monospace at SF Mono (omarchy font set)                 [inline]
#   4.   point GTK / GNOME apps at SF Pro / SF Mono (gsettings)        [inline]
#   5.   hinting back to GTK's default, slight (gsettings)            [inline]
#   5a.  Ghostty: font, prefs, unfocused-cursor shader                 ghostty/
#   5b.  strip GTK window buttons (gsettings)                          [inline]
#   5c.  the Preonic's Danish letters                                  xkb/
#   6.   hypr env + decoration + switcher/supermenu binds + input,
#        and the keybind allowlist (was 6b)                            hypr/
#   7.   the apps Omarchy doesn't theme:
#          bat/ lazygit/ lsd/ yazi/ lazydocker/ gh-dash/ starship/
#          cursor/ pi/ hunk/ ytm/ t3code/ orca/ superset/ bash/ git/
#          torrenttui/
#          superset-theme/ superset-hotkeys/ herdr/
#        VS Code is its own step, run from cursor/ (`cursor.sh vscode`)
#   7b.  restore saved display scaling + text size                     display/
#   7c.  session environment drop-ins                                  environment.d/
#   7d.  Chromium flags, zoom and neutral UI                           chromium/ (user)
#   7d2. Chrome + Electron apps: fontconfig's hinting back            font-flags/
#   7e.  launcher entries: Figma Desktop, T3 Code's window class       applications/
#   7f.  app icons for the menu (repainted + verbatim)                 icons/
#   7f2. post-update repair hook                                       hooks/
#   7h.  Omarchy shell.json: switcher, bar, disabled plugins, dock off omarchy/
#   7i.  Tailscale SSH -- no sshd, no open port                      tailscale/
#   7j.  Flea: folders, Show in folder, file dialogs, SUPER+ALT+SPACE  flea/
#   7j2. brwsr: installed or updated from its release, the default
#        browser, its row in the Omarchy menu (network), opt-in       brwsr/
#   7k.  Midi Fighter Twister: custom firmware, top-left push cycles
#        its LED colour (sudo to flash), opt-in                        twister/
#   8.   apply the theme                                               [inline]
#   8b.  keyd identity config + Figma modifier remap (sudo)            keyd/
#   8c.  hyprctl reload -- after 8b so the focus handler is seeded
#        against the keyd that is now running                          [inline]
#   9.   Chromium managed policy (sudo)                                chromium/ (policy)
#   9b.  Chromium theme extension, light + dark, swapped live on
#        every theme set; installs a passwordless sudo rule (sudo)    chromium-theme/
#   10.  CPU power limits (sudo), hardware-gated, opt-in               ryzen/
#   10b. DSC bit rate on the TV's link (sudo), hardware-gated, opt-in  dsc/
#   11.  Btrfs compression level (sudo) -- last, and the only step
#        that edits a file the machine will not boot without           [inline]


set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$HERE/lib.sh"

# Run an override's own script. Named rather than globbed: the ORDER is
# load-bearing and a glob would sort it alphabetically.
run() { # $1 folder  $2.. args
  local f="$HERE/$1/${1}.sh"
  [[ -x $f ]] || { skip "missing $1/${1}.sh — skipped"; return 0; }
  "$f" "${@:2}"
}

step_state() {
# revert.sh restores what this machine had before apply.sh first ran, rather
# than hardcoding Omarchy's stock font/theme — those are only right on a machine
# that was already stock. Written once and never overwritten, so re-running
# apply.sh can't clobber the original with our own values.
#
# Values that are already ours are refused outright: on a machine where apply.sh
# has run before, `omarchy font current` reports SF Mono, and recording that
# would quietly turn revert into a no-op.
record_prior "$STATE/previous-font" \
  "$(omarchy font current 2>/dev/null || true)" "SFMono Nerd Font Mono"

prior_theme="$(cat "$HOME/.local/state/omarchy/current/theme.name" 2>/dev/null || true)"
case "$prior_theme" in omarchy-cllpse-theme-*) prior_theme="" ;; esac
record_prior "$STATE/previous-theme" "$prior_theme" ""

}

step_symlinks() {
# Both themes are SUBMODULES, like the plugin below. Refuse before symlinking
# rather than after: a theme symlinked at an empty directory is not an error
# Omarchy reports -- `omarchy theme set` finds no colors.toml and the desktop
# keeps whatever it had, with nothing saying why. colors.toml is the file every
# consumer needs, so it is the one to test for.
for _t in dark light; do
  if [[ ! -f "$REPO/omarchy-cllpse-theme-$_t/colors.toml" ]]; then
    printf '\033[31m✗\033[0m %s\n' \
      "omarchy-cllpse-theme-$_t/ is empty — the themes are submodules." >&2
    printf '  %s\n' "Run: git -C \"$REPO\" submodule update --init --recursive" >&2
    exit 1
  fi
done

say "Linking themes into ~/.config/omarchy/themes/"
mkdir -p ~/.config/omarchy/themes
link_recorded "$REPO/omarchy-cllpse-theme-dark"  ~/.config/omarchy/themes/omarchy-cllpse-theme-dark
link_recorded "$REPO/omarchy-cllpse-theme-light" ~/.config/omarchy/themes/omarchy-cllpse-theme-light

say "Linking the window-switcher plugin into ~/.config/omarchy/plugins/"
mkdir -p ~/.config/omarchy/plugins
# Legacy folder name, from before the manifest id became cllpse.window-switcher.
# Must go, not merely be superseded: both links point at the SAME repo folder,
# so leaving it behind registers one manifest id under two plugin directories --
# two HUD instances, each registering the same "cllpse-switcher" global shortcut
# appid and each answering next/prev/commit. Removed only if it is a symlink, so
# an unrelated real directory of that name is never touched.
if [[ -L ~/.config/omarchy/plugins/io.eject.window-switcher ]]; then
  rm -f ~/.config/omarchy/plugins/io.eject.window-switcher
  skip "removed the legacy io.eject.window-switcher plugin link"
fi
# The plugin is a SUBMODULE (github.com/cllpse/omarchy-cllpse-plugin-switcher), so it
# is published to the Omarchy marketplace as a repository of its own. A plain
# `git clone` of this repo leaves that directory empty, and the symlink below
# would then point a registered plugin id at nothing: the shell finds no
# manifest, loads no HUD, and says so nowhere. Checked rather than assumed,
# because the failure is silent and the fix is one command.
if [[ ! -f "$REPO/omarchy-cllpse-plugin-switcher/manifest.json" ]]; then
  printf '\033[31m✗\033[0m %s\n' \
    "omarchy-cllpse-plugin-switcher/ is empty — the window-switcher plugin is a submodule." >&2
  printf '  %s\n' "Run: git -C \"$REPO\" submodule update --init --recursive" >&2
  exit 1
fi
link_recorded "$REPO/omarchy-cllpse-plugin-switcher" ~/.config/omarchy/plugins/cllpse.window-switcher

say "Linking the supermenu plugin into ~/.config/omarchy/plugins/"
# A submodule too (github.com/cllpse/omarchy-cllpse-plugin-supermenu), refused
# on an empty checkout for the same reason as the switcher above: the link would
# register a plugin id with no manifest behind it, and nothing would say so.
# SUPER+SPACE is then rebound to a plugin that is not there and does nothing.
if [[ ! -f "$REPO/omarchy-cllpse-plugin-supermenu/manifest.json" ]]; then
  printf '\033[31m✗\033[0m %s\n' \
    "omarchy-cllpse-plugin-supermenu/ is empty — the supermenu plugin is a submodule." >&2
  printf '  %s\n' "Run: git -C \"$REPO\" submodule update --init --recursive" >&2
  exit 1
fi
link_recorded "$REPO/omarchy-cllpse-plugin-supermenu" ~/.config/omarchy/plugins/cllpse.supermenu


}

step_monospace() {
if [[ "$(omarchy font current 2>/dev/null)" == "SFMono Nerd Font Mono" ]]; then
  skip "omarchy font already SFMono Nerd Font Mono"
else
  say 'omarchy font set "SFMono Nerd Font Mono"'
  omarchy font set "SFMono Nerd Font Mono" >/dev/null 2>&1 || true
fi
say "fc-match check"
for q in monospace sans-serif; do printf '    %-11s -> %s\n' "$q" "$(fc-match "$q")"; done


}

step_gtk_fonts() {
# 9pt is 12px, Omarchy's text-size anchor (12px = factor 1.0), so GTK text
# times the factor `omarchy display text size` sets lands on the text size
# itself: 14pt = 18.7px at 18. Chromium and Electron take their UI font from
# font-name and their whole-UI scale from the same factor, so their text lands
# there too (2026-10-10; was 11/12/10, which put every GTK, Chromium and
# Electron surface ~25% above the shell). The display step recomputes the
# factor when this changes it. See overrides/README.md, "One text size".
say "gsettings: GTK/GNOME fonts -> SF Pro / SF Mono, 9pt"
gsettings set org.gnome.desktop.interface font-name           'SFProText Nerd Font Propo 9'
gsettings set org.gnome.desktop.interface document-font-name  'SFProText Nerd Font Propo 9'
gsettings set org.gnome.desktop.interface monospace-font-name 'SFMono Nerd Font Mono 9'


}

step_hinting() {
# Hinting is the system's slight everywhere: fontconfig's own default, GTK's
# schema default, Ghostty's default. This step set 'none' until 2026-10-12, so
# it now resets the key, which puts a machine that ran it back on slight.
say "gsettings: GTK/GNOME font-hinting -> its default (slight)"
gsettings reset org.gnome.desktop.interface font-hinting
}

step_gtk_buttons() {
# Hyprland draws no titlebars; the min/max/close a GTK/libadwaita app shows are
# its own client-side decoration, laid out from this key (Nautilus, Files, the
# GNOME apps). ':' = nothing either side of the divider. Omarchy's default is
# 'appmenu:close'. Electron/Qt draw their own controls and ignore this — Cursor
# is handled in step 7. `gsettings reset` (revert.sh) restores the default.
say "gsettings: GTK window buttons -> none"
gsettings set org.gnome.desktop.wm.preferences button-layout ':'


}

step_theme() {
# `omarchy theme set` COPIES the theme folder into
# ~/.local/state/omarchy/current/theme/ — it does not symlink it. So this step
# is also what publishes any edit made to a theme folder (new background, changed
# shell.*.toml) to the live desktop; without it the running shell keeps serving
# the copy made by the last theme-set.
#
# Re-running must not yank a light-mode user back to dark, so an already-active
# cllpse-macos theme is refreshed in place; anything else defaults to dark.
# `omarchy theme set` does not keep the current wallpaper: choose_theme_background
# advances to the NEXT one in the folder every call (next_index = index + 1), so
# without this a re-run walks the background forward each time. Remember it by
# name and put it back afterwards if the new theme still has a file by that name.
# Filename of whatever wallpaper is live right now, or empty if there is none.
current_bg_name() {
  basename "$(readlink -f ~/.local/state/omarchy/current/background 2>/dev/null || true)" 2>/dev/null || true
}

prev_bg="$(current_bg_name)"

current_theme="$(cat ~/.local/state/omarchy/current/theme.name 2>/dev/null || true)"
case "$current_theme" in
  omarchy-cllpse-theme-dark | omarchy-cllpse-theme-light)
    say "omarchy theme set $current_theme  (already active — refreshing the copy)"
    omarchy theme set "$current_theme" >/dev/null 2>&1 || true
    ;;
  *)
    say "omarchy theme set omarchy-cllpse-theme-dark"
    omarchy theme set omarchy-cllpse-theme-dark >/dev/null 2>&1 || true
    ;;
esac

# Look in BOTH directories choose_theme_background enumerates, not just the
# theme's own. omarchy-theme-set builds its list from
# ~/.config/omarchy/backgrounds/<theme>/ as well as the staged theme's
# backgrounds/, and the user-level one sorts FIRST, so it is where a wallpaper
# dropped in by hand actually lives. Checking only the staged copy meant such a
# wallpaper never matched, the restore was skipped in silence, and every apply
# walked the background forward by one -- the exact behaviour this block exists
# to prevent. User-level first, mirroring that sort order.
now_theme="$(cat ~/.local/state/omarchy/current/theme.name 2>/dev/null || true)"
_cands=()
# Only reachable with a theme name; the staged copy below needs none.
if [[ -n $now_theme ]]; then
  _cands+=("$HOME/.config/omarchy/backgrounds/$now_theme/$prev_bg")
fi
_cands+=("$HOME/.local/state/omarchy/current/theme/backgrounds/$prev_bg")

restored_bg=""
if [[ -n $prev_bg ]]; then
  for _cand in "${_cands[@]}"; do
    [[ -f $_cand ]] || continue
    restored_bg="$_cand"; break
  done
fi

if [[ -n $restored_bg ]]; then
  if [[ "$(current_bg_name)" != "$prev_bg" ]]; then
    omarchy theme bg set "$restored_bg" >/dev/null 2>&1 || true
    skip "kept the current background ($prev_bg)"
  fi
fi


}

step_hypr_reload() {
# LAST of the 8s, after keyd, and that order is load-bearing for one thing: a
# reload rebuilds the Lua state, which makes macos-shortcuts.lua re-seed
# `figma_keyd_on` from the current focus and dispatch the helper to match. 8b
# restarts keyd, and a restart drops every runtime bind -- so with the reload
# ahead of it, an apply.sh run with Figma focused left the handler believing
# the remap was on against a daemon that had just reset it, and it stayed that
# way until the Figma focus boundary had been crossed twice. Reloading after
# the restart makes the two agree unconditionally.
#
# Otherwise: belt and braces, NOT a fix for an observed bug -- an earlier version of this
# comment claimed otherwise and was simply wrong. Hyprland's autoreload does
# pick up a change to a require()d module, not just to the config it was
# started with: measured by appending one bind to ~/.config/hypr/bindings.lua
# and watching `hyprctl binds` go 150 -> 151 within three seconds with no
# reload dispatched. The sync_fenced edits above land on their own.
#
# What this still buys is determinism -- apply.sh finishes with the config
# known live rather than depending on a watcher's timing -- and it covers
# `misc:disable_autoreload = true`, which a machine may legitimately set.
#
# Worth knowing if this is ever re-examined: **Hyprland logs nothing on a
# config reload.** Several reloads in a row left zero matching lines in a
# 15,000-line hyprland.log. So an old log with no reload lines in it is not
# evidence that no reload happened, which is exactly the bad inference the
# previous version of this comment was built on.
#
# That a reload suffices is not obvious and was measured too: Lua caches
# modules in package.loaded, so a reload that merely re-ran the top-level file
# would keep a stale bindings.lua. It does not -- a global set through
# `hyprctl eval` before a reload reads back nil after it, so the Lua state is
# rebuilt and every module is re-required from disk.
if command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1; then
  say "hyprctl reload  (autoreload already covers this; this makes it deterministic)"
  hyprctl reload >/dev/null 2>&1 || skip "hyprctl reload failed — run it yourself, or relogin"
else
  skip "no running Hyprland — the hypr overrides apply at the next login"
fi


}

step_btrfs() {
# Btrfs compresses every write, and zstd's level decides how hard it works.
# Level 3 -- the kernel's default, which is what a bare `compress=zstd` selects
# -- runs roughly 2-3x slower at compression than level 1 for ~5-10% better
# ratio on mixed data. On this machine that trade is wrong in both directions:
# the disk was 4% full when this was decided (10% on 2026-10-09), so the ratio buys nothing, and the CPU is thermally
# capped (step 10), so the watts the compressor takes come straight out of the
# cores. Reads are unaffected -- zstd decompression speed is essentially
# level-independent.
#
# Worth knowing before changing it back and forth: a mount option is not a
# property of the data. It says what to do with INCOMING writes, so existing
# extents keep whatever level they were written at until something rewrites
# them. `btrfs filesystem defragment -r -czstd` would rewrite them, and is
# deliberately NOT run here: on a filesystem with Snapper snapshots it unshares
# extents and can multiply disk usage.
#
# fstab is the one file in this script whose corruption stops the machine
# booting, so only lines whose FS type field is btrfs are rewritten, and the
# rewrite is verified before it replaces anything -- lib.sh's
# fstab_set_btrfs_compress, shared with revert.sh, says how. The first apply
# also keeps a copy as /etc/fstab.pre-cllpse, for reference only: nothing
# restores it, since it predates every fstab edit made since.
if [[ -f /etc/fstab ]] && grep -qE '^[^#]*[[:space:]]btrfs[[:space:]].*compress=zstd' /etc/fstab; then
  # One value across every btrfs line, or nothing is touched: a machine that
  # deliberately mounts subvolumes at different levels is not one to flatten,
  # and a mixed reading is also not something revert.sh could put back.
  _btrfs_now="$(grep -E '^[^#]*[[:space:]]btrfs[[:space:]]' /etc/fstab |
                grep -oE 'compress=zstd(:[0-9]+)?' | sort -u)"
  if [[ $(wc -l <<<"$_btrfs_now") -gt 1 ]]; then
    skip "/etc/fstab mounts btrfs at mixed compression levels ($(paste -sd' ' <<<"$_btrfs_now")) — left alone"
  elif [[ $_btrfs_now == "compress=zstd:1" ]]; then
    skip "Btrfs already mounts compress=zstd:1"
  else
    record_prior "$STATE/previous-btrfs-compress" "$_btrfs_now" "compress=zstd:1"
    say "Btrfs compression $_btrfs_now -> compress=zstd:1 in /etc/fstab (sudo)"
    [[ -e /etc/fstab.pre-cllpse ]] || sudo cp -a /etc/fstab /etc/fstab.pre-cllpse
    if fstab_set_btrfs_compress compress=zstd:1; then
      # Live too, so this does not wait for a reboot: once per filesystem.
      btrfs_remount_compress compress=zstd:1
    else
      skip "/etc/fstab left as it was — the rewrite did not verify or install (above)"
    fi
  fi
fi

}

# What a run leaves for you to do, for the steps it ran. This sat at the end of
# step_btrfs until 2026-11-13, so it printed only when that step ran -- which a
# full run's last step did, and `apply.sh btrfs` alone did as well, in full.
_followups() {
  local lines=() full=0
  _full_run && full=1   # only a full run gets the opt-in reminders
  _want hypr && lines+=(
    "omarchy-restart-shell for OMARCHY_MENU_FONT + QML_DISABLE_DISTANCEFIELD (relogin for apps launched through uwsm)"
    "quit Ghostty (its last window) and relaunch GTK4 apps for GDK_WAYLAND_DISABLE (blur)")
  _want bash && lines+=("open a new shell for the fzf colours")
  { _want ghostty || _want monospace || _want hinting; } && lines+=("restart Ghostty / Foot windows for SF Mono + slight hinting")
  _want fontconfig && lines+=("relaunch running GTK / Qt / Chromium / Chrome / Electron apps for the SF autohint")
  _want theme && lines+=(
    "light theme:  omarchy theme set omarchy-cllpse-theme-light"
    "boot splash / login screen (needs sudo, not run by this script):"
    "    omarchy plymouth set by theme omarchy-cllpse-theme-dark   # or -light")
  _want chromium-policy && lines+=(
    "the spellcheck/translate/password/autofill/Print/Cast/QR policy (9)"
    "  already refreshed live if Chromium was running — no relaunch needed")
  _want chromium-theme && lines+=(
    "Chromium's theme extension (9b) follows every theme set from now on;"
    "  the light/dark swap is live, a changed colors.toml lands on restart")
  _want keyd && lines+=(
    "Figma's Cmd+click / Cmd+scroll / Ctrl+C (eyedropper) work now — the focus"
    "  hook reaches keyd through newgrp until a reboot gives the session the"
    "  group (the systemd user manager outlives a logout; only a reboot reseeds it).")
  _want btrfs && lines+=(
    "Btrfs zstd:1 (11) applies to NEW writes only — existing extents keep"
    "  the level they were written at, and defragmenting to rewrite them"
    "  would unshare Snapper's snapshot extents, so it is not done here")
  if _want ryzen; then
    lines+=("CPU power limits (10) are live now and reapplied at boot and on resume;"
            "  systemctl status ryzen-tdp, values in /etc/default/ryzen-tdp")
  elif (( full )); then
    lines+=("CPU power limits (10) are opt-in and were not part of this run:"
            "  apply.sh ryzen")
  fi
  if _want dsc; then
    lines+=("the TV's DSC bit rate (10b) is set now and again at every boot;"
            "  sudo cllpse-dsc-bpp status, values in /etc/default/cllpse-dsc")
  elif (( full )); then
    lines+=("the TV's DSC bit rate (10b) is opt-in and was not part of this run:"
            "  apply.sh dsc")
  fi
  (( ${#lines[@]} )) || return 0
  echo
  say "Done. Follow-ups:"
  local l
  for l in "${lines[@]}"; do
    if [[ $l == ' '* ]]; then echo "    $l"; else echo "    • $l"; fi
  done

}

# The look-and-feel subset: the steps that change how the desktop LOOKS.
# Named explicitly rather than inferred from a label, so it can be audited --
# and validated against STEPS at startup, because a typo here would silently
# drop a step from the set rather than fail.
#
# In: fonts and their hinting, the theme itself, Hyprland's decoration (the
# rounding, borders and blur), the bar, the menu's app icons, and the per-app
# theming that makes terminal tools follow the palette.
#
# `hypr` is in as a whole even though the same fenced snippets also carry
# keybinds, the allowlist and mouse tuning: the decoration cannot be taken
# without them.
#
# `bash` is out. Its fenced block is shell aliases, and --look rewriting
# ~/.bashrc was the bug eddcac7 took it out for (bc584ed had put it in, an hour
# earlier, with a paragraph here arguing for it that outlived it until
# 2026-11-13). Its two palette parts follow a theme change without it:
# FZF_DEFAULT_OPTS is read out of the active colors.toml by every new shell, and
# LS_COLORS points lsd at ANSI slots the terminal repaints.
#
# Out: anything not about appearance -- keyboard layout (xkb), `git` (the pager,
# not a palette), session env, the launcher entries, the repair hook, input
# remapping (keyd), which file manager the desktop asks for (flea), the
# Twister's firmware (twister), where
# TorrentTUI saves (torrenttui; its config pins the ANSI theme too, but
# the download folder is the point), and
# everything needing sudo or the network. Also out, and
# deliberately: `display`, which is a hardware preference rather than a theme
# and can resize everything on screen; and `chromium-user`, whose neutral UI is
# appearance but which also sets page zoom and the device scale factor.
LOOKNFEEL=(
  fonts fontconfig monospace gtk-fonts hinting ghostty gtk-buttons
  hypr
  bat lazygit lsd yazi lazydocker gh-dash starship cursor vscode hunk ytm t3code orca superset superset-theme herdr
  icons omarchy theme
)
# state rides along for the same reason it does with a ticked selection:
# revert.sh needs what the machine had before, recorded on the first run that
# changes anything.
_look_ids() { printf '%s\n' state "${LOOKNFEEL[@]}"; }

# id|note|label|action|needs — execution order, and the menu's order.
STEPS=(
  "bar|optin|Reset the top bar to the declared layout|run:omarchy --bar-only|"
  "figma|optin|Install or update Figma Desktop (network, opt-in)|run:figma --no-apply|applications"
  "state||Record the pre-existing font and theme, for revert.sh|fn:step_state|"
  "symlinks||Symlink both themes + both plugins (switcher, supermenu)|fn:step_symlinks|"
  "fonts||SF + Comic Code fonts|run:fonts|"
  "fontconfig||fontconfig drop-ins (UI font, SF autohint)|run:fontconfig|"
  "monospace||Point monospace at SF Mono (omarchy font set)|fn:step_monospace|fonts,state"
  "gtk-fonts||Point GTK / GNOME apps at SF Pro / SF Mono|fn:step_gtk_fonts|fonts"
  "hinting||Font hinting -> the default, slight (GTK/GNOME side)|fn:step_hinting|"
  "ghostty||Ghostty font, prefs + unfocused-cursor shader|run:ghostty|"
  "gtk-buttons||Strip GTK window buttons|fn:step_gtk_buttons|"
  "xkb||Danish letters on the Preonic M0 layer|run:xkb|"
  "hypr||Hyprland env, decoration, binds, input + keybind allowlist|run:hypr|"
  "display||Display scaling + text size|run:display|"
  "bat||bat|run:bat|"
  "lazygit||lazygit|run:lazygit|"
  "lsd||lsd|run:lsd|"
  "yazi||yazi|run:yazi|"
  "lazydocker||lazydocker|run:lazydocker|"
  "gh-dash||gh-dash|run:gh-dash|"
  "starship||starship|run:starship|"
  "cursor||Cursor|run:cursor|"
  "vscode||VS Code: Cursor's settings + chrome|run:cursor vscode|"
  "pi||Pi agent: OpenRouter auto-router|run:pi|"
  "hunk||hunk|run:hunk|"
  "ytm||ytm-player|run:ytm|"
  "t3code||T3 Code: every colour from the theme|run:t3code|"
  "orca||Orca: both palettes as Warp themes to import|run:orca|"
  "superset||Superset: no opaque square behind README-type icons|run:superset|"
  "superset-theme||Superset: both palettes as its light/dark themes|run:superset-theme|"
  "superset-hotkeys||Superset: 75 shortcuts unassigned (needs Superset closed)|run:superset-hotkeys|"
  "herdr||Herdr: both palettes as its light/dark themes, no accent border on the focused pane|run:herdr|"
  "herdr-keys||Herdr: the keys dialog's three chords unbound|run:herdr keys|"
  "herdr-over9k||Herdr: the over9k sidebar and Timeline (vendored mods), its main-over9k layout and keys|run:herdr over9k|"
  "bash||bash aliases + fzf|run:bash|"
  "git||git diff through hunk|run:git|"
  "torrenttui||TorrentTUI: download folder + ANSI theme|run:torrenttui|"
  "environment.d||Session environment drop-ins|run:environment.d|"
  "chromium-user||Chromium flags, zoom, neutral UI|run:chromium user|"
  "font-flags||Chrome + Electron apps: fontconfig's hinting back|run:font-flags|"
  "applications||Launcher entries: Figma Desktop, T3 Code's class|run:applications|"
  "icons||App icons for the menu|run:icons|"
  "hooks||Post-update repair hook|run:hooks|"
  "omarchy||Omarchy shell.json, dock off|run:omarchy|symlinks"
  "tailscale||Tailscale SSH — no sshd, no open port|run:tailscale|"
  "flea||Flea: default file manager + file dialogs, SUPER+ALT+SPACE|run:flea|hypr"
  "brwsr|optin|brwsr: install or update, make it the default browser, its Omarchy menu row (network)|run:brwsr|"
  "twister|optin|Midi Fighter Twister: top-left push cycles its LED colour (custom firmware)|run:twister|"
  "theme||Apply the theme|fn:step_theme|symlinks,state"
  "keyd|sudo|keyd: Figma modifier remap (sudo)|run:keyd|hypr"
  "hypr-reload|auto|hyprctl reload|fn:step_hypr_reload|"
  "chromium-policy|sudo|Chromium managed policy (sudo)|run:chromium policy|"
  "chromium-theme|sudo|Chromium theme extension, light/dark on theme set (sudo)|run:chromium-theme|"
  "ryzen|optin|CPU power limits (sudo)|run:ryzen|"
  "dsc|optin|DSC bit rate on the TV's link (sudo)|run:dsc|"
  "btrfs|sudo|Btrfs compression level (sudo)|fn:step_btrfs|"
)

# ── selection ────────────────────────────────────────────────────────────────
# Running everything stays the default when there is no terminal to ask at, so
# `figma/figma.sh` and any other caller keep working unchanged. With a
# terminal and no arguments you get the picker, whose first entry is Everything.

_ids()   { printf '%s\n' "${STEPS[@]}" | cut -d'|' -f1; }
# What a bare --all runs: everything except the opt-in steps. figma and brwsr
# reach the NETWORK and install an application, which apply.sh otherwise never
# does -- and figma.sh finishes by calling `apply.sh --all` itself, so having
# it in --all would recurse. brwsr also takes the default browser, which a
# full run should not move behind anyone's back. ryzen writes the CPU's power limits: a thermal
# decision for one machine, made by asking for it rather than swept up in a
# full run (figma.sh's included). dsc is the same kind of decision for one
# display: a compression rate past what its adapter states it can decode.
_auto_ids() { printf '%s\n' "${STEPS[@]}" | awk -F'|' '$2!="optin"{print $1}'; }

_validate_look() {
  local id bad=()
  for id in "${LOOKNFEEL[@]}"; do _ids | grep -qxF -- "$id" || bad+=("$id"); done
  (( ${#bad[@]} == 0 )) || { printf 'apply.sh: LOOKNFEEL names unknown step(s): %s\n' "${bad[*]}" >&2; exit 3; }
}
_validate_look

usage() {
  cat <<EOF
Apply the cllpse-macos theme + the system overrides it needs. Idempotent.

  apply.sh                 pick what to run (everything, if there is no terminal)
  apply.sh bar             reset the top bar to the declared layout, and nothing else
  apply.sh --all           run everything, no prompt
  apply.sh --look          only the look-and-feel steps
  apply.sh <id> [<id>…]    run only these, in the canonical order
  apply.sh --list          show every id
  apply.sh --help          this

Ids are listed by --list, with whatever each one needs. Prerequisites are
added automatically and announced. Six steps need sudo and are marked; skip
those and the run needs no password at all.
EOF
}

list_steps() {
  printf '  %-18s %-5s %-12s %s\n' "ID" "NOTE" "NEEDS" "WHAT"
  local s; for s in "${STEPS[@]}"; do
    IFS='|' read -r id sudo label _ needs <<<"$s"
    printf '  %-18s %-5s %-12s %s\n' "$id" "$sudo" "$needs" "$label"
  done
}

# gum reads its colours from GUM_* in the environment, and Omarchy puts them
# there with hl.env from the theme's generated gum_env.lua -- at SESSION START.
# They are therefore whatever theme was active at login: switch theme afterwards
# and every gum menu keeps the old palette, because you cannot change the
# environment of a process that is already running. Black-on-white under a dark
# theme is exactly that, and it looks fine to anyone who logged in on light.
#
# So read the live file rather than trusting what we inherited. Same source
# Omarchy uses, just resolved now instead of at login, which also means the
# picker follows a theme switch with no relogin.
_load_gum_theme() {
  local f="$HOME/.local/state/omarchy/current/theme/gum_env.lua" k v
  [[ -r $f ]] || return 0
  while IFS='=' read -r k v; do
    [[ -n $k ]] && export "$k=$v"
  done < <(sed -n 's/^[[:space:]]*hl\.env("\([A-Z_0-9]*\)",[[:space:]]*"\([^"]*\)").*/\1=\2/p' "$f")
}

# Menu, in two stages.
#
# Stage one is a SINGLE choice, so Enter acts on whatever is highlighted with no
# Space needed. Stage two is the multi-select, reached only by asking for it.
# One flat list cannot express this: "run everything" has to win over anything
# else ticked beside it, so as a checkbox it either short-circuits the rest or
# is itself ignored.
#
# Both stages emit STEP IDS on stdout, never labels, so the caller does no
# string matching on what the user saw.
choose_steps() {
  _load_gum_theme
  # BAR is first because it is the cheapest and most repeated thing here: the
  # bar is drag-reorderable with no setting to disable it (see omarchy/README.md
  # (5)), so knocking a widget out of place is a thing that just happens, and
  # the fix should be the entry your hand is already on. It writes bar.layout
  # and bar.centerAnchor and nothing else -- no sudo, no theme-set, no restart.
  local BAR="Reset the top bar to the declared layout"
  local LOOK="Look and feel only (fonts, theme, decoration)"
  local EVERY="Run everything" FIGMA="Install or update Figma Desktop" PICK="Choose specific steps…"
  local top

  if command -v gum >/dev/null 2>&1; then
    top=$(gum choose --header "What would you like to do?" "$BAR" "$LOOK" "$FIGMA" "$EVERY" "$PICK" || true)
  else
    printf '  1) %s\n  2) %s\n  3) %s\n  4) %s\n  5) %s\n' "$BAR" "$LOOK" "$FIGMA" "$EVERY" "$PICK" >&2
    local n; read -rp "> " n || true
    case "$n" in 1) top="$BAR" ;; 2) top="$LOOK" ;; 3) top="$FIGMA" ;; 4) top="$EVERY" ;; 5) top="$PICK" ;; *) top="" ;; esac
  fi

  case "$top" in
    "$BAR")   printf 'bar\n'; return 0 ;;
    "$LOOK")  _look_ids; return 0 ;;
    "$EVERY") _auto_ids; return 0 ;;
    "$FIGMA") printf 'figma\n'; return 0 ;;
    "$PICK")  ;;
    *)        return 0 ;;   # cancelled
  esac

  # Stage two: tick as many as you like. The list is everything --all would run,
  # plus twister, brwsr, ryzen and dsc. bar and figma are not in it, both having
  # had their own entry above; the other four are opt-in too but have no entry
  # of their own, so this is where they are opted into. That is why the filter names bar and
  # figma rather than skipping every `optin` step -- a new top-level entry has
  # to be added to it.
  local menu=() s id note label
  for s in "${STEPS[@]}"; do
    IFS='|' read -r id note label _ _ <<<"$s"
    [[ $note == auto || $id == bar || $id == figma ]] && continue
    # A label that already says it ("… (sudo)") does not get the note again.
    [[ $label == *"($note)" ]] && note=
    menu+=("$(printf '%-18s %s%s' "$id" "$label" "${note:+  ($note)}")")
  done

  local picked=()
  if command -v gum >/dev/null 2>&1; then
    # Explicit prefixes: the defaults are easy to miss, and with nothing
    # visibly ticked a multi-select reads as a single-choice list.
    mapfile -t picked < <(gum choose --no-limit --height 20 \
      --cursor-prefix "☐ " --unselected-prefix "☐ " --selected-prefix "☑ " \
      --header "Tick as many as you like — SPACE toggles, ENTER runs the batch. Order is fixed." \
      "${menu[@]}" || true)
  else
    local i=1 m
    for m in "${menu[@]}"; do printf '  %2d) %s\n' "$i" "$m" >&2; i=$((i+1)); done
    local reply; read -rp "numbers, space-separated > " reply || true
    for n in $reply; do
      [[ $n =~ ^[0-9]+$ ]] && (( n >= 1 && n <= ${#menu[@]} )) && picked+=("${menu[$((n-1))]}")
    done
  fi

  (( ${#picked[@]} )) || return 0
  local p
  for p in "${picked[@]}"; do
    [[ -n ${p// } ]] || continue
    printf '%s\n' "${p%% *}"
  done
  # Recording what the machine had BEFORE is only useful if it happens on the
  # first run that changes anything, so it rides along with any selection rather
  # than being something you have to remember to tick.
  printf 'state\n'
}

SELECTED=()
case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  -l|--list) list_steps; exit 0 ;;
  -a|--all|--look)
    # Alone: `--look bat` ran the look set and dropped bat without a word.
    (( $# == 1 )) || { printf '%s takes no step ids; run those on their own\n' "$1" >&2; exit 2; }
    if [[ $1 == --look ]]; then mapfile -t SELECTED < <(_look_ids); else mapfile -t SELECTED < <(_auto_ids); fi
    ;;
  "")
    if [[ -t 0 && -t 1 ]]; then
      mapfile -t SELECTED < <(choose_steps)
      (( ${#SELECTED[@]} )) || { say "nothing selected — nothing to do"; exit 0; }
    else
      mapfile -t SELECTED < <(_auto_ids)
    fi
    ;;
  -*) printf 'unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  *)
    for a in "$@"; do
      [[ $a == -* ]] && { printf 'options come first and alone: %s\n' "$a" >&2; exit 2; }
      if _ids | grep -qxF -- "$a"; then SELECTED+=("$a")
      else printf 'unknown id: %s (see --list)\n' "$a" >&2; exit 2; fi
    done
    ;;
esac

# ── prerequisites ────────────────────────────────────────────────────────────
# Some steps are inert or actively wrong without another one. `monospace` points
# the monospace font at a family `fonts` installs, so on its own it names a font
# that is not there. `theme` asks Omarchy to set a theme `symlinks` puts in
# place. `omarchy` enables a plugin id whose directory is that same symlink.
# `keyd` defines the figma:C and figma_ctrl:C layers that hypr's
# macos-shortcuts.lua actually binds. `flea` binds SUPER+ALT+SPACE in a block
# that only survives if it lands after the `keybinds` block `hypr` writes.
# `figma` installs the app whose launcher entry `applications` corrects, which
# is why figma.sh normally calls apply.sh itself. `monospace` and `theme` also
# need `state`: they change the font and the theme revert.sh puts back, and the
# checklist, --look and --all all record those first, but `apply.sh theme` on
# its own did not until 2026-11-12, so revert had nothing to put back.
#
# Rather than refuse a selection, pull the missing ones in and say so. The loop
# repeats because a prerequisite can have its own.
_needs_of() { printf '%s\n' "${STEPS[@]}" | awk -F'|' -v k="$1" '$1==k{print $5}' | tr ',' '\n'; }
_want() { local x; for x in "${SELECTED[@]}"; do [[ $x == "$1" ]] && return 0; done; return 1; }
# Every step --all would pick is selected: a full run, however it was asked for.
# The checks below compared the selection with ${#STEPS[@]}, which --all never
# matched, since it leaves the five opt-in steps out (until 2026-11-13).
_full_run() { local id; while IFS= read -r id; do _want "$id" || return 1; done < <(_auto_ids); }

_expand_needs() {
  local added=1 id n
  while (( added )); do
    added=0
    for id in "${SELECTED[@]}"; do
      while read -r n; do
        [[ -n $n ]] || continue
        _want "$n" && continue
        SELECTED+=("$n"); skip "also running $n — $id needs it"; added=1
      done < <(_needs_of "$id")
    done
  done
  # Explicit: the loop's status is whatever its last command left behind, and a
  # bare call under `set -e` would make that the script's fate.
  return 0
}
# Dedupe before expanding. The menu appends `state` unconditionally and you may
# also have ticked it; `apply.sh bat bat` is the same shape. The run loop is
# membership-based so duplicates were harmless, but they made the selection
# misleading to read.
_dedupe() {
  local seen=() x y dup
  for x in "${SELECTED[@]}"; do
    dup=0; for y in "${seen[@]}"; do [[ $x == "$y" ]] && { dup=1; break; }; done
    (( dup )) || seen+=("$x")
  done
  SELECTED=("${seen[@]}")
}
# hypr-reload is not something to choose -- it is how a partial run LANDS.
# A full run already has it in canonical order; a partial one would otherwise
# leave the decoration, binds and input tuning sitting in the config unread.
# Appended after selection so it is never ticked, never forgotten, and still
# runs in its canonical position (last, after keyd) rather than where it was
# added.
#
# Only a run that includes a step writing something Hyprland reads needs it:
# the hypr config blocks (hypr), Flea's binds (flea), the monitor scale
# (display), the keyboard layout file (xkb), keyd's restart the focus handler
# has to be re-seeded against (keyd), and the theme's own hyprland.lua (theme).
# Until 2026-11-13 this was the other way round, a list of the two steps that
# needed NO reload (bar and tailscale), so every other single step reloaded:
# `apply.sh ryzen`, `dsc`, `pi`, `chromium-policy` and the rest rebuilt the
# whole Lua state for nothing, and each reload wiped any live `hyprctl eval`
# preview. Listed by id rather than inferred, so adding one is a deliberate act.
# The needs are expanded after this, but every step that needs one of these
# (flea and keyd need hypr) is on the list itself.
HYPR_RELOAD=(hypr flea display xkb keyd theme)
_touches_hypr() {
  local x y
  for x in "${SELECTED[@]}"; do
    for y in "${HYPR_RELOAD[@]}"; do [[ $x == "$y" ]] && return 0; done
  done
  return 1
}
if (( ${#SELECTED[@]} )) && ! _full_run && _touches_hypr; then
  SELECTED+=(hypr-reload)
fi

_dedupe
_expand_needs
_dedupe

# ── run ──────────────────────────────────────────────────────────────────────
# Always in STEPS order, never the order they were picked in: several steps only
# work after an earlier one (8c reloads Hyprland against the keyd 8b restarted),
# and letting a menu reorder them would be a silent way to break a run.
# Say what the batch is before running it, in the order it will run, so a
# multi-select that was misread is obvious before anything is written.
if ! _full_run; then
  _plan=()
  for s in "${STEPS[@]}"; do
    IFS='|' read -r id _ _ _ _ <<<"$s"
    _want "$id" && _plan+=("$id")
  done
  say "running ${#_plan[@]} step(s): ${_plan[*]}"
fi

# A step that fails ends the run where it stands, and on its own that is
# silent: from 2026-10-16 to 24 every full run stopped after step 7e, before the
# theme and all six sudo steps, and the only sign was that it no longer asked
# for a password. So name the step, and what it left unrun. A trap rather than
# `|| report` on the call: inside an `if` or `||`, set -e is off for the whole
# of an inline step, and those rely on it.
_current=""
_report_stop() {
  local rc=$? s id after=0 rest=()
  [[ -n $_current ]] && (( rc != 0 )) || return 0
  for s in "${STEPS[@]}"; do
    IFS='|' read -r id _ _ _ _ <<<"$s"
    (( after )) && _want "$id" && rest+=("$id")
    [[ $id == "$_current" ]] && after=1
  done
  printf '\033[31m✗\033[0m %s\n' "step $_current exited $rc — the run stopped there" >&2
  (( ${#rest[@]} )) && printf '  %s\n' "not run: ${rest[*]}" >&2
  printf '  %s\n' "re-run it alone to see why: apply.sh $_current" >&2
}
trap _report_stop EXIT

_ran=0
for s in "${STEPS[@]}"; do
  IFS='|' read -r id sudo label action needs <<<"$s"
  _want "$id" || continue
  _current=$id
  case "$action" in
    fn:*)  "${action#fn:}" ;;
    run:*) run ${action#run:} ;;
  esac
  _ran=$((_ran+1))
done
_current=""
_full_run || say "ran $_ran of ${#STEPS[@]} steps"
_followups
