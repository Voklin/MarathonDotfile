-- ==============================================================================
-- MARATHON Tactical — GUI Settings Hub Overrides (Lua API)
-- Auto-generated inside ~/.config/hypr/user-settings.lua
-- ==============================================================================

local M = _G.MARATHON or { apps = {} }
M.apps = M.apps or {}
M.apps.terminal = "kitty"
M.apps.fileManager = "dolphin"
M.apps.browser = "chromium"
M.apps.editor = "code"
M.apps.mediaPlayer = "vlc"
M.apps.imageViewer = "imv"
M.apps.pdfViewer = "zathura"
M.apps.systemMonitor = "btop"

hl.config({
    general = {
        gaps_in = 2,
        gaps_out = 2,
        border_size = 2,
        ["col.active_border"] = "rgba(c9ff16ff)",
        ["col.inactive_border"] = "rgba(2e343fff)",
        resize_on_border = true,
        allow_tearing = false,
        layout = "master",
    },
    decoration = {
        rounding = 0,
        active_opacity = 1.00,
        inactive_opacity = 1.00,
        shadow = {
            enabled = false,
        },
        blur = {
            enabled = false,
        },
    },
    debug = {
        vfr = true,
    },
    misc = {
        background_color = "rgba(101216ff)",
    },
    animations = {
        enabled = true,
    },
    input = {
        kb_layout = "us,ru",
        kb_variant = "",
        kb_options = "grp:alt_shift_toggle",
        repeat_rate = 35,
        repeat_delay = 250,
        follow_mouse = 1,
        sensitivity = 0.00,
        accel_profile = "flat",
        touchpad = {
            natural_scroll = false,
            disable_while_typing = true,
            tap_to_click = true,
            middle_button_emulation = false,
        },
    },
    xwayland = {
        force_zero_scaling = true,
    },
})

-- Compositor Animation Curves
hl.curve("marathonSnap", { type = "bezier", points = { { 0.2, 0.0 }, { 0.0, 1.0 } } })
hl.animation({ leaf = "windows", enabled = true, speed = 2, bezier = "marathonSnap", style = "slide" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2, bezier = "marathonSnap", style = "popin 92%" })
hl.animation({ leaf = "border", enabled = true, speed = 2, bezier = "marathonLinear" })
hl.animation({ leaf = "fade", enabled = true, speed = 2, bezier = "marathonSnap" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 2, bezier = "marathonSnap", style = "slide" })
hl.animation({ leaf = "layers", enabled = true, speed = 2, bezier = "marathonSnap", style = "fade" })

-- Displays
hl.monitor({ output = "eDP-1", mode = "preferred", position = "0x0", scale = 1.25, transform = 0 })

-- Opt-in bare Super release launcher trigger
hl.bind("SUPER + SUPER_L", hl.dsp.global("marathon-tactical:launcher"), { release = true })

-- Custom Environment Variables
hl.env("XCURSOR_SIZE", "24")

-- Cursor Size
hl.env("XCURSOR_SIZE", "32")
hl.env("HYPRCURSOR_SIZE", "32")