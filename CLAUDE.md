# omarchy-cllpse-macos

Two Omarchy 4.5 themes reproducing the macOS appearance, plus machine-level
overrides and two plugins: a window switcher and a launcher. The work is on
`main`; the `quattro` and `master` branches this file once named are gone.

**Both plugins are submodules:** `omarchy-cllpse-plugin-switcher/` →
[cllpse/omarchy-cllpse-plugin-switcher](https://github.com/cllpse/omarchy-cllpse-plugin-switcher),
and `omarchy-cllpse-plugin-supermenu/` (SUPER+SPACE) →
[cllpse/omarchy-cllpse-plugin-supermenu](https://github.com/cllpse/omarchy-cllpse-plugin-supermenu).
Clone with `--recurse-submodules`. Edits to `Hud.qml` or `Supermenu.qml` require
commits in that repo plus a submodule pointer bump here — two commits, not one.

Start with [`README.md`](README.md) for repo layout,
[`overrides/README.md`](overrides/README.md) for what `apply.sh` touches,
and [`reference/BUILD.md`](reference/BUILD.md) for the colour spec.

**Before editing anything, read [`AGENTS.md`](AGENTS.md) for task patterns.**

---

## Mechanics that silently break

### Themes and the live desktop

**`omarchy theme set` copies, it does not symlink.** It runs
`cp -r ~/.config/omarchy/themes/<name>/* ~/.local/state/omarchy/current/theme/`.
Editing a theme folder changes nothing until a theme-set re-runs. Symlinks
inside a theme folder are copied as symlinks and relative links pointing
outside the folder break. Keep real files in `backgrounds/`.

### Hyprland config load order

`default.hypr.omarchy` → `default/hypr/looknfeel.lua` → `input.lua` →
`windows.lua` → **theme's `hyprland.lua`** → user files
(`hypr/monitors|input|bindings|looknfeel|autostart`) →
`default.hypr.toggles` (`~/.local/state/omarchy/toggles/hypr/*.lua`). Our
overrides live in the user files and beat everything before them, but not
the toggles: Omarchy 4.6's glassy ones (`dock-glassy`, switched on by the
2026-12-07 update and gone the same day with the dock, below; `bar-glassy`,
`window-glassy`) run `default/hypr/glass.lua`, which sets a blur of its own,
4/2 at brightness 0.75. From that update until
the fix, the unfocused window blurred through Omarchy's settings. What must beat a toggle goes in
`hyprland-env.lua`, whose block ends `hyprland.lua` after the toggles: the
keyboard layout, and the blur again (the global `cllpse_macos_blur`, defined
in `looknfeel-decoration.lua`), and the floating-window titlebars Omarchy
4.6 switches on from `workspace-modes.lua` inside `default.hypr.toggles`
(`plugin.hyprbars.enabled = false`, guarded on the plugin being loaded; since
2026-12-08), and the shadows the same file gives floating-workspace windows
(since 2026-12-12: `shadow.enabled` stays true, so its runtime
`set_up_floating()` skips adding its rules, and a `.*` rule sets `no_shadow`
after the load-time ones). A toggle applies through a full reload, so
that order holds. Probe: `hyprctl getoption decoration:blur:passes` reads 5;
`hyprctl getoption plugin:hyprbars:enabled` reads false; `hyprctl getprop
address:<floating window> no_shadow` reads true.

### A blurred layer costs blur on every frame that touches it, seen or not

Hyprland re-runs a layer's blur on every frame whose damage reaches the
layer's box, including where `ignore_alpha` leaves nothing drawn. The window
switcher is a full-screen layer, so every redraw of it (the fade, the
highlight moving) pays for each blurred layer on screen. Omarchy 4.6's dock on
`hidden` (auto-hide) stays mapped while tucked, an invisible 3840x311 strip
that `dock-glassy` blurred: with the switcher open, 27% of frames missed their
vblank at 165 Hz; with the dock off, 2%; with blur off, 0-1% (2026-12-07). Only
`visibility = off` unmaps the layer, so `apply.sh omarchy` turns the dock off
through `omarchy dock visibility off`, which drops the toggle too. Omarchy's
notifications canvas is the same shape (always mapped, 873x2160 down the right
edge, opaque cards), so it left our layer blur rule that day: a stand-in strip
under the rule took the open switcher from 7-12% to 28-29% late frames. On
2026-12-08 the rest of that rule was commented out: every surface in it is
opaque, and all but the bar are full-screen layers, so the volume OSD stepping
ran at 82 fps with every frame late in it against 165 out of it. A layer under a
blur rule takes the cached blur only with `xray = true`. A new always-mapped
or full-screen layer under a blur rule is the same cost again: check
`hyprctl layers` after a bump. What is left (2.4% late) the switcher keeps: a
card-sized surface would bound its repaints, and was weighed and left for
those two points (`reference/window-switcher-notes.md`, *Look*). Probe: `hyprctl layers -j | jq -r
'.[].levels[][].namespace' | grep -c omarchy-dock` prints 0. See
`overrides/omarchy/README.md`, section 7.

### Window opacity works through a tag

Omarchy 4.5 (here since 2026-11-06) made transparency **opt-in**: `windows.lua`
gives only terminals, a few named apps and the `transparent` hotkey tag
`o.transparent_window()`, which sets `0.985 0.96` and tags the window
`+transparent-window`. Everything else is opaque and no per-app file strips
anything anymore. (4.0.x tagged every window `+default-opacity`, let the files
under `default/hypr/apps/` strip it from what must stay opaque, then applied
the opacity to the rest.) `looknfeel-decoration.lua` rebuilds that shape under
Omarchy's tag: `.*` gets `+transparent-window`, the 4.0.x exclusions (DaVinci
Resolve, PiP, webcam overlay, Steam, QEMU, RetroArch, YouTube/Zoom web apps),
Omarchy 4.6's `game` tag and Figma are untagged, and `opacity = "1.0 0.875"` goes on the tag. Omarchy's
own tag, so Settings ▸ Appearance ▸ Window Opacity's "opaque" still reaches
every window. The upgrade left the old tag match matching nothing from
2026-11-06 to 09; a bump that renames the tag does it again. Probe:
`hyprctl clients -j | jq '.[] | {class, tags}'` — every window but the
exclusions lists `transparent-window*`.

