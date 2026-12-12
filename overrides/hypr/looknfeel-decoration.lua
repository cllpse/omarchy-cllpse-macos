-- Window/shell decoration for cllpse-macos. Can't live in the theme folder:
-- Omarchy 4 strips .lua from git-cloned themes, and none of these have a
-- colors.toml key. Appended to ~/.config/hypr/looknfeel.lua by overrides/apply.sh.
-- Applies on the next Hyprland reload (theme-set, relogin, `hyprctl reload`); the
-- running shell re-reads what it mirrors on `omarchy theme set` /
-- `omarchy-restart-shell`.

-- ── Corner radius ──────────────────────────────────────────────────────────
-- Omarchy 4 defaults to rounding = 0; macOS has rounded window corners. BUILD.md
-- section 5 specifies 26 (macOS Tahoe toolbar-window radius, third-party
-- reported) with 12 as the defensible fallback -- 26 is dramatic on tiled
-- windows. cllpse-macos ships 18; 16 and 14 were earlier values.
--
-- The Omarchy shell (bar, menu, launcher, notifications, OSD) slaves its own
-- surface corner radius to this value: Style.qml runs `hyprctl getoption
-- decoration:rounding` on startup and after `omarchy theme set`. So 20 rounds
-- both the windows and the bar / menu / notifications.
--
-- rounding_power shapes the corner curve (2.0 = plain circular arc, higher =
-- squircle toward Apple's continuous corner). 2.8 since 2026-12-12, with the
-- radius at 20: as far as the border holds. Hyprland draws the border as the
-- band between two concentric superellipses (radius and radius + border_size),
-- which are not parallel above 2: at 45 degrees the 3px stroke is 3.31px at
-- 2.8, and the earlier 3-3.4 squircle trial saw it fatten visibly from ~3.4-3.6
-- (+0.5px; BUILD.md section 5 has the table). Before 2.8: 2.2, dropped for
-- reading as an inconsistency against the shell rather than as a curve, then
-- 2.1 and 2.05 (2026-10 to 2026-12-12), each half the deviation.
--
-- It is windows-only -- the shell's Rectangle.radius ignores rounding_power, so
-- the bar, menu and notifications are a pure arc whatever this says. Any value
-- above 2.0 is therefore a deliberate hair of disagreement between a window's
-- corner and the surfaces that mirror its radius.
--
-- border_part_of_window = false, asked for on 2026-10-30, draws the border as
-- its own decoration outside the window rather than inside its tile (`true`,
-- the Hyprland default, which shipped until then). It was used before too, while
-- rounding_power was high, for the way it curves a thin stroke's corner.
--
-- border_size is 3, asked for on 2026-10-16: one over Omarchy's default 2,
-- which shipped until then. BUILD.md section 5's hairline (1) is
-- macOS-faithful but a weak focus cue in a tiling WM.
--
-- gaps_in/gaps_out follow BUILD.md section 5's Apple 8pt layout grid: 12
-- between windows (the grid's `md` step), 24 (2x, the `xxl` step) at the
-- screen edge -- widened from the grid's sm/lg steps (8/16). Omarchy defaults
-- to 5/10.

-- ── Window opacity ──────────────────────────────────────────────────────────
-- Omarchy 4.5 (here since 2026-11-06) makes window transparency opt-in.
-- default.hypr.windows gives only terminals, a few named apps (omawrite,
-- 1Password, Nautilus, LocalSend) and the transparency hotkey's `transparent`
-- tag o.transparent_window(), which sets opacity = "0.985 0.96" and tags the
-- window +transparent-window. Everything else is opaque, and nothing carries
-- the 4.0 `default-opacity` tag this block matched until 2026-11-09: from the
-- upgrade to then, unfocused windows had lost their glass, Ghostty excepted
-- (Omarchy's own 0.96, too faint to notice).
--
-- This block restores the 4.0 shape under Omarchy's own tag. Every window is
-- tagged +transparent-window, the ones that must stay opaque are untagged
-- again, and the opacity goes on whatever keeps the tag. 4.0.x stripped its
-- tag from DaVinci Resolve, PiP and webcam overlays, Steam, QEMU, RetroArch
-- and the YouTube/Zoom web apps; 4.5 ships no exclusions, since nothing is
-- transparent by default, so that list lives here now, matched by the classes
-- and tags Omarchy's per-app files still set. Omarchy's tag rather than one
-- of ours so Settings > Appearance > Windows > Window Opacity keeps working:
-- its "opaque" choice (toggles/window-opaque.lua) pins that tag to 1 1 and
-- loads after this file. All of this runs after default.hypr.windows, so the
-- opacity rule lands later in load order than Omarchy's 0.985/0.96 on the
-- same tag and wins the field. The `transparent` tag windows.lua reserves for
-- its transparency hotkey (SUPER+BACKSPACE, 4.5's utilities.lua:18, which
-- keybind-allowlist.conf prunes here) opts a window in; here every window
-- already is, so it would change nothing.
--
-- Never a bare ".*" opacity rule: it would dim the exclusions below as well,
-- and sit beyond the reach of Omarchy's opacity toggle.
--
-- Focused windows fully opaque, per BUILD.md section 5 ("macOS windows are
-- opaque"). Unfocused drops to 0.875, not only as a focus cue.
--
-- blur.ignore_opacity is true, so a window made semi-transparent gets the full
-- blur pass rendered behind it: an unfocused window blurs whatever sits
-- beneath it. That is the intended look here, glass rather than a flat dim,
-- which is why the dim_inactive block below stays off -- stacking a darkening
-- pass on top of it muddied the result and worked against the effect.
--
-- Focused shipped at 0.99 for a long while -- a hair of the same glass so the
-- focused window read as the same material as unfocused rather than a flat
-- cutout -- and was kept deliberately despite being the single most expensive
-- thing on this desktop. Measured on Hyprland's own drm-engine-gfx (amdgpu's
-- counter; this machine's GPU is the Ryzen 7 8745HS's integrated Radeon 780M,
-- sharing DDR5 with the CPU) -- 10s samples, animating scene, medians of three
-- interleaved runs:
--
--     blur off                    10.8%
--     blur + focused opaque       13.0%
--     blur + focused 0.99         15.1%
--
-- i.e. the last 1% of translucency was ~60% of the whole blur bill, because
-- ignore_opacity makes Hyprland render a full blur pass under the largest and
-- most-damaged surface on screen to show 1% of what is behind it. Two
-- full-screen captures of the same scene differ by 1.3% of pixels. It is now
-- back at 1.0 on request: no translucency on the focused window at all, which
-- also drops that cost.
--
-- The blur PARAMETERS are not a lever either, measured the same way: size 28 /
-- passes 2 costs exactly what size 7 / passes 4 does (16.61% vs 16.60%), and
-- xray changes nothing. With new_optimizations caching the static background,
-- the cost is the damaged AREA being blurred, not the kernel. So there is no
-- cheaper blur to find; the only lever is translucency.
--
-- 1.0/0.875 currently. Focused was 1.0 (fully opaque), then 0.97, then 0.98,
-- then 0.99 (with a brief return to 1.0 for the measurement above), and is
-- back at 1.0; unfocused alone went through 0.9 and 0.88 on the way to 0.875.
-- Ghostty and Cursor alone had 0.98 focused on 2026-10-11, removed on request.
o.window(".*", { tag = "+transparent-window" })

-- The 4.0.x exclusions. Classes and tags as default/hypr/apps/*.lua sets them
-- (pip.lua, davinci-resolve.lua, steam.lua, retroarch.lua, webcam-overlay.lua,
-- browser.lua's YouTube/Zoom web-app pattern); QEMU by the loose class match
-- 4.0.x used. A matching window reads as video or colour-critical and keeps
-- 1 1, focused or not. Since 2026-12-10 also every window Omarchy 4.6 tags
-- `game` (games.lua: by content type, Proton's steam_app_<id>, Minecraft and
-- the rest), which before then kept the tag unless its class was listed here.
--
-- The two tag matches carry class = ".*" for the re-checks described at the
-- opacity rule below: a title change re-adds transparent-window through the
-- ".*" class rule above, and a tag-only exclusion sat that pass out. Measured
-- on a probe with Minecraft's class: tag-only it ended tagged at 1.0 0.875,
-- with the class term untagged at 1 1 (2026-12-10). The class-matched ones
-- below run in that pass already.
o.window({ class = ".*", tag = "pip" }, { tag = "-transparent-window" })
o.window(".*[Rr]esolve.*", { tag = "-transparent-window" })
o.window("steam", { tag = "-transparent-window" })
o.window(".*[Qq]emu.*", { tag = "-transparent-window" })
o.window("com.libretro.RetroArch", { tag = "-transparent-window" })
o.window("^WebcamOverlay-(small|medium|large)$", { tag = "-transparent-window" })
o.window("(^.+-youtube\\.com__.*$|^.+-app\\.zoom\\.us__wc_home.*$)", { tag = "-transparent-window" })
o.window({ class = ".*", tag = "game" }, { tag = "-transparent-window" })

-- class = ".*" matches every window; it is there for Hyprland's re-checks. An
-- opacity remembers only the match properties of the rule that set it last,
-- and a title or class change re-runs just the rules that match on those
-- (CWindowRuleApplicator::propertiesChanged, Hyprland 0.57.2). A tag-only rule
-- sat out those passes, so the class rule in Omarchy's windows.lua that gives
-- Files (folio), Nautilus, 1Password and Omawrite 0.985 0.96 won from their
-- first title change on, a focused Files window paying the blur behind it
-- (from 2026-11-09, Files since 4.6, to 2026-12-10; measured on a probe with
-- 1Password's class).
o.window({ class = ".*", tag = "transparent-window" }, { opacity = "1.0 0.875" })

-- Browsers need no rule of their own anymore. 4.0.x stripped them out of the
-- tag and pinned them to 1.0/0.985, which this file re-matched onto the
-- chromium-based-browser / firefox-based-browser tags to get the same glass;
-- 4.5's browser.lua sets no opacity, so the blanket tag above covers them.

-- ── Figma opacity: fully opaque, focused or not ────────────────────────────
-- Figma Desktop (nickvdp/figma-desktop-linux, an AppImage repack of Figma's
-- own Electron build) is a colour-critical design tool --
-- same rationale Omarchy's own davinci-resolve.lua gives DaVinci Resolve:
-- translucency, and the blur pass rendered behind it, distorts colour work.
-- Not one of the 4.0.x stock exclusions (browser/video/DaVinci/PiP/Steam/QEMU/
-- RetroArch), so it carried the tagged 0.98/0.875 rule above until 2026-09-05. Loosely matched -- ".*[Ff]igma.*" against the class, same idiom
-- as davinci-resolve.lua's ".*[Rr]esolve.*" -- because the live window class
-- is the lowercase "figma-desktop", not the "Figma" the AppImage's own
-- .desktop declares as StartupWMClass. Strip the tag and set opacity explicitly, same
-- belt-and-suspenders as Omarchy's own steam.lua / qemu.lua.
o.window(".*[Ff]igma.*", { tag = "-transparent-window", opacity = "1 1" })

-- ── Playing video: opaque, focused or not ─────────────────────────────────
-- An unfocused window showing a playing video stays fully opaque. The same
-- window with the video paused, or with another tab in front, dims as usual.
--
-- The signal is the idle inhibitor: a player asks the compositor to keep the
-- screen awake while it plays, and Hyprland ties that request to a window
-- (`inhibiting_idle` here, `inhibitingIdle` in `hyprctl clients -j`). Players
-- like mpv count while they hold it. In Chromium it is Blink's video wake lock
-- (VideoWakeLock::ShouldBeActive in third_party/blink/renderer/core/html/
-- media/video_wake_lock.cc, read 2026-12-05, not measured): a playing video on
-- a visible page, audible or else over 75% in view and over a fifth of the
-- viewport. A background tab is not a visible page, so the lock goes with the
-- tab and the flag already says whether the tab in view plays. Audio alone
-- takes kPreventAppSuspension, which power_save_blocker_linux.cc keeps off the
-- screensaver, so it raises no flag. Chromium puts the inhibitor on whichever
-- of its windows has focus when its first lock is taken.
--
-- Until 2026-12-05 the checker assumed Chromium kept the flag for a
-- background tab: it recorded the site in the title (the last " - " part)
-- when the flag rose and counted the window only while the tab in view was on
-- that site. The record reset only when the flag was seen down, which a
-- switch between two playing tabs can skip (the lock is dropped and retaken
-- within milliseconds, between two checks), so it went stale: a news
-- article's title stood as the site while a YouTube video played in front,
-- dimmed whenever the window lost focus.
--
-- Hyprland has no event for the flag. Focus, title and workspace changes
-- re-check, and a 500ms timer runs only while a visible window has the tag:
-- the one case no event catches is a video pausing or ending while you are in
-- another window. A 2s poll runs the rest of the time, for the reverse case:
-- a video started or resumed in a window without focus (a media key), which
-- raises no event either and stayed dim until the next focus or title change
-- (until 2026-11-13). One check is ~10us with four windows (measured inside
-- Hyprland, 2026-10-11). Windows on hidden workspaces are skipped: Hyprland
-- reports no flag for a surface it is not showing, and clearing the tag there
-- would flash the video dim on the way back.
--
-- Known gaps: a video in picture-in-picture keeps its lock with its tab in
-- the background, so the window behind it stays opaque with another tab in
-- front; a video Chromium starts while none of its windows has focus
-- (autoplay while you are elsewhere) may get no flag; a muted video under
-- the size and visibility thresholds above takes no lock and dims.
--
-- Some apps hold the inhibitor with no video in them. The Claude app
-- (com.anthropic.Claude, Electron) does: on 2026-10-17 it reported
-- inhibitingIdle true and kept the tag, so it never frosted when unfocused.
-- Those classes are listed in not_video below and never count as playing.
-- class = ".*" for the same re-checks as the transparent-window rule above.
o.window({ class = ".*", tag = "video-playing" }, { opacity = "1 1" })

local function has_tag(w, name)
  for _, t in ipairs(w.tags or {}) do
    if t == name or t == name .. "*" then -- dynamic tags carry a trailing "*"
      return true
    end
  end
  return false
end

-- Classes that inhibit idle without showing video (see the opacity block).
local not_video = { ["com.anthropic.Claude"] = true }

local video_timer, video_poll

local function sync_video_tags()
  local watching = false
  for _, w in ipairs(hl.get_windows({})) do
    local ws = w.workspace
    if ws and ws.visible then
      local playing = w.inhibiting_idle == true and not not_video[w.class or ""]
      if playing ~= has_tag(w, "video-playing") then
        hl.dispatch(hl.dsp.window.tag({ tag = (playing and "+" or "-") .. "video-playing", window = w }))
      end
      watching = watching or playing
    end
  end
  video_timer:set_enabled(watching)
  video_poll:set_enabled(not watching)
end

-- A reload starts a fresh Lua state (checked 2026-10-11: globals set before a
-- reload are gone after it), so the timer and hooks never pile up.
video_timer = hl.timer(sync_video_tags, { timeout = 500, type = "repeat" })
video_poll = hl.timer(sync_video_tags, { timeout = 2000, type = "repeat" })
hl.on("window.active", sync_video_tags)
hl.on("window.title", sync_video_tags)
hl.on("workspace.active", sync_video_tags)
sync_video_tags()

-- ── Blur (global) ─────────────────────────────────────────────────────────
-- BUILD.md section 5 ("NSVisualEffectView is a heavy blur"): vibrancy 0.20
-- ("macOS boosts saturation behind glass"), brightness/contrast 1.0 ("macOS
-- does not darken"). Omarchy ships blur disabled.
--
-- 3/5: effective spread (about size * 2^(passes-1)) is ~48, against ~32 for
-- section 5's original 8/3. Picked by eye on 2026-10-11, live, from 7/4 (~56),
-- where an earlier long walk had landed: 8/4, 6/4 and 4/5 (~64) were tried on
-- the way, and 3/5 is a touch less blur than 7/4 with the 5th pass's smoother
-- falloff. That walk found 12/4 (~96), 10/4 and 8/4 muddy -- the backdrop
-- turning into an undifferentiated wash rather than a suggestion of what sits
-- behind the surface -- and 6/3 (~24) overshot the other way and lost the glass.
--
-- Neither knob costs much. Hyprland's blur is dual-Kawase: `size` scales the
-- sampling OFFSETS (the same number of texture fetches, just further apart),
-- and each `pass` adds a downsample+upsample at half the previous resolution,
-- so a 5th pass works at 1/16 and 1/32 of the screen's pixels. Measured: size
-- 28 / passes 2 costs what size 7 / passes 4 does (see the opacity block). An
-- earlier note here put a pass at +30% blur work; that was never measured, and
-- the measurement says otherwise. What reach does change is how far Hyprland
-- widens each redrawn area around damage behind glass.
--
-- The reach is bought with passes rather than size on purpose: passes change
-- the character, giving the softer, more diffuse falloff a large macOS material
-- has, where more size just widens the same blur. So easing it is done with
-- size: a pass halves the spread and loses the falloff in one move. At 5
-- passes the next step down is size 2 (~32); below that, 4 passes at size 5
-- or 6 (~40/48).
--
-- Note this is only visible through whatever a surface leaves translucent, and
-- the shell surfaces no longer leave any: every shell.*.toml here now ships
-- background-alpha = 1.0, so the ONLY things these knobs still reach are the
-- unfocused window at 0.875 (the focused window is opaque, so nothing
-- blurs through it) and an app's translucent popups. The figures this was
-- tuned against were the earlier alphas -- menu/notifications 0.92, where
-- just 8% of the backdrop showed, and
-- the bar at 0.72, where it actually read -- so treat the walk below as a
-- record of how the knobs behave, not as a description of what is on screen.
-- Lowering background-alpha is still the stronger lever than widening blur.
--
-- This is only the global engine, and where it reaches differs in cost
-- (Hyprland 0.57.2's renderer, read 2026-12-08):
--  - a tiled window that is translucent (the unfocused 0.875), or leaves part
--    of itself undeclared opaque, draws from new_optimizations' cached blur of
--    the wallpaper and the background/bottom layers. The cache is redone only
--    when one of those changes; the wallpaper is a still, so that is next to
--    never. A video wallpaper would redo it every frame.
--  - a floating window, or one on the special workspace, is blurred afresh on
--    every frame that touches it (xray is off), when translucent.
--  - an app's popups (popups below) are always blurred afresh.
--  - a layer surface only through a layer rule, afresh on every frame. Ours
--    is commented out below (2026-12-08): see it for why.
-- A surface that declares itself wholly opaque at alpha 1 skips blur entirely.
--
-- A global, not a local, because this file does not have the last word.
-- Omarchy 4.6's glassy toggles (dock-glassy, which the update switched on on
-- 2026-12-07 and step 7h's dock-off dropped the same day, bar-glassy,
-- window-glassy) call default/hypr/glass.lua, which
-- sets its own blur (size 4, passes 2, brightness 0.75, vibrancy 0.35), and
-- the toggles load after hypr.looknfeel. From then until the fix the
-- unfocused window's blur was Omarchy's. hyprland-env.lua's block, at the end
-- of hyprland.lua after the toggles, applies this same table again. Two keys
-- glass.lua sets are not here, and it sets them to Hyprland's defaults anyway
-- (xray false, new_optimizations true). Probe: `hyprctl getoption
-- decoration:blur:passes` reads 5.
cllpse_macos_blur = {
  enabled = true,
  size = 3,
  passes = 5,
  -- Saturation of the blurred backdrop. BUILD.md section 5 started at 0.20
  -- ("macOS boosts saturation behind glass"); 0.30 pulled more colour
  -- through, and 0.50 (2026-10-11, picked live) more again. Pure shader
  -- parameters, no render cost.
  --
  -- Vibrancy is an ADDITIVE ceiling on HSL saturation, not a multiplier. From
  -- Hyprland's own blur shader (read out of the binary -- it is on disk
  -- nowhere):
  --
  --   saturation = clamp(hsl[1] + (boostBase * vibrancy) / passes, 0, 1)
  --
  -- applied once per downsample pass and divided by the pass count, so the
  -- boost is independent of `passes` above -- passes change the spread,
  -- never the colour. boostBase is a smoothstep over the pixel's existing
  -- saturation and its perceived brightness (0.299/0.587/0.114 through a
  -- sigmoid), so the effect is selective: the shader guards `hsl[1] > 0.0`,
  -- which means a NEUTRAL pixel gets exactly nothing, and an already
  -- saturated one has no headroom left. Worked through at 0.30 / 4 passes:
  -- #3B82F6 goes 0.901 -> 1.000, #E11D48 0.778 -> 0.971, a desaturated
  -- #6E8BA8 only 0.253 -> 0.258, and #ECECEC / #BDBDBD / any grey +0.000.
  --
  -- Which is the thing to remember here: both of our palettes are
  -- near-neutral, so vibrancy does almost nothing to the window backgrounds
  -- themselves. It only bites where something genuinely colourful sits
  -- behind an unfocused window -- a photo, a video, a syntax-highlighted
  -- editor. Don't reach for it to make the CHROME more colourful; it cannot.
  vibrancy = 0.50,
  -- How far vibrancy reaches into dark areas. Hyprland defaults this to 0,
  -- which means dark backdrops get almost no boost -- so the dark theme's
  -- glass read flat next to the light theme's. Matched to vibrancy so both
  -- themes saturate alike. Visible in the same shader math: at 0.0 every
  -- colour at lightness 0.35 gets +0.000 no matter how saturated, while at
  -- 0.30 the same row starts boosting. It enters as (1 - vibrancy_darkness)
  -- scaling both the sigmoid's knee and the smoothstep's centre, so raising
  -- it shifts WHICH colours qualify rather than how much they get.
  vibrancy_darkness = 0.50,
  -- Frosted grain, a touch above Hyprland's 0.0117 default. Worth knowing
  -- how little this shows: measured at the alphas in force at the time --
  -- menu 0.92, windows 0.875 -- only 8-12% of the noisy backdrop was
  -- visible, so even 0.2 was near-indistinguishable from this in a
  -- side-by-side, and the bar at 0.72 was the only surface transparent
  -- enough for grain to really read. With the shell surfaces now opaque,
  -- the unfocused window at 0.875 is the only place any of this lands.
  noise = 0.02,
  brightness = 1.0,
  contrast = 1.0,
  -- Blur behind an app's popups (right-click menus, dropdowns), where a popup
  -- is translucent. Hyprland's default is off, and it was off here until
  -- Omarchy 4.6's glass.lua turned it on (2026-12-07). Kept on request the same
  -- day (off for an hour in between), and set here so it holds without a
  -- glassy toggle. Blurred afresh while open, which is brief and small. Not
  -- the shell's menus: those are popups of layer surfaces, which only a layer
  -- rule's blur_popups reaches, and the rule below is off.
  popups = true,
}

-- ── Unfocused window dim: OFF, deliberately ────────────────────────────────
-- dim_inactive darkens unfocused windows as a focus cue. It was tried at 0.10
-- and removed: stacked on top of the unfocused opacity below it muddied the
-- result, and darkening works against the effect that opacity is there for.
-- The blur showing through an unfocused window is wanted here, not a side
-- effect to be suppressed -- see the window opacity block above. Set false
-- explicitly (it is also the Hyprland default) so the choice is on the record.
hl.config({
  decoration = {
    dim_inactive = false,
    rounding = 20,
    rounding_power = 2.8,
    border_part_of_window = false,
    blur = cllpse_macos_blur,
  },
  general = { border_size = 3, gaps_in = 12, gaps_out = 24 },
  -- ── Group bar: OFF ───────────────────────────────────────────────────────
  -- Hyprland draws a row of tabs across the top of a grouped window. macOS has
  -- no equivalent -- window tabbing there is per-app (NSWindow tabs, inside the
  -- app's own titlebar), never a compositor decoration -- and the strip is a
  -- 22px monospace bar that ignores the theme's typography entirely, so it
  -- reads as foreign chrome on every group.
  --
  -- Omarchy's default/hypr/looknfeel.lua styles the bar at length (font_size 12,
  -- monospace, indicator_height/gap, height 22, its own text and fill colours)
  -- but never sets `enabled`, so Hyprland's default of true stands.
  --
  -- Turning it off is the visible half of a choice this repo already made: the
  -- keybind sweep unbinds *every* group bind Omarchy ships -- SUPER+G,
  -- SUPER+ALT+G, the four SUPER+ALT arrows, SUPER+ALT+TAB, SUPER+CTRL+
  -- LEFT/RIGHT, the mouse wheel pair and the ten SUPER+ALT+code:NN slots (see
  -- the group lines of the generated keybind-unbinds.lua). With no way to form or navigate a group from
  -- the keyboard, the bar could only ever appear on a group made by a window
  -- rule, and then only as an unstyleable strip.
  --
  -- Grouping itself is untouched -- this hides the bar, it does not disable the
  -- feature. group.col.border_active / border_inactive stay theme-bound (the
  -- generated hyprland.lua sets both from colors.toml), so a group formed some
  -- other way still shows its border cue.
  group = { groupbar = { enabled = false } },
})

-- ── Blur on shell layer surfaces: OFF (2026-12-08) ────────────────────────
-- The rule at the end of this block opted Omarchy's shell surfaces into the
-- global blur above. It is commented out: every surface it named is opaque in
-- both themes (each shell.*.toml ships background-alpha = 1.0), so it drew
-- nothing, and it was not free.
--
-- Hyprland blurs a layer afresh on every frame whose damage reaches the
-- layer's box, including where ignore_alpha leaves nothing drawn: a layer
-- takes new_optimizations' cached blur only when its rule sets xray
-- (IHyprRenderer::shouldUseNewBlurOptimizations, Hyprland 0.57.2). Each
-- repaint touching a freshly blurred surface is also widened by the blur's
-- reach, about 465px on every side at size 3 / passes 5 (CRenderPass::render).
-- Every surface here but the bar is a full-screen layer -- Omarchy's
-- OverlayWindow, polkit, the lock preview and the keyboard panel anchor all
-- four edges -- so while one was up, a change anywhere on screen paid a blur.
-- Measured on the volume OSD, shown over IPC every 100ms at 165Hz with a 12px
-- probe timing compositor frames (2026-12-08), two rounds each: in the rule
-- 82-83 fps with every frame late, out of it 164-165 fps with 0-1% late.
-- Hyprland's GPU time was 67% against 58%, and 12% with no OSD up: even
-- unblurred, every step of a full-screen panel repaints the whole screen.
--
-- Kept, commented, as the whole cost of bringing glass back: lower a
-- background-alpha in a theme and uncomment it. Three things to know then.
--
-- ignore_alpha leaves any pixel below that alpha unblurred. A card and the
-- scrim behind it are one layer surface, so per layer the only controls are
-- blur on/off and this threshold; 0.6 sits between the scrims (0.25) and a
-- translucent card, so the card frosts while the backdrop stays sharp. A card
-- set BELOW 0.6 silently gets no blur, and a scrim set above it blurs the
-- desktop behind the dim. (It started at 0.1, only to keep the transparent
-- margin around a centred card from blurring into a rectangle.)
--
-- The bar would do better in a rule of its own with xray = true: that draws
-- the cached blur of the wallpaper, which is what sits behind the bar anyway,
-- at next to no cost (read from the source, not measured). xray on a
-- full-screen panel would frost the wallpaper rather than the windows under
-- its card.
--
-- blur_popups extends blur to a layer's popups (bar module menus, panel
-- flyouts).
--
-- What left the rule before it went off, each opaque:
--  - omarchy-menu, and our two plugins: window-switcher-hud
--    (omarchy-cllpse-plugin-switcher/, symlinked to
--    ~/.config/omarchy/plugins/cllpse.window-switcher) and supermenu
--    (omarchy-cllpse-plugin-supermenu/, symlinked to
--    ~/.config/omarchy/plugins/cllpse.supermenu, the launcher SUPER+SPACE
--    opens). Full-screen, with the menu's 0.25 scrim under ignore_alpha, the
--    switcher's off (showScrim in Hud.qml) and none in the supermenu by
--    default (`backdrop` in Supermenu.qml). Measured on the switcher with Qt's
--    render-loop timing while its highlight faded: frames every 16-17ms
--    (60 fps) in the rule, every 8ms (120 fps, the output's rate then) out of
--    it. The menu and the supermenu came out with it, unmeasured.
--  - omarchy-notifications (2026-12-07). Omarchy keeps its layer mapped while
--    idle (Service.qml: remapping re-evaluates focus), an invisible 873x2160
--    strip down the right edge, unmapped only under a fullscreen window, and
--    every frame of the switcher damages the whole screen. With the switcher
--    open and stepped every 250ms, a stand-in strip under this rule took late
--    frames from 7-12% to 28-29%, and the same strip unblurred cost nothing;
--    the probe inside the real strip cost Hyprland 6-7 points more GPU than
--    outside it.
--
-- Never named: omarchy-background (the wallpaper itself) and the transient
-- omarchy-bar-drag-ghost / -move-ghost surfaces.
--
-- hl.layer_rule({
--   match = { namespace = "^omarchy-(bar|osd|polkit|clipboard|emojis|reminders|image-selector|network-qr|keyboard-panel|lock-preview)$" },
--   blur = true,
--   blur_popups = true,
--   ignore_alpha = 0.6,
-- })

-- A short fade-in on the keyboard-driven panels, and on our switcher and
-- supermenu.
--
-- Hyprland fades a layer surface as it maps (`fadeLayersIn`, 60.6ms on
-- almostLinear at our speeds), but Omarchy opts its own panels out of it:
-- `default/hypr/apps/omarchy-shell.lua:5` for the bar and :12 for
-- ^(omarchy-menu|omarchy-image-selector|omarchy-emojis|omarchy-clipboard|
-- omarchy-keyboard-panel|omarchy-osd|omarchy-reminders|omarchy-network-qr|
-- omarchy-dock|omarchy-dock-apps)$. On 4.0.x that list ended at the keyboard
-- panel, which left the panels snapping in while notifications, the OSD,
-- polkit and reminders faded, so the shell was inconsistent with itself, and
-- this rule gave the panels the fade the rest had. 4.5 added the OSD,
-- reminders, the Wi-Fi QR code and the dock, so those snap in again while the
-- panels fade. That is left as Omarchy has it, by the owner's choice
-- (2026-11-13). Notifications and polkit still fade.
--
-- A later rule wins, so this is re-enabled here rather than by editing
-- Omarchy's file: layer rules accumulate, and ours load after the defaults
-- (user hypr files are read last). Verified by burst-screenshotting the menu's
-- scrim as it opens -- one hard step before this rule, a ~130ms ramp after it.
--
-- What this cannot do is fade the scrim alone. A card and its scrim are one
-- layer surface, so the compositor fades them together; per-surface, fade-or-
-- not is the whole of the control. Duration is the speed of `fadeLayersIn`
-- (`fadeLayersOut` on close) in the animation block below. Those two leaves set
-- a layer's alpha (Hyprland v0.56.2 LayerSurface.cpp:213-215, :251-253).
-- `layersIn` / `layersOut` set only its position and size, which the `fade`
-- style leaves still. The speed is shared with every other animated layer --
-- there is no per-rule duration or curve. The ~130ms ramp above was measured
-- when fadeLayersIn sat at the old 100ms floor.
--
-- The bar is deliberately NOT included: it is persistent chrome, so its fade
-- would only ever be seen on a shell restart, and Omarchy keeps it instant for
-- that reason.
--
-- The supermenu is here for the same reason the Omarchy menu is: it replaced
-- that menu on SUPER+SPACE, and should open the way it did. Omarchy's no_anim
-- list never named it, so it would fade without this line too; stating it keeps
-- the two in step if that list ever grows.
hl.layer_rule({
  match = { namespace = "^(omarchy-menu|omarchy-image-selector|omarchy-emojis|omarchy-clipboard|omarchy-keyboard-panel|omarchy-window-switcher-hud|omarchy-supermenu)$" },
  no_anim = false,
  animation = "fade",
})

-- The switcher has been in and out of the list above.
--
-- It shipped with a no_anim rule of its own: the card landed under the
-- keypress while Hud.qml faded the scrim alone (120ms, Easing.OutCubic), the
-- one split the compositor cannot make, since a card and its scrim are one
-- layer surface. It then joined this rule for consistency with the panels
-- (measured at 133ms on easeOutQuint, layersIn speed 1.33 ds), and left it
-- again because a card that ramps in reads as slower than one that is simply
-- there. Then its scrim was switched off (showScrim in Hud.qml), which left
-- the strip opening as a hard cut with nothing fading at all, and it came back
-- in for the fade.
--
-- The scrim's code and its QML fade are kept; the QML fade is now 60ms on
-- Hyprland's `default` curve, shared with the selection fade
-- (root.animDuration / root.animCurve in Hud.qml). Turned back on as things stand,
-- it fades with the card here and that QML ramp runs on top, so the dim lands a
-- little behind the card. For the split instead, take the namespace out of the
-- list above AND give it `no_anim = true, animation = "none"`: leaving it out
-- is not enough, since Omarchy's no_anim list never named it and it would
-- still fade on fadeLayersIn like any other layer.

-- The supermenu's keystroke catcher (omarchy-supermenu-catcher) is a 1x1
-- transparent surface that takes the keyboard while the card is being built,
-- and lets go by unmapping: it is destroyed and made anew on every open (the
-- plugin's AGENTS.md has why). Nothing of it is ever visible, so a layer fade
-- would only cost a snapshot at each unmap and frames nobody sees.
hl.layer_rule({
  match = { namespace = "^omarchy-supermenu-catcher$" },
  no_anim = true,
  animation = "none",
})

-- Background screen-corner masks sit on WlrLayer.Bottom right above
-- omarchy-background and must appear/disappear without a fade on modesets or
-- shell restarts.
hl.layer_rule({
  match = { namespace = "^cllpse-background-corners$" },
  no_anim = true,
  animation = "none",
})

-- ── Animation speed (4x, on whole 165Hz frames) ────────────────────────────
-- Can't live in the theme: colors.toml/shell.toml carry no animation keys at
-- all (checked shell.toml.tpl), and the shell's own per-component durations
-- (e.g. Hud.qml's 60ms selection fade) are hardcoded per QML file, not
-- theme-driven either. Hyprland's animation speed is the only lever, so this
-- has to be a hypr override, same as everything else in this file.
--
-- IMPORTANT direction: Hyprland's hl.animation `speed` is the duration in
-- tenths of a second -- SMALLER speed = FASTER animation. Verified empirically
-- (burst-screenshotted a window spawn at speed=0.3 vs speed=20; 0.3 finished
-- before the first capture, 20 was still mid pop-in several frames in). Every
-- leaf below is Omarchy's stock speed divided by 4 (4x faster), then rounded
-- to a whole number of frames at the TV's 165Hz: one frame is 6.06ms, so a
-- whole frame count is a speed in 16.5ths, written `frames / 16.5` so the
-- count reads off the line. An animation that ends between two frames shows
-- its last step for a partial frame; one that ends on a frame boundary does
-- not. The floor is 10 frames (60.6ms): six leaves (windowsOut, fadeIn,
-- fadeOut, layersOut, fadeLayersIn, fadeLayersOut) land at 6-7 frames on a
-- straight 1/4, and specialWorkspaceOut at 8, and are clamped to 10 instead,
-- rather than let the fastest animations get fast enough to look like a hard
-- cut.
--
-- Rounding moves no leaf by more than half a frame (3ms). layersIn sits on
-- exactly half (16.5 frames, 100ms) and goes up to 17, so it stays equal to
-- windowsIn as it was at 120Hz; fade (12.5 by a hair under) goes down to 12.
--
-- History: 3x on a floor of 1 (100ms), then 3.5x on a floor of 0.6 (60ms,
-- 7.2 frames) from 2026-09-11, then 4x on whole 120Hz frames on 2026-10-11
-- (asked for an even multiplier that matches 120Hz, with a 58ms floor: 7
-- frames, speeds in twelfths). Retimed to whole 165Hz frames on 2026-10-24,
-- when the TV moved to 165: the floor went to 10 frames, the whole count
-- nearest that 58.3ms (9 would be 54.5). The 3.5x step was prompted by the
-- layer fades reading a shade slow once the switcher joined the whole-surface
-- fade (see the layer rule above).
hl.animation({ leaf = "global", enabled = true, speed = 41 / 16.5, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 22 / 16.5, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows", enabled = true, speed = 16 / 16.5, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 17 / 16.5, bezier = "easeOutQuint", style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 10 / 16.5, bezier = "linear", style = "popin 87%" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 10 / 16.5, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 10 / 16.5, bezier = "almostLinear" })
hl.animation({ leaf = "fade", enabled = true, speed = 12 / 16.5, bezier = "quick" })
hl.animation({ leaf = "fadeSwitch", enabled = true, speed = 10 / 16.5, bezier = "default" })
hl.animation({ leaf = "layers", enabled = true, speed = 16 / 16.5, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 17 / 16.5, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 10 / 16.5, bezier = "linear", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 10 / 16.5, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 10 / 16.5, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces", enabled = false })
-- The special workspace's two children, not its parent: 4.5's qconsole.lua
-- sets specialWorkspaceIn and specialWorkspaceOut itself (3 and 2, the Quake
-- console dropping from the top and retracting), which overrode the parent
-- line this file set until 2026-11-13 (12 frames, slidevert), so the special
-- workspace ran at 4.5's own speed. 3/4 is 12 frames; 2/4 is 8.25, so 10.
-- The curves and styles are 4.5's.
hl.animation({ leaf = "specialWorkspaceIn", enabled = true, speed = 12 / 16.5, bezier = "easeOutQuint", style = "slide top" })
hl.animation({ leaf = "specialWorkspaceOut", enabled = true, speed = 10 / 16.5, bezier = "easeInOutCubic", style = "slide bottom" })

-- fadeSwitch is the one leaf not derived from Omarchy's speeds, since Omarchy
-- turns it off. It is the focus fade: a window going from 1.0 to 0.875 when it
-- loses focus (the opacity rule above), with the blur behind fading in as it
-- goes. Off, the opacity and the blur snapped in one frame. It runs at the
-- floor, 10 frames on Hyprland's `default` curve, the timing the switcher's own
-- fades use (root.animDuration / root.animCurve in Hud.qml), so focus changes
-- and the plugins fade alike. It was previewed live on 2026-10-09 and never
-- written down, so the next reload dropped it; written here on 2026-10-11.
-- Hyprland also runs a second, layout-side window alpha on this leaf, so it
-- moves more than the focus fade.

-- ── Presentation-popup size ────────────────────────────────────────────────
-- The floating terminal Omarchy shows for `omarchy pkg remove` / install /
-- menu actions (class org.omarchy.terminal, title "Omarchy") opens the
-- OMARCHY block-art banner via omarchy-show-logo -- built from U+2580/2584/2588
-- (upper/lower/full block). Ghostty rasterises those solid glyphs with a ~1px
-- inter-cell seam whenever the surface width does not land on a whole device
-- pixel at the monitor's fractional scale. Omarchy's default float size is
-- 875x600 (default/hypr/apps/system.lua, matched on the "floating-window" tag);
-- 875 x 1.25 = 1093.75 px -> seams. Invisible on a dark background, a stark
-- white grid on the light theme's white popup.
--
-- The width was 896 until 2026-10-17, the nearest above 875 that is a clean
-- multiple for the cell grid (896 x 1.25 = 1120 px exactly). Verified
-- 2025-09-05 by screenshotting the banner at 875..1000 in 1-4px steps: solid
-- from 896 on, seamed below. The height was Omarchy's 600. This rule loads
-- after default.hypr.omarchy (hyprland.lua requires hypr.looknfeel later), so
-- it wins by file position.
--
-- The sweep was at scale 1.25. At 1.33333 (2026-10-11 to 12) 896 x 4/3 =
-- 1194.67 px, where the seams may have been back; that was never re-swept. At
-- scale 1, since 2026-10-16, every width is whole device pixels, so this cause
-- is gone.
--
-- What sizes it now is the grid (2026-10-17). Text size 18 sets GTK's
-- text-scaling-factor to 1.5556, which Ghostty applies to its points: 9pt
-- draws 12x32 px cells, and the 14pt padding is 29 px a side. At 896 that is
-- 69 columns, and the 81-column banner wrapped into a grid of blocks. The
-- update prompt (banner, omarchy-update-confirm's box, gum's confirm and its
-- help line) is 29 rows. So:
--   width  = 2 x 29 + 81 x 12 = 1030
--   height = 2 x 29 + 29 x 32 = 986
-- Measured on the live popup, resized in place: solid and whole at 1030x986,
-- wrapped at 896, the top rows scrolled off at a height of 600.
--
-- A new text size changes the cells and the padding: re-measure both (resize
-- the popup with hl.dsp.window.resize and grim it) and redo the sums.
hl.window_rule({ match = { tag = "floating-window", class = "org.omarchy.terminal" }, size = { 1030, 986 } })
