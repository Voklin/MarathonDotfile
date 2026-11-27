-- ==============================================================================
-- MARATHON Tactical — Session Autostart (Lua API)
-- ==============================================================================
-- NOTE: Do NOT launch competing notification daemons (dunst / mako / swaync) here;
-- MARATHON NotificationsAdapter checks org.freedesktop.Notifications ownership first.

local M = _G.MARATHON or {}
local xdg_fallback = os.getenv("XDG_CONFIG_HOME") or ((os.getenv("HOME") or "/tmp") .. "/.config")
local qs_dir = M.quickshellDir or (xdg_fallback .. "/quickshell")

local function sh_quote(s)
    return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

hl.on("hyprland.start", function()
    -- Export Wayland display variables to systemd user / dbus environment
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XCURSOR_THEME XCURSOR_SIZE HYPRCURSOR_THEME HYPRCURSOR_SIZE")

    -- Apply GeometricLime MARATHON Tactical cursor immediately
    hl.exec_cmd("hyprctl setcursor GeometricLime 32")

    -- Start optional Wayland helper daemons safely (cliphist, hypridle, polkit) without conflicts
    hl.exec_cmd("bash " .. sh_quote(qs_dir .. "/scripts/session-daemons.sh"))

    -- Start MARATHON Tactical Quickshell entrypoint
    -- Tracked lifecycle + log at ~/.local/state/marathon-tactical/quickshell.log
    hl.exec_cmd("bash " .. sh_quote(qs_dir .. "/scripts/shell-ctl.sh") .. " start")
end)