**Never a bare `.*` opacity rule.** It dims the exclusions and sits beyond the
toggle's reach. Figma Desktop: `.*[Ff]igma.*` against the class (live class is
lowercase `figma-desktop`), untagged and pinned to `1 1`.

**Every tag-matched rule here carries `class = ".*"` too.** A title or class
change re-runs just the rules matching on those, plus those whose effect it
reset, and an opacity remembers only the match properties of the rule that set
it last (`CWindowRuleApplicator::propertiesChanged`, Hyprland 0.57.2). The
`.*` tag rule is class-matched, so it re-tags in that pass, and a tag-only rule
sits it out: Omarchy's class rule for Files, Nautilus, 1Password and Omawrite
(`0.985 0.96`) won from their first title change until 2026-12-10, and a
tag-only `game` exclusion left a game window tagged. Probe: on a window whose
title has changed, `hyprctl getprop address:<addr> opacity_inactive` reads
0.875, or 1 for an exclusion.

Omarchy 4.6's **Glassy** (the third Window Opacity choice, toggle
`window-glassy`) *is* a bare `.*` rule, `0.75 0.75`, loaded after our files,
and it blurs eleven shell layers. `hyprland-env.lua` comes after it: every
window without `transparent-window` and every `video-playing` one back to
`1 1`, blur off on the ten layers that are not the bar (all full-screen or
always mapped and opaque, the 82 fps OSD shape above). Ordinary windows take
Glassy's 0.75. Verified on hidden probe windows under a stand-in rule; Glassy
itself never switched on here (it also edits theme files and `gtk.css`).

A window showing a playing video gets a `video-playing` tag at runtime (`1 1`),
set by a Lua checker in `looknfeel-decoration.lua` from Hyprland's
idle-inhibit flag; Hyprland has no event for that flag. Probe:
`hyprctl clients -j | jq '.[] | {class, inhibitingIdle, tags}'`.

