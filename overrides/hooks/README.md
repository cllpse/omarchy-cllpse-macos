# Hooks

The post-update repair hook: it re-links what an `omarchy update` could quietly take out.

Everything apply.sh installs lives either in directories that are ours alone
(~/.icons/, ~/.local/, ~/.config/hypr/) or as symlinks inside directories
Omarchy ships and manages (~/.config/omarchy/{hooks,themed,themes,plugins}/).
No Omarchy command touches the first group. The second is exposed: Omarchy
ships its own content into those paths (config/omarchy/hooks/theme-set.d/
carries .sample files), so a refresh, a migration, or a future install step
that repopulates one of them takes our symlink with it, silently. The icons
would simply revert to vendor logos at the next theme change, with nothing to
say why.

omarchy-update calls `omarchy-hook post-update` (omarchy-update:121), so a
hook dropped here runs once per update at no scheduling cost.

## What it re-links

It re-links what the steps recorded. Every link a step makes in those
directories goes through `lib.sh`'s `link_recorded`, which notes it in
`~/.local/state/cllpse-macos/links` as one `link<TAB>target` line each. The
hook puts back the recorded links that are missing, and does nothing else:
- A link that is there is left alone, whatever it points at.
- A real file or directory in its place is left alone.
- A target the repo no longer has is skipped.

On a machine applied before the record existed, the first run seeds the
record from the links already there that point into the repo. Nothing but a
step links into the repo.

Until 2026-11-12 the hook linked a fixed list of fifteen. That kind of list
drifts in both directions:
- **It missed links.** It once re-linked five of the seven theme-set hooks, so
  gh-dash and ytm-player stopped tracking the theme after an update. It missed
  the supermenu's plugin link until 2026-10-09, and at the end it lacked VS
  Code's chrome hook and T3 Code's template.
- **It linked hooks whose step never ran.** It did this unconditionally, so an
  update could switch on starship's or Cursor's hook on a machine where that
  step had never run. The hook then rewrote a config no backup had been taken
  of. `revert.sh` also treated the Cursor link as proof the step ran.

A "three lists agree" one-liner compared this hook, the installers and
`revert.sh`. It no longer applies, because the hook keeps no list.

`revert.sh` still names each link it removes. It then removes every recorded
link that still points at its recorded target, and deletes the record.

Today's links, all through `link_recorded`, from:
- `icons/icons.sh`, `starship/starship.sh`, `yazi/yazi.sh`,
  `gh-dash/gh-dash.sh`, `chromium-theme/chromium-theme.sh`
- `cursor/cursor.sh`: one link per editor, `cursor-chrome.sh` or
  `vscode-chrome.sh`
- `ytm/ytm.sh`: the hook and `themed/ytm-player.toml.tpl`
- `t3code/t3code.sh`: `themed/t3code.json.tpl`
- `omarchy/omarchy.sh`: `post-boot.d/cllpse-bar-layout.sh`
- `fontconfig/fontconfig.sh`: `font-set.d/cllpse-monospace.sh`
- `hooks/hooks.sh`: this hook
- `apply.sh`: both themes and both plugins

## From the step table

Post-update repair hook.

Everything `apply.sh` installs is either in a directory that is ours alone
(`~/.icons/`, `~/.local/`, `~/.config/hypr/`) or a **symlink inside a
directory Omarchy ships and manages** (`~/.config/omarchy/{hooks,themed,themes,
plugins}/`). Omarchy's own `config/omarchy/hooks/theme-set.d/` carries
`.sample` files, so those paths are its territory.

The second group is exposed. A refresh, migration or future install step that
repopulates one of them takes our symlink with it, and nothing reports the
loss: icons would just revert to vendor logos at the next theme change.
`omarchy-update` calls `omarchy-hook post-update` (`omarchy-update:121`), so a
hook there puts back, once per update, every recorded link that has gone
missing.

It deliberately does **not** repair `shell.json`. That file is personal, and
rewriting it from a hook mid-update is a worse failure than the one it
prevents.

Script: [`hooks.sh`](hooks.sh), runnable on its own; [`../apply.sh`](../apply.sh) owns the order.
