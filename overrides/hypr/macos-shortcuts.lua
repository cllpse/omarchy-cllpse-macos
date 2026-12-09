-- macOS-parity keyboard shortcuts, built the same way clipboard.lua's
-- "universal copy/paste/cut" already works: intercept the Cmd-style chord
-- globally and synthesize the real keystroke the focused app already
-- understands, rather than trying to teach every app a new one.
--
-- Real macOS splits word-level navigation from line/document-level: Option
-- (Alt) is the word-level modifier, Cmd (Super) is the line/document one.
-- Implemented as that true split rather than putting everything on Alt:
--   ALT + LEFT/RIGHT             word jump            (Ctrl+Left/Right)
--   ALT + SHIFT + LEFT/RIGHT     select word           (Ctrl+Shift+Left/Right)
--   SUPER + LEFT/RIGHT           line start/end        (Home/End)
--   SUPER + SHIFT + LEFT/RIGHT   select to start/end   (Shift+Home/Shift+End)
-- The last two repurpose window-focus-left/right and swap-window-left/right
-- (see keybind-allowlist.conf) -- Cmd took over the line/document role
-- here, and there was no other free slot for those WM actions once it did.
--
-- Word jump / line start-end are never guarded against terminals: Ctrl+
-- Left/Right and Home/End are already the native readline bindings there,
-- same as real macOS Terminal.app.
-- The two select rows are, since 2026-11-13: a shell has no selection to
-- extend, and Ghostty answers their chords with a scroll to the top or bottom
-- and a tab switch (see the binds below).
--
-- Close/undo/redo/save (below) ARE guarded: Ctrl+Z is SIGTSTP in a shell
-- (suspends the foreground job), Ctrl+S is XOFF (freezes terminal output),
-- Ctrl+W deletes the word being typed. Forwarding any of those into a
-- terminal would be actively harmful, so those four do nothing there
-- rather than risk it. Quit is not part of that group -- see its own note
-- further down, it uses a different mechanism entirely.

-- None of these binds repeats while held (Hyprland's `repeating` is off for an
-- o.bind without it, `hyprctl binds -j` says repeat: false), so holding
-- Option+Left moves one word, where macOS keeps moving. Turning it on would
-- send presses faster than this releases them (50 ms), the overlap the SUPER +
-- scroll note below describes, so it stays off; not tried.
--
-- Down/up split (rather than Hyprland's built-in sendshortcut) works around
-- send_shortcut sometimes leaving synthetic key state stuck/repeating --
-- see the same note in clipboard.lua and
-- https://github.com/hyprwm/Hyprland/discussions/14099
local function send_shortcut_once(mods, key)
  return function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))

    hl.timer(function()
      hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
    end, { timeout = 50, type = "oneshot" })
  end
end

-- Duplicated from clipboard.lua rather than shared: each require'd file is
-- its own Lua chunk, so a `local` there isn't visible here.
local function active_window_is_terminal()
  local window = hl.get_active_window()
  if not window then
    return false
  end

  for _, tag in ipairs(window.tags or {}) do
    if tag:gsub("%*$", "") == "terminal" then
      return true
    end
  end

  return false
end

local function unless_terminal(mods, key)
  return function()
    if not active_window_is_terminal() then
      send_shortcut_once(mods, key)()
    end
  end
end

-- Same shape as unless_terminal, but instead of doing nothing in a terminal it
-- sends a different chord there. Used for Cmd+W, where the terminal has a real
-- equivalent -- it just isn't Ctrl+W.
-- The mirror of unless_terminal: fires ONLY in a terminal. Cmd+K has no
-- non-terminal equivalent worth synthesizing -- macOS gives it to whatever
-- search or quick-switcher the focused app happens to have -- so everywhere
-- else this stays deliberately inert.
local function only_in_terminal(mods, key)
  return function()
    if active_window_is_terminal() then
      send_shortcut_once(mods, key)()
    end
  end
end

local function terminal_aware(mods, key, terminal_mods, terminal_key)
  return function()
    if active_window_is_terminal() then
      send_shortcut_once(terminal_mods, terminal_key)()
    else
      send_shortcut_once(mods, key)()
    end
  end
end