### GTK 4.24 opts every GTK4 window out of blur

GTK 4.24 attaches an `ext-background-effect-v1` object to every surface and
sends an empty blur region unless a widget has `backdrop-filter: blur()`.
Hyprland 0.56 and 0.57.2 (`CWindow::shouldBlur`, re-read 2026-12-10) obey
that object ahead of `decoration:blur` and every window rule, so an empty
region means no blur. Changing the blur settings does nothing. Chromium and Electron don't use the protocol. `hyprland-env.lua` sets
`GDK_WAYLAND_DISABLE=ext_background_effect_manager_v1` so GTK never binds it.
It is read when a process starts, so a running Ghostty keeps blur off until its
last window closes. Re-check Hyprland's `shouldBlur` on a bump: if it falls back
to the config on an empty region, the variable can go. Probe:
`tr '\0' '\n' < /proc/$(pgrep -xo ghostty)/environ | grep GDK_WAYLAND_DISABLE`

### Generated files (never commit)

`btop.theme`, `hyprland.lua`, `vscode-theme.json`, `neovim.lua`, and terminal
colour files are produced from `colors.toml` on every theme-set. Omarchy strips
`.lua` from git-cloned themes; our themes are symlinked so nothing is stripped.

### App icons

The Omarchy menu draws app rows as a plain `Image` with no recolouring
(`plugins/menu/Menu.qml:1532` on 4.5). Vendor logos stay full-colour.

`AppLibrary.iconSource()` consults its own index before the themed lookup, so
`icon-theme` barely matters for apps. `$HOME/.icons` is the **first directory
scanned**, so a file dropped there outranks every installed theme. We use this
for our drop-in icon sets (`~/.icons/cllpse-flat/` and `cllpse-color/`).

The switcher reads four icon sources; the optional `~/.icons/cllpse-flat/apps/`
is one of them. See `overrides/icons/AGENTS.md`.

### Superset's Changes-tree icons are patched inside its `app.asar`

Its sprite builder strips each Material SVG's root tag, so seven icons whose
root is `fill="none"` (`readme`, `changelog`, `diff`, `log`, `lib`, `document`,
`settings`) inherit the row's status colour for a stray `<path d="M0 0h24v24H0z"/>`
and draw an opaque square. `apply.sh superset` swaps that path for a
same-length XML comment (14 places, no repack); `revert.sh` swaps it back. An
app update replaces the asar and the square returns: run the step again. Never
patch it in place, a running Superset reads the file by offset. Probe:
`npx @electron/asar extract-file ~/Applications/superset/resources/app.asar dist/renderer/file-icons/readme.svg`
See `overrides/superset/README.md`.

### Superset's shortcuts are unassigned in its localStorage, which needs the app closed

`apply.sh superset-hotkeys` writes a `null` for each id in
`overrides/superset-hotkeys/unbound.txt` (75) into the `hotkey-overrides` key of
`~/.config/Superset/Partitions/superset/Local Storage/leveldb`, what Backspace in
Settings ▸ Keyboard writes. A running app holds the store's lock and writes its
state back on exit, so the step skips and says so until Superset is quit. `pgrep`
cannot tell: its pty daemon and host service keep the name `superset` after the
window is gone, so the leveldb lock is the test. A shortcut Superset ships
unbound on Linux (the four Focus Pane ones) has no chord to remove. Probe:
`ls ~/.config/Superset/Partitions/superset/"Local Storage"/leveldb`, then the
writer's own dump in `overrides/superset-hotkeys/README.md`. See that README.

### SF ships unhinted; hinting reaches it only through the autohinter

