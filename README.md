# dotfiles

Personal dotfiles for macOS and Arch Linux.

## What's included

**Shell** — `.zshrc` (macOS), `.bashrc` (Linux)

**Git** — `.gitconfig`, global ignore, post-checkout hook

**Terminal** — Ghostty

**Prompt** — Starship

**Hyprland** (Linux) — Hyprland, Hyprpaper, Hypridle, Hyprlock, Waybar, Wofi, swaync, swayosd, clipse, btop, satty, GTK 3/4

**hotglass** (Linux) — the desktop's design system (2.0). `.config/hotglass/tokens.yml` is the source of truth for color, type, space, motion and depth; `.config/hotglass/generate` audits contrast, then renders `templates/*.erb` and every other derived file (`--check` prints the audit only). See `.config/hotglass/DESIGN.md`. The bar menus (calendar, power, Wi-Fi) need the ruby-gnome GTK 4 gem, which `rbenv` installs into every Ruby (see below).

**rbenv default gems** — `.rbenv/default-gems` (every OS) and `.rbenv/default-gems.<uname -s>` list gems that tools run outside any bundle, so every Ruby needs them: `riffer-rig`, and `gtk4` on Linux. The `.rbenv/plugins/default-gems` plugin installs them after each `rbenv install`, and `sweep` backfills any Ruby that's missing them; run it by hand with `rbenv default-gems [version...]`.

**Shell helpers** — `.config/sh/`: `repos` lists local projects from the untracked `~/.repos.local`, `sweep` resets the dev environment across them (supports `--dry-run`) — it removes every worktree without an open PR, so only run it when the worktrees you're using all have one (`git worktree lock` keeps one regardless), and `wta`/`wtd` add and remove git worktrees.

**Skills** — `.agents/skills/` is the single source for every skill. Skills shared across agent harnesses are written harness-neutral, and a skill's harness-specific steps live in its `harness/claude-code.md` and `harness/riffer.md` notes. It's linked whole to `~/.agents/skills` for riffer-rig, and per skill into `~/.claude/skills/` for Claude Code, minus the exclusion list in `install.sh` (riffer-only skills like `riffer-subagent`).

**Claude Code** — `.claude/`, symlinked into `~/.claude/`: global instructions and settings; skills come from `.agents/skills/` (above). Machine-specific config for the work-tracking skills lives in the untracked `~/.work.local.md`.

**riffer-rig** — `.riffer/`, symlinked into `~/.riffer/`: the same instructions adapted for [riffer-rig](https://github.com/bottrall/riffer-rig); skills come from `.agents/skills/` (above). `~/.riffer/auth.json` holds API keys and is never linked or committed.

## Usage

```sh
git clone git@github.com:bottrall/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh
```

## How install.sh works

The script detects the OS and symlinks each config file/directory to its corresponding location under `~`. Shared configs are always linked; platform-specific configs (zsh on macOS, bash + Hyprland on Linux) are linked conditionally.

If a file already exists at the target path, it gets moved to `~/.dotfiles-backup/` before the symlink is created. Existing symlinks pointing to the correct source are left as-is, making the script safe to re-run.
