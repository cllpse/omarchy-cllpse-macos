# Herdr theme

Herdr, the terminal workspace for coding agents, draws its terminals and the
panels around them (sidebar, tabs, cards, status dots) from a theme of its own,
not from Omarchy: four presets (`graphite`, `ink`, `moss` dark, `paper` light)
or any `~/.config/herdr-app/themes/<name>.json`. `herdr.sh` renders both
themes' `colors.toml` as two such files and makes them the app's light/dark pair:

```
themes/cllpse-macos-light.json   light
themes/cllpse-macos-dark.json    dark
```

The same step frames the focused pane like the others, in the grey `border`
hairline instead of Herdr's blue (`accent`), which is the layout's and not the
theme's: see *The focused pane's border*.

A third step, `herdr-over9k`, installs a sidebar of projects and their agents,
the coding plans' usage limits, and a timeline of the prompts in the agent
you're in, another author's mods
vendored here, and a layout of ours that shows them: see *over9k*.

Light or dark is the desktop portal's colour scheme
(`org.freedesktop.appearance color-scheme`), which `omarchy theme set` flips
through gsettings, so the app follows the theme with no hook of its own. Both
files are written on every run, whichever theme is active. The `herdr` TUI and
its `~/.config/herdr/config.toml` are a different program and untouched.

The app's icon is not this step's: `overrides/icons/verbatim/herdr-app.svg`
(Herdr's own ram-on-tile mark, kept in its colours) reaches the menu and the
switcher through `~/.icons/cllpse-color/apps/` on every theme set, outranking
the `hicolor` copy `~/.local/share/icons/` carries. See `../icons/AGENTS.md`.

## How it gets in

Read from the app's own `~/.config/herdr-app/AGENTS.md` and its `themes()`
API, 0.1.14, on 2026-11-09:

- A theme file is `{ background, foreground, selection, cursor?, ansi[16],
  colors? }`. Herdr derives the panel colours from the terminal ones and lays
  `colors` over that by name; the theme's lightness comes from `background`.
  The names are what the mods' `theme()` returns: `background`, `surface`,
  `canvas`, `chrome`, `popover`, `raised`, `hover`, `selected`, `border`,
  `input`, `foreground`, `muted`, `dim`, `accent`, `accent_foreground`,
  `solid`, `solid_foreground`, `selection`, `ring`, `working`, `blocked`,
  `done`, `idle`, `unknown`, `cursor`, `terminal_foreground`, `ansi0..15`.
  A probe mod that throws `JSON.stringify(themes())` under `herdr-app check`
  prints every preset with its derived values; that is how the list above and
  the derivation were read.
- Three places say which theme shows, in this order: the theme picker's saved
  choice for the layout (`layouts/.state/main.json`, key `theme`), the layout
  file's own `theme` (the shipped `main` has none), then `settings.json`'s.
  Each is a name or a `{light, dark}` pair. The step writes the pair into
  `settings.json` (merged; fonts and zoom stay) and into the picker's state,
  because a machine where the picker was ever used has that state and the
  setting is never consulted.
- The picker's state is the window's: held in memory while it is open, written
  when its own pick changes, never read back. So with a window open the step
  goes through the CLI, `herdr-app do app.theme --name <theme>`, which sets the
  half of the pair matching the named theme's lightness, re-reads the theme
  file, and writes the state. A pick the window already has writes nothing, so
  when the file still disagrees afterwards (an edit made while the window was
  open) the step picks `paper`/`graphite` and ours again to force the write.
  Without a window `herdr-app do` fails and the file is edited directly, which
  is safe exactly then.
- A theme file is re-read on `app.theme`, so a changed `colors.toml` lands in
  the open window by running the step again; a closed app reads it at start.

`herdr.sh --print` writes both files to stdout and changes nothing.

## The focused pane's border

Herdr's `main` layout draws every pane as a card with a 1 px `border`
hairline, and an `accent` one, the blue, in its place on the pane that has the
keyboard (`content.pane.focus` on its `main` block). The tab's only pane gets
the card too (`lone: true`), so the blue frame showed all the time. The step
sets `focus` to `{ "width": 1, "color": "border" }`: the focused pane is
framed like the others. `border` is written with it as shipped, so the two go
and come back as one value. The pane header and the tab bar still say which
pane and tab are current.

It cannot be done from the theme file: the layout names `accent` itself, and
`accent` is also the tab bar's, the settings screen's and every button's. The
layout file is Herdr's, replaced on every start (an edit moves it to
`main-edited`), so this is a click on the layout's look, kept with the
picker's pick in `layouts/.state/main.json` as
`nodes.main.pane = { border, focus, header_height }`. With the window at its
shipped value there is no record at all.