Apple's SF Pro and SF Mono carry no hints at all, so for these CFF fonts
`hintslight` and `hintnone` render identically. `99-cllpse-macos-autohint.conf`
forces FreeType's autohinter for the three SF families. Qt Quick takes it only
because `QML_DISABLE_DISTANCEFIELD=1` (`hyprland-env.lua`) replaces its
distance-field text. Chromium and Electron above device scale 1 set hinting to
none themselves, unless started with `--disable-font-subpixel-positioning`:
`chromium-flags.conf`, `overrides/font-flags/` (Chrome, Electron apps) and
`figma.sh` (Figma's launcher) add it. Hinting a TTF build (`ttfautohint`) does nothing at slight:
FreeType autohints TrueType there regardless. Probe:
`fc-match -v 'SFProText Nerd Font Propo' | grep autohint`. See
`overrides/fontconfig/README.md`.

### Files is Omarchy's, and a user `portals.conf` hides its file dialogs

Omarchy 4.6's Files (`folio`) opens folders (its packaged `mimeapps.list`),
answers "Show in folder" (its D-Bus service) and Open/Save dialogs
(`FileChooser=folio;gtk` in `~/.config/xdg-desktop-portal/hyprland-portals.conf`).
Nothing here configures it. Its SUPER+SHIFT+F is our Cmd+Shift+F forward, so
`macos-shortcuts.lua` opens it on SUPER+ALT+SPACE. xdg-desktop-portal takes its
whole config from the first file it finds, `~/.config` first, and Omarchy's
migrations skip installing theirs when a `portals.conf` is there: Flea's (the
file manager, and `apply.sh flea`, until 2026-12-09) left this machine without
the Files chooser and the keyring Secret portal. A user-level
`mimeapps.list` line or `dbus-1/services/` file shadows Files the same way.
Probe: `ls ~/.config/xdg-desktop-portal/` lists only `hyprland-portals.conf`,
and `xdg-mime query default inode/directory` prints `folio.desktop`.

### The Twister runs a custom firmware; its EEPROM resets on a layout change

The Midi Fighter Twister carries a build of DJ TechTools' open-source firmware
(`overrides/twister/`, since 2026-11-02): the 2026-08-24 source plus two
switch actions, *colour cycle* (9, a palette per press) and *colour toggle*
(10, by its first name: a press plays a two-second animation, every third one
a colour shift across all sixteen LEDs), and a 16th config
field, *colour from rotation* (SysEx tag 25, bit 7 of the active-colour EEPROM
byte), and *standalone mode*: with no USB host after 1 s the firmware
enables itself as the configuration event would, so the unit runs on a power
bank (stock stays dark). The six side buttons are dead by design, and the
unit boots into the last selected bank (EEPROM 0x0012), bank 4, where
rotation plus the animation push run on all sixteen with blended-bar
indicators; changing bank now takes a host CC 0-3 on channel 4.
The ring is eleven white LEDs plus one red/blue LED at 12 o'clock, so a dot
cannot take the RGB LED's colour; that one LED carries the colour's red and
blue shares instead (green goes dark). The stock nine
have no colour cycle, and the device gives no way to ask which bank is showing
or what colour an LED has (SysEx pulls return EEPROM only). Flashing the 2026
source over the 2019 firmware **factory-reset every setting once**
(`eeprom_init` checks a layout-version byte); `twister.sh flash` backs up and
replays for that. Every per-encoder SysEx push darkens the whole unit until a
global-settings push (its confirmation animation is what re-enables the LED
drivers), so `twister-sysex` ends `set-action` and `restore` with one. Never
`amidi` for anything that must work beside Chrome's
Web MIDI: rawmidi is exclusive and turns `Device or resource busy` the moment a
browser subscribes; `twister-sysex` uses the sequencer. The firmware's identity
check is the device inquiry, not the USB id, which the build keeps. Probe:
`overrides/twister/twister-sysex version` (2026-08-24 = ours) and
`overrides/twister/twister.sh` (status). See `overrides/twister/README.md`.

### Chromium's theme is a policy-forced extension, swapped on theme set

