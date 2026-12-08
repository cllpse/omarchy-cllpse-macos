# overrides/

Everything the `omarchy-cllpse-theme` themes need that lives **outside** an
Omarchy theme folder — fonts, fontconfig, GTK settings, font hinting, Hyprland
env var + window decoration (rounding, blur), Cursor and VS Code editor prefs, and colour
configs for apps Omarchy doesn't theme. Omarchy's design puts all of this at
machine level (it applies to every theme, reading whatever palette is active),
so it can't ship inside a theme folder.

## Use

**Never with `sudo`.** These are user-level scripts keyed on `$HOME`; as root
that is `/root`, so everything installs into root's home and leaves your desktop
untouched — and `gsettings` fails silently, because root has no session bus, so
the run *looks* like it worked. The six steps that need root call `sudo`
themselves when they get there. `lib.sh` refuses outright if `EUID` is 0, and
`revert.sh` sources it for that (it did not until 2026-11-12, so `sudo
./revert.sh` undid the system half and ran the user half against `/root`).

```bash
./apply.sh                  # pick what to run, or everything if there is no terminal
./apply.sh bar              # reset the top bar to the declared layout, and nothing else
./apply.sh --all            # everything, no prompt
./apply.sh --look           # only the steps that change how the desktop looks
./apply.sh cursor icons     # only these, still in the canonical order
./apply.sh --list           # every id, and which six need sudo
./revert.sh                 # undo everything, restoring what the machine had before
./figma/figma.sh            # install or update Figma Desktop, then run apply.sh --all
```

**Selection is by step, not by folder** — the inline steps (gsettings, the theme
apply, `hyprctl reload`, Btrfs) are selectable too, so `--all` is exactly the
old behaviour. Picking is two stages. The first is a single choice — **Reset the top bar to the
declared layout**, **Look and feel only**, **Install or update Figma Desktop**,
**Run everything**, or **Choose specific steps…** — so
Enter acts on whatever is highlighted, no Space needed. Only the last
opens the checklist, which is a **batch**: Space toggles as many as you like,
Enter runs them all. Ticked rows show `☑`, unticked `☐`. Whatever you pick,
the run prints the batch in execution order before it writes anything. One flat list cannot
express this: "run everything" has to win over anything ticked beside it,
so as a checkbox it either short-circuits the rest or is itself ignored.

**Look and feel only** is the 27-step subset that changes how the desktop
*looks*: fonts and hinting, the theme, Hyprland's decoration (rounding, borders,
blur), the bar, the menu's app icons, and the per-app theming that makes
terminal tools follow the palette. `hypr` is in as a whole, since the fenced
snippets carrying the decoration also carry the keybinds — you cannot take one
without the other. `bash` is out: its block is shell aliases, and
its fzf and `lsd` colours follow the active theme at every new shell on their
own. The set
leaves out keyboard layout, the `git` pager, session env, the repair hook, input
remapping, which file manager the desktop asks for (`flea`), the Twister's
firmware (`twister`), and everything
needing sudo or the network; also `display`, a
hardware preference that can resize everything on screen, and `chromium-user`,
whose neutral UI is appearance but which also sets page zoom and Chromium's
UI scale. The set is named explicitly in `apply.sh` and validated
against `STEPS` at startup, so a typo in it fails loudly instead of quietly
dropping a step. `--look` is the same set without the prompt.

`hypr-reload` is not in the checklist and is not yours to pick: it is how a
partial run *lands*. A full run already has it in canonical order; a partial one
would otherwise leave the decoration, binds and input tuning sitting in the
config unread. It is appended to a partial selection — including named ids on
the command line — that holds a step writing something Hyprland reads, and still
runs in its canonical position, last, rather than where it was added.

Those steps are listed by id in `HYPR_RELOAD` rather than inferred: `hypr`,
`flea`, `display`, `xkb`, `keyd` and `theme`. Any other step on its own, `bar`
or `ryzen` or `chromium-policy`, leaves Hyprland alone. Until 2026-11-13 the
list was the other way round, the two steps that needed no reload (`bar` and
`tailscale`), so every other single step rebuilt the whole Lua state for
nothing, and each reload wiped any live `hyprctl eval` preview.

**A step that exits non-zero ends the run**, `set -e` being what it is, and
`apply.sh` then names it, lists the selected steps it left unrun and gives the
command to re-run it alone. Before that the stop was silent: from 2026-10-16 to
24 every full run ended after step 7e, ahead of the theme and all six sudo
steps, and the only sign was that it no longer asked for a password. It is an
`EXIT` trap rather than `|| report` on each call, because inside an `if` or `||`
bash switches `set -e` off for the whole of an inline step.

`bar` is the first entry in the menu and the first step in `STEPS` because it is
the cheapest and most repeated thing here: Omarchy's bar is drag-reorderable
with no setting to turn that off (see [`omarchy/README.md`](omarchy/README.md)
§5), so knocking a widget out of place is a thing that just happens. Like
`figma` it is marked `optin`, which keeps it out of `--all` — a full run already
writes the layout as part of the `omarchy` step — and out of the stage-two
checklist, having had its own entry above.