- **Window open**: `herdr-app do layout.set {layout}`, the command Herdr 98's
  own mod uses for its pane frames. It takes the whole tree, and on a shipped
  layout it keeps the click and look fields only, *every one* of them from
  that tree: a tree without the root `theme` cleared the picker's pair
  (2026-11-13). A checked mod has no live `layout()` (`null` under
  `herdr-app check`), so the step builds the tree: the layout file, with the
  state's clicks laid over it by node id (a pane's under `content.pane`,
  `header_height` as `header.height`) and its root keys (the pick) on the
  root. Afterwards it diffs the state and warns if anything besides the
  pane's look moved. Only while the window shows `main`: `layout.set`
  applies to the shown layout, so on another one the step skips and says so.
  It runs ahead of the theme pick, because the tree carries the pick the
  state file holds. `herdr-app do` returns once the window has written the
  state.
- **Window closed**: the record is written into the state file directly, in
  the shape the window writes it.

Tried on 2026-11-13 and undone the same day, for the next time:

- No frame at all. Width 0 squares the card's 10 px corners: the border is
  what rounds it. A 1 px border in the card's own fill (`background`) hides
  the frame and keeps the corners.
- No lighter card behind the terminals: `colors.background` in the theme
  file set to the canvas tone. `background` is the terminals' fill and the
  cards' (and the Files, Changes and Settings panels'), so the window became
  one tone. The pane's `background` field is not a click field, so
  `layout.set` refuses it on `main`.
- No terminal padding. `terminal_padding` is not a click field either, and
  `main` sets it, so `settings.json` cannot win; it took a personal copy
  (`layout.clone`), which never takes Herdr's updates to `main`.

## Keys: the keys dialog unbound

`herdr.sh keys`, the `herdr-keys` step, merges [`keys.json`](keys.json) in this
directory into `~/.config/herdr-app/keys.json`, which Herdr reads live. It has
the shape of Herdr's own file, sections of chord to action; a `null` action
removes the chord, anything else sets it, and chords not named are left alone.
Today it unbinds the three chords of `app.help`, the keys dialog: `ctrl-?`,
`ctrl-shift-/` and `ctrl-shift-?`, which Cmd+Shift+/ reaches through the keyd
forwarder and lands on while typing `?` into an agent. The dialog stays
reachable from the command palette (`ctrl-shift-p`).

Herdr treats any edited `keys.json` as the person's and stops refreshing it on
upgrade (its `AGENTS.md`, *Keys*), so once this has run a new default chord of
a later release has to be added by hand. `herdr.sh keys --revert` puts each
chord back as recorded on the first apply
(`~/.local/state/cllpse-macos/previous-herdr-keys`), where it is still unbound.

## over9k: the projects-and-agents sidebar, Usage and the Timeline

`herdr.sh over9k`, the `herdr-over9k` step, installs three packages of
[herunan/herdr-over9k](https://github.com/herunan/herdr-over9k):
`over9k-sidebar` (added 2026-11-21), one sidebar listing every git repo in a
projects folder with its git state, and under each the agents working there
(model, context, what they started); and `over9k-timeline` (added
2026-11-23), one panel, `over9k-prompts`, listing the prompts in the Claude
Code agent you're in, newest first, with how long each took, the tokens it
wrote, the files it changed and the commands it ran, and its reply on a
click; and `over9k-usage` (added 2026-11-23), one block, `over9k-usage`,
showing Claude's, Codex's and Gemini's 5-hour and weekly limits with when
they reset (a click opens every limit as a bar). Three parts, each live in an
open window:

- **The mods**: twelve folders in [`over9k/mods/`](over9k/mods), copied file for
  file into `~/.config/herdr-app/mods/`, and a file gone from here is removed
  there. Left alone: what Herdr writes into every mod folder (its
  `gpui-kit.d.ts`, `herdr.d.ts`, `jsconfig.json`) and the launcher's
  `over9k-new-menu/servers.json`, once there, which the person fills.
  Vendored as upstream has them at commit `193e9cc` (MIT,
  [`over9k/LICENSE`](over9k/LICENSE)); [`over9k/RECIPE.md`](over9k/RECIPE.md)
  [`over9k/RECIPE-timeline.md`](over9k/RECIPE-timeline.md) and
  [`over9k/RECIPE-usage.md`](over9k/RECIPE-usage.md) are
  upstream's descriptions of what each draws and does (their preview images
  are not vendored).