Not Omarchy's `BrowserThemeColor` seed: `zz-cllpse-macos-theme.json` masks it
(the policy file that sorts last wins a key) and installs a light and a dark
theme CRX from `/usr/local/share/cllpse-macos/chromium-theme/`, plus a forced
switcher extension that enables the one named in its `3rdparty` policy. The
theme-set hook rewrites that mode through a passwordless, root-owned writer
(`apply.sh chromium-theme`, step 9b). Never flip a theme's
`installation_mode` to switch: forced and optional are different install
locations, so Chromium reinstalls both, raises the "Installed theme" bar and
applies whichever installed last. A `colors.toml` change needs that step again (repack
plus sudo). Applying any extension theme deletes `browser.theme.user_color2` /
`is_grayscale2` / `color_variant2`, so the blue menu separators and omnibox
selection (`#D3E3FD`, Chromium's palette) cannot be fixed alongside it. Probe:
`jq -r .extensions.theme.id ~/.config/chromium/Default/Preferences`. See
`overrides/chromium-theme/README.md`.

### The TV's DSC bit rate is a debugfs override, set again at every boot

amdgpu sizes the 4K120 stream by the TV's HDMI DSC rules (12 bpp, 2:1), though
the VMM7100 adapter is what decodes it. `apply.sh dsc` installs
`cllpse-dsc.service`, which forces 20 bpp through amdgpu's
`dsc_disable_passthrough` + `dsc_bits_per_pixel` debugfs files. Those live in
RAM per connector, so only a reboot loses them. While it is set, 4K144/165
exceed the link and amdgpu rejects the modeset: `sudo cllpse-dsc-bpp off`
first. A *saved* 165 needs the unit disabled as well: the boot run sets 20 bpp
at the console's 4K60, before Hyprland picks its mode. That is the state since
2026-10-24 (165, amdgpu's 12 bpp, unit disabled), and `apply.sh dsc` keeps it:
above 120 Hz it installs without enabling, and disables an enabled unit. Never `echo` into `dsc_disable_passthrough`: its handler returns 0 bytes
written, so `echo` retries forever as a root process. Probe:
`sudo cllpse-dsc-bpp status`. See `overrides/dsc/README.md`.

### Herdr's theme picker beats its settings.json, and only the open window can change it

The Herdr app (`herdr-app`, GPUI) keeps the theme the picker chose per layout in
`~/.config/herdr-app/layouts/.state/main.json`, and that wins over `theme` in
`settings.json`. The open window holds that state in memory, writes it only
when its own pick changes and never reads it back, so a `jq` edit under a
running window shows nothing and sits stale until the next pick (verified
2026-11-09); `apply.sh herdr` goes through `herdr-app do app.theme --name <theme>`
instead, which sets the half of the `{light, dark}` pair matching the named
theme's lightness and re-reads the theme file, and picks Herdr's own pair
first when the file disagrees, so the write happens. With no window,
`herdr-app do` fails and the files are edited directly. The mods' `theme()` names are what a theme file's `colors` block can
override; a probe mod that throws `JSON.stringify(themes())` under
`herdr-app check` prints them all. Probe:
`jq .theme ~/.config/herdr-app/layouts/.state/main.json`. See `overrides/herdr/README.md`.

The blue frame on the focused pane is not the theme's: the shipped `main`
layout names `accent` for it, so `apply.sh herdr` sets that one look field
(`focus` to the `border` hairline) with `herdr-app do layout.set`. That command
takes the **whole** tree and, on a shipped layout, every click field from it:
a tree without the root `theme` cleared the picker's pair (2026-11-13). The
step lays the state's clicks and pick over the layout file, sends that, and
diffs the state for anything else that moved. A checked mod has no live
`layout()` to read instead. The pane's fill and the terminals' padding are
not click fields: `layout.set` refuses them on `main`. Probe:
`jq .nodes.main ~/.config/herdr-app/layouts/.state/main.json`.

Its `keys.json` is read live, but any edit, even whitespace, stops Herdr
refreshing it on upgrade: a later release's new default chord is then missing
until added by hand. `apply.sh herdr-keys` makes that edit (three `app.help`
chords removed), and `herdr-over9k` adds over9k's two sections. Probe: `diff <(jq -S . ~/.config/herdr-app/keys.json) <(jq -S . ~/.config/herdr-app/keys.json.pre-cllpse)`.

The window shows `main-over9k`, not `main` (since 2026-11-21): the over9k
sidebar's mods, vendored in `overrides/herdr/over9k/mods/` (upstream
herunan/herdr-over9k at `193e9cc`), need a layout of ours, because a
`"place": "left"` mod never docks into a layout Herdr ships (it stays out of
`seen.json`). `apply.sh herdr-over9k` writes that layout from `main.json` on
every run (Spaces and Agents swapped for the over9k block, the Timeline,
`over9k-prompts`, a `timeline` column at the right, Ctrl+Shift+Y), so edit the
generator in `herdr.sh`, not the file. Its keys sit under
`layout:main-over9k`: a `<mod>.<command>` key reaches only a copy that is
showing. Anything the steps send to the *shown* layout (`app.theme`) now
lands on `main-over9k`; the focus-border click is main's only. Probe:
`herdr-app status | jq .layout`. See `overrides/herdr/README.md`, *over9k*.

### The two plugins cancel each other over Hyprland's event socket

Opening either one sends `hl.dsp.event("overlay-open>><plugin id>")`, which
reaches every client as `custom>>overlay-open>><id>`. Whichever is open closes
on an id that is not its own, so the last one opened wins. Neither plugin names
the other, and Omarchy's shell has no bus for this: a plugin can only summon or
hide itself. Change the event string in both repos or in neither. Probe:
`hyprctl dispatch 'hl.dsp.event("overlay-open>>x")'` closes whichever is open.

### Ghostty's prompt sits on the bottom row through bash, not Ghostty

Ghostty has no setting for it. `overrides/bash/shell.sh` (Ghostty only, by
`TERM_PROGRAM`) appends a CUD to the last row to `PROMPT_COMMAND`, and on a
blank screen (first prompt, `clear`, Ctrl+L) prints twice the screen height in
newlines so a screen of blank rows sits in scrollback: Ghostty 1.4.0 grows a
window by pulling scrollback back only while the cursor is on the bottom row
(`PageList.resize`), and with none to pull it appends rows *below* the prompt.
Cmd+K lands in the same `bind -x` on Ctrl+L: `clear_screen` erases, then
writes a form feed to the pty when OSC 133 says the cursor is at a prompt.
`bind -x` is the one shell hook readline repaints after; a `WINCH` trap runs
after readline's own redraw and cannot move the prompt. New shells only.
Probe: `bind -X | grep C-l` in a fresh Ghostty. See `overrides/bash/README.md`.

## Unreachable on 4.5 — don't re-litigate

Checked against 4.0.4 and re-run on 4.5.0-3 (2026-11-12). The probes are named
so the next bump is a re-run.

- **Bar font family:** `Style.qml` hardcodes `fontFamily = "monospace"` ("the
  family stays system-wide"). Cannot be done through config. Probe:
  `grep -n fontFamily /usr/share/omarchy/shell/Commons/Style.qml`

- **The whole `[launcher]` section** is a dead section. Omarchy's SUPER+SPACE is
  the **menu** plugin (`omarchy-menu`), so `shell.menu.toml` styles it — and
  here SUPER+SPACE is the supermenu, which binds the same `Color.menu` tokens. The
  `shell.launcher.toml` files are spliced into `shell.toml` and read by nobody.

- **Font size** is machine-level only: `~/.config/omarchy/shell.toml`
  `[font] base-size`. Themes must not touch it.

- **`Style.qml` and `Color.qml` live in `shell/Commons/`, not `shell/Ui/`**.

Two that 4.0.4 had are reachable on 4.5:

- **Bar-only text/icon sizing:** `[bar] icon-font` / `icon-slot` /
  `icon-canvas` / `icon-size` / `status-slot` are populated now
  (`Style.qml:433-434`). On 4.0.4 `applyShellValues` never set them.

- **A third-party `menu` plugin gets the shell's app library.** On 4.0.4
  `shell.qml`'s `manifestHasKind()` tested `Array.isArray(manifest.kinds)` on a
  manifest the panel loader's Instantiator had turned into a V4Sequence, which
  never passed, so the supermenu built its own `AppLibrary`. The probe reports
  `sharedAppLibrary: true` (68 entries) on 4.5:
  `omarchy-shell shell call cllpse.supermenu stats "" | jq .sharedAppLibrary`

## Traps already hit

Selective — the full list is in git history of this file. What's worth
retaining across version bumps:

### jq `//` drops `false`

`.bar.transparent // empty` emits nothing for `false`. Use:
`.key | if . == null then empty else tostring end`. Same trap for any
boolean or zero default behind `//`.

### Lua `{ class = nil }` is `{}` — matches everything

`hl.get_windows({ class = x })` with nil `x` is `hl.get_windows({})`,
matching every window. Guard the value before it reaches the table.

### XML comments cannot contain `--`

fontconfig then skips the whole drop-in and reports it only on stderr, which
`fontconfig.sh` silences. A flag name quoted in a comment is enough: it
turned the SF autohint off from 2026-10-23 to 24. `xmllint --noout` catches it.

### Rewriting an installed font in place crashes the apps that map it

`cp` over an existing file keeps its inode, and every running app that has the
face memory-mapped reads the new bytes under the old offsets: Ghostty died in
FreeType's autohinter the second the rebuilt SF Pro landed (2026-10-24).
`fonts.sh` uses `cp --remove-destination`, so the old file stays valid for
whoever has it open. Probe: `grep '(deleted)' /proc/$(pgrep -x quickshell)/maps`
lists faces a process still reads from a replaced file.

### `grep -qxF` with pattern starting with `-`

`grep -qxF "-- >>> cllpse-macos overrides >>>"` fails with
`invalid option`. Always pass with `-e`:
`grep -qxF -e "-- >>> cllpse-macos overrides >>>"`.

### `sed` range matching on `.lua` files

GNU sed's range address re-arms after each closing match, so one pass removes
all fenced blocks, not just the first. A range whose closing match never comes
runs to the end of the file, so revert's `strip_fenced` now parses the fence in
awk and refuses a malformed one, as `sync_fenced` does.

### Hyprland `hl.dsp` takes keyword args

`hl.dsp.window.close({ window = w })` closes that window.
`close(w)`, `close(w.address)`, `close("address:0x…")` all close **nothing**
with no error. Test on an unfocused window.

### `hyprctl dispatch` takes an expression

Multi-statement chunks silently fail with `expected a dispatcher` on stdout.
Use `hyprctl eval` for anything with more than one statement.

### `hyprctl keyword` / `dispatch` are Lua-only now

They print a helpful error and change nothing. Use `hyprctl eval` with
`hl.config(...)` or `hl.dispatch(...)`.

### `keyd` group membership

`usermod -aG` does not reach existing processes; supplementary groups are
fixed at process creation. `systemctl restart user@1000` reseeds it (kills
the desktop). `newgrp keyd` runs a command with the correct group set.

### Quickshell `PanelWindow` with no `screen` dies with a transient output

A modeset that drops the link (a scale change on the TV) leaves Hyprland with
only its `FALLBACK` output for a few seconds. Unbound layer surfaces get
recreated there and die with it. Bind them with a `Variants` over
`Quickshell.screens` and `screen: modelData`, as `Bar.qml` does. Probe:
`hyprctl layers | grep omarchy-window-switcher-corner`

### A layer surface that took the keyboard must let go by unmapping

Hyprland 0.56.2 keeps an `Exclusive` layer on its exclusive list until a
commit setting `None` is applied, and Quickshell sends that only with the
surface's next frame. While it is listed, closing another layer hands the
keyboard to it, invisibly. The supermenu's keystroke catcher unmaps instead.
Separately, keys typed in the ~5-30 ms a focus change takes are discarded by
fcitx5 when the window left had an input method active (upstream). Details
and probes: `omarchy-cllpse-plugin-supermenu/AGENTS.md`.

### A Ghostty probe window needs a dotted `--class`, and a hidden one never resizes its pty

`ghostty --class=cllpse-probe` is silently ignored (GTK application ids need a
period), so the window kept the stock class, missed its `workspace 4 silent` /
`no_focus` rule and took the user's focus (2026-11-09); `io.cllpse.probe`
works. A window rule's `match` is a regex, so `"^io%.cllpse%.probe$"` matches
nothing (the `hl.get_windows` trap, again). And a window on a workspace nobody
is looking at accepts `hl.dsp.window.resize` in Hyprland's eyes while its
terminal keeps the old rows and columns: GTK does not resize an unmapped
surface. Resize behaviour is read from Ghostty's source, or measured in a
visible window with the user's go-ahead.

### Two shell restarts at once leave two shells

`omarchy-restart-shell` kills every Omarchy shell, then has Hyprland launch
one. Two run together both launch, and Quickshell's `-n` duplicate guard
cannot see a twin starting in the same instant. Both shells then load every
plugin: two switchers answer SUPER+TAB, two supermenus, two bars, docks and
corner sets. `app-icons.sh` restarts the shell itself (detached) when an icon
changed, so never chain a restart after it: that is how it happened on
2026-12-07, twice. One restart run alone clears it. Probe:
`hyprctl globalshortcuts | grep -c cllpse-switcher:next` prints 1, and
`pgrep -xc quickshell` counts one per shell (plus a cover while one starts).

### `pgrep -f` matches whole command lines

It matches the *caller*. Resolve `/proc/<pid>/exe` instead.

### `keyd check <file>` validates without root

Worth using before anything reaches `/etc`: keyd exits on parse errors and
presents as a quietly unmappable keyboard.

### `keyd bind` / `keyd listen` / `keyd monitor`

These are the runtime inspection tools. There is **no way to query runtime
binds** — the only check is issuing one and reading the exit status.

### Bash `printf` parses `\u` in the format string

`printf "\u%04x" 0xf268` is a parse error. Build the escape as data:
`printf '%b' "\u$hex"`.

### ImageMagick `-extent` pads with background colour

A transparent icon centred on a canvas gains an opaque white box unless
`-background none` is repeated before `-extent`.

### ImageMagick `-strip` before output filename

PNG `date:create`/`date:modify` chunks make two runs differ. `-strip` makes
idempotent output.

### `String.fromCharCode` is 16-bit, truncates codepoints

Use `String.fromCodePoint` for U+10000+ (Material Design range).

### `sourceSize` on SVG means rasterization resolution

Leaving it unset rasterises at the SVG's intrinsic size, then scales up.
Set it to `drawn × Screen.devicePixelRatio`, not the output scale. It was 2
when measured, at output scale 1.25 (2026-10-12 to 16; 1.33333 on 2026-10-08
to 10 and 2026-10-11 to 12). The output is at scale 1 since 2026-10-16, where
it should be 1; not re-measured.

### Recolouring SVGs with regex has three failure modes

Single-quoted attributes (Inkscape), character classes that run past `}`
or `<`, and files with no paint at all (simple-icons bare `<path>`).

## Where to find things

| Question | File |
|---|---|
| What does `apply.sh` touch? | `overrides/README.md` |
| Colour spec and provenance | `reference/BUILD.md` |
| App icon adding workflow | `overrides/icons/AGENTS.md` |
| Switcher icon contract | `omarchy-cllpse-plugin-switcher/AGENTS.md` |
| Supermenu ranking, invariants, traps | `omarchy-cllpse-plugin-supermenu/AGENTS.md` |
| Task patterns for agents | `AGENTS.md` (this dir) |
| Per-app override details | `overrides/<app>/README.md` |
| brwsr: its install, the default browser, the menu row in a JSONC fence | `overrides/brwsr/README.md` |
| How the SF fonts are built from Apple's DMGs | `overrides/fonts/README.md` |
| The TV's DSC bit rate: why 12 bpp, how 20 is forced | `overrides/dsc/README.md` |
| The Twister's firmware: the patch, the build, the flash, the unit as measured | `overrides/twister/README.md` |
| The TV's service menu, every item and value | `reference/samsung-qn90f-service-menu.md` |
| Chromium theme extension: design, mechanism, Chromium source findings | `overrides/chromium-theme/README.md` |
| Herdr's theme files: the palette mapping, the picker state, the CLI; the over9k sidebar and its layout | `overrides/herdr/README.md` |
| Window switcher design log | `reference/window-switcher-notes.md` |
| Keybind parity audit | `KEYBINDS-PARITY.md` |

