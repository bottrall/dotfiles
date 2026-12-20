-- Keybindings.
-- See https://wiki.hypr.land/Configuring/Basics/Binds/

-- Programs
local terminal    = "ghostty"
local fileManager = "nautilus"
local menu        = "wofi --show drun"

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

hl.bind(mainMod .. " + return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + Q",      hl.dsp.window.close())
hl.bind(mainMod .. " + E",      hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + T",      hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + F",      hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "maximized" })) -- keeps bar + gaps
hl.bind(mainMod .. " + space",  hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + P",      hl.dsp.window.pseudo())    -- dwindle
hl.bind(mainMod .. " + J",      hl.dsp.layout("togglesplit")) -- dwindle
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd("ghostty --class=dev.jake.clipse -e clipse"))

hl.bind(mainMod .. " + Escape", hl.dsp.exec_cmd("hyprlock"))

-- Take a screenshot of a region and pipe it to satty for editing
-- (options live in .config/satty/config.toml)
hl.bind(mainMod .. " + HOME", hl.dsp.exec_cmd("hyprshot -z --raw -m region | satty -f -"))
-- Take a screenshot of a window and pipe it to satty for editing
hl.bind(mainMod .. " + SHIFT + HOME", hl.dsp.exec_cmd("hyprshot -z --raw -m window | satty -f -"))

-- Move focus with mainMod + arrow keys
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- Move windows with mainMod + SHIFT + arrow keys
hl.bind(mainMod .. " + SHIFT + left",  hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.move({ direction = "right" }))
hl.bind(mainMod .. " + SHIFT + up",    hl.dsp.window.move({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + down",  hl.dsp.window.move({ direction = "down" }))

-- Resize windows with mainMod + CTRL + arrow keys (repeats while held)
hl.bind(mainMod .. " + CTRL + left",  hl.dsp.window.resize({ x = -40, y = 0, relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + right", hl.dsp.window.resize({ x = 40,  y = 0, relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + up",    hl.dsp.window.resize({ x = 0, y = -40, relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + down",  hl.dsp.window.resize({ x = 0, y = 40,  relative = true }), { repeating = true })

-- Snap the focused dwindle split to thirds/halves with mainMod + CTRL + [1-3].
-- splitratio runs 0.1-1.9 with 1 an even split, and the left/top window gets
-- ratio / 2 of the space whichever side is focused: 0.667 → ⅓, 1.333 → ⅔.
hl.bind(mainMod .. " + CTRL + 1", hl.dsp.layout("splitratio 0.667 exact")) -- left/top ⅓
hl.bind(mainMod .. " + CTRL + 2", hl.dsp.layout("splitratio 1 exact"))     -- even
hl.bind(mainMod .. " + CTRL + 3", hl.dsp.layout("splitratio 1.333 exact")) -- left/top ⅔

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Special workspace (scratchpad)
hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Cycle workspaces from the keyboard
hl.bind(mainMod .. " + Tab",          hl.dsp.focus({ workspace = "previous" }))
hl.bind(mainMod .. " + bracketleft",  hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + bracketright", hl.dsp.focus({ workspace = "e+1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging.
-- No bind flag needed: the no-arg drag()/resize() dispatchers carry the
-- press-and-hold mouse semantics themselves.
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag())
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize())

-- Multimedia keys for volume. hotglass shows a volume OSD through swayosd
-- (`pacman -S swayosd`; the server starts in hyprland.lua). Until it's
-- installed, or if its server is down, each key falls back to plain wpctl.
local function osd_or(osd_args, fallback)
    return hl.dsp.exec_cmd("swayosd-client " .. osd_args .. " 2>/dev/null || " .. fallback)
end

hl.bind("XF86AudioRaiseVolume", osd_or("--output-volume raise --max-volume 100", "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", osd_or("--output-volume lower",                  "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        osd_or("--output-volume mute-toggle",            "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     osd_or("--input-volume mute-toggle",             "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })

-- Caps Lock OSD: on release (so the LED state has settled), without eating
-- the key itself.
hl.bind("Caps_Lock", hl.dsp.exec_cmd("swayosd-client --caps-lock 2>/dev/null || true"), { release = true, non_consuming = true })

-- Requires playerctl
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })
