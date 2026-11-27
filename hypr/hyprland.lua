-- ==============================================================================
-- MARATHON Tactical — Hyprland Lua Profile Entrypoint
-- ==============================================================================
-- Target Syntax: Modern Hyprland Lua configuration (`hyprland.lua`, `hl.*` API).
--
-- Standard deployment installs into:
--   ~/.config/hypr/hyprland.lua      (auto-loaded by Hyprland)
--   ~/.config/quickshell/shell.qml   (auto-loaded by Quickshell)
-- Standalone repo preview test:
--   Hyprland --config ./hypr/hyprland.lua
-- ==============================================================================

local home = os.getenv("HOME") or "/tmp"
local xdg_config = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
local quickshell_dir = xdg_config .. "/quickshell"

local info = debug.getinfo(1, "S")
local source_path = (info and info.source) and info.source:match("^@(.+)$") or ""
local hypr_dir = source_path:match("^(.+)/[^/]+$") or (xdg_config .. "/hypr")

package.path = hypr_dir .. "/?.lua;" .. package.path

_G.MARATHON = {
    dir = quickshell_dir,
    quickshellDir = quickshell_dir,
    hyprDir = hypr_dir,
    apps = {
        terminal = "ghostty",
        terminalFallback = "alacritty",
        fileManager = "dolphin",
        browser = "firefox",
        editor = "nvim",
        mediaPlayer = "mpv",
        imageViewer = "imv",
        pdfViewer = "zathura",
        systemMonitor = "btop",
        menuLauncher = "qs ipc call marathon toggleLauncher",
    },
}

require("modules.env")
require("modules.monitors")
require("modules.input")
require("modules.appearance")
require("modules.animations")
require("modules.rules")
require("modules.binds")
require("modules.autostart")
require("user-settings")