`ryzen` is `optin` too, for a different reason: it writes the CPU's power
limits, a thermal decision for one machine that should be made by asking for it
rather than swept up in a full run (`figma.sh`'s `--all` included). `dsc` is
`optin` for the same reason, on the display side: it pushes one TV's DSC
compression past what its adapter states it can decode. `brwsr` is `optin` for
`figma`'s reason and one more: it downloads and installs an application, and it
makes brwsr the default browser, which a full run should not take back from a
browser picked since. None of the three has a top-level entry, so all three
stay in the checklist (with `twister`); the checklist skips `bar` and `figma`
by id rather than skipping every `optin` step. Run them with `apply.sh ryzen` /
`apply.sh dsc` / `apply.sh brwsr` or by ticking them.

Ticking anything in that checklist also runs `state`, which records what the
machine had before — only useful if it happens on the first run that changes
something, so it rides along rather than being yours to remember. A numbered
prompt stands in where gum is absent.

The menu re-reads the active theme's `gum_env.lua` before it draws. Omarchy
exports those `GUM_*` colours through `hl.env` at **session start**, so they are
whatever theme was active at login — switch theme afterwards and every gum menu
keeps the old palette, because a running process's environment cannot be
changed. That shows up as black-on-white under a dark theme, and looks fine to
anyone who logged in on light. Resolving the file at run time instead means the
picker follows a theme switch with no relogin.

**Prerequisites are pulled in automatically**, and announced when they are.
Some steps are inert or actively wrong alone: `monospace` points the monospace
font at a family `fonts` installs, `theme` asks Omarchy to set a theme
`symlinks` puts in place, `omarchy` enables a plugin id whose directory is that
same symlink, `keyd` defines the `figma:C` / `figma_ctrl:C` layers that
`hypr`'s `macos-shortcuts.lua` actually binds, `flea` binds SUPER+ALT+SPACE in a
block that only survives if it lands after the `keybinds` block `hypr` writes,
and `figma` installs the app whose launcher entry `applications` corrects.
`monospace` and `theme` also pull in `state`, which records the font and theme
revert.sh puts back (on their own they did not until 2026-11-12, so revert had
nothing to restore). `--list` shows what each one needs.

Order is always the canonical one regardless of what you pick or the order you
name it in: several steps only work after an earlier one — `hypr-reload` reloads
Hyprland against the keyd that `keyd` just restarted — and letting the menu
reorder them would be a silent way to break a run.

Skipping the six sudo steps means the run needs no password at all, which is
the quickest way to reapply the user-level half of the config.

`figma/figma.sh` and `brwsr/brwsr.sh` are the odd ones out: the only scripts
here that download and install an **application** — `apply.sh` otherwise
installs nothing. brwsr's release carries its own installer, which the step
runs; see [`brwsr/README.md`](brwsr/README.md). Figma has no self-updater, so installing and updating are one
command. `--check` reports installed vs. latest and changes nothing; the rest of
its flags are in the root [`README.md`](../README.md#figma-desktop--installing-and-updating-it).

`revert.sh` only ever **undoes** — it never picks a font or theme for you. Omarchy
has no `font reset` / `theme reset`, so `apply.sh` records the font and theme the
machine had *before* it first ran (in `~/.local/state/cllpse-macos/`) and
`revert.sh` puts those back. Values that are already ours are refused at record
time, so re-running `apply.sh` can't turn revert into a no-op.

With nothing recorded, revert deletes the `fonts.conf` that `omarchy-font-set`
generates — `monospace` then falls back to the packaged default on its own — and
tells you the terminal configs may still name SF Mono rather than guessing a
replacement.

Both are idempotent and safe to re-run. Neither needs sudo except six steps in
each — keyd's config plus the `keyd` group grant (`apply.sh` step 8b),
installing/removing the Chromium managed-policy file (step 9), the Chromium
theme extension's CRXs, policy writer and passwordless rule (step 9b), the CPU
power limits (step 10), the TV's DSC bit rate (step 10b) and `/etc/fstab`'s
Btrfs compression level (step 11) — everything else in both scripts is
user-level.

## Before running `apply.sh`

**`apply.sh` installs nothing** — no packages, no gh extensions, no mise tools.
Install these first for a complete result. The two applications it does
install are behind opt-in steps: Figma Desktop (`figma`) and brwsr (`brwsr`).

| Channel | Install | Needed for |
|---|---|---|
| `pacman -S` | `lsd` `bat` `lazygit` `yazi` `lazydocker` `starship` `fzf` `jq` `ghostty` `sqlite` | theme configs (step 7 / 7\*), the Cursor + `shell.json` merges (`jq`), Cursor's layout-mode correction (`sqlite3`, step 7). `imagemagick` was listed here for the app-icon hook, which has been SVG-only and ImageMagick-free since `7f57c0c` |
| `yay -S` (AUR) | `bibata-cursor-theme-bin` | the cursor theme. Genuinely AUR — `pacman -S` will not find it |
| `pacman -S` (`extra`) | `msedit` | the `edit` alias. Needs no theme config — see *How each app is themed* |
| `pacman -S` (`omarchy` repo) | `cursor-bin` | the editor step 7 merges `settings.json` into, and the one the *Cursor marketplace* row below extends. Absent, the merge is skipped with a message saying so (the merge-by-hand message is for a `settings.json` `jq` cannot parse) |
| `omarchy-install-editor-vscode`, optional | `visual-studio-code-bin` | the `vscode` step, which merges the same `settings.json` and chrome into VS Code. Install it **before** that step: the installer overwrites `~/.config/Code/User/settings.json`. Microsoft's build only; Code - OSS and VSCodium keep their profiles elsewhere (`cursor/editors.sh`). Absent, the step is skipped with a message saying so |
| `yay -S` (AUR) + `pacman -S` | `ytm-player` (AUR) `python-secretstorage` (`extra`) | the music player. Step 7 writes its preferences through `ytm/config-prefs.py`, renders `themed/ytm-player.toml.tpl` and installs the `ytm-player.sh` theme hook, so its colours follow `omarchy theme set` like everything else. `python-secretstorage` is separate and easy to miss: without it `cllpse-ytm-signin` cannot read the Chromium keyring and sign-in fails through a `yt-dlp` path that gives no useful error |
| `pacman -S` | `avr-gcc` `avr-libc` `dfu-programmer` | the Twister's firmware build and flash (step 7k, opt-in): the compiler and C library for the ATxmega128A4U, and the Atmel DFU flasher. Only `twister.sh build` and `flash` need them; the step itself does not. Absent, those two say so and stop |
| `yay -S` (AUR) | `ryzenadj` | the CPU power limits (step 10), and only on the machine this repo was measured on — a Ryzen 7 8745HS in a Geekom A8. The step checks `/proc/cpuinfo` and DMI before writing anything, so on any other hardware it is inert whether or not `ryzenadj` is installed. `ryzen_smu` (DKMS) is optional and only buys the read-back of the live limits |
| `pacman -S` (daemon) | `keyd` | Figma's Cmd+click / Cmd+scroll (step 8b). The first dependency that is a system service rather than a program — `tailscale` below is the other — and one of the two `apply.sh` configures with **sudo** (`ryzenadj` above is the other) — it writes `/etc/keyd/default.conf` and adds you to the `keyd` group. Install it *before* applying, or the step skips and you re-run later |
| `pacman -S` (daemon) | `tailscale` | reaching this machine's shell from the tailnet (step 7i). The second dependency that is a system service, and unlike `keyd` it needs no sudo here — install it with Omarchy's own `omarchy-install-service-tailscale`, which enables the daemon, logs in, and grants this user Tailscale's operator bit, which is what keeps step 7i passwordless. Absent, the step skips and says so |
| AUR, via `omarchy pkg aur add` | `flea-bin` | the file manager (step 7j): folders, "Show in folder" and Open/Save dialogs all go to Flea, opened on SUPER+ALT+SPACE. The fourth dependency `apply.sh` configures but does not install. Upstream's recommended package: `omarchy pkg aur add flea-bin`, kept current by `omarchy update`. Omarchy's repository carries the same release as `flea` a day or more later. Install one, never both. Absent, the step skips and gives the command |
| `mise use -g` | `hunk` `gh` | the `git diff` pager, on its own terminal-following theme; `gh` is what the row below runs through — this machine takes it from mise rather than `pacman`, so it is missing from a package-list restore too |
| `gh extension install` | `dlvhdr/gh-dash` | the `dash` alias, and its theme-set colour hook |
| Omarchy menu: Install > AI > T3 Code | the app's self-updating AppImage, `~/.local/share/t3code/` (Omarchy 4.5; the `t3code-bin` package before) | the coding-agent app whose 57 colours step 7's template all sets from the theme (Omarchy's sets 25, and T3 Code generated the rest from the accent's hue: a blue-violet cast under both themes). Absent, the step skips and names the menu entry |
| AppImage, from [`stablyai/orca`](https://github.com/stablyai/orca)'s releases | Orca | the agent IDE whose terminal themes step 7 renders from both themes' palettes as Warp YAML, for Orca's own Import from Warp. Orca keeps what it imports, so the import is done once by hand, in its Settings. Absent (Orca has never run), the step skips and says so |
| the unpacked Linux build in `~/Applications/superset/` | Superset (Paradev) | the agent workspace app whose Changes tree draws seven of its file icons (README, changelog, diff, log, lib, document, settings) on an opaque square, until step 7 blanks one stray path in its `app.asar`. Absent, the step skips and says so; the AppImage build is not patchable. Its light/dark themes (step 7, `superset-theme`) need only its CLI, `~/.superset/bin/superset`. Its unassigned shortcuts (step 7, `superset-hotkeys`) need it closed, and `npm` once, for a leveldb module cached in `~/.cache/cllpse-macos/superset-hotkeys/` |
| the desktop app, `~/.local/bin/herdr-app` | Herdr | the terminal workspace for coding agents, whose window step 7 themes from both palettes: two files in `~/.config/herdr-app/themes/`, and the light/dark pair set in its `settings.json` and in the main layout's picked theme, through the open window when there is one; the main layout's focused pane loses its blue (`accent`) border, framed like the others. Only `~/.config/herdr-app` is required (Herdr has run once); without the app's CLI an open window shows the pair at its next start. Absent, both steps skip and say so. The `herdr-keys` step removes the keys dialog's chords from its `keys.json`, after which Herdr no longer refreshes that file on upgrade. The `herdr-over9k` step installs the over9k sidebar's mods (vendored here, nothing to download) (its sidebar, and the Timeline of the focused Claude Code agent's prompts) and a `main-over9k` layout that shows them; once running they call `git`, `gh`, `jq` and Python 3 (`glab` for GitLab badges) and do without what is missing |
| GitHub release, verified with `gh` | [`thijsvos/torrentTUI`](https://github.com/thijsvos/torrentTUI) | the BitTorrent client, whose config step 7 writes. It is in no package manager, so the install is a release binary: download, `gh attestation verify`, `install` into `~/.local/bin`, in [`torrenttui/README.md`](torrenttui/README.md). Absent, the step skips and points there |
| `omarchy plugin add` + its own `setup` | [`io.github.thisisgm.omapods`](https://github.com/thisisgm/omarchy-pods) | the AirPods widget — the one third-party plugin step 7h's `bar.layout` names, and the only entry in it this repo does not ship. Two commands, because the widget is a front end to a daemon: `omarchy plugin add https://github.com/thisisgm/omarchy-pods` clones the plugin, and `~/.config/omarchy/plugins/io.github.thisisgm.omapods/setup` builds `librepods` into `~/.local` and enables `librepods.service`. Skip `--enable`: it would place the widget on the bar itself, and the recorded layout already names it. Without the plugin the layout entry is inert; with the plugin but no daemon the icon is there and reads nothing |
| Cursor marketplace, and VS Code's for the `vscode` step (`code --install-extension …`) | `beardedbear.beardedtheme` `beardedbear.beardedicons` | the colour + icon theme, in each editor. The only marketplace dependency in the whole override; without them the editor silently falls back to its defaults |

`hunk`, `gh`, `gh-dash` and TorrentTUI are the four that are not packages, so a
`pacman -Qqe` restore will not bring them back:

```bash
mise use -g hunk gh
gh extension install dlvhdr/gh-dash
# TorrentTUI: a release binary, verified with gh -- torrenttui/README.md
```

**How each one fails if you skip it.** Only some of these are guarded, and the
difference matters — `apply.sh` runs under `set -euo pipefail`, so "degrades" is
a property of how the call is written, not a promise:

- *Guarded, with a skip message*: `lsd` (alias + theme files), `yazi`,
  `lazydocker`, `gh-dash` and `hunk` (their theme configs), TorrentTUI (its
  config; the skip names its README for the install), T3 Code (its template),
  Orca (its two Warp themes),
  Cursor and VS Code
  (`settings.json` merge), `starship`
  (`|| skip`). `bibata-cursor-theme-bin` warns but the cursor theme is set in
  `gsettings`/`hl.env` anyway, so it falls back **visibly** — the one omission
  you will notice unprompted.
- *Guarded, with a skip message pointing at the table above*:
  `io.github.thisisgm.omapods`. The check is mechanical rather than a list —
  a first-party widget id is `omarchy.`-prefixed, so step 7h names any other id
  in the declared layout that has no directory under
  `~/.config/omarchy/plugins/`. It exists because the failure is otherwise
  completely silent: `Bar.qml` resolves an unknown widget id to a null
  component, so the slot loads nothing and the bar looks merely one widget
  shorter. The daemon behind it is *not* checked — `librepods` missing shows
  up as an icon that reads nothing, which at least points at itself.
- *Guarded, with a skip message, and the skip tells you the command*: `keyd`,
  `ytm-player` and `flea`. Without `flea`, folders, "Show in folder" and file
  dialogs stay on Nautilus and the GTK chooser, and SUPER+ALT+SPACE is never
  bound. Without `keyd`, Figma keeps Ctrl+click and Ctrl+scroll on
  the pinky; nothing else on the desktop changes, since the only remap is issued
  at runtime on Figma focus and dropped again on blur. Without `ytm-player`,
  the theme template and its hook are skipped — and `python-secretstorage` is
  reported separately, because ytm can be installed and still fail to sign in.
- *Guarded at every interactive shell rather than at apply time*: the `ls`,
  `edit`, `diff`, `log` and `dash` aliases, and the `ytm` function. The guard is
  re-evaluated per shell, so installing the tool later is enough — no re-apply
  needed.

Two of those six are worth knowing about beyond the guard:

- **`diff` shadows `/usr/bin/diff`.** Its guard is `command -v hunk`, falling
  back to `git diff`, so on every machine this targets it is always active.
  Bash does not expand aliases in non-interactive shells, so scripts — including
  `apply.sh`'s own `diff -q` — still reach diffutils, and `command diff a b`
  does too. But an interactive `diff a b` is `hunk diff a b`, which is a
  different tool with different arguments and output. It is `hunk diff` rather
  than `git diff` because both things wanted here are impossible through
  `git/pager.conf`: git pipes its output to the pager, hunk treats piped stdin
  as pager mode, and pager mode closes the files pane before config is read and
  has no `--watch` at all. The reload itself comes from `watch = true` under
  `[vcs]` in `hunk/config.toml.tpl`, not from a flag here — scoped to that
  section because a top-level `watch` breaks the pager path. Two costs come with that. watch refuses a
  non-terminal stdout and there is no `--no-watch`, so `diff > out.patch` and
  `diff | grep` fail — use `git diff`, which is unchanged and still paints
  through the hunk pager. And git-only flags (`--stat`, `-w`, `--name-only`)
  are rejected by hunk's parser, while untracked files are now included. If you
  want diffutils back, delete the line from `bash/shell.sh` rather than from
  `~/.bashrc`, or the next apply puts it back.
- **`ytm` is a function, not an alias, and it is not cosmetic.** It runs ytm
  with `:GNOME` appended to `XDG_CURRENT_DESKTOP`. yt-dlp maps that variable to
  a Chromium cookie-decryption backend and its table has no entry for Hyprland,
  so it falls through to a backend that assumes unencrypted cookies and returns
  no key — while Chromium here runs `--password-store=gnome-libsecret` and
  writes v11. Without the wrapper every cookie fails to decrypt, which breaks
  `cllpse-ytm-signin` *and* ytm's own silent session renewal, turning every
  token expiry into a manual re-signin. Hyprland stays first in the list, so
  everything else that reads the variable is unaffected.
- *Degrades with no message naming the tool*: `jq`. Every call sits inside an
  `if` condition or ends in `|| true`, so a missing `jq` skips the Cursor merge
  and step 7h instead of aborting, but nothing says why. `pi` is the exception
  that does say so — and until 2026-10-09 it was the exception that aborted the
  whole run instead.
- *Falls back silently*: the two Bearded extensions, in Cursor and in VS Code. The settings keys are written either way; the editor just uses its own default theme and icons until the extensions are installed.
- *Harmless when absent*: `bat`, `lazygit` (their config files are copied
  regardless — a config for a program you have not installed yet), `fzf`
  (`FZF_DEFAULT_OPTS` is exported and simply unused), `hunk` (git writes the
  diff to stdout and exits 0, measured — inert, not broken).
- *An actual trap*: `ghostty`. `sync_fenced` **creates** its target, so on a
  machine with no `~/.config/ghostty/config` the file it writes contains only
  our block — losing Omarchy's `config-file` line and with it the theme colours.
  See the gaps table below.

## Layout

Each override owns a directory, and each directory owns **its script and its
documentation**:

```
overrides/<name>/<name>.sh     what it does — runnable on its own
overrides/<name>/README.md     why it does it
```

`apply.sh` is an orchestrator: it sources `lib.sh` and calls those scripts in
the order the table below sets out. Two things deliberately do not live in a
folder — steps that configure the system rather than an app (gsettings, the
theme apply, `hyprctl reload`, the Btrfs mount option), which have no folder to
go in and stay inline; and the **order**, which is the one thing a per-folder
script cannot own. Sudo is needed by six steps and they are all late on
purpose, which is why `chromium/chromium.sh` takes a `user`/`policy` argument:
its two halves run at opposite ends of a run.

`lib.sh` holds what every script shares — `say`/`skip`/`backup`/`sync_fenced`/
`record_prior`, plus `STATE` and `MARK`. Sourcing it twice is harmless, so a
script works the same whether you run it by hand or `apply.sh` calls it.

## What `apply.sh` does

| # | Action | Target |
|---|---|---|
| 0 | Record the font and theme the machine had *before* the first apply, so `revert.sh` has something true to restore. Written once; values already ours are refused | `~/.local/state/cllpse-macos/previous-{font,theme}` |
| 1 | Symlink both `omarchy-cllpse-theme-{dark,light}/` folders as themes, and `omarchy-cllpse-plugin-switcher/` and `omarchy-cllpse-plugin-supermenu/` as plugins. All four are **submodules** ([dark](https://github.com/cllpse/omarchy-cllpse-theme-dark), [light](https://github.com/cllpse/omarchy-cllpse-theme-light), [switcher](https://github.com/cllpse/omarchy-cllpse-plugin-switcher), [supermenu](https://github.com/cllpse/omarchy-cllpse-plugin-supermenu)), so the step first refuses outright if any of those directories is empty — a plain `git clone` leaves it so, and symlinking a registered plugin id at nothing fails silently in the shell. A real directory already at a link path (a plugin installed from the marketplace under the same id) is refused too, where `ln -sfn` used to nest the link inside it and report success; the links are recorded for the post-update repair hook ([`hooks/README.md`](hooks/README.md)) | `~/.config/omarchy/themes/omarchy-cllpse-theme-{dark,light}`, `~/.config/omarchy/plugins/cllpse.{window-switcher,supermenu}` |
| 2 | Install SF + Comic Code fonts + the fontconfig drop-ins (UI font, and the autohinter for SF, which ships unhinted)<br>**Per-override detail: [`fonts/`](fonts/README.md), [`fontconfig/`](fontconfig/README.md)** | `~/.local/share/fonts/{SF,ComicCode}/`, `~/.config/fontconfig/conf.d/99-cllpse-macos-ui-font.conf`, `99-cllpse-macos-autohint.conf` (and deletes the retired `11-cllpse-macos-hinting.conf`) |
| 3 | Monospace → SF Mono (Omarchy's own knob) | `omarchy font set` → terminal configs + `fonts.conf` |
| 4 | GTK/GNOME fonts → SF Pro / SF Mono | `gsettings org.gnome.desktop.interface` |
| 5 | Font hinting → the default, slight: GTK's key is reset, which undoes the `none` this step set until 2026-10-12. fontconfig and Ghostty are at slight by their own defaults. GTK 4 in its default mode ignores the key and draws at slight anyway<br>**Per-override detail: [`fontconfig/`](fontconfig/README.md)** | `gsettings reset … font-hinting` (GTK/GNOME) |
| 5a | Ghostty: Comic Code at 9pt (Omarchy's text size through the GTK factor), a few non-default prefs, confirm-close-surface back on, and the unfocused cursor as a block at 10% strength by a custom shader, in place of Ghostty's hollow outline. Open windows keep what they started with<br>**Per-override detail: [`ghostty/`](ghostty/README.md)** | `~/.config/ghostty/config` (fenced block), `~/.config/ghostty/shaders/cllpse-unfocused-cursor.glsl` (link) |
| 5b | GTK window buttons → none. Hyprland draws no titlebars (Omarchy 4.6's, on floating windows, are switched off in step 6); a GTK/libadwaita app's min/max/close is its own CSD, laid out from this key. `':'` vs Omarchy's `'appmenu:close'`. Electron/Qt ignore it — Cursor's are step 7 | `gsettings org.gnome.desktop.wm.preferences button-layout ':'` |
| 5c | Danish letters on the Preonic's M0 layer — a static, single-group xkb symbols file, referenced by `hyprland-env.lua`'s `kb_layout`. **Full detail: [`xkb/README.md`](xkb/README.md).** | `~/.config/xkb/symbols/us-danish-letters` |
| 6 | Five fenced snippets into the user's own hypr config: env + cursor theme + keyboard layout + no titlebars on floating windows, decoration/blur/animations, window-switcher binds, mouse tuning, and `SUPER+SPACE` handed to the supermenu. **Full detail: [`hypr/README.md`](hypr/README.md).** | fenced blocks synced into `~/.config/hypr/hyprland.lua`, `looknfeel.lua`, `bindings.lua` and `input.lua` |
| 6b | Keybind allowlist + macOS-parity shortcuts: scan the live binds, unbind what the allowlist omits, then re-sync the parity and window-management blocks. **Full detail: [`hypr/README.md`](hypr/README.md).** | `overrides/hypr/keybind-allowlist.conf` (seeded once, user-owned, committed); `overrides/hypr/keybind-current.conf` + `overrides/hypr/keybind-unbinds.lua` (both regenerated every run in the repo itself, gitignored); three more fenced blocks (`: keybinds`, `: macos-shortcuts`, `: window-management-mod`) in `~/.config/hypr/bindings.lua` |
| 7 | The apps Omarchy doesn't theme. TUI palettes point at the terminal's ANSI slots (`gh-dash` cannot — see *How each app is themed*); `lsd` additionally needs `color.theme: custom` to read the remap. Plus Cursor's editor prefs (VS Code's too, as the separate `vscode` step), the shell aliases and Ghostty's bottom-row prompt, the `git diff` pager (hunk, on its terminal-following theme), the `pi` agent's model routing (OpenRouter's auto-router), TorrentTUI's download folder, Orca's terminal themes (both palettes as Warp YAML, imported once by hand in Orca), and a one-line fix to Superset's own bundle: seven file icons that draw an opaque square in its Changes tree, its light/dark themes (both palettes, imported through its CLI), and 75 of its shortcuts unassigned (`superset-hotkeys`, a step of its own because it needs Superset closed), and Herdr's light/dark themes (both palettes as its own theme files, picked through the open window) with the accent border off its focused pane, and its keys dialog's three chords unbound (`herdr-keys`), and the over9k sidebar of projects and their agents with its prompt Timeline (`herdr-over9k`: another author's mods, vendored, in a layout of ours built from Herdr's `main` on every run).<br>**Per-override detail: [`bat/`](bat/README.md), [`lazygit/`](lazygit/README.md), [`lazydocker/`](lazydocker/README.md), [`lsd/`](lsd/README.md), [`yazi/`](yazi/README.md), [`gh-dash/`](gh-dash/README.md), [`cursor/`](cursor/README.md), [`pi/`](pi/README.md), [`bash/`](bash/README.md), [`git/`](git/README.md), [`hunk/`](hunk/README.md), [`torrenttui/`](torrenttui/README.md), [`orca/`](orca/README.md), [`superset/`](superset/README.md), [`superset-theme/`](superset-theme/README.md), [`superset-hotkeys/`](superset-hotkeys/README.md), [`herdr/`](herdr/README.md)** | `~/.config/bat/config`, `~/.config/lazygit/config.yml`, `~/.config/lazydocker/config.yml`, `~/.config/lsd/{config,colors}.yaml`, `~/.config/yazi/theme.toml`, `~/.config/gh-dash/config.yml` (merged), `~/.config/Cursor/User/settings.json` (and `~/.config/Code/User/settings.json`), `~/.pi/agent/settings.json` (merged), `~/.config/torrenttui/config.toml`, `~/.config/hunk/config.toml`, `~/.local/share/warp-terminal/themes/cllpse-macos-{light,dark}.yaml`, `~/Applications/superset/resources/app.asar` (14 same-length byte swaps), `~/.superset/app-state.json` (via Superset's CLI), `~/.config/Superset/Partitions/superset/Local Storage/leveldb` (the `hotkey-overrides` key), `~/.config/herdr-app/themes/cllpse-macos-{light,dark}.json`, `~/.config/herdr-app/settings.json` (the `theme` key), `layouts/.state/main.json` (the pick via `herdr-app do app.theme`, the focused pane's border via `herdr-app do layout.set`) and `keys.json` (three chords removed; over9k's under `layout:main-over9k` and `mod:over9k-switcher`), `~/.config/herdr-app/mods/over9k*/` (eleven folders), `layouts/main-over9k.json`, fenced blocks in `~/.bashrc` and `~/.config/git/config` |
| 7\* | Prompt colours that must be BAKED per theme rather than named: Starship has no config-import mechanism. Plus T3 Code's colours, through a template that replaces Omarchy's.<br>**Detail: [`starship/`](starship/README.md), [`t3code/`](t3code/README.md)** | `~/.config/omarchy/hooks/theme-set.d/starship-colors.sh` (symlinked), `~/.config/starship.toml`, `~/.config/omarchy/themed/t3code.json.tpl` (symlinked) |
| 7b | Restore saved display scaling + text size. **Full detail: [`display/README.md`](display/README.md).** | `omarchy display text size`, the two scale variables in `~/.config/hypr/monitors.lua` |
| 7c | Session environment drop-ins (Figma → native Wayland). Read at session start, so they need a relogin. **Full detail: [`environment.d/README.md`](environment.d/README.md).** | `~/.config/environment.d/50-cllpse-macos-figma-wayland.conf` |
| 7d | Chromium flags (UI scale 23/17 with pixel-canvas recording, so menu separators stay one pixel row tall; a default page zoom of 150 / that scale, 110.87%, so pages sit at 1.5 device px per CSS px), overlay scrollbars, a neutral browser UI and our profile avatar. **Full detail: [`chromium/README.md`](chromium/README.md).** | fenced block in `~/.config/chromium-flags.conf` + `partition.default_zoom_level`, `extensions.theme.system_theme` and `browser.theme.is_grayscale2` in each `~/.config/chromium/*/Preferences` + `~/.config/chromium/Avatars/avatar_abstract_sandwich.png` |
| 7d2 | `--disable-font-subpixel-positioning` for Chrome and the Electron apps (VS Code, Claude, T3 Code, Cursor, Obsidian), each through the flags file its own launcher reads. Above a device scale of 1 Chromium sets hinting to none; this hands fontconfig's (the SF autohint) back. Chromium's copy is in step 7d, Figma's in its own step<br>**Per-override detail: [`font-flags/`](font-flags/README.md)** | fenced blocks in `~/.config/{chrome,code,claude-desktop,t3code,electron}-flags.conf` |
| 7e | Launcher entries. Figma Desktop's — the app gets `Name=` and `StartupWMClass` wrong for this desktop and regenerates its own entry on every launch. And T3 Code's, whose `StartupWMClass=t3code` misses its window class `com.t3tools.T3Code`: a copy with that one line corrected, derived from the package's on every run. **Full detail: [`applications/README.md`](applications/README.md).** | `~/.local/share/applications/figma-desktop-appimage.desktop`, `~/.local/share/applications/t3code.desktop`, and `~/Applications/figma-desktop/AppRun` restored if wrapped |
| 7f | App icons for the menu, which draws app rows as a plain image and cannot recolour. **Full detail: [`icons/README.md`](icons/README.md).** | `~/.icons/cllpse-flat/apps/`, `~/.icons/cllpse-color/apps/`, `~/.config/omarchy/hooks/theme-set.d/app-icons.sh` (symlinked) |
| 7f2 | Post-update repair hook — re-link what an `omarchy update` could quietly take out. **Full detail: [`hooks/README.md`](hooks/README.md).** | `~/.config/omarchy/hooks/post-update.d/cllpse-macos-repair.sh` (symlinked) |
| 7h | Five targeted `jq` writes into `shell.json`: the switcher and supermenu plugins, a transparent bar, the recorded bar layout, disabled first-party plugins. And Omarchy's dock off, through `omarchy dock visibility off`: auto-hidden it stays mapped as an invisible, blurred strip the width of the screen, which made the switcher drop frames. **Full detail: [`omarchy/README.md`](omarchy/README.md).** | `~/.config/omarchy/shell.json` (`dock.visibility` through Omarchy's command, which also drops `~/.local/state/omarchy/toggles/hypr/dock-glassy.lua`), `~/.config/omarchy/hooks/post-boot.d/cllpse-bar-layout.sh` (symlinked), `$STATE/previous-dock-visibility` |
| 7i | Tailscale SSH: one `RunSSH` pref so other tailnet nodes can reach this machine's shell — **no** `sshd`, host keys, `authorized_keys` or open port, and `ufw` untouched. Needs no sudo (Omarchy's installer already granted the operator bit) and never prompts. Also warns when the tailnet's policy allows nobody. **Full detail: [`tailscale/README.md`](tailscale/README.md).** | `RunSSH` in tailscaled's prefs, and nothing on disk |
| 7j | Flea as the desktop's file manager: the folder handler, the user-level `org.freedesktop.FileManager1` registration behind "Show in folder", and Flea's own `flea --picker` for Open/Save dialogs. That is everything `flea --default` does except its keys block, which takes SUPER+SHIFT+F from the Cmd+Shift+F forward. The step removes that block when it finds it and binds Flea to SUPER+ALT+SPACE instead (macOS's Cmd+Option+Space). Needs no sudo. **Full detail: [`flea/README.md`](flea/README.md).** | `~/.config/mimeapps.list`, `~/.local/share/dbus-1/services/org.freedesktop.FileManager1.service`, `~/.config/xdg-desktop-portal/portals.conf`, the `flea --picker` block and a `: flea` fenced block in `~/.config/hypr/bindings.lua` |
| 7j2 | brwsr as the browser: installed, or updated to its latest GitHub release when that is newer and brwsr is not running (the `.sha256` checked, the release's own `install.sh` run); made the default with the call `omarchy default browser` makes for the browsers it lists, which it cannot do for brwsr; and a row of its own under the Omarchy menu's Setup ▸ Defaults ▸ Browser, in a fence just inside the menu extension's opening brace. Re-asserts the default on every run. **Opt-in**: `--all` skips it. Needs no sudo. **Full detail: [`brwsr/README.md`](brwsr/README.md).** | `~/.local/lib/brwsr/`, `~/.local/bin/brwsr`, `~/.local/share/applications/brwsr.desktop` and its icon (all through the release's installer), `~/.config/mimeapps.list`, a `: brwsr` fenced block in `~/.config/omarchy/extensions/omarchy-menu.jsonc`, `$STATE/previous-browser` |
| 7k | The Midi Fighter Twister's top-left push cycles its own LED colour, on-device: a custom build of DJ TechTools' open-source firmware with two new switch actions (*colour cycle*, 9: next of twelve palette colours per press, kept in EEPROM; *colour toggle*, 10, by its first name: a press plays a two-second animation on the encoder, every third press a colour shift across all sixteen LEDs) and a per-encoder *colour from rotation* flag (a free EEPROM bit, SysEx tag 25). Bank 4 runs rotation plus toggle on all sixteen encoders, set over SysEx. The step itself only checks the firmware date and sets the actions and the flags; `twister.sh build` and `twister.sh flash` (sudo, DFU bootloader) put the build on, backing every setting up first and replaying it after, since the 2026 firmware factory-resets an older EEPROM layout once. **Opt-in**: `--all` skips it. **Full detail: [`twister/README.md`](twister/README.md).** | the Twister's flash and EEPROM; `~/.cache/cllpse-macos/twister/` (source + build); `$STATE/twister-config-<stamp>.txt` (backups) |
| 8 | Apply the theme — refreshes whichever cllpse-macos theme is already active, else sets dark | `omarchy theme set …` |
| 8b | keyd, for Figma alone: an identity config, the inert `[figma:C]` and `[figma_ctrl:C]` layers, the focus helper and the group grant, plus a `keyd.service` drop-in that restarts the daemon on a segfault (it has one, twice measured, and the packaged unit has no restart policy at all). The config is published — and the daemon disturbed — only when the file actually changed. Needs **sudo**. **Full detail: [`keyd/README.md`](keyd/README.md).** | `/etc/keyd/default.conf`, `/etc/systemd/system/keyd.service.d/restart.conf`, `~/.local/bin/cllpse-figma-keyd`, the `keyd` group |
| 8c | `hyprctl reload` — determinism, since autoreload already covers the hypr files. After 8b on purpose: a keyd restart drops every runtime bind, and the reload is what makes `macos-shortcuts.lua` re-seed its remap state from the live focus | the running compositor |
| 9 | Chromium managed policy: context-menu declutter, new tabs open `about:blank`, plus two force-installed extensions. Needs **sudo**. **Full detail: [`chromium/README.md`](chromium/README.md).** | `/etc/chromium/policies/managed/cllpse-macos.json` |
| 9b | Chromium theme extension: a light and a dark theme generated from the two themes' `colors.toml`, packed with per-machine keys, force-installed by managed policy and swapped live by a theme-set hook on every `omarchy theme set` (any other Omarchy theme turns it off). Installs a passwordless sudo rule for one root-owned writer and its three exact arguments, the way Omarchy's own `color.json` writer is set up. Needs **sudo**. **Full detail: [`chromium-theme/README.md`](chromium-theme/README.md).** | `/usr/local/share/cllpse-macos/chromium-theme/`, `/usr/local/bin/cllpse-chromium-theme-policy`, `/etc/sudoers.d/cllpse-chromium-theme`, `/etc/chromium/policies/managed/zz-cllpse-macos-theme.json`, `~/.config/omarchy/hooks/theme-set.d/chromium-theme.sh`, keys in `$STATE/chromium-theme/` |
| 10 | CPU power limits via `ryzenadj`, reapplied at boot and on resume. Hardware-gated, and **opt-in**: `--all` skips it; `apply.sh ryzen` or the checklist runs it. Needs **sudo**. **Full detail: [`ryzen/README.md`](ryzen/README.md).** | `/etc/default/ryzen-tdp`, `/etc/systemd/system/ryzen-tdp.service` |
| 10b | The TV's DSC bit rate: amdgpu sizes the 4K120 stream by the TV's HDMI DSC rules (12 bpp, 2:1) and then has the VMM7100 adapter decode it, so the TV's limit never applied. A root helper sets two amdgpu debugfs files, the adapter's own caps plus a forced 20 bpp (1.2:1), and a unit sets them again at every boot, since amdgpu keeps them in RAM. Gated on the TV's EDID and the adapter's USB id, never written at a mode the rate does not fit (4K144/165), and **opt-in**: `--all` skips it; `apply.sh dsc` or the checklist runs it. Needs **sudo**. **Full detail: [`dsc/README.md`](dsc/README.md).** | `/usr/local/bin/cllpse-dsc-bpp`, `/etc/default/cllpse-dsc`, `/etc/systemd/system/cllpse-dsc.service` |
| 11 | Btrfs compression: `compress=zstd` (a bare `zstd` is the kernel's level 3) → `compress=zstd:1` on every btrfs line in `/etc/fstab`, then a live `mount -o remount` of each filesystem (once: compression belongs to the filesystem, not the subvolume mount) so it doesn't wait for a reboot. Level 3 costs ~2–3× the CPU of level 1 at compression for ~5–10% better ratio — the wrong trade on a disk that was 4% full when this was decided (10% on 2026-10-09) and a CPU that is thermally capped. Rewrites **only** lines whose FS-type field is `btrfs` (a commented line, a `compress-force=`, or the same string on an ext4 line are all left alone — tested), into a temp file that `findmnt --verify` checks before it replaces anything: installed (a rename) only if it has no more errors than the live file, so an error the file already had does not block it and nothing ever needs rolling back. Until 2026-11-12 the edit was in place and a failed verify restored `/etc/fstab.pre-cllpse`, the first apply's copy, undoing every fstab edit since; that copy is still made once, for reference. Bails out entirely if the machine mounts btrfs at mixed levels. Needs **sudo** | `/etc/fstab`, plus a live remount of each btrfs mountpoint |

`7\*` is not a separate step in the script — starship, the Cursor and VS Code chrome repaint, yazi's syntect theme, gh-dash and ytm-player are all theme-set hooks installed from inside step 7. It is split out here because a hook behaves differently from a config file: it re-runs on every `omarchy theme set`.

Step 7 has two targets that are **not** config files, both in Cursor's
`~/.config/Cursor/User/globalStorage/state.vscdb`. Neither has a settings key, so
`cursor/settings.json` cannot carry them, and Cursor updates flip both:

- `cursor/unifiedAppLayout` → `agent` replaces the editor tab bar with the agent
  pane's own strip (enum `{ Agent: "agent", Editor: "editor" }`, default
  `editor`).
- `cursor/noTitlebarLayout.visibility` → `hide` applies a **-35px top inset to the
  whole workbench**, exactly one tab-strip height, on the assumption that the tabs
  themselves serve as the titlebar. With this override's `window.controlsStyle` /
  `menuBarVisibility` hidden the titlebar part is already collapsed, so the inset
  eats the tab strip instead.

Both present identically as *the tabs have disappeared*, with
`workbench.editor.showTabs` unset (still `multiple`) and every `tab.*` colour
correct. `apply.sh` writes the right value over the one wrong value only: an
absent key is Cursor's default and is left absent, any other value is a
deliberate choice and is left alone, and the
`cursor/migrateEditorMode.forceUnified` latch behind the first one is left at
`true`, because clearing it invites the migration to run again. Prior values go to
`$STATE/previous-cursor-layout` and `$STATE/previous-cursor-titlebar`, which is
all `revert.sh` acts on. Both the write and the revert are skipped while Cursor is
running — it holds that DB open and rewrites it from memory — and the running
check resolves `/proc/<pid>/exe`, since Cursor's binary is `electron` and
neither `pgrep` form is relied on: `pgrep -x cursor` found nothing when this was
written (on 3.22.7 the main process's name reads `cursor`, every helper's `electron`),
and `pgrep -f` matches its own caller.

The blur `layer_rule` that opted the shell surfaces *into* blur is commented
out (2026-12-08); the matching translucency (`background-alpha`) is the
theme's half — `*/shell.*.toml` — and every card there is opaque, so it drew
nothing. It still cost: Hyprland blurs a layer afresh on every frame that
touches it, and every surface it named but the bar is a full-screen layer. The
volume OSD, stepped every 100 ms, ran at 82 fps with every frame late in the
rule against 165 fps out of it. The menu and both plugins had left it earlier
(120 fps to 60 on the switcher), and notifications on 2026-12-07.
`looknfeel-decoration.lua` has the numbers, and what to change if an alpha is
lowered again.

A second `layer_rule` re-enables Hyprland's layer fade (measured ~130ms when `fadeLayersIn` sat at the old 100ms floor; 60.6ms now, 10 frames at 165Hz) for the
keyboard-driven panels — menu, clipboard, emojis, image-selector,
keyboard-panel — and for both plugins. The supermenu replaced the menu on
`SUPER+SPACE` and opens the way it did. The switcher has been in and out of the
rule (`looknfeel-decoration.lua` has the history): it is in again now that its
scrim is switched off (`showScrim` in `Hud.qml`), since without the fade the
strip opened as a hard cut. The scrim and its own QML fade are kept; turned back
on, it fades with the card and its QML ramp stacks on top. Omarchy opts its panels
out in `default/hypr/apps/omarchy-shell.lua` while leaving notifications, OSD,
polkit and reminders fading, so the shell was inconsistent with itself; layer
rules accumulate and ours load later, so this needs no edit to Omarchy's file.
The bar is deliberately excluded: it is persistent chrome, so the fade would
only ever show on a shell restart. A third (a fourth until the switcher's own
`no_anim` rule went) gives the supermenu's keystroke
catcher (`omarchy-supermenu-catcher`) `no_anim`: a 1x1 transparent surface the
plugin unmaps and recreates on every open, so a fade there would be a snapshot
and frames nobody sees.

Injected blocks are wrapped in `>>> cllpse-macos overrides >>>` fences (comment
leader `--` in Lua, `//` in JSONC, `#` in shell — Ghostty config takes `#`;
the one JSONC block, `: brwsr` in the Omarchy menu's extension file, sits just
inside the object's opening brace, see [`brwsr/README.md`](brwsr/README.md) §3), optionally suffixed
`: <name>` for a second/third/fourth block in the same file (`bindings.lua` carries
six: the plain one plus `: keybinds` / `: macos-shortcuts` /
`: window-management-mod` / `: supermenu` / `: flea`);
`revert.sh` deletes all of them, matching the suffix generically. Pre-existing
`~/.config/bat/config` / `~/.config/lazygit/config.yml` /
`~/.config/lsd/{config,colors}.yaml` / `~/.config/{Cursor,Code}/User/settings.json` /
`~/.config/starship.toml` are saved as `*.pre-cllpse` and restored on revert.
That is `lib.sh`'s `backup()`, which every step that replaces a user file
calls, and the first call wins. Since 2026-10-16, when there was no file to
keep, it leaves a marker under `~/.local/state/cllpse-macos/no-prior/`
instead, and revert.sh removes the file. A file with neither was never written
by apply.sh (the step skipped it, the tool not being installed yet) and revert
leaves it alone; until 2026-11-12 it removed it, which would have taken the
config of a tool installed after the apply. Before the markers, the second run
backed up what the first had written, so a revert restored our own file: seven such
backups were found on this machine (bat, lazygit, lazydocker, both lsd files,
yazi and hunk) and replaced with markers.

Cursor's and VS Code's `settings.json` are the JSON targets: `cursor/cursor.sh`
deep-merges `cursor/settings.json` into each with `jq` (`*` — our keys win,
everything else stays), then the editor's own `cursor/settings.<id>.json` on top. It refuses if the live file has JSONC comments `jq` can't parse, and
never writes an empty result. `workbench.colorTheme` is intentionally absent from
our file — `omarchy-theme-set-vscode` rewrites it to `"Omarchy"` on every theme
switch, and merging in a competing value would just lose that race.

**Re-running updates an existing block in place.** `sync_fenced` replaces the
fenced region and leaves everything around it alone, so edits to
`hypr/looknfeel-decoration.lua` reach an already-applied machine. (The earlier
`append_fenced` bailed whenever it saw the marker, which silently pinned a
machine to whatever version it first installed.) If the block already matches the
snippet the file is not rewritten at all. A fence edited by hand — an open line
with no close, the two swapped, or a block present twice — is refused with the
line numbers rather than rewritten, and revert.sh's `strip_fenced` refuses the
same files: until 2026-11-12 both would have dropped every line after an
unclosed open marker.

## Display scaling + text size

```bash
./display/save-display.sh    # capture the machine's current values into display/display.conf
./apply.sh           # restore them (step 7b)
```

`display.conf` holds three keys — `text-size`, `monitor-scale`, `gdk-scale`.
Only the two **scale variables** in `~/.config/hypr/monitors.lua` are written
(`omarchy_monitor_scale` / `omarchy_gdk_scale`, both stock Omarchy variables the
`hl.monitor()` lines reference). Monitor topology — outputs, modes, positions —
is never touched, so the same `display.conf` is safe on different hardware even
though the values themselves are a preference.

`text-size` goes through `omarchy display text size`, which moves the shell's rem
root, the GTK `text-scaling-factor` and the terminal point size together.

**One text size** (2026-10-10). Every app's body text is that one number,
18.7 desktop px at text size 18 (17.3 at 17, 14.7 at 14, 13.3 at 13), with Chromium pinned a step under it:

| App | Base size | Times |
|---|---|---|
| Omarchy shell, bar, switcher, supermenu, Flea | `base-size` = text size | — |
| GTK apps (Files, Evince, file dialogs…) | `font-name` 9pt = 12px | GTK factor |
| Chromium address bar / tab titles (and its web apps) | 14 DIP / `font-name` → 12 DIP | 23/17, pinned under the factor: 18.9 / 16.2 px |
| Google Chrome tab titles | `font-name` → 12 DIP | GTK factor (its own flags file, not ours) |
| Cursor (and VS Code, not measured): UI / editor / terminal | 13 CSS px × zoom 12/13 | GTK factor |
| Ghostty | `font-size=9` pt = 12px | GTK factor (`gtk-xft-dpi`) |

The GTK factor is round(pt × text size / 12) / pt for the 9pt UI font: 14/9 at
18 (13/9 at 17, 11/9 at 14, 10/9 at 13). So base 12px times the factor is the text size, up to that rounding.
Chromium and Electron round the factor again, to 1/64ths (100/64 at 18, 92/64 at 17, 78/64 at 14, 71/64 at 13). Omarchy anchors 12px to factor
1.0 and 9pt terminals. Its stock GTK font of 11pt (14.7px) sits above that
anchor, which put every GTK, Chromium and Electron surface ~25% above the
shell: 16-16.4px at 13. Hence the 9pt fonts in `apply.sh`'s gtk-fonts step.
The display step re-runs the text size when the GTK factor was computed for
another font size. Ghostty and Cursor are pinned in `ghostty/ghostty.conf` and
`cursor/settings.json`.

On Wayland the factor is also Chromium's and every Electron app's whole-UI
scale (toolbars, icons, pages), not a text-only one. Raising the text size
grows them with it. Chromium's is pinned under it instead, at 23/17 for text
size 18: an odd 17th, which with pixel-canvas recording keeps menu separators
one pixel row tall, and two under the one nearest the factor, so its toolbar
sits closer to GTK's header bars (`chromium/README.md` §2). It moves by hand
with the text size, and `chromium.sh` says when. Its toolbar is fixed in
DIPs, with 14-DIP address bar text whatever the GTK font: 18.9 px at 23/17.
Pages get a default zoom of 150 / the scale, 110.87%, which puts them at 1.5
device px per CSS px, with web body text at 24 px. Earlier pins:
`--force-device-scale-factor=0.95` (2026-10-11 to 12, address bar text 13.3),
then 2× with fractional scaling off (2026-10-12 to 16, 14 and 12), when the
toolbar no longer followed the text size and pages followed it through a
default zoom of 12 × the factor / 13: web body text at 21.33 px at text size
17 (133.329%; 22.98 at 18, 18.05 at 14), set at apply rather than live
(`chromium/README.md` §4).

These are **the author's values**, tuned for a 43" 3840x2160 TV, and they are
not part of the macOS look — edit `display.conf` or re-run `display/save-display.sh` on
your own machine. Since `apply.sh` reasserts them on every run, retuning by hand
and *not* re-saving means the next apply pulls you back; `display/save-display.sh` is how
you make a change stick. Scale changes land on the next Hyprland reload.

Step 8 matters more than it looks: `omarchy theme set` **copies** the theme
folder into `~/.local/state/omarchy/current/theme/` rather than symlinking it, so
it is also what publishes a theme-folder edit — a new background, a changed
`shell.*.toml` — to the live desktop.

Hinting is slight, the system's, on all three fronts that don't share a knob:
fontconfig's own default covers Qt / Alacritty, `gsettings font-hinting` (reset
to its default) covers GTK 3, and Ghostty's default covers Ghostty (Kitty
hardcodes light hinting). GTK 4 hardcodes slight in its default mode. Until
2026-10-12 the repo forced `none` on all three. SF itself ships with no hints,
so slight does nothing to it without step 2's autohint drop-in, which forces
FreeType's autohinter for the SF families (2026-10-23). The shell's text takes
it only because step 6 sets `QML_DISABLE_DISTANCEFIELD` (Qt Quick's distance
fields take no hinting). Chromium and Electron apps run above a device scale of
1, where they switch hinting off themselves; `--disable-font-subpixel-positioning`
(steps 7d and 7d2, and Figma's step) hands it back to every one of them. Not
reached at all: Figma's canvas.
Detail: [`fontconfig/README.md`](fontconfig/README.md).


## How each app is themed

Omarchy repaints the terminal's 16-colour ANSI palette from the active theme's
`colors.toml` on every `omarchy theme set`. Any TUI that names palette *slots*
rather than literal colours therefore follows a theme switch for free, with
nothing to regenerate. That is the preferred mechanism here, and most of these
take it:

| App | Mechanism | Notes |
|---|---|---|
| `bat` | ANSI | `--theme=ansi` |
| `lazygit` | ANSI | colour names + `bold`/`reverse` per theme key |
| `lazydocker` | ANSI | same gocui colour layer and vocabulary as lazygit; four theme keys rather than lazygit's seven |
| TorrentTUI | ANSI | `theme = "system"`, its default, pinned in `torrenttui/config.toml`; its named themes are 24-bit and dark-only. The in-app picker (`T`) rewrites that one line, and the next apply puts it back |
| `lsd` | ANSI | `color.theme: custom` opts into `colors.yaml`; filetype colours go through `LS_COLORS` in `bash/shell.sh` instead |
| `fzf` | live palette | `FZF_DEFAULT_OPTS` is *derived* in `bash/shell.sh` by reading `colors.toml` at shell start — real hex, not slots, because fzf needs more than 16 distinct roles |
| `yazi` | ANSI + generated | Split by surface. **Chrome, filetypes and icons are ANSI** — the chrome preset already was; the ~725 icon rules were fixed hex and are regenerated onto ANSI names by `yazi/generate-icons.py`, which reads the table out of the installed binary (re-run after a yazi upgrade). **The previewer is generated**: syntect reads a `.tmTheme`, which is hex-only, so `yazi-syntax.sh` bakes one per theme. That is a deliberate trade — unset, the previewer highlights in ANSI and tracks the terminal live; set, it gets the full macOS palette and Xcode's project-vs-system symbol split, but only updates at theme-set. Delete `syntect_theme` from `yazi/theme.toml` to go back |
| `gh-dash` | baked hex (theme-set hook) | termenv resolves a bare index against its OWN table and emits converted RGB, so slots 0-15 never reach the terminal — measured on v4.25.2, `"4"` rendered as xterm navy. Hex, regenerated per theme, is the only thing that tracks |
| `starship` | generated | no ANSI surface worth using; `accent` is substituted into a template by a `theme-set` hook |
| `yazi` previewer | generated | see the `yazi` row above |
| Cursor / VS Code chrome | generated | Chrome repainted from Omarchy's generated VS Code theme so the window frame matches every other window; the editor pane and syntax stay Bearded. **[`cursor/README.md`](cursor/README.md)** |
| `hunk` | ANSI | `theme = "terminal"`, its built-in theme that reads the terminal's 16 colours, syntax scopes included; Omarchy 4.5's `omarchy-theme-set-hunk` makes an open session re-read them on a theme switch. Until 2026-11-13 a `theme-set` hook baked `colors.toml` into a custom theme, from when hunk's validator took hex only and every built-in theme was a Shiki one |
| `ytm-player` | generated + a flag | Two halves, because one of them is out of reach of a colour file. `themed/ytm-player.toml.tpl` renders per theme and the hook copies it to `~/.config/ytm-player/theme.toml`; but `theme.toml` cannot set Textual's `dark` flag, and that flag drives every *derived* contrast token, so the hook also rewrites `[ui] theme` in `config.toml` to `textual-light`/`textual-dark` from the theme's own `mode`. Insert-or-replace on that one key, so the preferences `apply.sh` wrote stay put |
| T3 Code | generated (Omarchy's template, ours replacing it) | Omarchy renders `t3code.json` per theme and T3 Code follows it live, but generates every colour the theme leaves out from canvas and accent: surfaces in the accent's hue, the primary with it turned 50°, a blue-violet cast from macOS blue. Omarchy's sets 25 of 57; `themed/t3code.json.tpl` is Omarchy's plus the other 32, neutral greys mixed from `background` and `foreground`, the accent only on buttons, focus and the update banner |
| Superset | generated, then imported by its CLI | Superset themes its chrome, terminals and code views from its own list. `superset-theme/superset-theme.sh` renders both themes' `colors.toml` as two custom themes (Ghostty's terminal palette slot for slot, selection included, and the chrome from the palette's surfaces and accent), imports them with `superset settings theme import` and points the system light and dark slots at them, so the app follows `omarchy theme set` through the OS colour scheme. The light theme's yellow, green and cyan syntax colours are weak on white. **[`superset-theme/README.md`](superset-theme/README.md)** |
| Herdr | generated theme files | Herdr draws its terminals and panels from a theme of its own: four presets, or a `themes/<name>.json` of terminal colours from which it derives the panels. `herdr/herdr.sh` renders both `colors.toml` files as two such files (Ghostty's palette slot for slot, selection included) with every panel colour named from the palette rather than derived, sets the `{light, dark}` pair in `settings.json`, and picks it in the open window with `herdr-app do app.theme`, because the picker's saved choice beats the setting. Light or dark is the desktop portal's colour scheme, which `omarchy theme set` flips. The focused pane's blue frame is the layout's `accent`, not the theme's: the step sets that one look field to the `border` hairline with `herdr-app do layout.set`. **[`herdr/README.md`](herdr/README.md)** |
| Orca | generated, then imported by hand | Orca themes its xterm.js terminals from its own list, and an imported theme is a copy in its settings. `orca/orca.sh` renders both themes' `colors.toml` as Warp YAML, slot for slot what `ghostty.conf.tpl` gives Ghostty, into the folder Orca's Import from Warp scans. Picked once per Orca mode (Dark, Light), it follows `omarchy theme set` through the system colour scheme. Warp has no selection key, so the selection is xterm's default, invisible on the light theme. **[`orca/README.md`](orca/README.md)** |
| `msedit` | nothing to do | it queries the terminal for its palette (emits OSC `4`/`10`/`11`, parses the `rgb:` replies) and has no colour config at all — its `settings.json` holds only `files.associations`. It already follows the theme |

The generated ones are the fragile half: a hook writes the whole file, so a
hand-edited `starship.toml`, `yazi/cllpse-macos.tmTheme` or
`ytm-player/theme.toml` is overwritten at the next theme switch. `starship.toml` is backed up once before
its first run; the yazi `.tmTheme` is not, because nothing pre-existing lives
at that path — it is a file this repo introduces.

The generated ones also need contrast work the ANSI ones get for free. A palette
slot is whatever the terminal paints it, but a literal hex has to be legible
against a literal background, and these themes' system hues are macOS *UI* fills
rather than text colours: on the light theme, `systemYellow` `#FFCC00` sits at
1.51:1 against the `#FFFFFF` window background — invisible as code. So
`yazi-syntax.sh` raises each hue toward the background's opposite in 2% steps
until it clears WCAG 4.5:1 (3.0:1 for comments, which are meant to recede),
stopping at the first step that passes so the macOS hue is darkened as little as
possible — `#FFCC00` lands on `#8E7200` at 4.61:1. On the dark theme most hues
already clear the bar and pass through untouched.

## What `apply.sh` does and does not guarantee

Within what it controls it is deterministic: every step is idempotent, fenced
blocks are replaced rather than appended so a re-run converges on the snippet,
pre-existing state is recorded once and never overwritten, and re-running changes
nothing that already matches. Running it twice gives the same result as once.

It is **not** a complete machine build. On a clean install these are the gaps:

| Gap | Effect |
|---|---|
| **Six steps use sudo (8b's keyd config and group grant, step 9's Chromium policy, step 9b's Chromium theme extension, step 10's CPU power limits, step 10b's DSC bit rate and step 11's `/etc/fstab` compression level), all deliberately near the end.** No package installation happens anywhere — `keyd` in particular must already be present, and step 8b skips with the `pacman -S keyd` line if it is not — see *Before running `apply.sh`* above for the full list and what each omission costs. `bibata-cursor-theme-bin` is the only one that fails loudly-ish (warned about, and the cursor theme is set in `gsettings`/`hl.env` regardless, so it falls back visibly); every other guard just skips, at most with one line in the output. The two non-package channels, `mise` (`hunk`, `gh`) and `gh extension` (`gh-dash`), won't be restored by a `pacman -Qqe` rebuild | Cursor visibly wrong; other items silently absent |
| **Cursor or VS Code not installed.** Each editor's `settings.json` merge and chrome hook are skipped when both its binary and its profile are absent (`/usr/bin/cursor` and `~/.config/Cursor/User/`; `/usr/bin/code` and `~/.config/Code/User/`). The merge itself needs no network step, but three of its keys name themes from the Bearded marketplace extensions (`workbench.preferred{Light,Dark}ColorTheme`, `workbench.iconTheme`), which fall back silently until those are installed — see *Before running `apply.sh`* | Merge skipped on a machine without that editor |
| **Third-party plugins are not installed.** `apply.sh` has no source URL for any of them, and step 7h's recorded `bar.layout` names exactly one — `io.github.thisisgm.omapods`, whose entry is inert without the plugin, since `Bar.qml` resolves an unknown widget id to a null component. Step 7h does *say so* rather than leaving that silent, and *Before running `apply.sh`* above carries the two install commands. The other widgets that were there (`dizziee.system-updates`, `jankeesvw.notification-center`, `io.github.twiking.omasettings`) were removed along with the plugins. Since a third-party plugin is enabled iff its id appears somewhere in `shell.json`, a layout without it *is* the uninstall as far as the shell is concerned; the plugin directory under `~/.config/omarchy/plugins/` still has to be deleted by hand | Nothing to render, and nothing to install |
| **`display.conf` values are hardware-specific** — text size 18, monitor scale 1, GDK scale 2 (Omarchy's default; 1.25 and 1 until 2026-10-16) are tuned for one ~102 PPI 3840x2160 display (a 43" TV). `gdk-scale` 1 is right for standard DPI and 2 for a HiDPI panel; the 2 here is the author's choice, and it reaches only X11 apps under XWayland, which it draws at twice the size at monitor scale 1 | Wrong sizing on different hardware, applied confidently |
| **Tailscale has to be logged in already, and step 7i cannot verify itself.** The step skips unless `.BackendState` reads `Running`, so a clean install reaches it before `omarchy-install-service-tailscale` has ever run and it does nothing. Even when it succeeds it can only confirm the pref and the tailnet policy: a node cannot Tailscale-SSH to itself, so the connection is untestable from the machine it was just enabled on | Silently skipped until Tailscale is up; afterwards, working-but-unproven until a second node tries it |
| **Some settings need a relogin** — the `environment.d` drop-in (Figma → Wayland) and `OMARCHY_MENU_FONT` are read at session start | State immediately after `apply.sh` is not the final state |
| **`sync_fenced` creates the target if absent.** If `~/.config/ghostty/config` does not exist, the file it writes contains only our block — losing Omarchy's `config-file` line that pulls in theme colours | Terminal colours silently unthemed |
| **Plugin-owned regions are won on file position, not ownership.** A settings plugin writing its own block into `looknfeel.lua`/`input.lua` beats ours if it lands later — and its block outlives the plugin, since uninstalling leaves it behind. OmaSettings is the sharpest case: it writes a whole separate `~/.config/hypr/omasettings.lua` and appends `require("hypr.omasettings")` to the *end* of `hyprland.lua`, i.e. after every user file, so while that file exists it wins every key it sets. Folding one of its values into this repo means deleting the line there too, not just adding it here. The keyboard layout sits after `default.hypr.toggles` for the same reason. `flea --default` has the same shape: run by hand, or through Flea's Settings ▸ About switch, it appends its keys block after ours and takes Cmd+Shift+F until the next `apply.sh flea` removes it (step 7j) | Look/mouse/keyboard settings can be silently overridden by a leftover block |
| **Figma updates are a command you run, `figma/figma.sh`.** There is no self-updater. It used to be one manual step — extract the new AppImage over `~/Applications/figma-desktop/`, then re-run this script — and `figma.sh` now does both: it swaps the extracted directory in, reapplies the Electron argv cap and the UI scale and finishes with `apply.sh --all` to restore the launcher entry. Those two patches are the only things this repo writes inside the app directory, so a hand extraction loses them; `figma/figma.sh --no-apply` puts them back (see the follow-ups below and `figma/README.md`) | `figma/figma.sh` — no hand-editing |
| **`revert.sh`'s restore paths are unit-tested but never run end-to-end** | Unverified on a real machine |

So: an agent following this on a clean install gets the look right, and every value
in it is written down. It will not get a byte-identical machine, and the
differences above are the ones to check by hand.

## Follow-ups `apply.sh` can't do live

The end of every run prints the ones for the steps it ran, under "Done. Follow-ups:" (until 2026-11-13 only the Btrfs step printed them, all of them).

- **`omarchy-restart-shell`** for `OMARCHY_MENU_FONT` and `QML_DISABLE_DISTANCEFIELD` in the shell: Hyprland's own children see `hl.env` after the step-8c reload. Apps launched through uwsm read the systemd user environment, which only a **log out / back in** updates. (The `looknfeel.lua` decoration block — rounding, blur — picks up on the theme-set reload in step 8; the Omarchy shell re-reads what it mirrors on that same `omarchy theme set`, or `omarchy-restart-shell`.)
- **Quit Ghostty entirely** (it is one process, so its last window) and relaunch other GTK4 apps for `GDK_WAYLAND_DISABLE`, which gives them back Hyprland's blur. Hyprland's children see it after the step-8c reload; D-Bus-activated apps after a **log out / back in**.
- **Open a new shell** for the `fzf` colours.
- **Restart Ghostty / Foot** windows for the new monospace font + slight hinting (Kitty/Alacritty reload themselves).
- **Relaunch running GTK / Qt / Chromium / Chrome / Electron apps** (Figma included) to pick up the SF autohint drop-in and the flag that lets Chromium-based apps use it.
- **Log out / back in** for the `environment.d` drop-in — the systemd user session reads it at session start.
- **The app icons (7f) appear as soon as the menu next opens** — `AppLibrary.refreshIcons()` rescans when a consumer opens, so no restart is needed to *find* them. Changing their *colour* is different: Qt caches decoded images by URL, and the path does not change between themes, so a re-render only shows up after a shell restart. `omarchy theme set` does not restart the shell (it pushes the palette over IPC), so `app-icons.sh` restarts it itself whenever its output actually changed — except on a locked session, where `omarchy-restart-shell` refuses and the old colour stands until the next theme change or shell restart.
- **Quit Chromium before the step 7d zoom-clearing and theme halves**, and relaunch after. Chromium rewrites `Preferences` from memory on exit, so a write made while it is running is discarded; the script detects this and skips rather than reporting a change that will not survive. revert.sh keeps its record of the machine's own zoom and theme when that happens, so the re-run puts them back; until 2026-11-12 it deleted the record regardless. The flag half needs only a relaunch. Sites already zoomed with ctrl+/- keep their own `per_host_zoom_levels` and ignore the default.
- **Step 9 (the whole managed policy — the context-menu declutter *and* the two force-installed extensions) needs no relaunch** if Chromium is already running: the step calls `chromium --refresh-platform-policy --no-startup-window` itself after writing the file — the same live reload `omarchy-theme-set-browser` uses for Omarchy's own `color.json` — and that reloads the whole managed-policy directory. (This used to lean on step 8's own refresh, back when the policy step ran before the theme; it runs after it now, so that refresh comes too early.)
- **DevTools is deliberately not in the policy.** `DeveloperToolsAvailability:
  2` was there originally, as part of the same context-menu declutter, and it
  was the one key whose blast radius went past the menu — it blocks Inspect
  *everywhere*, local dev servers included. The key is now dropped rather than
  set to `1`, so Chromium's own default applies (`0`: available except on
  force-installed extensions); a managed policy should only assert what we
  actually have an opinion about. "Inspect" is back in the context menu as a
  consequence — no lever separates the two. That default now bites in one
  place: `0` means "available except on force-installed extensions", and as of
  the forcelist there are two of those, so uBOL's and Proton Pass's own pages
  and service workers cannot be inspected. They are not pages we wrote, so
  nothing is lost — but it reads like a DevTools bug the first time you hit
  it.
- **Figma's `figma://` login needs the launch to stay under 9 argv elements,
  and `FIGMA_USE_WAYLAND=1` is what pushes it over.**
  [electron/electron#52020](https://github.com/electron/electron/issues/52020):
  when a second instance hands its argv to the running one across the
  singleton socket, a payload of **9 or more elements fails to parse** —
  Chromium logs `additional_data_size exceeds payload length` from
  `process_singleton_posix.cc` — and the second instance then *seizes the lock
  and kills the first*. Eight or fewer is fine. `build_electron_args()` adds
  one flag for XWayland and four for native Wayland, so the native path is
  `electron` + 6 flags + `app.asar` + the URL = **exactly 9**; XWayland
  installs sit at 6 and never see this. The symptom is not a login error: the
  app **closes and reopens** and asks you to log in again, forever, because
  the browser's `figma://app_auth/redeem?g_secret=…` is lost in the failed
  handoff and every retry burns a fresh secret the same way. `figma/figma.sh`
  comments out the two Wayland IME flags to bring the native path to 7, one
  under the most that parses. Its UI scale flag (`--force-device-scale-factor`
  = 1 / the monitor scale, see `figma/README.md`) took it to 8 from 2026-10-12
  to 16, with no headroom; it is gone, and `figma.sh` removes it where an
  earlier run left it. That patch and that removal are the only things this
  repo writes *inside* the app directory, which is why `figma.sh` reapplies
  them on every run. Diagnose from
  `~/.cache/figma-desktop-linux/launcher.log`: it records every launch's full
  argv, and the error appears there verbatim.
- **What the argv cap costs, and the alternative if that changes.** Only Wayland input-method support, in Figma alone. fcitx5 here runs a bare `keyboard-us` passthrough with no engine installed, and the Preonic's Danish letters come from xkb via `wl_keyboard`, which `text-input` is not in the path of — so nothing on this machine currently uses those two flags. Install a real fcitx5 engine and it becomes a live loss. The alternative, verified working: drop `--enable-features=UseOzonePlatform,WaylandWindowDecorations` instead and keep both IME flags. `UseOzonePlatform` is default-on in this Chromium, so the app still runs natively (`hyprctl clients` reports `xwayland: false`), and the launch lands at 8 — correct, but with **zero headroom**, so one added upstream flag silently brings the login loop back. With the UI scale flag also in, that alternative lands at 9 and breaks login, so it now costs the scale flag too. The IME pair is the better thing to give up while it is unused.
- **The `keyd` group grant (8b) needs a reboot, and a relogin is not enough.** `uwsm` starts Hyprland as a unit of the systemd *user manager*, and with logind's stock `KillUserProcesses=no` that manager survives a logout — so every process on the desktop keeps inheriting the group set the manager was created with. Measured: two full graphical logins after the grant, Hyprland's `/proc/<pid>/status` still read the old `Groups:`. The tell is `getent group keyd` listing you while `id` does not. Nothing is broken in the meantime: `cllpse-figma-keyd` falls back to `newgrp`, which is setuid-root and reads `/etc/group` directly, so the remap works in the session that granted it — the reboot just moves it onto the fast path.
- **The CPU power limits (10) are live the moment the step runs**, and reapplied at boot and on resume — `ryzenadj` writes to the SMU at runtime and its settings persist across neither, which is the whole reason the unit exists rather than a line in a login script. Check them with `systemctl status ryzen-tdp`, or read them back with no root at all from `/sys/kernel/ryzen_smu_drv/pm_table` (STAPM limit, STAPM value, PPT fast limit, PPT fast value, PPT slow limit, PPT slow value — little-endian floats, in that order) if the `ryzen_smu` module is loaded. A `oneshot` that has already run shows as `inactive (dead)`; that is success, not failure.
- **The TV's DSC bit rate (10b) is live the moment the step runs**: the bpp write flags the output for a re-modeset on the next frame, so the TV blanks once. It is reapplied at every boot, and only a reboot loses it: amdgpu keeps it in RAM per connector, through suspend and the TV going off and on. `sudo cllpse-dsc-bpp status` reads the rate the adapter decodes at. While it is set, 4K144 and 4K165 do not fit the link and amdgpu rejects them, so run `sudo cllpse-dsc-bpp off` before trying either, and `on` after.
- **Step 11's `zstd:1` applies to NEW writes only.** A mount option is not a property of the data — existing extents keep whatever level they were written at until something rewrites them. `btrfs filesystem defragment -r -czstd` would rewrite them and is deliberately *not* run: on a filesystem with Snapper snapshots it unshares extents and can multiply disk usage. Reads are unaffected either way, since zstd decompression speed is essentially level-independent.
- **The boot splash / login screen needs its own command, deliberately not run by `apply.sh`'s main flow**: `omarchy plymouth set by theme omarchy-cllpse-theme-dark` (or `-light`), which needs sudo. A run that includes the theme step prints this as a reminder.

## Contents

```
apply.sh  revert.sh  lib.sh
starship/starship.toml.tpl    stock starship.toml with {{ accent }} in place of every literal "cyan", plus a custom.git_branch module that middle-truncates long branch names to 24 chars
hooks/theme-set.d/starship-colors.sh  renders the template above into ~/.config/starship.toml on every theme switch
fonts/                        28 SF .otf (12 SF Mono, 16 SF Pro Text and Display), all built from Apple's DMGs by build/build-sf.sh, plus comic-code/ -- 2 Comic Code .otf, the editor font, kept out of the SF glob
fontconfig/conf.d/99-cllpse-macos-ui-font.conf   SF Pro for sans-serif/system-ui + optical-size crossover
ghostty/ghostty.conf          the Comic Code font at 9pt, a few non-default prefs, the unfocused-cursor shader, and confirm-close-surface back on (Omarchy ships it off)
ghostty/unfocused-cursor.glsl the unfocused cursor as a block at 10% strength, not Ghostty's hollow outline; linked into ~/.config/ghostty/shaders/
bat/config                    --theme="ansi"
lazygit/config.yml            gui.theme with ANSI colour names
lazydocker/config.yml         gui.theme with ANSI colour names (lazydocker's four keys)
yazi/theme.toml               ANSI theme; accent pinned to blue, chrome flattened onto `reset`, plus the regenerated ANSI icon table
yazi/generate-icons.py        rewrites yazi's ~725 icon rules onto ANSI names, read out of the installed binary — re-run after a yazi upgrade
yazi/cllpse-macos.tmTheme.tpl  previewer syntax theme with {{ placeholders }} — Xcode's scope assignment in the macOS palette; hex-only, so generated per theme
hooks/theme-set.d/yazi-syntax.sh  renders the template above into ~/.config/yazi/cllpse-macos.tmTheme on every theme switch, raising hues to 4.5:1 against the background
hooks/theme-set.d/cursor-chrome.sh  linked once per editor (cursor-chrome.sh, vscode-chrome.sh; the link's name picks the editor), copies Omarchy's window-chrome colours into that editor's workbench.colorCustomizations (plus the muted@25% sidebar/tab dividers, and indent guides cut down to the active one, in the selection colour; the matching-bracket box is off in cursor/settings.json), scoped to the Bearded themes named in cursor/settings.json
gh-dash/theme.yml.tpl         theme.colors as HEX, baked from colors.toml by the theme-set hook and merged into gh-dash's own config.yml
hooks/theme-set.d/gh-dash-colors.sh  that hook: renders the template above and replaces only theme.colors in ~/.config/gh-dash/config.yml on every theme switch
hunk/config.toml              hunk's config, written whole: its terminal theme, the view settings, watch for `hunk diff`
hooks/theme-set.d/hunk-colors.sh  renders the template above into ~/.config/hunk/config.toml on every theme switch
themed/ytm-player.toml.tpl    ytm-player's palette as an Omarchy template, rendered by Omarchy's own renderer once ytm/ytm.sh links it into ~/.config/omarchy/themed/
hooks/theme-set.d/ytm-player.sh  copies the rendered file to ~/.config/ytm-player/theme.toml and sets [ui] theme to textual-light/dark from the theme's mode
hooks/theme-set.d/chromium-theme.sh  swaps Chromium's force-installed theme extension to light/dark (or off, for any other theme) through the passwordless writer, then refreshes Chromium's policy -- live, no relaunch
ytm/config-prefs.py           ytm-player's nine preference keys (startup page, playhead style, clutter toggles), insert-or-replace into its config.toml
ytm/cllpse-ytm-signin         sign-in with the keyring workaround (symlinked into ~/.local/bin)
themed/t3code.json.tpl        Omarchy's T3 Code template plus the 32 of 57 colour tokens it leaves to T3 Code's generator, so none are tinted with the accent's hue
t3code/t3code.sh              links it into ~/.config/omarchy/themed/ and warns when Omarchy's own template has a line ours lacks
pi/pi.sh                      pi agent -> OpenRouter's auto-router: defaultProvider/defaultModel jq-merged into ~/.pi/agent/settings.json, stale modelThinkingLevels dropped
torrenttui/config.toml        TorrentTUI: upstream's default config with download_dir ~/Downloads and the ANSI theme pinned
torrenttui/torrenttui.sh      copies it to ~/.config/torrenttui/ after a one-time backup; skips when torrenttui is not installed (a release binary, see its README)
xkb/symbols/us-danish-letters  US layout plus six otherwise-unused function keys for ae/oe/aa, the Preonic's M0 layer (installed to ~/.config/xkb/symbols/)
lsd/config.yaml               color.theme: custom (opts into colors.yaml below)
lsd/colors.yaml               user/group/size/date/etc. remapped from lsd's fixed 256-colour defaults onto basic ANSI; filetype colours (directory/executable/symlink/etc.) are LS_COLORS instead, in bash/shell.sh
cursor/settings.json          editor prefs Cursor and VS Code share, jq-merged in; omits workbench.colorTheme (Omarchy's) + extension-dependent keys
cursor/settings.cursor.json   Cursor's own keys, merged over the shared ones in Cursor only
cursor/settings.vscode.json   VS Code's own keys (as configured by hand 2026-10-17), merged over the shared ones in VS Code only
cursor/editors.sh             the editors table (profile, extensions dir, hook link name) that cursor.sh, the chrome hook and revert.sh all read
hypr/hyprland-env.lua         OMARCHY_MENU_FONT + QML_DISABLE_DISTANCEFIELD + GDK_WAYLAND_DISABLE (GTK4 blur) + cursor theme/size + no_warps + kb layout + window blur after the glassy toggles
hypr/window-switcher-bindings.lua  SUPER+TAB keybinds driving the switcher plugin.
                                   The plugin repo ships a GENERIC copy for other
                                   people; this one is the local variant, and carries
                                   the keyd/Figma carve-out that only matters here
hypr/supermenu-bindings.lua   SUPER+SPACE -> the supermenu plugin's global shortcut, Omarchy's
                              menu bind unbound first. Same split as the switcher: the plugin
                              repo ships a generic copy, this one notes what applies here
hypr/keybind-scan.lua         sandboxes hyprland.lua to enumerate every live bind (dump/unbinds modes)
hypr/keybind-allowlist.conf   seeded once from that scan, then user-owned -- delete a line to unbind it
hypr/keybind-unbinds.lua      generated every apply from the allowlist (gitignored)
hypr/keybind-current.conf     generated every apply, the raw scan before allowlist diffing (gitignored)
hypr/macos-shortcuts.lua      word/line nav, close tab / window / whole app, undo/redo/save as Cmd-style chords
hypr/window-management-mod.lua  window nav/arrangement moved SUPER -> CTRL+ALT (Preonic firmware workaround)
hypr/input-tuning.lua         mouse sensitivity/accel + follow_mouse = 2 (scroll-under-cursor, click-to-focus) + wheel scroll_factor 1.5, trackpad 0.35
hypr/looknfeel-decoration.lua rounding 18 / rounding_power 2.05 (a hair off a plain arc) / border_part_of_window false (border outside the window; true until 2026-10-30) / blur 3/5, vibrancy 0.50 / border_size 3 (Omarchy's 2 until 2026-10-16) / gaps 12,24 / groupbar off / window opacity 1.0 0.875 (focused fully opaque, was 0.99 -- that 1% was ~60% of the blur cost; Figma opaque unfocused too, and any window showing a playing video: video-playing tag from the idle-inhibit flag (the Claude app excluded: it inhibits with no video), timer only while one is tagged) / 4x animations on whole 165Hz frames, floor 10 frames/60.6ms (was 7 frames/58ms at 120Hz, 3.5x on 0.6, 3x on 1), focus fade (fadeSwitch) on at 60.6ms/default / layer_rule blur on shell surfaces
bash/shell.sh                 FZF_DEFAULT_OPTS derived from the live palette + lsd alias/LS_COLORS + the edit/diff/log/dash aliases and the ytm keyring wrapper, each guarded on its tool + the prompt on the bottom row in Ghostty (PROMPT_COMMAND CUD, blank-screen fill into scrollback, bind -x on Ctrl+L which Cmd+K's form feed also reaches)
git/pager.conf                `git diff` through the hunk pager (fenced into ~/.config/git/config, which also holds the user's own [user] block)
display/                      display scaling + text size: the step, the capture tool, the shared lib and the saved values
environment.d/*.conf          systemd user-session env (Figma native Wayland). The FreeType stem-darkening drop-in was removed -- Chromium/Electron ignore FREETYPE_PROPERTIES -- and apply.sh/revert.sh delete an already-installed copy by name
applications/figma-desktop-appimage.desktop.tpl  Figma Desktop's launcher entry -- corrects upstream's Name= and StartupWMClass=
applications/applications.sh  writes that entry, and T3 Code's package entry with StartupWMClass=com.t3tools.T3Code (no template: derived each run)
figma/                        installs/updates Figma Desktop from IliyaBrook/figma-linux: reads the installed version from the app's own bundled entry, refuses to extract over a running Figma, swaps the directory only after the extracted AppRun proves to be the real launcher, then runs apply.sh for the entry
cursor/derive-dark-from-light.py  generates the dark scheme FROM Bearded Theme Light: contrast-preserving for text, delta-mirroring for surfaces, verbatim for alpha/accents/transparent. Re-run after a Bearded update
cursor/bearded-dark-colors.json   GENERATED -- 318 workbench colours, merged by the theme hook under the chrome copy (dark mode only)
cursor/bearded-dark-tokens.json   GENERATED -- 55 textMate + 10 semantic rules, merged into settings.json by apply.sh, scoped to the dark variant so light mode is untouched
chromium/chromium-flags.conf  --force-device-scale-factor=1.3529411765 (23/17) + --enable-features=…,OverlayScrollbar,enable-pixel-canvas-recording + --disable-features=MediaSessionService, i.e. a UI scale under the text factor held to whole pixels, so menu separators stay one row tall (fenced into Omarchy's flags file)
chromium/avatar.png           the profile avatar, copied over built-in avatar 55's downloaded picture (no pref or policy sets one)
chromium/chromium_prefs.py    shared plumbing for the two profile-preference scripts below
chromium/hidpi-assets/        SHELVED trial, loaded by nothing: an extension that tells pages the screen is 2x so they serve sharp images (see its README.md)
chromium/default-zoom.py      reads, sets or clears the default page zoom (a profile preference, no flag exists); since 2026-10-17 apply.sh sets 150 / the UI scale (110.87% at 23/17), after a day with none; revert.sh puts back what the machine had before
chromium/neutral-theme.py     system (GTK) theme + grayscale -> a neutral browser UI (the theme-colour policy can only give a tinted palette)
keyd/default.conf             identity config pinned to the Preonic, plus the inert [figma:C] / [figma_ctrl:C] layers the runtime bind activates (installed to /etc with sudo)
keyd/keyd.service.d/restart.conf  Restart=on-failure + a 5-in-60 start limit for keyd, which ships with no restart policy and segfaults (installed to /etc/systemd/system with sudo)
keyd/cllpse-figma-keyd        toggles that layer in the running daemon on Figma focus; diagnoses its own failures, since it is only ever reached through exec_raw
figma/figma.sh                installs/updates the AppImage repack, and is the ONLY thing here that writes inside the app directory: on every run it reapplies the Electron argv cap (electron/electron#52020) that keeps figma:// login working under FIGMA_USE_WAYLAND=1, and removes the UI scale pin earlier runs added (1 / display.conf's monitor scale, 2026-10-12 to 16), so Figma follows the GTK text factor -- see the follow-ups section and figma/README.md
flea/flea.sh                  Flea as the file manager for folders, Show in folder (a user D-Bus registration byte-identical to flea's own) and file dialogs (`flea --picker`), minus the keys block `flea --default` writes
flea/flea-bindings.lua        SUPER+ALT+SPACE -> Flea, macOS's Cmd+Option+Space; synced after the keybinds block so the allowlist's unbind cannot reach it
brwsr/brwsr.sh                installs/updates brwsr from its latest release (sum checked, its own install.sh; never over a running brwsr or a newer build), makes it the default browser as omarchy-default-browser would, and fences its menu row into the user's menu extension
brwsr/omarchy-menu.jsonc      the Setup > Defaults > Browser row: sets brwsr through xdg-settings, checked while it is the default, shown while it is installed
tailscale/tailscale.sh        turns Tailscale SSH on, once, recording what the machine had first; verifies the pref read back and the tailnet policy, and states plainly that it cannot test the connection (a node cannot Tailscale-SSH to itself)
ryzen/ryzen-tdp.env           the power limits themselves: 50W sustained / 58W burst, with the measurements behind them (installed to /etc/default/ryzen-tdp with sudo)
ryzen/ryzen-tdp.service       reapplies them at boot AND on resume -- ryzenadj's settings survive neither (installed to /etc/systemd/system with sudo)
ryzen/burst-bench.py          times fixed all-core work at several burst limits, which is what settled the 58W figure; needs sudo, restores the env file's limits on exit, not run by apply.sh
ryzen/hwgraph.py              live bar graphs (bright top, dimmed body) with dotted, labelled gridlines: CPU clock + Tctl, with sustained power against its limit as a label line (needs ryzen_smu), the GPU's utilisation (orange) + edge temperature (mint), the memory clock, each RAM stick's and the SSD's temperature, each labelled with its current reading, mean and peak, the CPU's and RAM's throttle points as red lines; logs every sample to ~/.local/state/hwgraph/ and replays the last 24 h on start; no root, no deps, not run by apply.sh
dsc/cllpse-dsc-bpp            the root helper (boot|on|off|status): gates on the TV's EDID and the adapter's USB id, writes amdgpu's dsc_disable_passthrough and dsc_bits_per_pixel once each (echo would loop on the first), reads the decoder's rate back (installed to /usr/local/bin with sudo)
dsc/cllpse-dsc.env            the rate (0x140 = 20 bpp), the largest pixel clock it fits (1188 MHz), the TV and adapter ids (installed to /etc/default/cllpse-dsc with sudo)
dsc/cllpse-dsc.service        sets it again at every boot, waiting for the TV -- amdgpu keeps it in RAM only (installed to /etc/systemd/system with sudo)
twister/twister.sh            the step (status + set the action), and build / flash / backup / restore / set / --revert for the Twister's custom firmware
twister/color-cycle.patch     the firmware change: SW_COLOR_CYCLE (action 9), SW_COLOR_TOGGLE (action 10), colour-from-rotation (field 25) with the ring's red/blue LED tinted to match, six local and four global two-second one-shots on a push, standalone mode (runs on a power bank, side buttons dead, boots into the last bank), four banks, one include's case
twister/Makefile.linux        the Microchip Studio project's flags and sources as a Linux Makefile (-fcommon for the 2026 toolchain)
twister/twister-sysex         SysEx over the ALSA sequencer, shareable with Chrome's Web MIDI where amidi is not: send, pull, pull-all, restore, set-action, bootloader, version
twister/config-backup-2026-11-02.txt  every setting the unit had before the flash, replayable
chromium/policies-managed.json  spellcheck/translate/password/autofill/Print/Cast/QR-code off, NewTabPageLocation about:blank, plus ExtensionInstallForcelist pinning uBlock Origin Lite + Proton Pass (managed policy, installed to /etc with sudo). DevTools deliberately absent — see the follow-ups section
chromium-theme/build.py        renders a Chromium theme manifest from a colors.toml: background = darker_background (light) / dark_background (dark), active tab = lighter_background, text = light_foreground, toolbar icons computed so the derived toolbar/page line equals the address field's background, the same focused or not
chromium-theme/chromium-theme.sh  step 9b (sudo): packs light + dark with per-machine keys in $STATE, installs the CRXs root-owned to /usr/local/share/cllpse-macos/chromium-theme, the writer to /usr/local/bin and its passwordless rule to /etc/sudoers.d/cllpse-chromium-theme, links the theme-set hook, applies the current mode
chromium-theme/cllpse-chromium-theme-policy  the root-owned writer (light|dark|off): writes /etc/chromium/policies/managed/zz-cllpse-macos-theme.json, which installs both themes (optional) and the switcher (forced), hands the switcher the mode through 3rdparty policy, and masks Omarchy's BrowserThemeColor
chromium-theme/switcher/       the switcher extension (MV3, force-installed): on a policy refresh it enables the named theme, which Chromium applies without the "Installed theme" bar a fresh install raises
omarchy/shell-bar.json        the recorded bar: widget layout, centerAnchor, disabledPlugins (jq-written into shell.json by step 7h)
icons/icons/              app icons REPAINTED to the theme: <Icon=>.svg placed by hand; see its README for the naming + silhouette contract
icons/verbatim/           full-colour marks copied UNTOUCHED; same 86 the switcher plugin ships, kept in step by hand
hooks/post-update.d/cllpse-macos-repair.sh  after an omarchy update, puts back the recorded links (lib.sh's link_recorded) that went missing
hooks/font-set.d/cllpse-monospace.sh  after `omarchy font set`, rewrites fonts.conf's monospace rule so a mono font an app names stays first; linked by the fontconfig step
hooks/post-boot.d/cllpse-bar-layout.sh  restores the declared bar layout once per session (`omarchy.sh --bar-only`), since the bar is drag-reorderable
hooks/theme-set.d/app-icons.sh  syncs icons/icons/ into ~/.icons/cllpse-flat/apps/ in the active theme's foreground, on every theme switch; ALSO copies icons/verbatim/ untouched into ~/.icons/cllpse-color/apps/ so the menu gets the full-colour marks
```