-- Word / line navigation -- safe everywhere, terminals included.
o.bind("ALT + LEFT", "Word jump left (Option+Left)", send_shortcut_once("CTRL", "Left"))
o.bind("ALT + RIGHT", "Word jump right (Option+Right)", send_shortcut_once("CTRL", "Right"))
o.bind("SUPER + LEFT", "Line start (Cmd+Left)", send_shortcut_once("", "Home"))
o.bind("SUPER + RIGHT", "Line end (Cmd+Right)", send_shortcut_once("", "End"))

-- Selection -- not in a terminal. A shell has no selection to extend, and the
-- chords these become are Ghostty's own: Shift+Home/End scroll to the top and
-- bottom of the scrollback, Ctrl+Shift+Left/Right switch to the previous and
-- next tab (its defaults, `ghostty +list-keybinds --default`). Until
-- 2026-11-13 they were sent there too, so Cmd+Shift+Left scrolled the
-- scrollback away and Option+Shift+Left changed tabs. Not press-tested.
o.bind("ALT + SHIFT + LEFT", "Select word left (Option+Shift+Left)", unless_terminal("CTRL SHIFT", "Left"))
o.bind("ALT + SHIFT + RIGHT", "Select word right (Option+Shift+Right)", unless_terminal("CTRL SHIFT", "Right"))
o.bind("SUPER + SHIFT + LEFT", "Select to line start (Cmd+Shift+Left)", unless_terminal("SHIFT", "Home"))
o.bind("SUPER + SHIFT + RIGHT", "Select to line end (Cmd+Shift+Right)", unless_terminal("SHIFT", "End"))

-- Close/undo/redo/save -- terminal-guarded, see the note above.

-- Cmd+W. Ctrl+W is "close this tab, or the window if it's the last one" in
-- most GUI apps -- Chromium and Nautilus both -- but in a shell it is the
-- readline word-erase, which is why this used to do nothing at all in a
-- terminal. (This line used to name Cursor in that list and was wrong to:
-- Ctrl+W there closes one editor tab at a time and reaches the window only
-- once the last one is gone. That error is what hid the missing close-window
-- chord -- see the Cmd+Q note below.) Doing nothing was never right: terminals do have a close-tab
-- chord, it just isn't Ctrl+W. Ghostty binds Ctrl+Shift+W to
-- `close_tab:this` and kitty binds it to `close_window` (its word for a
-- split), both of which fall through to closing the OS window when it is the
-- last tab -- which is exactly Cmd+W's behaviour. Alacritty and foot bind it
-- to nothing, so those two are no worse off than before.
--
-- Ghostty's `close_surface` (close one split, then the tab, then the window)
-- is the closer match to macOS Ghostty's own Cmd+W, but it ships with no
-- keybind on Linux, so reaching it would mean inventing a chord in
-- overrides/ghostty/ghostty.conf purely to synthesize it back. Not worth a
-- second moving part unless closing individual splits turns out to matter.
o.bind("SUPER + W", "Close tab/window (Cmd+W)", terminal_aware("CTRL", "W", "CTRL SHIFT", "W"))

-- Cmd+Shift+W: close this window. A SYNONYM for SUPER + Q below, deliberately
-- kept rather than tidied away once Q went back to meaning the window. It is
-- the chord a tabbed app's muscle memory reaches for -- read out of the
-- installed bundle, Cursor's own action table registers Close Window as mac
-- `Cmd+Shift+W` (linux `Alt+F4`, with `Ctrl+Shift+W` as a secondary) -- and it
-- is the one of the two that survives the keyd layer in Figma, where the layer
-- hands Figma a real Ctrl+Shift+W and its own menu table answers that with
-- `Close`, the window `closeActiveTab` never closes. Two routes to one result:
-- this chord through the app, SUPER + Q through the compositor.
--
-- hl.dsp.window.close(), not a synthesized Ctrl+Shift+W, for the same reason
-- Cmd+Q below is a close request rather than a Ctrl+Q: the compositor's polite
-- close is what every app already answers, so this needs no chord bound
-- app-side, and it means the WINDOW regardless of what the app's own close
-- chord walks through first. Ctrl+Shift+W is also already spoken for here --
-- SUPER + W forwards it to a terminal as close_tab:this -- so synthesizing it
-- would be the one chord that collides with an existing bind. Same request as
-- clicking the window's own close button, so an app with unsaved work still
-- gets to prompt.
--
-- No terminal guard, for the same reason Cmd+Q has none: a compositor close
-- request is not one of the destructive control characters send_shortcut_once
-- forwards. In a terminal it takes the window and its tabs with it, which is
-- what Cmd+Shift+W does in Terminal.app.
--
-- It also settles the asymmetry SUPER + W leaves in Figma (see
-- ../keyd/default.conf): there `closeActiveTab` never closes the window, not
-- even on the last tab, and this is the chord that does.
o.bind("SUPER + SHIFT + W", "Close window (Cmd+Shift+W)", function()
  hl.dispatch(hl.dsp.window.close())
end)
o.bind("SUPER + Z", "Undo (Cmd+Z)", unless_terminal("CTRL", "Z"))
o.bind("SUPER + SHIFT + Z", "Redo (Cmd+Shift+Z)", unless_terminal("CTRL SHIFT", "Z"))
o.bind("SUPER + S", "Save (Cmd+S)", unless_terminal("CTRL", "S"))

