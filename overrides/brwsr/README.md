# brwsr

[brwsr](https://github.com/cllpse/brwsr) is a web browser for Omarchy: GPUI
draws the window and toolbar, CEF (Chromium, off-screen) draws the pages. This
step makes it the desktop's browser. It installs brwsr or brings it up to its
latest release, sets it as the default browser, and adds the row Omarchy's
menu lacks under **Setup ▸ Defaults ▸ Browser**.

**Opt-in**: `--all` skips it, since it reaches the network, installs an
application and changes the default browser. Run it with `apply.sh brwsr`,
by ticking it in the checklist, or alone as `overrides/brwsr/brwsr.sh`. No
sudo; nothing outside `$HOME`.

## 1. Install or update, from the latest release

brwsr is in no package repository. Its releases on GitHub carry
`brwsr-<version>-x86_64.tar.zst` with a `.sha256` beside it, and the tarball
holds the release's own `install.sh`. The step reads the latest release from
the GitHub API, compares its tag with `~/.local/lib/brwsr/VERSION`, and when
they differ downloads both files, checks the sum, unpacks to a temporary
directory and runs that `install.sh`. The installer, not this step, decides
where brwsr goes:

| Path | What |
|---|---|
| `~/.local/lib/brwsr/` | the browser and the CEF runtime, replaced whole on update |
| `~/.local/bin/brwsr` | a link to it |
| `~/.local/share/applications/brwsr.desktop` | the launcher entry, which the default browser names |
| `~/.local/share/icons/hicolor/scalable/apps/brwsr.svg` | its own icon; the menu draws ours from `~/.icons` (`icons/`) |

The profile, `~/.local/share/brwsr`, is brwsr's own and no install touches it.

It leaves the install alone in three cases, each with a skip line:

- **Already the latest.** The usual case, and the only cost is one API call.
- **Newer than the latest release.** A build installed from a checkout of
  brwsr (`package.sh`, then its `install.sh`) is not downgraded.
- **brwsr is running.** `install.sh` replaces `~/.local/lib/brwsr` whole, and
  a running brwsr starts each page's process from that path, so its new tabs
  would run the new version's binary against the old one. Quit it and re-run.
  Running means a process whose `/proc/<pid>/exe` is the installed binary,
  not a `pgrep -f` match, which would also find the caller.

When the API cannot be reached, an installed brwsr is kept and the step
carries on; with none installed it stops, since the rest needs the browser.

## 2. The default browser

`omarchy default browser` takes only the names it lists (Chromium, Chrome,
Brave, Brave Origin, Edge, Firefox, Zen, Ladybird), so `omarchy default
browser brwsr` fails. The step does what that command does for one of its
own, with the same call:

```
env -u BROWSER XDG_CURRENT_DESKTOP= xdg-settings set default-web-browser brwsr.desktop
```

That writes `~/.config/mimeapps.list`. Omarchy's own reader,
`omarchy-cmd-default-browser`, then answers `brwsr.desktop`, which is what
`omarchy-launch-browser`, the browser key and links from other apps follow
(`~/.config/hyprland-mimeapps.list` sends links through
`omarchy-browser.desktop`, which hands them to it). The two environment
changes are Omarchy's: `xdg-settings` checks its write by reading the handler
back, and with the desktop set it would read the desktop-specific list and
see `omarchy-browser.desktop` instead. The step reads the answer back through
`omarchy-cmd-default-browser` and says so if it is not brwsr.

Omarchy's web apps keep opening in Chrome or Chromium, as brwsr's own README
says. The step re-asserts brwsr on every run: one picked since in the menu is
replaced the next time it runs, which is the reason it is opt-in.

The browser it found the first time is kept in `$STATE/previous-browser` for
`revert.sh`. Nothing is recorded when brwsr already was the default.

Since Omarchy 4.6, `omarchy-browser-prewarm.service` starts the default
browser at login with no window and `--keep-alive-for-test`, so it opens
instantly and outlives its last window. It takes only Chromium, Chrome, Brave
and Edge, so with brwsr the default it starts nothing. Nothing stops it when
the default changes, Omarchy's own `omarchy default browser` included: the
Chromium it started at the 2026-12-07 login ran hidden until 2026-12-10, ten
processes and ~1.3 GiB, two days after brwsr took over. So while brwsr is the
default and the service is still active, the step runs
`omarchy-restart-browser --quiet`, which ends every browser process and
restarts the service, which then exits. It leaves the browser alone while it
has a window open (Omarchy's `omarchy-runs-browser` decides), and says so.
brwsr's own processes are named `brwsr`, so the restart does not reach them.

## 3. The menu row

Omarchy's **Setup ▸ Defaults ▸ Browser** lists its browsers from
`/usr/share/omarchy/default/omarchy/omarchy-menu.jsonc`, which an update
overwrites. Rows of one's own go in
`~/.config/omarchy/extensions/omarchy-menu.jsonc`, which the shell merges into
it and reloads on save (the supermenu reads the same file). The row is
[`omarchy-menu.jsonc`](omarchy-menu.jsonc) here, kept in that file in a
`// >>> cllpse-macos overrides: brwsr >>>` fence, and works like Omarchy's
own: selecting it runs the call in (2) and sends the same "brwsr is now the
default browser" notification; the ✓ shows while `omarchy-default-browser`
answers `brwsr.desktop`; the row shows only while `~/.local/bin/brwsr` is
there. The shell merges Omarchy's rows first and appends ids it has not
seen, so `setup.default.browser.brwsr` lands after Ladybird.

The fence goes **inside** the object, on the line after its opening `{`.
`sync_fenced` appends a missing block at the end of a file, which in JSONC is
after the closing brace, and a file that does not parse shows none of its
rows with nothing said about it. After the opening brace the block owes no
comma to a row before it; its own trailing comma is dropped by the menu's
reader (`stripJsonc` in the shell's `plugins/menu/MenuModel.js`), which also
drops whole-line `//` comments, the fence lines among them. A file with no
line that is just `{` is refused. Once the fence is there, `sync_fenced`
keeps it current as it does every other block. The step then reads the file
back as the menu does and says so if it no longer parses.

A row of the same id further down the file replaces ours whole: `JSON.parse`
keeps the last of a repeated key.

## 4. What `revert.sh` does, and removing brwsr

`revert.sh` removes the fence from the menu file and, while brwsr is still
the default, sets the browser recorded in (2) back the same way and starts
Omarchy's prewarm for it, as the next login would. brwsr stays
installed, as Figma Desktop does. To remove it, delete what the release's
`install.sh` put in place (its `--uninstall` does the same):

```
rm -rf ~/.local/lib/brwsr
rm -f ~/.local/bin/brwsr ~/.local/share/applications/brwsr.desktop \
  ~/.local/share/icons/hicolor/scalable/apps/brwsr.svg
```

The profile in `~/.local/share/brwsr` and the cache in `~/.cache/brwsr` stay
either way.

## Probes

```
cat ~/.local/lib/brwsr/VERSION
omarchy-cmd-default-browser                                    # brwsr.desktop
systemctl --user is-active omarchy-browser-prewarm.service     # inactive
grep -n 'cllpse-macos overrides: brwsr' ~/.config/omarchy/extensions/omarchy-menu.jsonc
```
