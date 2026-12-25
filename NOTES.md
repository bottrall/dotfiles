# Notes

Setup reminders and workarounds.

## Arch

Steam desktop needs the following:

```toml
Exec=env DRI_PRIME=0 steam
```

hypridle dims the monitor over DDC/CI, which needs `ddcutil` and the `i2c-dev` kernel module (the ddcutil package's udev `uaccess` rule grants the logged-in user access to the i2c buses — no `i2c` group needed):

```sh
sudo pacman -S ddcutil
echo i2c-dev | sudo tee /etc/modules-load.d/i2c-dev.conf
sudo modprobe i2c-dev
```

The case fan RGB is a static hot pink (`FF0080`, picked by eye: the theme's pinks wash out on these LEDs), turned off with the screen and back on with activity by hypridle, through `.config/hypr/scripts/case_rgb.rb`. Not the plain `openrgb -m static -c` CLI: something in each session leaves the server holding the board's Static mode in a random colour mode (one Static doesn't support), and the CLI then applies no colour and still exits 0, so the case stays lit until the server restarts. The trigger isn't pinned down — it isn't the CLI itself, a keyboard replug, or a short screen-off — so the script talks to the SDK directly, sets Static's colour mode to per-LED on every call, reads the state back, and restarts the server and retries if it didn't take. The fans' ARGB cable must be on the motherboard's `JRAINBOW` header (not the case's own controller), and it needs OpenRGB — its package ships the udev rules for hidraw access. hypridle's calls go through a user-level OpenRGB server (`.config/systemd/user/openrgb.service`, enabled by `install.sh`); leave the package's root `openrgb.service` disabled so the two don't fight over the controller:

```sh
sudo pacman -S openrgb
```

The board shows the mode saved on it whenever its controller resets — at boot and on every resume from suspend — and the factory one is rainbow. The OpenRGB CLI can't save, so once, with the server running, size the JRAINBOW zones (they default to 0 LEDs, and the controller ignores mode changes until sized; the server remembers the sizes), set the pink, and save it over the SDK:

```sh
openrgb --nodetect -d "MSI PRO B650M-P" -z 2 -sz 30 -d "MSI PRO B650M-P" -z 3 -sz 30 -d "MSI PRO B650M-P" -m static -c FF0080
uv run --no-project --with openrgb-python python -c 'from openrgb import OpenRGBClient; next(d for d in OpenRGBClient().devices if "B650M" in d.name).save_mode()'
```

The script's logic lives in `lib/dotfiles/case_rgb/` (tested there; `case_rgb.rb` only opens the socket and restarts the service). It speaks SDK protocol v3, the newest whose controller data has no zone segments (v4) or flags (v5) to walk past; packet ids come from OpenRGB's `NetworkProtocol.h`, and everything on the wire is little-endian. A mode's name is followed by twelve u32s (value, flags, speed min/max, brightness min/max, colours min/max, speed, brightness, direction, colour mode) then a u16 colour count and the colours, and each parsed mode keeps its raw bytes so the update resends it with only the colour mode changed. After a restart the server listens at once but takes about 3 s to detect the board, so the retry polls (20 tries, 0.5 s apart) rather than trying once.

## Transcript archive

Claude Code [deletes transcripts after 30 days](https://code.claude.com/docs/en/claude-directory#cleaned-up-automatically). `claude-archive.timer` copies them, and riffer-rig's sessions, to `~/claude-archive` daily, or at the next login if the machine was off at midnight. It needs rsync:

```sh
sudo pacman -S rsync
```

`install.sh` enables the timer, which starts it at the next login. To start it now and make the first copy:

```sh
systemctl --user start claude-archive.timer claude-archive.service
```

Never add `--delete` to the rsync commands: it would remove from the archive whatever Claude Code has deleted. A failed copy shows a critical notification, retried until the notification daemon is up. The copy fails until both Claude Code and riffer-rig have been used on the machine, because it doesn't skip missing sources.

The archive is plain text that can include credentials from command output, so it's readable only by its owner and must stay out of this repo. It's on the same disk as the originals, so it isn't a backup.

## Bar menus

The waybar menus (`.config/waybar/menus/`, design in `.config/hotglass/DESIGN.md`) run as one resident GTK process: Hyprland starts `menus.rb --gapplication-service` at login and `toggle.sh <menu>` toggles one over D-Bus in ~15ms, or starts the script with the menu name if it isn't running (loading the GTK gems takes about a second, which is why it stays resident). After editing a menu, restart it: `pkill -f menus.rb`, then `toggle.sh <menu>`. Workarounds that live in the code:

- The click catcher is an invisible full-screen layer (exclusive zone -1, so it covers the bar too); GTK won't map a window with no content, so it holds an empty box. Closing on focus loss can't work: Hyprland's `follow_mouse` moves focus on hover.
- ruby-gnome keeps an async call's block alive only as a "relative" of the Ruby wrapper it was called on (the subprocess, the stream), and once the method that started the call returns, nothing but that block references the wrapper: the GC can free both while GLib still holds the callback, which then runs a freed Proc (segfaults, "undefined method 'call' for an instance of String"). `MenuUI.hold`/`release` keep the wrappers in a set until the call is done.
- nmcli rescans (and waits seconds) whenever its last scan is over ~30s old unless asked `--rescan no`, so the Wi-Fi menu lists with `no` first and asks for a fresh scan 200ms later.
- No pop-in: Wi-Fi is fetched at startup, every minute and on each open; media and sound follow `playerctl --follow` and `pactl subscribe` for the life of the process; the Claude menu reads the bar module's cache. Each menu renders its last snapshot at once and only rebuilds rows when what they show changes.
- A slider the user just moved (within 0.6s) isn't moved back by the echo of their own change, and slider writes are coalesced to one per 40ms (100ms for seeking).

## Claude usage

The waybar module (`.config/waybar/scripts/claude_usage.rb`, logic in `lib/dotfiles/claude_usage/`) shows Claude Code's 5-hour and weekly limits. It reads the OAuth token Claude Code stores at `~/.claude/.credentials.json` and asks Anthropic's usage endpoint, so the numbers match `/usage` in the app and cover every machine on the account. It prints one line of JSON for a waybar custom module: plain "5h N% · 7d N%" when healthy, with the class `claude-usage-warning` or `claude-usage-critical` at 80% and 95% of the fuller window, and `claude-usage-error` when nothing could be loaded. There's no tooltip; a click opens the usage menu, which reads the same cache.

The API is hit at most once per 5 minutes however often waybar or the menu runs the script. The last good response is kept in `~/.cache/claude-usage.json` (`{ fetched_at, windows: [{ label, short, used, resets_at }] }`) and served if the endpoint errors or rate-limits; a failure adds `error` and `failed_at` next to the numbers so the menu can say so. `resets_at` is null while a window is idle. Pace isn't projected in the first 5% of a window, where a few minutes of use extrapolates to nonsense.
