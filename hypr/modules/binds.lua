-- ==============================================================================
-- MARATHON Tactical — Keybindings & Safe Launcher Activation (Lua API)
-- ==============================================================================
-- Synced with docs/KEYBINDINGS.md
-- Super+Space and Super+D always work directly; bare-Super release activation is
-- managed in user-settings.lua ({ release = true }) so Super+* chords stay intact.

local M = _G.MARATHON or { apps = {} }
local xdg_fallback = os.getenv("XDG_CONFIG_HOME") or ((os.getenv("HOME") or "/tmp") .. "/.config")
local hypr_dir = M.hyprDir or (xdg_fallback .. "/hypr")
local qs_dir = M.quickshellDir or (xdg_fallback .. "/quickshell")

local function sh_quote(s)
    return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

-- --- Core Fallback Controls (independent of Quickshell health) ---
hl.bind("SUPER + Return", function()
    hl.exec_cmd(M.apps.terminal or "ghostty")
end)
hl.bind("SUPER + SHIFT + Return", function()
    hl.exec_cmd(M.apps.terminalFallback or "alacritty")
end)
hl.bind("SUPER + E", function()
    hl.exec_cmd(M.apps.fileManager or "dolphin")
end)
hl.bind("SUPER + B", function()
    hl.exec_cmd(M.apps.browser or "firefox")
end)
hl.bind("SUPER + T", function()
    hl.exec_cmd(M.apps.terminal or "ghostty")
end)
hl.bind("SUPER + Q", hl.dsp.window.close())
hl.bind("SUPER + W", hl.dsp.window.float({ action = "toggle" }))
hl.bind("SUPER + SHIFT + Space", hl.dsp.window.float({ action = "toggle" }))
hl.bind("SUPER + P", hl.dsp.window.pseudo())
hl.bind("SUPER + S", hl.dsp.layout("togglesplit"))
hl.bind("SUPER + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind("SUPER + SHIFT + F", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))

-- --- MARATHON Tactical Shell Overlays (GlobalShortcut + Safe Fallbacks) ---
hl.bind("SUPER + comma", hl.dsp.global("marathon-tactical:settings"))
hl.bind("SUPER + Space", hl.dsp.global("marathon-tactical:launcher"))
hl.bind("SUPER + D", hl.dsp.global("marathon-tactical:launcher"))
hl.bind("SUPER + C", hl.dsp.global("marathon-tactical:control-center"))
hl.bind("SUPER + N", hl.dsp.global("marathon-tactical:notifications"))
hl.bind("SUPER + X", hl.dsp.global("marathon-tactical:session"))
hl.bind("SUPER + SHIFT + E", hl.dsp.global("marathon-tactical:session"))
hl.bind("SUPER + V", hl.dsp.global("marathon-tactical:clipboard"))
hl.bind("Print", hl.dsp.global("marathon-tactical:capture"))
hl.bind("SUPER + SHIFT + S", hl.dsp.global("marathon-tactical:capture"))
hl.bind("SUPER + M", hl.dsp.global("marathon-tactical:sysmon"))
hl.bind("CTRL + SHIFT + Escape", hl.dsp.global("marathon-tactical:sysmon"))
hl.bind("SUPER + A", hl.dsp.global("marathon-tactical:calendar"))
hl.bind("SUPER + slash", hl.dsp.global("marathon-tactical:cheatsheet"))
hl.bind("SUPER + F1", hl.dsp.global("marathon-tactical:cheatsheet"))
hl.bind("SUPER + SHIFT + N", hl.dsp.global("marathon-tactical:nightlight"))
hl.bind("SUPER + L", hl.dsp.exec_cmd("hyprlock --config " .. sh_quote(hypr_dir .. "/hyprlock.conf")))

-- --- Windows-Style Hold-Alt+Tab MRU Window Switcher ---
-- Track Alt release outside bind release-callbacks so releasing Alt (even when pressed before
-- entering the submap or released very quickly) fires a full keybind press context for Quickshell.
local alttab_commit_timer = nil

local function stop_alttab_timer()
    if alttab_commit_timer then
        alttab_commit_timer:set_enabled(false)
        alttab_commit_timer = nil
    end
end

local function alt_still_held()
    return hl.is_key_down("Alt_L")
        or hl.is_key_down("Alt_R")
        or hl.is_key_down("Meta_L")
        or hl.is_key_down("Meta_R")
        or hl.is_key_down("ISO_Level3_Shift")
end

local function commit_alttab()
    stop_alttab_timer()
    if hl.get_current_submap() == "marathon-alttab" then
        hl.dispatch(hl.dsp.submap("reset"))
        hl.dispatch(hl.dsp.global("marathon-tactical:switcher-commit"))
    end
end

local function cancel_alttab()
    stop_alttab_timer()
    if hl.get_current_submap() == "marathon-alttab" then
        hl.dispatch(hl.dsp.submap("reset"))
        hl.dispatch(hl.dsp.global("marathon-tactical:switcher-cancel"))
    end
end

local function schedule_alttab_release_check(delay_ms)
    stop_alttab_timer()
    alttab_commit_timer = hl.timer(function()
        alttab_commit_timer = nil
        if hl.get_current_submap() == "marathon-alttab" and not alt_still_held() then
            commit_alttab()
        end
    end, { timeout = delay_ms or 5, type = "oneshot" })
end

hl.on("input.keyboard.key", function()
    if hl.get_current_submap() == "marathon-alttab" then
        schedule_alttab_release_check(5)
    end
end)

hl.on("keybinds.submap", function()
    if hl.get_current_submap() ~= "marathon-alttab" then
        stop_alttab_timer()
    end
end)

local function enter_alttab(dispatcher)
    hl.dispatch(hl.dsp.submap("marathon-alttab"))
    hl.dispatch(dispatcher)
    schedule_alttab_release_check(35)
end

hl.bind("ALT + Tab", function()
    enter_alttab(hl.dsp.global("marathon-tactical:switcher-next"))
end)
hl.bind("ALT + SHIFT + Tab", function()
    enter_alttab(hl.dsp.global("marathon-tactical:switcher-prev"))
end)
hl.bind("ALT + ISO_Left_Tab", function()
    enter_alttab(hl.dsp.global("marathon-tactical:switcher-prev"))
end)

hl.define_submap("marathon-alttab", function()
    hl.bind("ALT + Tab", hl.dsp.global("marathon-tactical:switcher-next"))
    hl.bind("ALT + SHIFT + Tab", hl.dsp.global("marathon-tactical:switcher-prev"))
    hl.bind("ALT + ISO_Left_Tab", hl.dsp.global("marathon-tactical:switcher-prev"))
    hl.bind("Tab", hl.dsp.global("marathon-tactical:switcher-next"))
    hl.bind("SHIFT + Tab", hl.dsp.global("marathon-tactical:switcher-prev"))
    hl.bind("ISO_Left_Tab", hl.dsp.global("marathon-tactical:switcher-prev"))
    hl.bind("ALT + right", hl.dsp.global("marathon-tactical:switcher-next"))
    hl.bind("ALT + down", hl.dsp.global("marathon-tactical:switcher-next"))
    hl.bind("ALT + left", hl.dsp.global("marathon-tactical:switcher-prev"))
    hl.bind("ALT + up", hl.dsp.global("marathon-tactical:switcher-prev"))
    hl.bind("right", hl.dsp.global("marathon-tactical:switcher-next"))
    hl.bind("down", hl.dsp.global("marathon-tactical:switcher-next"))
    hl.bind("left", hl.dsp.global("marathon-tactical:switcher-prev"))
    hl.bind("up", hl.dsp.global("marathon-tactical:switcher-prev"))
    hl.bind("Return", commit_alttab)
    hl.bind("ALT + Return", commit_alttab)
    hl.bind("Escape", cancel_alttab)
    hl.bind("ALT + Escape", cancel_alttab)
end)

-- Bare-Super release trigger is enabled by default inside user-settings.lua
-- (using `{ release = true }` so Super+* chords continue working normally).

-- --- Focus Movement (Vim + Up/Down Arrows; bracketright handles focus-right since Super+L is lock) ---
hl.bind("SUPER + H", hl.dsp.focus({ direction = "l" }))
hl.bind("SUPER + bracketright", hl.dsp.focus({ direction = "r" }))
hl.bind("SUPER + bracketleft", hl.dsp.focus({ direction = "l" }))
hl.bind("SUPER + J", hl.dsp.focus({ direction = "d" }))
hl.bind("SUPER + K", hl.dsp.focus({ direction = "u" }))
hl.bind("SUPER + up", hl.dsp.focus({ direction = "u" }))
hl.bind("SUPER + down", hl.dsp.focus({ direction = "d" }))

-- --- Move Windows Across Tile Grid ---
hl.bind("SUPER + SHIFT + H", hl.dsp.window.move({ direction = "l" }))
hl.bind("SUPER + SHIFT + bracketright", hl.dsp.window.move({ direction = "r" }))
hl.bind("SUPER + SHIFT + J", hl.dsp.window.move({ direction = "d" }))
hl.bind("SUPER + SHIFT + K", hl.dsp.window.move({ direction = "u" }))
hl.bind("SUPER + SHIFT + left", hl.dsp.window.move({ direction = "l" }))
hl.bind("SUPER + SHIFT + right", hl.dsp.window.move({ direction = "r" }))
hl.bind("SUPER + SHIFT + up", hl.dsp.window.move({ direction = "u" }))
hl.bind("SUPER + SHIFT + down", hl.dsp.window.move({ direction = "d" }))

-- --- Resize Active Window ---
hl.bind("SUPER + ALT + left", hl.dsp.window.resize({ x = -40, y = 0, relative = true }), { repeating = true })
hl.bind("SUPER + ALT + right", hl.dsp.window.resize({ x = 40, y = 0, relative = true }), { repeating = true })
hl.bind("SUPER + ALT + up", hl.dsp.window.resize({ x = 0, y = -40, relative = true }), { repeating = true })
hl.bind("SUPER + ALT + down", hl.dsp.window.resize({ x = 0, y = 40, relative = true }), { repeating = true })
hl.bind("SUPER + ALT + H", hl.dsp.window.resize({ x = -40, y = 0, relative = true }), { repeating = true })
hl.bind("SUPER + ALT + L", hl.dsp.window.resize({ x = 40, y = 0, relative = true }), { repeating = true })
hl.bind("SUPER + ALT + K", hl.dsp.window.resize({ x = 0, y = -40, relative = true }), { repeating = true })
hl.bind("SUPER + ALT + J", hl.dsp.window.resize({ x = 0, y = 40, relative = true }), { repeating = true })

-- --- Workspaces (1..9) ---
for i = 1, 9 do
    local ws = tostring(i)
    hl.bind("SUPER + " .. ws, hl.dsp.focus({ workspace = ws }))
    hl.bind("SUPER + SHIFT + " .. ws, hl.dsp.window.move({ workspace = ws }))
end

-- Flip/scroll active monitor workspaces (Left/Right arrows + Scroll wheel)
hl.bind("SUPER + left", hl.dsp.focus({ workspace = "r-1" }))
hl.bind("SUPER + right", hl.dsp.focus({ workspace = "r+1" }))
hl.bind("SUPER + mouse_down", hl.dsp.focus({ workspace = "r+1" }))
hl.bind("SUPER + mouse_up", hl.dsp.focus({ workspace = "r-1" }))

-- --- Mouse Drag Move & Resize ---
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- --- Audio & Backlight Hardware Keys (PipeWire + brightnessctl + OSD signal) ---
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"), { repeating = true, locked = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { repeating = true, locked = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })

hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("bash " .. sh_quote(qs_dir .. "/scripts/backlight-ctl.sh") .. " 5%+"), { repeating = true, locked = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("bash " .. sh_quote(qs_dir .. "/scripts/backlight-ctl.sh") .. " 5%-"), { repeating = true, locked = true })

-- --- Emergency Shell Reload / Exit (always works even if UI hangs) ---
hl.bind("SUPER + SHIFT + R", hl.dsp.exec_cmd("bash " .. sh_quote(qs_dir .. "/scripts/shell-ctl.sh") .. " restart"))
hl.bind("SUPER + SHIFT + CTRL + BackSpace", hl.dsp.exit())

