# hunk

hunk, the `git diff` pager, on its built-in `terminal` theme: it reads the
terminal's 16 ANSI colours, so the Omarchy palette reaches it at render time,
and Omarchy 4.5's `omarchy-theme-set-hunk` sends a running hunk SIGWINCH on
every theme switch, which makes it re-read them. The step writes
[`config.toml`](config.toml) whole to `~/.config/hunk/config.toml`: that theme,
the view settings and `watch` for `hunk diff`. The file is backed up before the
first write.

Script: [`hunk.sh`](hunk.sh) — runnable on its own; [`../apply.sh`](../apply.sh) owns the order.

## What the terminal theme covers

Read from the 0.24.1 binary (`TERMINAL_THEME_ID = "terminal"`): the editor
background and foreground come from the terminal's, added, removed and modified
lines from its green, red and blue, and the syntax scopes from its other slots.
`transparent_background` lets the terminal's own background show through the
chrome.

## Until 2026-11-13: a palette baked per theme

A `theme-set` hook, `hunk-colors.sh`, rendered the active `colors.toml` into a
`[custom_theme]` on every theme switch: diff backgrounds blended over the theme
background at 18% and 30%, and a GitHub Shiki theme for syntax, light or dark
by the `mode` key. That was on the reading that hunk could not follow the
terminal, which held for 0.21 and 0.22 (a hex-only validator and Shiki-only
built-ins). It had two costs. A hunk that was open kept its old colours after
a switch, since only a new session read the rewritten file, and syntax
highlighting never followed the palette. The step removes the hook's link and
its entry in the link record.

hunk writes this same file when you save view changes from inside it (the
"save view preferences?" prompt on quit). The next `apply.sh hunk` puts the
repo's back, so a view key belongs in [`config.toml`](config.toml).