-- Cmd+K clears the terminal (screen and scrollback), via Ghostty's clear_screen
-- action -- see overrides/ghostty/ghostty.conf, which binds CTRL+SHIFT+K to it.
--
-- Routed through a synthesized chord rather than letting Ghostty bind super+k
-- directly: that was tried and did not fire even at a plain shell prompt, while
-- CTRL+SHIFT+K is proven to reach Ghostty here (with no binding for it, Ghostty
-- encoded it to the shell as ESC[107;6u -- seen with `cat -v`).
--
-- Terminal-guarded: Ctrl+Shift+K outside a terminal opens the web console in
-- Firefox, which is emphatically not what Cmd+K should do.
o.bind("SUPER + K", "Clear terminal (Cmd+K)", only_in_terminal("CTRL SHIFT", "K"))

-- App shortcuts for Chrome (new tab/reopen closed tab/reload/address bar/new
-- window/print or Quick Open/command palette) -- safe everywhere, no terminal
-- guard needed: none of Ctrl+T (transpose-chars), Ctrl+Shift+T (unbound),
-- Ctrl+R (reverse-isearch), Ctrl+L (clear-screen), Ctrl+N (next-history),
-- Ctrl+P (previous-history) or Ctrl+Shift+P are destructive readline bindings
-- the way Ctrl+Z/W/S are, so there's nothing to protect against.
--
-- Cmd+L is the one where the terminal behaviour is actively WANTED rather than
-- merely harmless, so it is ungated on purpose -- unlike SUPER+K above. In a
-- browser Ctrl+L focuses the address bar; at a shell prompt readline's Ctrl+L
-- clears the screen, which is what the same chord does in Terminal.app. One
-- bind, both behaviours, no app check needed.
-- These started as keyboard firmware key overrides, then moved here to
-- match how Z/W/S/Q already work: Hyprland can see the focused app and
-- could add per-app handling later (e.g. the Ctrl+P print-vs-Quick-Open
-- mismatch between a browser and Cursor/VSCode) -- firmware never can.
o.bind("SUPER + T", "New tab (Cmd+T)", send_shortcut_once("CTRL", "T"))
o.bind("SUPER + SHIFT + T", "Reopen closed tab (Cmd+Shift+T)", send_shortcut_once("CTRL SHIFT", "T"))
o.bind("SUPER + R", "Reload (Cmd+R)", send_shortcut_once("CTRL", "R"))
o.bind("SUPER + SHIFT + R", "Force reload (Cmd+Shift+R)", send_shortcut_once("CTRL SHIFT", "R"))
o.bind("SUPER + L", "Focus address bar (Cmd+L) / clear terminal", send_shortcut_once("CTRL", "L"))
o.bind("SUPER + N", "New window (Cmd+N)", send_shortcut_once("CTRL", "N"))
o.bind("SUPER + P", "Print / Quick Open (Cmd+P)", send_shortcut_once("CTRL", "P"))
o.bind("SUPER + SHIFT + P", "Command palette (Cmd+Shift+P)", send_shortcut_once("CTRL SHIFT", "P"))

-- Cmd+Q. NOT a synthesized Ctrl+Q -- most Linux apps (Chrome, Cursor) don't
-- bind it at all, so it silently did nothing. window.kill() was the other
-- candidate but is a hard kill: confirmed live (killed a focused Figma window
-- in under a second) that it gives the app no chance to intercept and prompt
-- "save changes?" -- unacceptable given how much of this workflow lives in
-- terminals that would die instantly and silently. window.close() sends the
-- same polite close request as clicking the window's own close button, which
-- is what apps actually listen for to show that prompt. No terminal guard
-- needed: this is the same graceful request already used elsewhere, not one of
-- the harmful control characters send_shortcut_once forwards for the others
-- above.
--
-- This closes the FOCUSED WINDOW ONLY, and that is a decision taken twice --
-- read it before changing it back on the strength of "but Cmd+Q quits the
-- app". The bind shipped exactly like this first (0b0f99a), was promoted to a
-- class-wide sweep two days later (8eac53a) on precisely that reasoning, and
-- has now been put back on purpose. The sweep is not gone, it moved one chord
-- over to SUPER + SHIFT + Q below; what changed is which of the two sits on
-- the key that gets hit by reflex.
--
-- Cursor is what decided it. With Q meaning the app there was no chord at all
-- for "drop one of these windows": Ctrl+W in Cursor walks the editor tabs one
-- at a time and only reaches the window once the last one is gone, so the only
-- way out was Cmd+Q, taking every other instance with it. The comment 8eac53a
-- wrote to justify the sweep -- "Ctrl+W is close this tab, or the window if
-- it's the last one, in essentially every GUI app -- Chromium, Nautilus,
-- Cursor" -- names in its own list the one app that breaks it, which is why
-- the gap read as covered for four weeks instead of as a bug.
o.bind("SUPER + Q", "Close window (Cmd+Q)", function()
  hl.dispatch(hl.dsp.window.close())
end)

-- Cmd+Shift+Q: every window of the app, on every workspace -- what Cmd+Q did
-- here until now, and what macOS itself spells Cmd+Option+W ("Close All
-- Windows"). Kept on a Q chord rather than moved to that one because it reads
-- as an escalation of the key beside it: Q closes this window, Shift+Q closes
-- all of them. Hyprland has no "quit application" dispatcher, but
-- hl.get_windows() plus a close per address is the same thing: each window
-- still receives its own polite request, so an app with unsaved work still
-- gets to prompt, per window, exactly as if you had clicked each close button.
--
-- It needs no keyd carve-out in Figma either, and that is documented rather
-- than assumed: keyd(1) says "bindings are not affected by the modifiers of
-- the layer in which they are defined ... shift+capslock+j will produce
-- shift+down as expected", so the `q = M-q` carve-out in [figma:C] passes a
-- held Shift through and Hyprland sees SUPER + SHIFT + Q.
--
-- Grouping is by class rather than pid, which is what macOS means by "the
-- app": two separately launched instances of the same program quit together.
-- get_windows()'s class filter is an **exact string match**, not a regex --
-- measured: "ghost", ".*ghostty.*" and "^chromium$" all return 0 against a
-- live com.mitchellh.ghostty/chromium window, while the full class returns
-- them. That is the opposite of Hyprland's window *rules*, where class: is a
-- regex, and it is the safe direction: no substring can drag an unrelated
-- app into the sweep.
--
-- The selector has to be passed as the `window` KEY -- close({ window = w }).
-- Every other shape builds a valid HL.Dispatcher without complaint and then
-- closes nothing: close(w), close(w.address) and close("address:0x...") were
-- all measured against a live unfocused window and left it open, with no
-- error anywhere. A bogus selector is inert rather than falling back to the
-- active window (checked with address:0xdeadbeef against a focused canary),
-- which is what makes it safe to run this as a loop.
--
-- The empty-list branch cannot normally fire (the active window is always in
-- its own class's list), but a window that unmaps between the two calls would
-- leave nothing to close; falling back to the plain dispatcher keeps the
-- keybind from silently doing nothing in that race.
-- The class guard below is load-bearing, not defensive noise. Lua stores no key
-- at all for a nil value, so `{ class = active.class }` with a nil class is
-- literally `{}` -- an EMPTY filter, which matches every window on every
-- workspace and turns this loop into "close the entire desktop". An empty
-- string is the same hazard one step milder: it exact-matches every classless
-- window rather than the focused app. Neither can reach the sweep; both fall
-- back to the plain dispatcher, which closes the focused window and nothing
-- else -- the same fallback the empty-list race above already uses.
o.bind("SUPER + SHIFT + Q", "Close every window of the app (Cmd+Shift+Q)", function()
  local active = hl.get_active_window()
  if not active then
    return
  end

  if not active.class or active.class == "" then
    hl.dispatch(hl.dsp.window.close())
    return
  end

  local windows = hl.get_windows({ class = active.class })

  if #windows == 0 then
    hl.dispatch(hl.dsp.window.close())
    return
  end

  for _, window in ipairs(windows) do
    hl.dispatch(hl.dsp.window.close({ window = window }))
  end
end)

-- ── Everything else Cmd does: forward SUPER + <key> as CTRL + <key> ─────────
-- The binds above are the chords that need THOUGHT -- a terminal-aware
-- variant, a different key entirely, a window sweep. Everything below is the
-- boring majority, where macOS's Cmd+<key> and Linux's Ctrl+<key> are already
-- the same action and the only thing missing was the translation.
--
-- Enumerated by hand before; generated here, because the enumerated list was
-- the actual problem. Figma is the case that exposed it: Cmd+D duplicate,
-- Cmd+G group, Cmd+A select-all, Cmd+B/I/U, Cmd+F find, Cmd+/ quick actions,
-- Cmd+[ / Cmd+] send backward/forward -- none of which were listed, all of
-- which are the plain forward. Adding them one at a time is how you end up
-- doing this again for the next app.
--
-- Left OUT of keybind-allowlist.conf on purpose, all of them. The allowlist's
-- rule is "anything bound and not listed gets an hl.unbind() generated", and
-- those unbinds land in the `keybinds` block, which sits ABOVE this one in
-- bindings.lua. So an omitted chord is unbound first and re-bound here --
-- exactly the SUPER+W pattern, and the right semantics for a blanket claim:
-- whatever Omarchy binds to one of these now or in a future release is
-- removed, and this file's version is the one that survives. Listing them
-- instead would let both register.
--
-- Terminal-guarded without exception, and not defensively: Ctrl+D is EOF,
-- Ctrl+U kills the line, Ctrl+B/E/A move the cursor, and Ctrl+[ IS Escape.
-- Forwarding any of those into a shell would be actively destructive, so the
-- whole generated set does nothing in a terminal rather than being audited
-- key by key.
--
-- H and M are deliberately absent. On macOS Cmd+H hides the app and Cmd+M
-- minimises the window -- system actions the focused app never sees -- so
-- forwarding them would not reproduce macOS, it would invent something
-- (Ctrl+H opens browser history). Leaving them unbound is the honest match.
-- `grave` is out for the same reason: Cmd+` cycles an app's windows on macOS,
-- while Ctrl+` toggles the terminal panel in Cursor.
local FORWARD_LETTERS = { "A", "B", "D", "E", "F", "G", "I", "J", "O", "U", "Y" }
local FORWARD_DIGITS = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" }
local FORWARD_PUNCTUATION = {
  "bracketleft", "bracketright", "slash", "backslash",
  "semicolon", "apostrophe", "comma", "period",
}

-- Shift is forwarded for letters and punctuation (Cmd+Shift+G ungroups in
-- Figma, Cmd+Shift+[ sends to back) but not for digits: Cmd+Shift+<digit> is
-- not a shortcut anywhere this targets, and 10 inert binds are 10 more lines
-- in the generated unbinds for nothing.
local function forward_group(keys, with_shift)
  for _, key in ipairs(keys) do
    o.bind("SUPER + " .. key, "Cmd+" .. key .. " -> Ctrl+" .. key,
      unless_terminal("CTRL", key))

    if with_shift then
      o.bind("SUPER + SHIFT + " .. key, "Cmd+Shift+" .. key .. " -> Ctrl+Shift+" .. key,
        unless_terminal("CTRL SHIFT", key))
    end
  end
end

forward_group(FORWARD_LETTERS, true)
forward_group(FORWARD_DIGITS, false)
forward_group(FORWARD_PUNCTUATION, true)

-- ── Zoom: Cmd+scroll and Cmd+= / Cmd+- ─────────────────────────────────────
-- SUPER + scroll was free to take: Omarchy binds it to workspace switching
-- (default/hypr/bindings/tiling.lua:80-81) and keybind-allowlist.conf already
-- drops both, so nothing had to be given up for this.
--
-- Why a keystroke and not a scroll event: Hyprland cannot synthesize one.
-- Enumerating hl.dsp live gives cursor, dpms, event, exec_cmd, exec_raw, exit,
-- focus, force_idle, force_renderer_reload, global, group, layout, no_op, pass,
-- release_input_capture, send_key_state, send_shortcut, submap, window,
-- workspace -- every one of which moves keys, windows or workspaces. There is
-- no pointer-axis dispatcher, so "make the app see Ctrl+scroll" is not
-- available at this layer; it would take an evdev-level remapper (keyd,
-- interception-tools) running as a service, which this repo installs nothing
-- of. One zoom step per wheel notch is the approximation, and it is a close
-- one on a notched wheel -- the Pulsar here has no free-spin mode and no
-- trackpad is attached, so each detent is one event, not a burst.
--
-- Figma is special-cased because its canvas zoom is the BARE key. Figma
-- Desktop is Electron, so Ctrl+= there is Chromium's own UI zoom -- the whole
-- interface -- rather than the canvas. `=` and `-` unmodified are what Figma's own
-- shortcut list documents for zoom, on every platform.
--
-- Everything else gets Ctrl+= / Ctrl+-, which is what Chromium wants: it zooms
-- the page.
--
-- This one is NOT terminal-guarded, and the reason has changed. It used to be
-- that Ghostty's own defaults bound ctrl+= / ctrl+- to
-- increase/decrease_font_size -- the same thing Cmd+scroll does in macOS
-- Terminal -- so forwarding into a terminal was the wanted behaviour.
-- ../ghostty/ghostty.conf now unbinds all four of Ghostty's font-size chords,
-- because the font size belongs to `omarchy display text size` rather than to
-- the terminal, so the forward reaches the running program instead of resizing
-- anything. Left unguarded because a program is free to answer Ctrl+= / Ctrl+-
-- if it wants to; `unless_terminal` is the one-line change if that is noise.
local function active_window_class_matches(pattern)
  local window = hl.get_active_window()

  if not window or not window.class then
    return false
  end

  return window.class:match(pattern) ~= nil
end

-- Figma gets NOTHING here, which is the correct macOS match rather than a gap.
-- Figma's own shortcut for zoom is the BARE = / - on every platform -- there is
-- no Cmd+= in Figma to reproduce -- and a bare keypress needs no bind at all,
-- since nothing here intercepts an unmodified key. So the right behaviour in
-- Figma is for this chord to stay out of the way.
--
-- The first version sent a synthetic bare = when Figma was focused, which could
-- not have worked: the physical SUPER is still held while the bind runs, so the
-- app receives Meta+= rather than the = it was meant to see. Inert is both
-- simpler and actually right.
--
-- The live class is lowercase `figma-desktop`; matched loosely for the same
-- reason looknfeel-decoration.lua's opacity rule is, since the AppImage has
-- reported it both ways across versions.
--
-- With keyd's Figma layer on, which it is whenever Figma has focus (below),
-- this bind never sees Figma at all: the layer makes Cmd BE Ctrl below the
-- compositor, and `equal` / `minus` are not among its carve-outs (tab, q,
-- space), so Figma receives Ctrl+= / Ctrl+- itself. The Figma branch here
-- runs only with the layer off (keyd down). Whether Figma takes Ctrl+= as
-- canvas or as Chromium UI zoom is not recorded (found 2026-11-13); if it is
-- the UI, carving the two keys out of the layer lets this keep Cmd+= inert
-- there, as the paragraph above intends.
local function zoom(key)
  return function()
    if not active_window_class_matches("[Ff]igma") then
      send_shortcut_once("CTRL", key)()
    end
  end
end

o.bind("SUPER + equal", "Zoom in (Cmd+=)", zoom("equal"))
o.bind("SUPER + minus", "Zoom out (Cmd+-)", zoom("minus"))

-- SUPER + scroll is deliberately NOT bound, after trying it and reverting.
--
-- Synthesizing a keystroke per notch cannot work here, for two independent
-- reasons that only show up under a real gesture. send_shortcut_once presses
-- the key and schedules its release 50ms later, but wheel notches arrive far
-- faster than that, so the pairs overlap: the second notch presses a key that
-- is already down and the first release lands in the middle of the gesture.
-- And the physical SUPER is still held throughout, so what the app actually
-- receives is Meta+= rather than the bare = Figma wants.
--
-- Leaving the chord unbound is the better mechanism, not a surrender. An
-- unbound SUPER + scroll passes through to the focused window as a REAL wheel
-- event carrying the Meta modifier, which is continuous and pixel-accurate in
-- a way a stepped keystroke never is -- and Figma is a web app whose wheel
-- handler has to accept Cmd on macOS, so it reads ctrlKey || metaKey and zooms
-- on it. Omarchy's own SUPER + scroll workspace binds stay unbound (see
-- keybind-allowlist.conf) so nothing reclaims the chord.
--
-- If a future app wants a literal Ctrl+wheel instead, that is an evdev-level
-- remap (keyd, interception-tools) and not something this layer can reach:
-- hl.dsp has no pointer-axis dispatcher at all -- enumerated live, it holds
-- cursor, dpms, event, exec_cmd, exec_raw, exit, focus, force_idle,
-- force_renderer_reload, global, group, layout, no_op, pass,
-- release_input_capture, send_key_state, send_shortcut, submap, window,
-- workspace.

-- ── Cmd+Option+Space: a Files window ────────────────────────────────────────
-- Apple lists Cmd+Option+Space under Spotlight, as the way "to perform a
-- Spotlight search from a Finder window", and it opens a Finder window from
-- anywhere. This opens Files, the file manager Omarchy ships since 4.6
-- (`folio`), through the same `omarchy-launch-files` Omarchy binds to
-- SUPER + SHIFT + F. That chord is the forwarder's Cmd+Shift+F -> Ctrl+Shift+F
-- here (find in files) and SUPER + ALT + SHIFT + F is pruned, so this is the
-- one key that opens Files.
--
-- SUPER + ALT + SPACE is Omarchy's "Apps" (the dock's app grid), which
-- keybind-allowlist.conf prunes, and it stays OUT of the allowlist on purpose:
-- the `keybinds` block unbinds whatever Omarchy puts there now or later, and
-- this block, synced after it, is the one that survives -- the SUPER + W
-- pattern above. From 2026-10-09 to 2026-12-09 the chord opened Flea, from a
-- step of its own; Files took it when that step was retired.
--
-- Reachable while Figma is focused through the figma:C keyd layer's SPACE
-- carve-out, which a held ALT passes through (see below).
o.bind("SUPER + ALT + SPACE", "Files", { omarchy = "files" })

-- ── Figma: make SUPER actually BE Ctrl, below the compositor ────────────────
-- The forwarder above translates Cmd+<key>, which covers most of Figma. It
-- cannot cover the other two gestures, and that is a hard limit rather than an
-- omission: hl.dsp has no dispatcher for a pointer button or a scroll axis
-- (only cursor.move and cursor.move_to_corner), so Cmd+click and Cmd+scroll
-- cannot be synthesized at this layer at all.
--
-- Nor can they be passed through. Measured with a QML probe: SUPER + scroll
-- arrives at a Wayland client as META(Super) on 14 of 14 events, so Hyprland
-- forwards the modifier perfectly and Figma discards it -- it tests ctrlKey on
-- Linux and only honours metaKey when it thinks it is on a Mac.
--
-- So the fix is below the compositor: keyd binds the leftmeta KEY to the
-- `figma:C` layer while Figma is focused, and drops the bind the moment it is
-- not. Click, scroll and every shortcut then carry a real Ctrl, with nothing
-- synthesized anywhere.
--
-- The cost, which is real and bounded: while Figma is focused Hyprland never
-- sees SUPER, so a chord the layer does not carve out cannot reach a bind
-- here. The layer's own carve-outs are TAB (the window switcher, since Cmd+Tab
-- is the app switcher on macOS and not a Figma shortcut), SPACE (the
-- supermenu, the top bar toggle and Files: Cmd+Space is Spotlight on macOS)
-- and Q (below). WM_MOD is untouched -- it is Ctrl+Alt, and the Control key's
-- own layer (figma_ctrl) keeps Control on every chord but C -- so workspaces
-- and window management still work, which is the way out. Note the corollary:
-- in Figma, SUPER + ALT on any key the layer does not carve out emits Ctrl+Alt
-- and therefore fires the WM_MOD binds.
--
-- SUPER + Q is carved out because Figma cannot answer it at all: its menu
-- table registers Quit as Electron's `Command+Q`, which is macOS-only, so on
-- Linux the Ctrl+Q the layer would otherwise emit lands on nothing. The
-- carve-out sends a clean Meta+Q to the SUPER + Q bind above, which closes the
-- focused window; a held Shift passes through the same carve-out to
-- SUPER + SHIFT + Q, which closes every Figma window -- see
-- overrides/keyd/default.conf for the measurement.
--
-- SUPER + W is NOT carved out, because Figma does answer it:
-- `CommandOrControl+W` is bound to closeActiveTab, which is the same chord
-- this file's own SUPER + W would have synthesized. It closes the TAB though,
-- not the window, and not even on the last tab.
--
-- No daemon and no watcher: `window.active` fires on every focus change, and
-- the guard below means a process is spawned only when the Figma boundary is
-- actually crossed, not on every focus event.
local FIGMA_KEYD = (os.getenv("HOME") or "") .. "/.local/bin/cllpse-figma-keyd"

local function active_class()
  local window = hl.get_active_window()
  return (window and window.class) or ""
end

local function figma_focused()
  return active_class():match("[Ff]igma") ~= nil
end

local function set_figma_keyd(on)
  hl.dispatch(hl.dsp.exec_raw(FIGMA_KEYD .. (on and " on" or " off")))
end

-- Seeded from the CURRENT focus rather than assumed off. A reload builds a
-- fresh Lua state while keyd keeps whatever runtime bind it already had, so
-- starting from `false` with Figma focused would leave the two disagreeing --
-- and the next focus change would compare want=false against state=false, skip
-- the dispatch, and strand leftmeta as leftcontrol system-wide.
local figma_keyd_on = figma_focused()
set_figma_keyd(figma_keyd_on)

-- LEVEL-triggered going in, edge-triggered coming out, and the asymmetry is
-- the whole point.
--
-- `figma_keyd_on` is this file's BELIEF about a daemon it cannot interrogate.
-- keyd has `listen` and `monitor` and no way whatsoever to report its runtime
-- binds, so a disagreement between the two is undetectable from here -- and
-- keyd restarts underneath us for real: it segfaulted twice in four days, and
-- keyd.service.d/restart.conf now deliberately respawns it, which drops every
-- runtime bind by design.
--
-- A plain `want == figma_keyd_on` guard LATCHES on that. Crash while Figma has
-- focus and this still says `on` against a daemon holding nothing; focusing
-- Figma again compares true against true, skips the dispatch, and the remap
-- never comes back for the life of the session. That is a silent, permanent
-- loss of Cmd+click and Cmd+scroll whose only cure is a hyprctl reload.
--
-- So the `on` direction re-asserts unconditionally and cannot drift for longer
-- than one focus event, while `off` keeps its guard: the skipped case is
-- want=false against state=false, which is focus moving between two non-Figma
-- windows -- the common case, and the one worth keeping free. Dropping `off`
-- is safe to repeat anyway (a `keyd bind reset` against a daemon holding
-- nothing is a no-op), it just is not worth a spawn.
--
-- Cost of the change: one ~3ms helper spawn per focus INTO Figma, rather than
-- per Figma boundary crossing. Still human-rate, and still no daemon.
hl.on("window.active", function()
  local want = figma_focused()

  if not want and not figma_keyd_on then
    return
  end

  figma_keyd_on = want
  set_figma_keyd(want)
end)

-- Hyprland exiting must not leave the remap behind. A runtime keyd bind
-- outlives the compositor -- it is dropped only by `keyd bind reset`, a keyd
-- restart or a reboot -- so without this, quitting Hyprland while Figma had
-- focus would hand the next session a meta key that types Ctrl, with nothing
-- on screen to say why.
hl.on("hyprland.shutdown", function()
  -- `exact`: the helper otherwise applies the focus it reads from Hyprland,
  -- which may still be Figma as Hyprland exits.
  hl.dispatch(hl.dsp.exec_raw(FIGMA_KEYD .. " off exact"))
end)
