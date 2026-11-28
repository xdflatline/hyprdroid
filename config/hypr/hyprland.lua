-- Hyprland 0.57 config (Lua) — Catppuccin Mocha rice
-- Docs: https://wiki.hypr.land/configuring/
-- Tuned for software rendering (llvmpipe in the Android VM): blur is off and
-- animations are short. On a real GPU, flip `blur.enabled` and raise shadow range.

local c = require("colors")

------------------
---- MONITORS ----
------------------
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})

-- The Android VM display changes resolution with the host window (seen:
-- 1326x515 and 2652x1030), so pick the scale from the real pixel width:
-- 2x on high-density modes, 1x otherwise.
local HIDPI_MIN_WIDTH = 2000

local function fitScale()
    for _, m in ipairs(hl.get_monitors()) do
        -- m.width/m.height are in pixels; 2x needs both to divide evenly
        local even = m.width % 2 == 0 and m.height % 2 == 0
        local want = (m.width >= HIDPI_MIN_WIDTH and even) and 2 or 1
        if m.scale ~= want then
            hl.monitor({ output = m.name, mode = "preferred", position = "auto", scale = want })
        end
    end
end

hl.on("hyprland.start", fitScale)
hl.on("monitor.added", fitScale)
hl.on("monitor.layout_changed", fitScale)

-- Rotating the phone does not resize the display: the VM unplugs the output
-- and plugs in a new one (Virtual-1 <-> Virtual-2). The new output comes up
-- on a fresh, empty workspace, so the open windows look gone. Remember the
-- workspace that was showing and switch back to it once the new output is up.
local shownWs = nil    -- last regular workspace the user was looking at
local swapping = false -- between monitor.removed and the restore

local function rememberWs()
    if swapping then return end
    local ws = hl.get_active_workspace()
    if ws and ws.id and not ws.special then shownWs = ws.id end
end

rememberWs() -- covers config reloads; at startup there is no workspace yet
hl.on("hyprland.start", rememberWs)
hl.on("workspace.active", rememberWs)

hl.on("monitor.removed", function() swapping = true end)

hl.on("monitor.added", function()
    if not swapping then return end
    -- let Hyprland finish moving workspaces onto the new output first
    hl.timer(function()
        swapping = false
        if shownWs then hl.dispatch(hl.dsp.focus({ workspace = shownWs })) end
    end, { timeout = 150, type = "oneshot" })
end)

------------------
---- PROGRAMS ----
------------------
local terminal = "foot"
local menu     = "fuzzel"
local home     = os.getenv("HOME")

-- Hyprland itself comes from Nix and runs with Nix's Mesa; everything it
-- launches is a Debian binary, so strip those overrides via the hypr-run helper.
local function run(cmd)
    return "hypr-run '" .. cmd:gsub("'", "'\\''") .. "'"
end

-------------------
---- AUTOSTART ----
-------------------
hl.on("hyprland.start", function()
    hl.exec_cmd(run("swaybg -m fill -i " .. home .. "/.config/hypr/wallpaper.png"))
    hl.exec_cmd(run("waybar"))
    hl.exec_cmd(run("mako"))
    hl.exec_cmd(run("wl-paste --watch cliphist store"))
    -- multi-finger touchscreen gestures; `hyprdroid-gestures -v` to debug
    hl.exec_cmd(run("hyprdroid-gestures"))
end)

-------------
---- ENV ----
-------------
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("MOZ_ENABLE_WAYLAND", "1")

-----------------------
---- LOOK AND FEEL ----
-----------------------
hl.config({
    general = {
        gaps_in     = 5,
        gaps_out    = 12,
        border_size = 2,

        col = {
            active_border   = { colors = { c.rgba(c.mauve, "ff"), c.rgba(c.blue, "ff") }, angle = 45 },
            inactive_border = c.rgba(c.surface1, "cc"),
        },

        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding       = 12,
        rounding_power = 2.4,

        active_opacity   = 1.0,
        inactive_opacity = 0.94,

        shadow = {
            enabled      = true,
            range        = 10,
            render_power = 3,
            color        = 0x99111118,
        },

        blur = {
            enabled  = false, -- expensive without a GPU
            size     = 6,
            passes   = 2,
            vibrancy = 0.17,
        },
    },

    animations = {
        enabled = true,
    },

    dwindle = {
        preserve_split = true,
    },

    master = {
        new_status = "master",
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
    },

    input = {
        kb_layout    = "us",
        follow_mouse = 1,
        sensitivity  = 0,

        touchpad = {
            natural_scroll = true,
        },
    },
})

-- Snappy curves: short durations keep things smooth on a software renderer
hl.curve("easeOutQuint", { type = "bezier", points = { {0.23, 1},   {0.32, 1}  } })
hl.curve("almostLinear", { type = "bezier", points = { {0.5, 0.5},  {0.75, 1}  } })
hl.curve("quick",        { type = "bezier", points = { {0.15, 0},   {0.1, 1}   } })
hl.curve("linear",       { type = "bezier", points = { {0, 0},      {1, 1}     } })