- **The layout**: `layouts/main-over9k.json`, Herdr's `main` with the column
  holding Spaces and Agents (`sidebar-lists`) replaced by one `over9k` block,
  a `usage` block (`over9k-usage`) above the sidebar's footer, where
  upstream's own layout has it: a block with that id is what makes the mod
  draw rows rather than a strip across the window's bottom, and it resizes
  the block to fit them (150 px until it does), a `timeline` block
  (`over9k-prompts`, 368 px) appended to the work row
  (`work-body`) to the right of the Files/Changes panel, and the focused pane framed in the `border` hairline as the `herdr` step
  frames main's. Generated from `layouts/main.json` on every run, so it
  follows Herdr's updates to `main` (after the step runs again), which a
  `layout.clone` copy never does. Edits to the file are overwritten. Sizes and
  the theme pick are clicks, kept by Herdr in `layouts/.state/main-over9k.json`,
  and stay. With a window open, the step switches to the layout the run that
  creates it; after that the shown layout is the person's (Ctrl+Shift+L).
  The layout is written before the mods are copied: a mod folder Herdr has
  not seen docks a copy of itself into the shown layout unless that layout
  already holds it (the Timeline asks for `"place": "right"`, Usage for
  `"bottom"`).
- **The keys**: [`over9k/keys.json`](over9k/keys.json), merged like the
  `herdr-keys` one, with its own record (`previous-herdr-over9k-keys`).
  Ctrl+Tab opens over9k's agent switcher (most recent first), Ctrl+Shift+W and
  Ctrl+Shift+X close the tab or pane and ask first when a space would go or
  an agent is still working. Upstream binds them in `global`; here they are in
  `layout:main-over9k`, because a `<mod>.<command>` key reaches only a copy
  that is showing: in `main` they would do nothing, so `main` keeps
  `tab.next`, `tab.close` and `pane.close`. Plus `mod:over9k-switcher`, the
  switcher's own Ctrl+Tab and Ctrl+Shift+Tab. Ctrl+Shift+Y hides and shows
  the Timeline (`layout.toggle:timeline`, ours, not upstream's: Herdr's tab
  bar has buttons for Files and Changes only, and upstream's full layout
  puts the Timeline in that panel behind a button of its own tab bar mod,
  `over9k-tabs`, not vendored). Hidden or shown is a click Herdr keeps. A
  chord added to `keys.json` here after the first run joins the record with
  what it held then, so revert takes it out too.

**Why a layout of our own.** A mod whose `mod.json` says `"place": "left"`
docks itself into the shown layout the first time Herdr sees it, but never
into one of Herdr's own: Herdr 0.1.16 marked the nine overlay mods as seen
and left `over9k` out of `seen.json`, waiting. `main`'s file is Herdr's
(replaced on every start; an edit moves it to `main-edited`), and on a shipped
layout `layout.set` changes clicks only. Probe:
`jq 'index("over9k")' ~/.config/herdr-app/seen.json` (a number once it showed).
If Herdr renames `sidebar-lists` or `sidebar` in a later `main`, the step
leaves the layout as it was and warns; the sidebar reads its width from the
`sidebar` node to draw its narrow rail.

**What it does once it runs.** Mods are trusted code. Everything below is the
mod's own doing, read from its source at `193e9cc`:

- Every 5 minutes, `git fetch` in each listed repo (prompts off, so it fails
  instead of asking), and `gh` for each GitHub repo's pull requests, issues
  and stars (`glab` for GitLab; not installed here, so no badges there).
- `git status` on its repos when something could have changed, a `find`
  under `~` three levels deep for project folders (git repos, `CLAUDE.md`,
  `AGENTS.md`, `.claude`), `/proc` of running `ssh`/`mosh` processes to link
  agents to the machines they work on, and Claude Code's
  `~/.claude/sessions/` and transcripts for each agent's model and context.
- It writes `~/.cache/over9k/` and `~/.local/share/over9k/` (copies of its
  `handoff.sh` and `resume.sh`, its folders and open spaces as JSON).
- Off until switched on in its Options: the hand-off rule (a block in
  `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md`, `~/.pi/agent/AGENTS.md` and
  Kimi Code's, on this computer and on any remote machine it is turned on
  for), an optional Claude Code status line in `~/.claude/settings.json`
  (any existing one kept aside), and Antigravity's. Options also has an
  Update card (`git pull` and upstream's `install.sh` in the clone it was
  installed from), shown only when over9k's footer mod reports a newer
  commit; the footer is not in this package, so it never shows here.

The Timeline, read from its source at `193e9cc`: every 2 seconds it reads the
followed agent's conversation under `~/.claude/projects/` with its
`prompts.py` (only when the file has grown), and, while the agent works,
its screen with `hc read`, for the CLI's own time and token counter. To find
which conversation runs in which terminal it reads the sidebar's
`~/.cache/over9k/agents/<terminal>.json`; without those it runs its own
`claude-info.py`, the sidebar's file byte for byte, which writes them. Claude
Code agents only; nothing leaves the machine. Its page in over9k's Options
(*Timeline* on/off) does nothing here: only `over9k-tabs` reads it.

