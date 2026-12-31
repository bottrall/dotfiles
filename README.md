# dotfiles

Personal dotfiles for macOS and Arch Linux.

## What's included

**Shell** — `.zshrc` (macOS), `.bashrc` (Linux)

**Git** — `.gitconfig`, global ignore, post-checkout hook

**Terminal** — Ghostty

**Prompt** — Starship

**Hyprland** (Linux) — Hyprland, Hyprpaper, Hypridle, Hyprlock, Waybar, Wofi, swaync, swayosd, clipse, btop, satty, GTK 3/4

**hotglass** (Linux) — the desktop's design system (2.0). `.config/hotglass/tokens.yml` is the source of truth for color, type, space, motion and depth; `.config/hotglass/generate` audits contrast, then renders `templates/*.erb` and every other derived file (`--check` prints the audit only). See `.config/hotglass/DESIGN.md`. The bar menus need the ruby-gnome GTK 4 gem, from the repo bundle (see Ruby below).

**T3 Code** — `.t3/userdata/themes/`, linked to `~/.t3/userdata/themes`: the hotglass theme, which `install.sh` also selects. Only that directory is linked, because the rest of `~/.t3` is data and secrets, and T3 Code ignores a theme file that is itself a symlink. Themes published from T3 Code land in this repo. The window opacity is a Hyprland rule, so it is Linux only.

**rbenv default gems** — `.rbenv/default-gems` (every OS) and `.rbenv/default-gems.<uname -s>` list gems that tools run outside any bundle, so every Ruby needs them: `riffer-rig`. The `.rbenv/plugins/default-gems` plugin installs them after each `rbenv install`, and `sweep` backfills any Ruby that's missing them; run it by hand with `rbenv default-gems [version...]`.

**Shell helpers** — `.config/sh/`: `repos` lists local projects from the untracked `~/.repos.local`, `sweep` resets the dev environment across them (supports `--dry-run`) — it removes every worktree without an open PR, so only run it when the worktrees you're using all have one (`git worktree lock` keeps one regardless). It uninstalls superseded gem versions, except any that a `Gemfile.lock` in those projects or this repo pins. `wta`/`wtd` add and remove git worktrees.

**Skills** — `.agents/skills/` is the single source for every skill. Skills shared across agent harnesses are written harness-neutral, and a skill's harness-specific steps live in its `harness/claude-code.md` and `harness/riffer.md` notes. It's linked whole to `~/.agents/skills` for riffer-rig, and per skill into `~/.claude/skills/` for Claude Code, minus the exclusion list in `install.sh` (riffer-only skills like `riffer-subagent`).

**Claude Code** — `.claude/`, symlinked into `~/.claude/`: global instructions and settings; skills come from `.agents/skills/` (above). Machine-specific config for the work-tracking skills lives in the untracked `~/.work.local.md`.

**riffer-rig** — `.riffer/`, symlinked into `~/.riffer/`: the same instructions adapted for [riffer-rig](https://github.com/bottrall/riffer-rig); skills come from `.agents/skills/` (above). `~/.riffer/auth.json` holds API keys and is never linked or committed.

**Transcript archive** (Linux) — `.config/systemd/user/claude-archive.timer` copies Claude Code and riffer-rig transcripts to `~/claude-archive` every day and never deletes from it. See `NOTES.md`.

## Ruby

The desktop's Ruby (hotglass's generator, the Claude usage bar module, the case fan RGB, and the bar menus' logic) lives in `lib/dotfiles/` under the `Dotfiles::` namespace, loaded by Zeitwerk, typed with rbs-inline and checked by Steep, and tested to 100% branch coverage. It follows the [workshop](https://github.com/bottrall/workshop) Ruby conventions. The scripts under `.config/` are thin entry points: each `require`s `boot.rb`, which loads the repo bundle and `lib/`, then passes in the clock, paths, sockets and HTTP client the code needs. The menus' GTK code stays in `.config/waybar/menus/`, outside the type check and coverage, since ruby-gnome ships no signatures.

The bundle is per Ruby version: after `rbenv install`ing a new Ruby and switching to it, rerun `bin/setup` or the desktop scripts can't load their gems. The `gtk4` gem is in the Gemfile's optional `desktop` group, which `install.sh` turns on for Linux.

```sh
bin/setup       # install gems and RBS signatures
bin/test        # Minitest; 100% branch coverage of lib/
bin/lint        # RuboCop (--fix applies safe corrections)
bin/typecheck   # Steep over lib/
bin/generate    # regenerate sig/generated from the rbs-inline annotations (--watch)
bin/check       # lint, typecheck and test
```

## Usage

```sh
git clone git@github.com:bottrall/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh
```

## How install.sh works

The script detects the OS and symlinks each config file/directory to its corresponding location under `~`. Shared configs are always linked; platform-specific configs (zsh on macOS, bash + Hyprland on Linux) are linked conditionally.

If a file already exists at the target path, it gets moved to `~/.dotfiles-backup/` before the symlink is created. Existing symlinks pointing to the correct source are left as-is, making the script safe to re-run.
