-- Session-level Hyprland settings for cllpse-macos.
-- Appended to ~/.config/hypr/hyprland.lua by overrides/apply.sh, which puts this
-- block at the END of the file -- after `require("default.hypr.toggles")`. That
-- position matters for the keyboard layout, the window blur, what stays
-- opaque under Omarchy's Glassy toggle and the floating-window titlebars below.
-- hl.env reaches Hyprland's own children from the next reload (checked
-- 2026-10-23: a child exec'd after `hyprctl reload` saw a new variable), which
-- covers the Omarchy shell. The systemd user environment, which apps launched
-- through uwsm inherit, is only set at session start: relogin/reboot for those.

-- Omarchy shell popups (menu, launcher, polkit, emoji, clipboard) draw in this
-- family instead of the monospace alias -- see Style.qml menuFontFamily. The bar
-- itself has no such override and stays on `monospace`. cllpse-macos wants the
-- proportional macOS UI face here (BUILD.md section 4).
hl.env("OMARCHY_MENU_FONT", "SFProText Nerd Font Propo")

-- Qt Quick draws text as distance fields by default: unhinted and a touch soft.
-- This makes every Text use native FreeType glyphs instead, so the bar, the
-- Omarchy menus, the switcher and the supermenu take fontconfig's hinting,
-- which for SF is the autohinter (fontconfig/conf.d/99-cllpse-macos-autohint.conf).
-- Chosen by eye 2026-10-23 from a Qt Quick render of the plugins' text. Text
-- under a scale transform blurs in native mode; the shell has a few (the
-- slider's 1.15x hover, the monitor and speed-test panels). The shell inherits
-- this from Hyprland: omarchy-launch-shell runs from autostart, and
-- omarchy-restart-shell relaunches it through hl.dsp.exec_cmd.
hl.env("QML_DISABLE_DISTANCEFIELD", "1")

-- GTK 4.24 attaches an ext-background-effect-v1 object to every surface it
-- creates when the compositor offers the protocol (gdksurface-wayland.c), and
-- leaves its blur region empty unless a widget has `backdrop-filter: blur()` of
-- 10px or more. Hyprland lets that object decide (shouldBlur, in Renderer.cpp
-- on 0.56 and CWindow::shouldBlur in desktop/view/window/Window.cpp on 0.57.2,
-- re-read 2026-12-10): an empty region is no blur, ahead of decoration:blur and
-- every window rule. So from gtk4 4.24.1 (2026-10-24) no GTK4 window was blurred, and
-- an unfocused Ghostty showed the wallpaper sharp through its 0.875. Chromium
-- and Electron don't speak the protocol and kept their blur. This keeps GTK
-- from binding it, as 4.22 never did; GTK apps lose only asking for blur
-- themselves, which none here do. GTK's documented skip list
-- (docs/reference/gtk/running.md), read once at startup: Ghostty is one
-- process, so it takes effect once its last window has closed.
hl.env("GDK_WAYLAND_DISABLE", "ext_background_effect_manager_v1")

-- Cursor theme (Bibata Modern Ice). Xcursor only; Hyprland falls back from
-- hyprcursor to Xcursor automatically since no hyprcursor variant is installed.
-- Needs the bibata-cursor-theme package -- apply.sh warns if it is missing
-- rather than installing it (no sudo).
hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Ice")
-- 24, Omarchy's own size (default/hypr/envs.lua sets the size and no theme),
-- since 2026-10-16; 22 before. Restated rather than dropped so that this and
-- gsettings cursor-size, which apply.sh set to 22 until then and sets to match,
-- move together. Read by clients at LAUNCH, so a change here reaches an app
-- only when it next starts -- gsettings is the half that GTK apps pick up live.
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

-- Never warp the pointer to a window on focus changes -- the window switcher,
-- workspace switches, focuswindow dispatches. Keeps the cursor where it was,
-- matching follow_mouse = 2 / mouse_refocus = false in input-tuning.lua.
hl.config({ cursor = { no_warps = true } })

-- The Preonic emits plain US keycodes in firmware (key overrides on the
-- board itself, not an xkb translation), so this stays a single us-based
-- group -- no secondary layout, no alt+shift toggle, nothing Omarchy's own
-- default keyboard behaviour has to fight with. The one addition is
-- us-danish-letters (installed by apply.sh to ~/.config/xkb/symbols/), a
-- static layer adding ae/oe/aa + uppercase on six otherwise-unused function
-- keys, which the Preonic's M0 layer reaches via shift-qualified taps -- see
-- that file for why. No dk(mac), no toggle, no compose, no host-side macro.
hl.config({
  input = {
    kb_layout = "us-danish-letters",
  },
})

-- The window blur, again, after the toggles. Omarchy 4.6's glassy toggles
-- (dock-glassy among them, on from the 2026-12-07 update until step 7h
-- turned the dock off the same day; bar-glassy and window-glassy remain) run
-- default/hypr/glass.lua, which sets a blur of its own, and they load after
-- hypr.looknfeel, so without this the unfocused window blurred through
-- Omarchy's 4/2 at brightness 0.75 instead of ours. The values live in one
-- place, looknfeel-decoration.lua, as the global cllpse_macos_blur; the guard
-- keeps a reload without that block from failing here.
if cllpse_macos_blur then
  hl.config({ decoration = { blur = cllpse_macos_blur } })
end

-- What must stay opaque, again, after the toggles. Omarchy 4.6's Glassy window
-- opacity (Settings > Appearance > Window Opacity, the window-glassy toggle)
-- sets o.window(".*", { opacity = "0.75 0.75" }) after looknfeel-decoration.lua,
-- the bare ".*" rule that file must never have: the last matching rule wins
-- (WindowRuleApplicator.cpp, Hyprland 0.57.2), so Figma, playing video and
-- the 4.0.x exclusions (Resolve, PiP, Steam...) would dim with everything
-- else. Every window the decoration file leaves without transparent-window is
-- one of those, so one negative tag match pins them all (TagKeeper::isTagged
-- takes "negative:"). Ordinary windows keep whatever the toggle picks. Without
-- Glassy these two rules restate what is already in force. class = ".*" keeps
-- them in the passes that re-run Glassy's class rule on every title change
-- (looknfeel-decoration.lua says why): without it a probe with RetroArch's
-- class read 0.75 under a stand-in for Glassy's rule, with it 1 1 (2026-12-10).
o.window({ class = ".*", tag = "negative:transparent-window" }, { opacity = "1 1" })
o.window({ class = ".*", tag = "video-playing" }, { opacity = "1 1" })

-- Glassy also blurs eleven shell layers. All but the bar are full-screen or
-- always mapped and opaque in both themes, the shape looknfeel-decoration.lua
-- took out of its own layer blur on 2026-12-07 and 08 (the volume OSD at 82 fps
-- with it, 165 without), so blur goes off on those again; a later layer rule
-- wins too (LayerRuleApplicator.cpp). The bar is a strip and transparent here
-- (step 7h), so it frosts as the toggle means it to.
hl.layer_rule({
  match = { namespace = "^omarchy-(menu|notifications|osd|polkit|reminders|clipboard|emojis|image-selector|keyboard-panel|network-qr)$" },
  blur = false,
})

-- No titlebars on floating windows. Omarchy 4.6 (the 2026-12-08 update) loads
-- its hyprbars fork, omarchy-hyprland-titlebars, from
-- default/hypr/workspace-modes.lua and enables it for every floating window,
-- dialogs and Super+T floats included: a 30 px bar with close, tile, maximize
-- and minimize. That runs inside default.hypr.toggles, after the user files,
-- so it is switched off here, after it. Disabled, the plugin reserves no
-- height, draws nothing and takes no input (barDeco.cpp, getPositioningInfo).
-- The plugin is loaded on every config load and reloads the config once it is
-- in; until then it has no table, hence the guard.
if hl.plugin and hl.plugin.hyprbars then
  hl.config({ plugin = { hyprbars = { enabled = false } } })
end

-- No shadows on floating windows. The same file's set_up_floating() turns
-- shadows on for windows on a floating workspace (its tag), and it runs either
-- while the config loads, inside default.hypr.toggles, or at runtime the
-- moment a workspace starts floating (Super+L), adding its rules after every
-- one of ours. It does so only when decoration.shadow.enabled is false, so
-- shadows stay enabled here, which makes the runtime call skip its shadow
-- block, and no window draws one: no_shadow on everything, after the load-time
-- call's own ".*" and tag rules (the last matching rule wins).
hl.config({ decoration = { shadow = { enabled = true } } })
o.window({ class = ".*" }, { no_shadow = true })
