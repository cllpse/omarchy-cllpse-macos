# Hyprland

Five fenced snippets appended to the user's own hypr config, plus the keybind allowlist that decides which of Omarchy's stock binds survive.

## 1. keybind-scan.lua sandboxes the live ~/.config/hypr/hyprland.lua

keybind-scan.lua sandboxes the live ~/.config/hypr/hyprland.lua (dofile'd
under a fake hl/o -- no interaction with the running Hyprland session, see
the script itself) to enumerate every bind currently in effect: Omarchy
defaults, the active theme, and the overrides just synced above.

The stand-in it answers every Hyprland query with is Omarchy 4.5's own, from
`omarchy-menu-keybindings`: comparisons, arithmetic and loops over it come
out harmless, so the whole config runs. The scan's earlier stand-in raised on
4.5's `qconsole.lua:127` (`mon.scale > 0`), which ended every scan from
2026-11-06 to 2026-11-13 there, before the theme and every `~/.config/hypr`
file, while it still exited 0. A config that raises now fails the scan
(exit 1), and the apply keeps the previous keybind files instead of pruning
from a partial list. The unbinds are computed from that same scan's output
(`unbinds <allowlist> keybind-current.conf`), so the config is scanned once
per apply.

The scan sees the overrides' own binds too, and any it does not find in the
allowlist get an `hl.unbind()` as well. That is harmless by position: the
generated block sits in bindings.lua above the overrides that bind those
chords again. The exception is window-switcher-bindings.lua, synced above the
generated block, so its `SUPER + TAB`, `SUPER + SHIFT + TAB` and
`SUPER + mouse:272` must stay listed in the allowlist, or the next apply
unbinds them.

Two files, two lifecycles:
  keybind-current.conf    regenerated from that scan on EVERY apply --
                           reference only, never hand-edit, diff it against
                           the allowlist below to see what Omarchy
                           added/changed
  keybind-allowlist.conf  seeded from -current once, then yours -- delete
                           a line to have the next apply unbind it;
                           apply.sh never rewrites it again once it exists.
                           It is TRACKED IN GIT and therefore already exists
                           in a fresh clone, so the seeding never runs there
                           and a second machine is diffed against the
                           author's bind set rather than its own. Delete it
                           and re-apply to seed from this machine instead;
                           the file's own header covers the consequences.

## 2. Note this ALWAYS fires on a fresh clone

Note this ALWAYS fires on a fresh clone: the allowlist is tracked in git,
so it exists before the first apply and the seeding branch below is
unreachable until someone deletes it. That means a second machine is
diffed against the author's bind set, not its own — see the file's header.

## 3. macOS-parity shortcuts

What is *not* bound, and why, is audited in
[`../../KEYBINDS-PARITY.md`](../../KEYBINDS-PARITY.md)
against Apple's own shortcut list — including the chords that look taken in
Omarchy's bindings but are free here because the allowlist prunes them.

macOS-parity shortcuts. Must be synced AFTER keybind-unbinds.lua above:
some of these repurpose a combo (SUPER+LEFT/RIGHT, SUPER+SHIFT+LEFT/RIGHT)
that the allowlist diff just unbound from its old WM meaning -- these
bindings need to be the last word for that combo, not the unbind.

## 4. Window navigation/arrangement on CTRL+ALT instead of SUPER

Window navigation/arrangement on CTRL+ALT instead of SUPER -- see the
header comment in window-management-mod.lua for why (the Preonic
keyboard's Gui-triggered symbol overrides were eating SUPER+UP/SHIFT+UP
before Hyprland ever saw them). Also synced after keybind-unbinds.lua,
same reasoning as macos-shortcuts.lua above, though these don't actually
share a chord with anything being unbound.

## 5. SUPER+SPACE opens the supermenu

`supermenu-bindings.lua` unbinds Omarchy's `SUPER+SPACE` (its menu) and binds
the chord to `hl.dsp.global("cllpse-supermenu:toggle")`, a Hyprland global
shortcut delivered straight to the supermenu plugin rather than an IPC call that
starts a Quickshell process per press. Synced last, after the keybind unbinds,
for the same reason as sections 3 and 4: this bind has to be the last word on
its chord. `keybind-allowlist.conf` keeps `SUPER + SPACE`, so the sweep never
unbinds it; the line's description now says `Supermenu`.