Usage, read from its source at `193e9cc`: every 30 seconds it reads
`~/.cache/over9k/usage/claude.json` and `antigravity.json`, the plan and
account in `~/.claude.json`, and the newest Codex session file's
`rate_limits`; on each connected Herdr machine it reads the same two files.
Claude Code hands its limits only to a status line, so the Claude row needs
over9k's (`claude-statusline.sh`), which writes `claude.json`; Gemini's need
Antigravity's. Both are off here: Usage shows no Claude row, and a *Claude ·
Show its limits* link that turns over9k's status line on in
`~/.claude/settings.json`, keeping the one there (Orca's, on this machine)
aside in `~/.claude/.over9k-statusline-was.json` until it goes off. Billed by
use (Bedrock, an API key) it shows an estimated cost from the transcripts
(`api-cost.py`) instead. Its services can be hidden in over9k's Options ›
Usage.

It needs `jq`, `git` and Python 3 (`setup.sh check` in `over9k-options` names
what is missing). The over9k layout's other packages (launcher, to-do,
footer, its tab bar) are not part of this step.

**Updating it.** Take a newer commit from upstream, read what changed, and
replace `over9k/mods/` with `git archive <commit> over9k-sidebar/mods
over9k-timeline/mods over9k-usage/mods` from a clone (the three packages'
`mods/` into the one folder). Then `herdr-app check` each folder, update the commit named above,
and run the step. A mod folder upstream drops stays in the app's `mods/`
until removed by hand; the step knows only the folders it ships.

## What it carries

**Terminal**: Ghostty's palette, slot for slot, the keys Omarchy's
`ghostty.conf.tpl` uses: `ansi0` is `background`, `ansi7` is `foreground`,
`ansi8` is `muted`, `ansi15` and the cursor are `bright_foreground`, the rest
the matching hue and `bright_` hue. Plus `selection`.

**Panels** (`colors`), every one named so nothing is derived:

| Herdr | `colors.toml` |
|---|---|
| `foreground` | `foreground` (labelColor) |
| `muted` | `dark_foreground` (secondaryLabelColor) |
| `dim`, `idle`, `unknown` | `muted` (tertiaryLabelColor) |
| `surface` | `background` |
| `chrome`, `canvas` | `dark_background` (the sidebar) |
| `popover` | `lighter_background` |
| `accent`, `ring` | `accent`; `accent_foreground` white |
| `solid` / `solid_foreground` | `light_foreground` / `background` (a primary button, ink on paper) |
| `selection` | `selection` |
| `working` | `orange` |
| `blocked` | `red` (`bright_red` in dark) |
| `done` | `green` (`bright_green` in dark) |

The tones not in the palette are macOS's cuts from `textColor`, so they are
`light_foreground` over `background`: `border` 10% (light: `#e6e6e6`, which is
`darker_background` exactly), `hover` 5%, `selected` 10%, `input` 20%, and
`raised` 5% over `popover`. Herdr's presets use translucent whites for these;
opaque mixes are used here because the theme file's format is documented as
`#rrggbb`.

Herdr's own status colours are yellow for working and blue for done. Orange
and green are the palette's: the system's warning and success hues, and the
light theme's yellow is unreadable on white.

## Undoing it

`herdr.sh --revert`, which `revert.sh` runs, puts `settings.json`'s `theme` key
back as recorded on the first apply (`~/.local/state/cllpse-macos/previous-herdr-theme`,
absent means removed), moves the main layout's pick back to what it was
(`previous-herdr-picker`; through the open window if there is one, where a
pick cannot be removed, only moved, so Herdr's own `paper`/`graphite` stand in
when nothing was recorded), and removes both theme files. First, while it is
still ours, it puts the focused pane's border back: the click it found on the
first apply (`previous-herdr-frame`), else the layout file's `accent`, which
leaves no record. With the window on another layout that part skips and keeps
its record for the next run.

`herdr.sh over9k --revert`, which `revert.sh` runs ahead of that, moves an open
window off `main-over9k` and back to `main`, then takes out what over9k's
Options turned on outside Herdr on this computer, and only where it is
over9k's: its Claude Code and Antigravity status lines through its own
`setup.sh` (which puts back one it kept aside), and the hand-off rule from
each instruction file holding both its markers (a file that held only the
rule goes). Then it removes the twelve mod folders by name, `main-over9k.json`,
the files the sidebar wrote in `~/.local/share/over9k/` (the folder too, when
nothing else is in it) and `~/.cache/over9k/`, and its chords where they are
still over9k's. Herdr's clicks for the layout (`layouts/.state/main-over9k.json`)
and the sidebar's shared state (`shared.json`: pinned projects, options) are
Herdr's files and stay. A remote machine it put the hand-off rule on keeps it;
switch that off in Options before reverting.