hl.animation({ leaf = "global",     enabled = true, speed = 6,   bezier = "default" })
hl.animation({ leaf = "border",     enabled = true, speed = 4,   bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",    enabled = true, speed = 3,   bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn",  enabled = true, speed = 3,   bezier = "easeOutQuint", style = "popin 90%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.5, bezier = "linear",       style = "popin 90%" })
hl.animation({ leaf = "fade",       enabled = true, speed = 2,   bezier = "quick" })
hl.animation({ leaf = "layers",     enabled = true, speed = 2.5, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 2.5, bezier = "easeOutQuint", style = "slide" })

hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

---------------------
---- KEYBINDINGS ----
---------------------
-- SUPER is the main modifier. Every bind is mirrored on ALT+SHIFT-free "ALT"
-- variants below for keyboards / hosts where SUPER never reaches the VM.

-- Move the focused window left/right/up/down. Left/right from the edge of the
-- workspace moves it onto the previous/next workspace instead. Global so the
-- touch gestures can use it too: hyprctl eval 'hyprdroid_move("left")'
function hyprdroid_move(dir)
    local me = hl.get_active_window()
    if me and me.workspace and (dir == "left" or dir == "right") then
        local beside = false
        for _, w in ipairs(hl.get_windows({ workspace = me.workspace.id })) do
            if w.address ~= me.address and w.mapped and not w.hidden and w.floating == me.floating
                and ((dir == "left" and w.at.x < me.at.x) or (dir == "right" and w.at.x > me.at.x)) then
                beside = true
                break
            end
        end
        if not beside then
            hl.dispatch(hl.dsp.window.move({ workspace = dir == "left" and "r-1" or "r+1" }))
            return
        end
    end
    hl.dispatch(hl.dsp.window.move({ direction = dir }))
end

local function bindAll(mod)
    hl.bind(mod .. " + Return", hl.dsp.exec_cmd(run(terminal)))
    hl.bind(mod .. " + Q",      hl.dsp.window.close())
    hl.bind(mod .. " + D",      hl.dsp.exec_cmd(run(menu)))
    hl.bind(mod .. " + V",      hl.dsp.window.float({ action = "toggle" }))
    hl.bind(mod .. " + P",      hl.dsp.window.pseudo())
    hl.bind(mod .. " + J",      hl.dsp.layout("togglesplit"))
    hl.bind(mod .. " + C",      hl.dsp.exec_cmd(run("cliphist list | fuzzel --dmenu | cliphist decode | wl-copy")))
    hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd(run('grim -g "$(slurp)" - | wl-copy && notify-send "Screenshot" "Region copied to clipboard"')))
    hl.bind(mod .. " + SHIFT + E", hl.dsp.exec_cmd(run("hyprctl dispatch 'hl.dsp.exit()'")))

    hl.bind(mod .. " + left",  hl.dsp.focus({ direction = "left" }))
    hl.bind(mod .. " + right", hl.dsp.focus({ direction = "right" }))
    hl.bind(mod .. " + up",    hl.dsp.focus({ direction = "up" }))
    hl.bind(mod .. " + down",  hl.dsp.focus({ direction = "down" }))

    for _, dir in ipairs({ "left", "right", "up", "down" }) do
        hl.bind(mod .. " + SHIFT + " .. dir, function() hyprdroid_move(dir) end)
    end
    hl.bind(mod .. " + CTRL + right", hl.dsp.focus({ workspace = "r+1" }))
    hl.bind(mod .. " + CTRL + left",  hl.dsp.focus({ workspace = "r-1" }))
    hl.bind(mod .. " + F",     hl.dsp.window.fullscreen())
    hl.bind(mod .. " + equal", hl.dsp.window.resize({ x = 80, y = 80, relative = true }))
    hl.bind(mod .. " + minus", hl.dsp.window.resize({ x = -80, y = -80, relative = true }))

    for i = 1, 10 do
        local key = i % 10
        hl.bind(mod .. " + " .. key,           hl.dsp.focus({ workspace = i }))
        hl.bind(mod .. " + SHIFT + " .. key,   hl.dsp.window.move({ workspace = i }))
    end

    hl.bind(mod .. " + S",           hl.dsp.workspace.toggle_special("magic"))
    hl.bind(mod .. " + SHIFT + M",   hl.dsp.window.move({ workspace = "special:magic" }))

    hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
    hl.bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

    hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
    hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
end

bindAll("SUPER")
bindAll("ALT")

-- Cycle dwindle -> master -> scrolling. Global so waybar's layout button can
-- call it: hyprctl eval 'hyprdroid_cycle_layout()'
local NEXT_LAYOUT = { dwindle = "master", master = "scrolling", scrolling = "dwindle" }
function hyprdroid_cycle_layout()
    local layout = NEXT_LAYOUT[hl.get_config("general.layout")] or "dwindle"
    hl.config({ general = { layout = layout } })
    hl.exec_cmd(run('notify-send -t 1500 "Layout" "' .. layout .. '"'))
end
hl.bind("SUPER + L", hyprdroid_cycle_layout)
hl.bind("ALT + L",   hyprdroid_cycle_layout)

hl.bind("Print", hl.dsp.exec_cmd(run('grim ~/screenshot-$(date +%Y%m%d-%H%M%S).png && notify-send "Screenshot" "Saved to home folder"')))

---------------
---- RULES ----
---------------
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})