Omarchy's menu itself stays installed and reachable through `omarchy menu` and
the scripts that use it as a picker. Its other chord, `SUPER+ALT+SPACE`, is one
the allowlist already prunes, and it now opens Files, Omarchy's file manager
since 4.6, from `macos-shortcuts.lua` (it opened Flea until 2026-12-09). Every
entry the menu holds is searchable in the supermenu.

## 6. Wheel distance: every app scrolls as far a notch as brwsr

brwsr is the reference (since 2026-12-12). At `scroll_factor = 1.5` a notch
reaches a client as `value120 = 180`, and brwsr's pages, which take the wheel
from Chromium's own Wayland code since its CEF embedding of 2026-12-11, scroll
that as **180 CSS px at a dpr of 1.5: 270 device px**, measured with a page
logging `wheel` and `scroll` events (one event, `deltaY` 180, `wheelDeltaY`
-180). Before that embedding brwsr scrolled GPUI's 3 lines a notch, which is
the "the multiplier changed" of 2026-12-12: Hyprland, aquamarine and
Chromium's `wayland_pointer.cc` were diffed across the 12-07 and 12-10 updates
and none of them changed their wheel path.

Every other app converts the notch in its own unit, so each is matched where
it has a knob:

| App | Unit | Was | Set to |
|---|---|---|---|
| Ghostty | rows: 1.5 × multiplier × the 32 px cell | 0.95, 46 px | `discrete:5.625` in `../ghostty/ghostty.conf` |
| VS Code, Cursor | 50 CSS px × `wheelDeltaY/120` × sensitivity, at dpr 1.556 (GTK text factor) × 0.923 (`window.zoomLevel` -0.439) | 1, 108 px | 2.5 on the editor, list and terminal keys in `../cursor/settings.json` |
| Files (folio) | a fixed 96 px per 120 units, Qt at scale 1 | 144 px | `scroll_mouse = 2.8125` on class `folio` in `input-tuning.lua` |

`scroll_mouse` replaces `scroll_factor` for that window, it does not multiply
it, and it is the lever for any further app without a setting of its own:
270 / (its px per 120 units). Electron apps already land within 4% (dpr 1.556
against brwsr's 1.5). GTK4 scrolled windows step `page_size^(2/3)` a notch,
so no factor matches them at every height. What moves the reference: the
global `scroll_factor`, brwsr's page zoom, and the text size (Ghostty's cell,
VS Code's dpr). The VS Code figure is from its source and the measured
`wheelDeltaY`, not measured inside VS Code. Probes:
`ghostty +show-config | grep mouse-scroll`, and on a Files window
`hyprctl getprop address:<addr> scroll_mouse` reads 2.8125.

## From the step table

`OMARCHY_MENU_FONT` + `QML_DISABLE_DISTANCEFIELD` (native, hinted text in the shell and both plugins; [`../fontconfig/README.md`](../fontconfig/README.md)) + `GDK_WAYLAND_DISABLE=ext_background_effect_manager_v1` (without it GTK 4.24 opts every GTK4 window, Ghostty included, out of Hyprland's blur; [`hyprland-env.lua`](hyprland-env.lua)) + cursor theme + `no_warps` + keyboard layout + the window blur re-applied after Omarchy 4.6's glassy toggles, whose `glass.lua` sets its own (`cllpse_macos_blur`, defined in `looknfeel-decoration.lua`) + after the Glassy window toggle's bare `.*` opacity, every window without `transparent-window` (Figma and the exclusions) and every `video-playing` one pinned to `1 1` again, and blur off on the ten full-screen or always-mapped shell layers it blurs (the bar keeps it) + floating windows' titlebars off (`plugin.hyprbars.enabled = false`: Omarchy 4.6 turns on its `omarchy-hyprland-titlebars` plugin for every floating window from `workspace-modes.lua`, inside `default.hypr.toggles`, so only this block comes after it; disabled, the plugin reserves no height and draws nothing) + no shadows on floating windows (the same file's `set_up_floating()` gives floating-workspace windows one, at load or the moment a workspace starts floating; `decoration.shadow.enabled` stays true so the runtime call skips its rules, and `no_shadow` on every window, after the load-time ones)
(`hyprland.lua`), decoration/blur/opacity/animations (`looknfeel.lua`),
window-switcher and supermenu keybinds (`bindings.lua`), mouse tuning (`input.lua`) +
`decoration` (`rounding = 20` (18 until 2026-12-12) / `rounding_power = 2.8` (2.05 until
2026-12-12) — a squircle as far as the border holds; 2.05, 2.1, 2.2 and 3-3.4 were all tried /
`border_part_of_window = false` (true until 2026-10-30), `blur` on @ size 3 / passes 5 / vibrancy 0.50,
`border_size = 3` (Omarchy's 2 until 2026-10-16), `gaps_in/out = 12/24`) + window `opacity = 1.0 0.875`
(on Omarchy 4.5's `transparent-window` tag, which this file puts on every
window and takes off DaVinci Resolve, PiP, the webcam overlay, Steam, QEMU,
RetroArch, the YouTube/Zoom web apps, Omarchy 4.6's `game` tag and Figma, each
tag match with `class = ".*"` so it re-runs on a title change; until 2026-11-09 it re-matched
4.0's `default-opacity` tag, which the 4.5 upgrade of 2026-11-06 removed, so
unfocused windows went opaque for three days) + `1 1` on a window showing a
playing video (a `video-playing` tag set from Hyprland's idle-inhibit flag,
which Chromium drops for a background tab; until 2026-12-05 Chromium also had
to stay on the site in its title that the video started on, a record that went
stale) + 4× animation speeds on whole
165Hz frames (floor 10 frames, 60.6ms; was 7 frames, 58ms at 120Hz, 3.5× on
0.6, 3× on 1), except the
focus fade (`fadeSwitch`), which Omarchy leaves off and which runs here at the
60.6ms floor on `default`, like the plugins' internal fades +
`layer_rule` blur on the shell surfaces + `layer_rule` re-enabling the layer
fade on the keyboard-driven panels + a separate `no_anim` rule making the
window switcher and supermenu reveal and hide immediately (the switcher's
scrim is switched off via `showScrim` in its `Hud.qml`)

## From the step table

Keybind allowlist + macOS-parity shortcuts. `keybind-scan.lua` sandboxes the
live `hyprland.lua` (fake `hl`/`o`, no live Hyprland IPC) to enumerate every
bind in effect; `keybind-allowlist.conf` seeds from that scan once and is
yours from then on — delete a line to have the next apply unbind it;
`keybind-unbinds.lua` is regenerated from the current allowlist on every
apply, so an Omarchy update that adds new default binds gets pruned too,
without reseeding. `macos-shortcuts.lua` (word/line navigation,
close tab/undo/redo/save — synthesized via `send_key_state`, guarded off
inside terminals where forwarding Ctrl+Z/W/S would be destructive; close tab
sends the terminal's own Ctrl+Shift+W there instead of nothing — plus the
close ladder above the tab, which is graceful `hl.dsp.window.close()` requests
rather than synthesized chords and so needs no guard: `SUPER+Q` (and its
synonym `SUPER+SHIFT+W`) closes the focused window, `SUPER+SHIFT+Q` closes
every window of its class; and `SUPER+ALT+SPACE`, Cmd+Option+Space, opens
Files through Omarchy's `omarchy-launch-files`) and
`window-management-mod.lua` (window nav/arrangement moved `SUPER` →
`CTRL+ALT`, working around the Preonic firmware's key overrides suppressing
`SUPER` on the keys they trigger on) are synced in *after* the unbinds, so
their own binds land fresh every run

Script: [`hypr.sh`](hypr.sh) — runnable on its own; [`../apply.sh`](../apply.sh) owns the order.
