import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../../ui/tokens"
import "../../ui/logic/DesktopParsing.js" as Parsing
import "../../ui/logic/HyprLua.js" as HyprLua

QtObject {
    id: root

    readonly property string _xdgConfigHome: {
        var xdg = Quickshell.env("XDG_CONFIG_HOME")
        if (xdg && String(xdg) !== "") return String(xdg).replace(/\/+$/, "")
        var home = Quickshell.env("HOME")
        return ((home && String(home) !== "" ? String(home) : "/tmp") + "/.config")
    }
    readonly property string _quickshellRoot: _xdgConfigHome + "/quickshell"
    readonly property string _hyprRoot: _xdgConfigHome + "/hypr"

    property bool available: true
    property bool loading: true
    property string errorMessage: ""
    property bool dirty: false
    property string statusNote: "SETTINGS ADAPTER INITIALIZING..."
    property string activeSection: "profile"
    property string searchQuery: ""
    property string settingsFilePath: _quickshellRoot + "/settings.json"
    property string hyprOverridePath: _hyprRoot + "/user-settings.lua"

    property var hostSpecs: ({
        hostname: "cachyos",
        distro: "CachyOS Linux",
        kernel: "linux",
        cpu: "Detecting...",
        gpu: "Detecting...",
        memory: "Detecting...",
        compositor: Hyprland.workspaces !== null ? "Hyprland Lua (Active IPC)" : "Hyprland Lua (Offline)",
        shellVersion: "MARATHON Tactical v1.1 // Quickshell"
    })

    // Shell & HUD
    property string hudPosition: "top"
    property int hudHeight: 38
    property bool hudMultiMonitorAll: true
    property bool showRunnerBadge: true
    property bool showMonitorTag: true
    property bool showWorkspaces: true
    property bool showActiveWindow: true
    property bool showAudioPill: true
    property bool showNetworkPill: true
    property bool showBatteryPill: true
    property bool showClockSeconds: true
    property bool showDateInClock: true
    property bool use24HourClock: true

    // Appearance & Wallpaper
    property string surfaceTheme: "TACTICAL"
    property string customAccentHex: ""
    property string customEmblemIconPath: ""
    property string customEmblemBannerPath: ""
    property bool emblemPickerBusy: false
    property int cornerRadius: 0
    property int borderThickness: 1
    property real motionMultiplier: 1.0
    property string wallpaperId: "matrix"
    property string customWallpaperPath: ""
    property var wallpaperFiles: []
    property var wallpaperDirs: []
    property bool wallpaperPickerBusy: false
    property bool backdropMatrixEnabled: true
    property real backdropMatrixOpacity: 0.42
    property real backdropDim: 0.0
    property bool wallpaperAccentSync: false
    property bool appThemeSyncEnabled: true

    // Launcher, Notifications, OSD & Session
    property string launcherDefaultLayout: "list"
    property bool launcherShowRecents: true
    property int launcherMaxRecents: 6
    property bool launcherShowCommandsTab: true
    property bool launcherCloseOnLaunch: true
    property string toastPosition: "top-right"
    property int toastTimeoutMs: 5000
    property int toastMaxVisible: 3
    property bool osdEnabled: true
    property int osdDurationMs: 1600
    property bool lockShowHostSpecimen: true
    property string lockBackdropMode: "tactical"
    property int idleLockMinutes: 10
    property int idleDpmsMinutes: 15
    property bool confirmPowerActions: true

    // Hyprland Compositor Layout & Animations
    property string hyprLayout: "dwindle"
    property int hyprGapsIn: 4
    property int hyprGapsOut: 8
    property int hyprBorderSize: 2
    property int hyprRounding: 0
    property real hyprActiveOpacity: 1.0
    property real hyprInactiveOpacity: 1.0
    property bool hyprBlurEnabled: false
    property bool hyprShadowEnabled: false
    property bool hyprVfrEnabled: true
    property bool hyprAllowTearing: false
    property bool hyprResizeOnBorder: true
    property bool hyprAnimationsEnabled: true
    property real hyprAnimationSpeed: 1.0
    property string hyprAnimStyle: "tactical"

    // Displays
    property var displayConfigs: []
    property bool xwaylandForceZeroScaling: true

    // Input & Peripherals
    property string kbLayout: "us,ru"
    property string kbVariant: ""
    property string kbOptions: "grp:alt_shift_toggle"
    property int repeatRate: 35
    property int repeatDelay: 250
    property real pointerSensitivity: 0.0
    property string accelProfile: "flat"
    property int followMouse: 1
    property int cursorSize: 32
    property bool touchpadNaturalScroll: false
    property bool touchpadDisableWhileTyping: true
    property bool touchpadTapToClick: true
    property bool touchpadMiddleEmulation: false

    property bool reducedMotion: false
    property bool hudAutoHideOnFullscreen: true

    // Keybinds & Default Apps
    property string defaultTerminal: "ghostty"
    property string defaultFileManager: "dolphin"
    property string defaultBrowser: "firefox"
    property string defaultEditor: "nvim"
    property string defaultMediaPlayer: "mpv"
    property string defaultImageViewer: "imv"
    property string defaultPdfViewer: "zathura"
    property string defaultSystemMonitor: "btop"
    property bool bareSuperLauncher: true

    readonly property var keybindCatalog: [
        { category: "SHELL", chord: "SUPER + ,", action: "Toggle Settings Hub", target: "marathon-tactical:settings" },
        { category: "SHELL", chord: "SUPER + SPACE / D", action: "Toggle Application Launcher", target: "marathon-tactical:launcher" },
        { category: "SHELL", chord: "SUPER + C", action: "Toggle Control Center", target: "marathon-tactical:control-center" },
        { category: "SHELL", chord: "SUPER + N", action: "Toggle Notification Center", target: "marathon-tactical:notifications" },
        { category: "SHELL", chord: "SUPER + X", action: "Toggle Session Menu", target: "marathon-tactical:session" },
        { category: "SHELL", chord: "SUPER + V", action: "Toggle Clipboard Vault (cliphist)", target: "marathon-tactical:clipboard" },
        { category: "SHELL", chord: "ALT + TAB", action: "Windows-Style MRU Switcher (Release Alt to Switch)", target: "marathon-tactical:switcher-next" },
        { category: "SHELL", chord: "PRINT / SUPER+SHIFT+S", action: "Capture Suite & Color Picker", target: "marathon-tactical:capture" },
        { category: "SHELL", chord: "SUPER + M / CTRL+SHIFT+ESC", action: "Task Manager, System Monitor & Audio Mixer", target: "marathon-tactical:sysmon" },
        { category: "SHELL", chord: "SUPER + A", action: "Calendar, Pomodoro & Scratchpad", target: "marathon-tactical:calendar" },
        { category: "SHELL", chord: "SUPER + / (or F1)", action: "Keybinds Briefing & Quick-Start", target: "marathon-tactical:cheatsheet" },
        { category: "SHELL", chord: "SUPER + SHIFT + N", action: "Toggle Night Light (hyprsunset)", target: "marathon-tactical:nightlight" },
        { category: "SHELL", chord: "SUPER + L", action: "Lock Workstation (hyprlock)", target: "exec hyprlock" },
        { category: "SHELL", chord: "SUPER + SHIFT + R", action: "Reload Quickshell", target: "scripts/shell-ctl.sh restart" },
        { category: "APPS", chord: "SUPER + RETURN", action: "Launch Terminal", target: "$terminal" },
        { category: "APPS", chord: "SUPER + E", action: "Launch File Manager", target: "$fileManager" },
        { category: "APPS", chord: "SUPER + B", action: "Launch Browser", target: "$browser" },
        { category: "APPS", chord: "SUPER + T", action: "Launch Terminal", target: "$terminal" },
        { category: "TILING", chord: "SUPER + Q", action: "Close Active Window", target: "killactive" },
        { category: "TILING", chord: "SUPER + W / SHIFT+SPACE", action: "Toggle Floating Mode (also in HUD)", target: "togglefloating" },
        { category: "TILING", chord: "SUPER + F", action: "Fullscreen (Auto-Hide HUD)", target: "fullscreen, 0" },
        { category: "TILING", chord: "SUPER + P / S", action: "Pseudo / Toggle Split", target: "pseudo / togglesplit" },
        { category: "WORKSPACES", chord: "SUPER + 1..9", action: "Switch Workspace 1..9", target: "workspace 1..9" },
        { category: "WORKSPACES", chord: "SUPER + LEFT / RIGHT", action: "Flip Prev / Next Workspace", target: "workspace r-1 / r+1" },
        { category: "WORKSPACES", chord: "SUPER + SCROLL", action: "Cycle Monitor Workspaces", target: "workspace r-1 / r+1" },
        { category: "WORKSPACES", chord: "SUPER + SHIFT + 1..9", action: "Move Window to Workspace", target: "movetoworkspace 1..9" },
        { category: "HARDWARE", chord: "XF86AudioRaise/Lower/Mute", action: "PipeWire Volume & OSD", target: "wpctl" },
        { category: "HARDWARE", chord: "XF86MonBrightnessUp/Down", action: "Backlight & OSD", target: "brightnessctl" }
    ]

    property var customKeybinds: []

    readonly property var builtinRules: [
        { name: "marathon-float-utilities", matchExpr: "match = { class = \"^(pavucontrol|nm-connection-editor|blueman-manager|polkit...)$\" }", effect: "float = true, center = true" },
        { name: "marathon-float-portals", matchExpr: "match = { class = \"^(xdg-desktop-portal-...)$\" }", effect: "float = true, center = true" },
        { name: "marathon-float-dialogs", matchExpr: "match = { title = \"^(Open File|Save File|Confirm|Preferences|Settings)$\" }", effect: "float = true, center = true" },
        { name: "marathon-pip", matchExpr: "match = { title = \"^(Picture-in-Picture|Picture in picture)$\" }", effect: "float = true, pin = true" },
        { name: "marathon-fullscreen-idleinhibit", matchExpr: "match = { fullscreen = true }", effect: "idle_inhibit = \"focus\"" },
        { name: "marathon-suppress-auto-maximize", matchExpr: "match = { class = \".*\" }", effect: "suppress_event = \"maximize\"" },
        { name: "marathon-terminal-suppress-fullscreen", matchExpr: "match = { class = \"^(kitty|ghostty|Alacritty|foot|dolphin)$\" }", effect: "suppress_event = \"maximize fullscreen\"" },
        { name: "marathon-shell-layers", matchExpr: "hl.layer_rule match = { namespace = \"^marathon-(hud|launcher|...|settings)$\" }", effect: "no_anim = true, blur = false" }
    ]

    property var customWindowRules: []
    property var autostartItems: []
    property var envVars: [{ id: "env-1", key: "XCURSOR_SIZE", value: "32", enabled: true }]
    property string gpuRenderMode: "auto"
    property var gpuDevices: []
    property string generatedHyprConf: ""
    property string generatedAppThemesPreview: ""
    property var generatedThemeTargets: [
        "apps/generated/ghostty-colors",
        "apps/generated/kitty-colors.conf",
        "apps/generated/alacritty-colors.toml",
        "apps/generated/foot-colors.ini",
        "apps/generated/btop-marathon.theme",
        "apps/generated/yazi-colors.toml",
        "apps/generated/gtk-colors.css",
        "apps/generated/qt6ct-colors.conf"
    ]

    property bool _dirReady: false
    property bool _applyingPayload: false
    property bool _pendingLockEmblemSync: false
    property bool _luaLatched: false
    property bool _luaConfigExists: false
    readonly property bool _useLua: Hyprland.usingLua || _luaLatched || _luaConfigExists
    property bool _pendingHyprReload: false
    property bool _pendingIdleReload: false
    property string _emblemPickKind: ""
    property string _pickedEmblemStdout: ""

    property Process _luaProbe: Process {
        command: ["test", "-f", root._hyprRoot + "/hyprland.lua"]
        running: true
        onExited: function(code, _status) {
            if (code === 0) root._luaConfigExists = true
        }
    }

    property string _pickedWallpaperStdout: ""

    function _scriptPath(name) {
        var resolved = Qt.resolvedUrl("../../scripts/" + name).toString()
        if (resolved.indexOf("file://") === 0) return decodeURIComponent(resolved.slice(7))
        var sp = Quickshell.shellPath("scripts/" + name)
        if (sp && String(sp) !== "") return String(sp)
        return root._quickshellRoot + "/scripts/" + name
    }

    property Process wallpaperScanProc: Process {
        command: ["bash", root._scriptPath("wallpaper-ctl.sh"), "scan"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var parsed = Parsing.parseWallpaperScan(text)
                root.wallpaperDirs = parsed.dirs
                root.wallpaperFiles = parsed.files
            }
        }
    }

    property Process wallpaperPickProc: Process {
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root._pickedWallpaperStdout = String(text || "").trim()
            }
        }
        onExited: function(code, _status) {
            root.wallpaperPickerBusy = false
            var picked = (root._pickedWallpaperStdout || "").trim()
            root._pickedWallpaperStdout = ""
            if (code === 0 && picked !== "") {
                root.selectWallpaperFile(picked)
            } else if (code === 127) {
                root.statusNote = "INSTALL KDIALOG OR ZENITY FOR FILE PICKER"
            } else if (code !== 0 && code !== 1) {
                root.statusNote = "WALLPAPER PICKER EXIT " + code
            }
        }
    }

    property Process emblemPickProc: Process {
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root._pickedEmblemStdout = String(text || "").trim()
            }
        }
        onExited: function(code, _status) {
            var kind = root._emblemPickKind
            var picked = (root._pickedEmblemStdout || "").trim()
            root._emblemPickKind = ""
            root._pickedEmblemStdout = ""
            root.emblemPickerBusy = false
            if (code === 0 && picked !== "") {
                if (kind === "banner") root.selectEmblemBannerFile(picked)
                else root.selectEmblemIconFile(picked)
            } else if (code === 127) {
                root.statusNote = "INSTALL KDIALOG OR ZENITY FOR FILE PICKER"
            } else if (code !== 0 && code !== 1) {
                root.statusNote = "EMBLEM PICKER EXIT " + code
            }
        }
    }

    property Process lockEmblemSyncProc: Process {
        running: false
        onExited: function(_code, _status) {
            if (root._pendingLockEmblemSync) {
                root._pendingLockEmblemSync = false
                root._syncLockEmblemAssets()
            }
        }
    }

    property Connections _hyprLuaConn: Connections {
        target: Hyprland
        function onUsingLuaChanged() {
            if (Hyprland.usingLua) root._luaLatched = true
        }
    }

    property Connections _tokensConn: Connections {
        target: Tokens
        function onSignalChanged() {
            root._rebuildHyprConf()
            root._rebuildAppThemes()
            root._persistAppThemes()
            root._persistLockAndIdleConfigs()
        }
        function onBackgroundChanged() {
            root._rebuildAppThemes()
            root._persistAppThemes()
            root._persistLockAndIdleConfigs()
        }
        function onEmblemIdChanged() {
            if (root._applyingPayload || !root._dirReady) return
            settingsFileView.setText(root.exportSettingsJson())
            root._persistLockAndIdleConfigs()
        }
        function onRunnerNameChanged() {
            if (root._applyingPayload || !root._dirReady) return
            settingsFileView.setText(root.exportSettingsJson())
        }
        function onCustomEmblemIconPathChanged() {
            root.customEmblemIconPath = Tokens.customEmblemIconPath
            if (root._applyingPayload || !root._dirReady) return
            settingsFileView.setText(root.exportSettingsJson())
            root._persistLockAndIdleConfigs()
        }
        function onCustomEmblemBannerPathChanged() {
            root.customEmblemBannerPath = Tokens.customEmblemBannerPath
            if (root._applyingPayload || !root._dirReady) return
            settingsFileView.setText(root.exportSettingsJson())
            root._persistLockAndIdleConfigs()
        }
    }

    signal settingsApplied(string section, string message)
    signal sectionReset(string section)

    // Ensure standard target dirs exist (~/.config/quickshell/{apps/generated}, ~/.config/hypr)
    property Process ensureDirProc: Process {
        command: ["mkdir", "-p", root._quickshellRoot, root._hyprRoot, root._quickshellRoot + "/apps/generated"]
        running: true
        onExited: function(code, _status) {
            root._dirReady = (code === 0)
            settingsFileView.reload()
        }
    }

    property FileView settingsFileView: FileView {
        path: root.settingsFilePath
        atomicWrites: true
        printErrors: false
        onLoaded: {
            root._applyJsonPayload(settingsFileView.text())
            root.loading = false
            root.statusNote = "SETTINGS LOADED FROM CONFIG"
        }
        onLoadFailed: function(_err) {
            root.loading = false
            root._syncVisualTokens()
            root._rebuildHyprConf()
            root._persistLockAndIdleConfigs()
            root.statusNote = "USING DEFAULTS (FIRST LAUNCH)"
        }
    }

    property FileView hyprConfView: FileView {
        path: root.hyprOverridePath
        atomicWrites: true
        onSaved: {
            if (root._pendingHyprReload) {
                root._pendingHyprReload = false
                _reloadDebounceTimer.restart()
            }
        }
        onSaveFailed: function(_err) {
            root._pendingHyprReload = false
            root.errorMessage = "FAILED WRITING " + root.hyprOverridePath
        }
    }

    property FileView hypridleView: FileView {
        path: root._hyprRoot + "/hypridle.conf"
        atomicWrites: true
        printErrors: false
        onSaved: {
            if (root._pendingIdleReload) {
                root._pendingIdleReload = false
                _idleReloadDebounceTimer.restart()
            }
        }
        onSaveFailed: function(_err) {
            root._pendingIdleReload = false
            root.errorMessage = "FAILED WRITING " + root._hyprRoot + "/hypridle.conf"
        }
    }

    property FileView hyprlockThemeView: FileView {
        path: root._hyprRoot + "/hyprlock-theme.conf"
        atomicWrites: true
        printErrors: false
        onSaveFailed: function(_err) {
            root.errorMessage = "FAILED WRITING " + root._hyprRoot + "/hyprlock-theme.conf"
        }
    }

    property Process idleReloadProc: Process {
        command: ["bash", root._scriptPath("idle-ctl.sh"), "reload"]
        running: false
        onExited: function(code, _status) {
            if (code !== 0) {
                root.statusNote = "SAVED HYPRIDLE (RELOAD EXIT " + code + ")"
            }
        }
    }

    property Timer _idleReloadDebounceTimer: Timer {
        interval: 150
        repeat: false
        onTriggered: {
            if (Hyprland.workspaces !== null && !idleReloadProc.running) {
                idleReloadProc.running = true
            }
        }
    }

    property Process hyprReloadProc: Process {
        command: ["hyprctl", "reload"]
        running: false
        onExited: function(code, _status) {
            if (code !== 0) {
                root.statusNote = "SAVED CONFIG (HYPRCTL RELOAD EXIT " + code + ")"
            }
        }
    }

    property Timer _reloadDebounceTimer: Timer {
        interval: 120
        repeat: false
        onTriggered: {
            if (Hyprland.workspaces !== null && !hyprReloadProc.running) {
                hyprReloadProc.running = true
            }
        }
    }

    property FileView ghosttyThemeView: FileView { path: root._quickshellRoot + "/apps/generated/ghostty-colors"; atomicWrites: true }
    property FileView kittyThemeView: FileView { path: root._quickshellRoot + "/apps/generated/kitty-colors.conf"; atomicWrites: true }
    property FileView alacrittyThemeView: FileView { path: root._quickshellRoot + "/apps/generated/alacritty-colors.toml"; atomicWrites: true }
    property FileView footThemeView: FileView { path: root._quickshellRoot + "/apps/generated/foot-colors.ini"; atomicWrites: true }
    property FileView btopThemeView: FileView { path: root._quickshellRoot + "/apps/generated/btop-marathon.theme"; atomicWrites: true }
    property FileView yaziThemeView: FileView { path: root._quickshellRoot + "/apps/generated/yazi-colors.toml"; atomicWrites: true }
    property FileView gtkThemeView: FileView { path: root._quickshellRoot + "/apps/generated/gtk-colors.css"; atomicWrites: true }
    property FileView qt6ctThemeView: FileView { path: root._quickshellRoot + "/apps/generated/qt6ct-colors.conf"; atomicWrites: true }

    // One-shot Linux hardware & OS specimen probes (zero polling)
    property Process hostNameProc: Process {
        command: ["uname", "-n", "-r"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var parts = (text || "").trim().split(/\s+/)
                if (parts.length >= 2) {
                    var next = Object.assign({}, root.hostSpecs)
                    next.hostname = parts[0]
                    next.kernel = parts[1]
                    root.hostSpecs = next
                }
            }
        }
    }

    property FileView osReleaseView: FileView {
        path: "/etc/os-release"
        onLoaded: {
            var lines = (osReleaseView.text() || "").split("\n")
            for (var i = 0; i < lines.length; ++i) {
                if (lines[i].indexOf("PRETTY_NAME=") === 0) {
                    var val = lines[i].slice(12).replace(/^["']|["']$/g, "")
                    var next = Object.assign({}, root.hostSpecs)
                    next.distro = val
                    root.hostSpecs = next
                    break
                }
            }
        }
    }

    property FileView cpuInfoView: FileView {
        path: "/proc/cpuinfo"
        onLoaded: {
            var lines = (cpuInfoView.text() || "").split("\n")
            for (var i = 0; i < lines.length; ++i) {
                if (lines[i].indexOf("model name") === 0) {
                    var idx = lines[i].indexOf(":")
                    if (idx !== -1) {
                        var next = Object.assign({}, root.hostSpecs)
                        next.cpu = lines[i].slice(idx + 1).trim()
                        root.hostSpecs = next
                        break
                    }
                }
            }
        }
    }

    property FileView memInfoView: FileView {
        path: "/proc/meminfo"
        onLoaded: {
            var m = /MemTotal:\s+(\d+)\s+kB/.exec(memInfoView.text() || "")
            if (m && m[1]) {
                var gib = (parseInt(m[1], 10) / (1024 * 1024)).toFixed(1)
                var next = Object.assign({}, root.hostSpecs)
                next.memory = gib + " GiB RAM"
                root.hostSpecs = next
            }
        }
    }

    property Process monitorsProbeProc: Process {
        command: ["hyprctl", "monitors", "-j"]
        running: Hyprland.workspaces !== null
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var arr = JSON.parse(text || "[]")
                    if (!Array.isArray(arr)) return
                    var out = []
                    for (var i = 0; i < arr.length; ++i) {
                        var m = arr[i]
                        if (!m) continue
                        var modes = ["preferred"]
                        if (Array.isArray(m.availableModes)) {
                            for (var j = 0; j < m.availableModes.length && modes.length < 6; ++j) {
                                var cleaned = String(m.availableModes[j]).replace("Hz", "")
                                if (modes.indexOf(cleaned) === -1) modes.push(cleaned)
                            }
                        }
                        out.push({
                            name: String(m.name || ("OUT-" + i)),
                            description: String(m.description || m.model || "Wayland Output"),
                            mode: (m.width || 1920) + "x" + (m.height || 1080) + "@" + Math.round(m.refreshRate || 60),
                            availableModes: modes,
                            scale: Number(m.scale || 1.0),
                            transform: Number(m.transform || 0),
                            position: (m.x || 0) + "x" + (m.y || 0),
                            enabled: m.disabled !== true,
                            primary: m.focused === true || i === 0
                        })
                    }
                    if (out.length > 0 && root.displayConfigs.length === 0) {
                        root.displayConfigs = out
                        root._rebuildHyprConf()
                    }
                } catch (_err) {
                }
            }
        }
    }

    property Process gpuProbeProc: Process {
        command: ["lspci", "-mm"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = (text || "").split("\n")
                var gpus = []
                for (var i = 0; i < lines.length; ++i) {
                    var ln = lines[i]
                    if (ln.indexOf("VGA compatible controller") !== -1 || ln.indexOf("3D controller") !== -1) {
                        var idx = gpus.length
                        gpus.push({
                            id: "card" + idx,
                            vendor: ln.indexOf("NVIDIA") !== -1 ? "NVIDIA" : (ln.indexOf("AMD") !== -1 ? "AMD" : "INTEL"),
                            name: ln.replace(/"/g, "").slice(0, 56),
                            role: ln.indexOf("3D controller") !== -1 ? "DISCRETE" : "PRIMARY",
                            active: idx === 0
                        })
                    }
                }
                if (gpus.length > 0) {
                    root.gpuDevices = gpus
                    var next = Object.assign({}, root.hostSpecs)
                    next.gpu = gpus[0].name
                    root.hostSpecs = next
                }
            }
        }
    }

    property Process hyprApplyProc: Process {
        running: false
        onExited: function(code, _status) {
            if (code !== 0) {
                root.statusNote = "SAVED CONFIG (HYPRCTL EXIT " + code + ")"
            }
        }
    }

    property Process cursorApplyProc: Process {
        running: false
    }

    function _applyCursorLive() {
        if (Hyprland.workspaces === null || cursorApplyProc.running) return
        var sz = Math.max(16, Math.min(64, Number(cursorSize || 32)))
        cursorApplyProc.command = ["hyprctl", "setcursor", "GeometricLime", String(sz)]
        cursorApplyProc.running = true
    }

    function _colorToHyprRgba(c) {
        function hx(v) {
            var n = Math.max(0, Math.min(255, Math.round(v * 255)))
            var s = n.toString(16)
            return s.length < 2 ? ("0" + s) : s
        }
        return "rgba(" + hx(c.r) + hx(c.g) + hx(c.b) + hx(c.a) + ")"
    }

    function _luaQuote(val) {
        return "\"" + String(val === undefined || val === null ? "" : val).replace(/\\/g, "\\\\").replace(/"/g, "\\\"").replace(/\r?\n/g, " ") + "\""
    }

    function _rebuildHyprConf() {
        var lines = [
            "-- ==============================================================================",
            "-- MARATHON Tactical — GUI Settings Hub Overrides (Lua API)",
            "-- Auto-generated inside ~/.config/hypr/user-settings.lua",
            "-- ==============================================================================",
            "",
            "local M = _G.MARATHON or { apps = {} }",
            "M.apps = M.apps or {}",
            "M.apps.terminal = " + _luaQuote(defaultTerminal || "ghostty"),
            "M.apps.fileManager = " + _luaQuote(defaultFileManager || "dolphin"),
            "M.apps.browser = " + _luaQuote(defaultBrowser || "firefox"),
            "M.apps.editor = " + _luaQuote(defaultEditor || "nvim"),
            "M.apps.mediaPlayer = " + _luaQuote(defaultMediaPlayer || "mpv"),
            "M.apps.imageViewer = " + _luaQuote(defaultImageViewer || "imv"),
            "M.apps.pdfViewer = " + _luaQuote(defaultPdfViewer || "zathura"),
            "M.apps.systemMonitor = " + _luaQuote(defaultSystemMonitor || "btop"),
            "",
            "hl.config({",
            "    general = {",
            "        gaps_in = " + hyprGapsIn + ",",
            "        gaps_out = " + hyprGapsOut + ",",
            "        border_size = " + hyprBorderSize + ",",
            "        [\"col.active_border\"] = " + _luaQuote(_colorToHyprRgba(Tokens.signal)) + ",",
            "        [\"col.inactive_border\"] = " + _luaQuote(_colorToHyprRgba(Tokens.border)) + ",",
            "        resize_on_border = " + (hyprResizeOnBorder ? "true" : "false") + ",",
            "        allow_tearing = " + (hyprAllowTearing ? "true" : "false") + ",",
            "        layout = " + _luaQuote(hyprLayout) + ",",
            "    },",
            "    decoration = {",
            "        rounding = " + hyprRounding + ",",
            "        active_opacity = " + hyprActiveOpacity.toFixed(2) + ",",
            "        inactive_opacity = " + hyprInactiveOpacity.toFixed(2) + ",",
            "        shadow = {",
            "            enabled = " + (hyprShadowEnabled ? "true" : "false") + ",",
            "        },",
            "        blur = {",
            "            enabled = " + (hyprBlurEnabled ? "true" : "false") + ",",
            "        },",
            "    },",
            "    debug = {",
            "        vfr = " + (hyprVfrEnabled ? "true" : "false") + ",",
            "    },",
            "    misc = {",
            "        background_color = " + _luaQuote(_colorToHyprRgba(Tokens.background)) + ",",
            "    },",
            "    animations = {",
            "        enabled = " + (hyprAnimationsEnabled ? "true" : "false") + ",",
            "    },",
            "    input = {",
            "        kb_layout = " + _luaQuote(kbLayout || "us,ru") + ",",
            "        kb_variant = " + _luaQuote(kbVariant || "") + ",",
            "        kb_options = " + _luaQuote(kbOptions || "") + ",",
            "        repeat_rate = " + repeatRate + ",",
            "        repeat_delay = " + repeatDelay + ",",
            "        follow_mouse = " + followMouse + ",",
            "        sensitivity = " + pointerSensitivity.toFixed(2) + ",",
            "        accel_profile = " + _luaQuote(accelProfile) + ",",
            "        touchpad = {",
            "            natural_scroll = " + (touchpadNaturalScroll ? "true" : "false") + ",",
            "            disable_while_typing = " + (touchpadDisableWhileTyping ? "true" : "false") + ",",
            "            tap_to_click = " + (touchpadTapToClick ? "true" : "false") + ",",
            "            middle_button_emulation = " + (touchpadMiddleEmulation ? "true" : "false") + ",",
            "        },",
            "    },",
            "    xwayland = {",
            "        force_zero_scaling = " + (xwaylandForceZeroScaling ? "true" : "false") + ",",
            "    },",
            "})"
        ]

        var animLines = HyprLua.animationConfigLines(hyprAnimationsEnabled, hyprAnimStyle, hyprAnimationSpeed)
        if (animLines.length > 0) {
            lines.push("")
            lines.push("-- Compositor Animation Curves")
            for (var ai = 0; ai < animLines.length; ++ai) {
                lines.push(animLines[ai])
            }
        }

        if (displayConfigs && displayConfigs.length > 0) {
            lines.push("")
            lines.push("-- Displays")
            for (var d = 0; d < displayConfigs.length; ++d) {
                var mon = displayConfigs[d]
                if (!mon.enabled) {
                    lines.push("hl.monitor({ output = " + _luaQuote(mon.name) + ", disabled = true })")
                } else {
                    lines.push("hl.monitor({ output = " + _luaQuote(mon.name) + ", mode = " + _luaQuote(mon.mode) + ", position = " + _luaQuote(mon.position) + ", scale = " + Number(mon.scale).toFixed(2) + ", transform = " + Number(mon.transform) + " })")
                }
            }
        }

        if (bareSuperLauncher) {
            lines.push("")
            lines.push("-- Opt-in bare Super release launcher trigger")
            lines.push("hl.bind(\"SUPER + SUPER_L\", hl.dsp.global(\"marathon-tactical:launcher\"), { release = true })")
        }

        if (customKeybinds && customKeybinds.length > 0) {
            lines.push("")
            lines.push("-- Custom Keybinds")
            for (var k = 0; k < customKeybinds.length; ++k) {
                var kb = customKeybinds[k]
                if (!kb.enabled) continue
                lines.push(HyprLua.customKeybindLine(kb))
            }
        }

        if (customWindowRules && customWindowRules.length > 0) {
            lines.push("")
            lines.push("-- Custom Window Rules (Hyprland Lua API)")
            for (var r = 0; r < customWindowRules.length; ++r) {
                var wr = customWindowRules[r]
                if (!wr.enabled) continue
                lines.push("hl.window_rule({")
                lines.push("    name = " + _luaQuote(wr.name) + ",")
                lines.push("    match = { " + wr.matchType + " = " + _luaQuote(wr.pattern) + " },")
                if (wr.floatWin) lines.push("    float = true,")
                if (wr.centerWin) lines.push("    center = true,")
                if (wr.pinWin) lines.push("    pin = true,")
                lines.push("})")
            }
        }

        if (envVars && envVars.length > 0) {
            lines.push("")
            lines.push("-- Custom Environment Variables")
            for (var e = 0; e < envVars.length; ++e) {
                var ev = envVars[e]
                if (!ev.enabled) continue
                lines.push("hl.env(" + _luaQuote(ev.key) + ", " + _luaQuote(ev.value) + ")")
            }
        }

        lines.push("")
        lines.push("-- Cursor Size")
        lines.push("hl.env(\"XCURSOR_SIZE\", " + _luaQuote(String(cursorSize)) + ")")
        lines.push("hl.env(\"HYPRCURSOR_SIZE\", " + _luaQuote(String(cursorSize)) + ")")

        if (autostartItems && autostartItems.length > 0) {
            lines.push("")
            lines.push("-- Custom Autostart")
            lines.push("hl.on(\"hyprland.start\", function()")
            for (var a = 0; a < autostartItems.length; ++a) {
                var item = autostartItems[a]
                if (!item.enabled) continue
                lines.push("    hl.exec_cmd(" + _luaQuote(item.command) + ")")
            }
            lines.push("end)")
        }

        generatedHyprConf = lines.join("\n")
    }

    function _buildAppThemeMap() {
        var pal = Tokens.paletteSnapshot()
        var bg = pal.background
        var sf = pal.surface
        var sfe = pal.surfaceElevated
        var sig = pal.signal
        var sigm = pal.signalMuted
        var txt = pal.text
        var tos = pal.textOnSignal
        var mut = pal.muted
        var brd = pal.border
        var alrt = pal.alert
        var wrn = pal.warning

        function rawHex(h) {
            return String(h || "").replace(/^#/, "").toLowerCase()
        }

        var ghostty = [
            "# MARATHON Tactical — Ghostty Dynamic Faction Palette (" + pal.factionId + ")",
            "background = " + bg,
            "foreground = " + txt,
            "cursor-color = " + sig,
            "cursor-text = " + tos,
            "selection-background = " + sig,
            "selection-foreground = " + tos,
            "palette = 0=" + sf,
            "palette = 1=" + alrt,
            "palette = 2=" + sig,
            "palette = 3=" + wrn,
            "palette = 4=" + sigm,
            "palette = 5=" + brd,
            "palette = 6=" + sig,
            "palette = 7=" + mut,
            "palette = 8=" + sfe,
            "palette = 9=" + alrt,
            "palette = 10=" + sig,
            "palette = 11=" + wrn,
            "palette = 12=" + sig,
            "palette = 13=" + sigm,
            "palette = 14=" + txt,
            "palette = 15=" + txt
        ].join("\n")

        var kitty = [
            "# MARATHON Tactical — Kitty Dynamic Faction Palette (" + pal.factionId + ")",
            "background " + bg,
            "foreground " + txt,
            "cursor " + sig,
            "cursor_text_color " + tos,
            "selection_background " + sig,
            "selection_foreground " + tos,
            "active_border_color " + sig,
            "inactive_border_color " + brd,
            "active_tab_background " + sig,
            "active_tab_foreground " + tos,
            "inactive_tab_background " + sf,
            "inactive_tab_foreground " + mut,
            "tab_bar_background " + bg,
            "color0 " + sf,
            "color1 " + alrt,
            "color2 " + sig,
            "color3 " + wrn,
            "color4 " + sigm,
            "color7 " + mut,
            "color8 " + sfe,
            "color10 " + sig,
            "color15 " + txt
        ].join("\n")

        var alacritty = [
            "# MARATHON Tactical — Alacritty Dynamic Faction Palette (" + pal.factionId + ")",
            "[colors.primary]",
            "background = \"" + bg + "\"",
            "foreground = \"" + txt + "\"",
            "[colors.cursor]",
            "text = \"" + tos + "\"",
            "cursor = \"" + sig + "\"",
            "[colors.selection]",
            "text = \"" + tos + "\"",
            "background = \"" + sig + "\"",
            "[colors.normal]",
            "black = \"" + sf + "\"",
            "red = \"" + alrt + "\"",
            "green = \"" + sig + "\"",
            "yellow = \"" + wrn + "\"",
            "blue = \"" + sigm + "\"",
            "magenta = \"" + brd + "\"",
            "cyan = \"" + sig + "\"",
            "white = \"" + txt + "\""
        ].join("\n")

        var foot = [
            "# MARATHON Tactical — Foot Dynamic Faction Palette (" + pal.factionId + ")",
            "[colors]",
            "background=" + rawHex(bg),
            "foreground=" + rawHex(txt),
            "cursor=" + rawHex(tos) + " " + rawHex(sig),
            "selection-foreground=" + rawHex(tos),
            "selection-background=" + rawHex(sig),
            "regular0=" + rawHex(sf),
            "regular1=" + rawHex(alrt),
            "regular2=" + rawHex(sig),
            "regular3=" + rawHex(wrn),
            "regular4=" + rawHex(sigm),
            "regular7=" + rawHex(txt)
        ].join("\n")

        var btop = [
            "# MARATHON Tactical — btop++ Dynamic Faction Theme (" + pal.factionId + ")",
            "theme[main_bg]=\"" + bg + "\"",
            "theme[main_fg]=\"" + txt + "\"",
            "theme[title]=\"" + sig + "\"",
            "theme[hi_fg]=\"" + sig + "\"",
            "theme[selected_bg]=\"" + sig + "\"",
            "theme[selected_fg]=\"" + tos + "\"",
            "theme[inactive_fg]=\"" + mut + "\"",
            "theme[graph_text]=\"" + mut + "\"",
            "theme[meter_bg]=\"" + sf + "\"",
            "theme[proc_misc]=\"" + sigm + "\"",
            "theme[cpu_box]=\"" + brd + "\"",
            "theme[mem_box]=\"" + brd + "\"",
            "theme[net_box]=\"" + brd + "\"",
            "theme[proc_box]=\"" + brd + "\"",
            "theme[div_line]=\"" + brd + "\"",
            "theme[temp_start]=\"" + sig + "\"",
            "theme[temp_mid]=\"" + wrn + "\"",
            "theme[temp_end]=\"" + alrt + "\"",
            "theme[cpu_start]=\"" + sigm + "\"",
            "theme[cpu_mid]=\"" + sig + "\"",
            "theme[cpu_end]=\"" + wrn + "\"",
            "theme[free_start]=\"" + sigm + "\"",
            "theme[free_mid]=\"" + sig + "\"",
            "theme[free_end]=\"" + txt + "\"",
            "theme[cached_start]=\"" + sigm + "\"",
            "theme[cached_mid]=\"" + sig + "\"",
            "theme[cached_end]=\"" + wrn + "\"",
            "theme[available_start]=\"" + sig + "\"",
            "theme[available_mid]=\"" + wrn + "\"",
            "theme[available_end]=\"" + alrt + "\"",
            "theme[used_start]=\"" + sigm + "\"",
            "theme[used_mid]=\"" + sig + "\"",
            "theme[used_end]=\"" + alrt + "\"",
            "theme[download_start]=\"" + sigm + "\"",
            "theme[download_mid]=\"" + sig + "\"",
            "theme[download_end]=\"" + txt + "\"",
            "theme[upload_start]=\"" + wrn + "\"",
            "theme[upload_mid]=\"" + sig + "\"",
            "theme[upload_end]=\"" + alrt + "\"",
            "theme[process_start]=\"" + sigm + "\"",
            "theme[process_mid]=\"" + sig + "\"",
            "theme[process_end]=\"" + alrt + "\""
        ].join("\n")

        var yazi = [
            "# MARATHON Tactical — Yazi Dynamic Faction Theme (" + pal.factionId + ")",
            "[mgr]",
            "cwd = { fg = \"" + sig + "\", bold = true }",
            "hovered = { fg = \"" + tos + "\", bg = \"" + sig + "\", bold = true }",
            "preview_hovered = { underline = true }",
            "find_keyword = { fg = \"" + wrn + "\", bold = true }",
            "find_position = { fg = \"" + sig + "\", bg = \"reset\", italic = true }",
            "marker_copied = { fg = \"" + sig + "\", bg = \"" + sig + "\" }",
            "marker_cut = { fg = \"" + alrt + "\", bg = \"" + alrt + "\" }",
            "marker_marked = { fg = \"" + sigm + "\", bg = \"" + sigm + "\" }",
            "marker_selected = { fg = \"" + wrn + "\", bg = \"" + wrn + "\" }",
            "tab_active = { fg = \"" + tos + "\", bg = \"" + sig + "\", bold = true }",
            "tab_inactive = { fg = \"" + mut + "\", bg = \"" + sf + "\" }",
            "border_symbol = \"│\"",
            "border_style = { fg = \"" + brd + "\" }",
            "[status]",
            "separator_open = \"\"",
            "separator_close = \"\"",
            "mode_normal = { fg = \"" + tos + "\", bg = \"" + sig + "\", bold = true }",
            "mode_select = { fg = \"" + tos + "\", bg = \"" + wrn + "\", bold = true }",
            "mode_unset = { fg = \"" + tos + "\", bg = \"" + alrt + "\", bold = true }",
            "progress_label = { fg = \"" + txt + "\", bold = true }",
            "progress_normal = { fg = \"" + sig + "\", bg = \"" + sf + "\" }",
            "progress_error = { fg = \"" + alrt + "\", bg = \"" + sf + "\" }",
            "[input]",
            "border = { fg = \"" + sig + "\" }",
            "title = { fg = \"" + txt + "\" }",
            "value = { fg = \"" + txt + "\" }",
            "selected = { reversed = true }",
            "[notify]",
            "title_info = { fg = \"" + sig + "\" }",
            "title_warn = { fg = \"" + wrn + "\" }",
            "title_error = { fg = \"" + alrt + "\" }"
        ].join("\n")

        var gtk = [
            "/* MARATHON Tactical — GTK 3.0 / 4.0 Dynamic Faction Palette (" + pal.factionId + ") */",
            "@define-color marathon_bg " + bg + ";",
            "@define-color marathon_surface " + sf + ";",
            "@define-color marathon_elevated " + sfe + ";",
            "@define-color marathon_signal " + sig + ";",
            "@define-color marathon_signal_muted " + sigm + ";",
            "@define-color marathon_text " + txt + ";",
            "@define-color marathon_text_on_signal " + tos + ";",
            "@define-color marathon_muted " + mut + ";",
            "@define-color marathon_border " + brd + ";",
            "@define-color marathon_alert " + alrt + ";",
            "@define-color marathon_warning " + wrn + ";"
        ].join("\n")

        var qt6ct = [
            "[ColorScheme]",
            "active_colors=" + txt + ", " + sf + ", " + sfe + ", " + brd + ", " + bg + ", " + pal.surfaceZebra + ", " + txt + ", " + txt + ", " + txt + ", " + bg + ", " + bg + ", " + bg + ", " + sig + ", " + tos + ", " + sig + ", " + sigm + ", " + sf + ", " + txt + ", " + sf + ", " + txt + ", " + mut,
            "disabled_colors=" + mut + ", " + sf + ", " + sfe + ", " + brd + ", " + bg + ", " + pal.surfaceZebra + ", " + mut + ", " + mut + ", " + mut + ", " + bg + ", " + bg + ", " + bg + ", " + brd + ", " + mut + ", " + sigm + ", " + sigm + ", " + sf + ", " + mut + ", " + sf + ", " + mut + ", " + mut,
            "inactive_colors=" + txt + ", " + sf + ", " + sfe + ", " + brd + ", " + bg + ", " + pal.surfaceZebra + ", " + txt + ", " + txt + ", " + txt + ", " + bg + ", " + bg + ", " + bg + ", " + sigm + ", " + tos + ", " + sig + ", " + sigm + ", " + sf + ", " + txt + ", " + sf + ", " + txt + ", " + mut
        ].join("\n")

        return {
            ghostty: ghostty,
            kitty: kitty,
            alacritty: alacritty,
            foot: foot,
            btop: btop,
            yazi: yazi,
            gtk: gtk,
            qt6ct: qt6ct
        }
    }

    function _rebuildAppThemes() {
        var pal = Tokens.paletteSnapshot()
        var m = _buildAppThemeMap()
        generatedAppThemesPreview = [
            "# MARATHON Tactical — Synced External App Palette Snapshot",
            "# Faction: " + pal.factionId + " // Surface: " + pal.surfaceTheme + " // Sync: " + (appThemeSyncEnabled ? "ENABLED" : "PAUSED"),
            "# Targets: ghostty, kitty, alacritty, foot, btop, yazi, gtk-3.0/4.0, qt6ct",
            "",
            "[ghostty-colors]",
            m.ghostty,
            "",
            "[kitty-colors.conf]",
            m.kitty,
            "",
            "[alacritty-colors.toml]",
            m.alacritty,
            "",
            "[gtk-colors.css]",
            m.gtk
        ].join("\n")
    }

    function _syncLockEmblemAssets() {
        if (!_dirReady) return
        if (lockEmblemSyncProc.running) {
            _pendingLockEmblemSync = true
            return
        }
        var pal = Tokens.paletteSnapshot()
        var outIcon = root._hyprRoot + "/lock-emblem.png"
        var outBanner = root._hyprRoot + "/lock-emblem-banner.png"
        lockEmblemSyncProc.command = [
            "bash",
            _scriptPath("emblem-ctl.sh"),
            "prepare-lock",
            outIcon,
            Tokens.emblemId || "U73_CRUCIFORM",
            Tokens.customEmblemIconPath || root.customEmblemIconPath || "",
            pal.signal,
            pal.background,
            pal.surface,
            pal.text,
            pal.muted,
            outBanner,
            Tokens.customEmblemBannerPath || root.customEmblemBannerPath || ""
        ]
        lockEmblemSyncProc.running = true
    }

    function _persistLockAndIdleConfigs() {
        if (!_dirReady) return
        _syncLockEmblemAssets()
        var pal = Tokens.paletteSnapshot()
        hyprlockThemeView.setText(Parsing.buildHyprlockThemeConf({
            lockBackdropMode: lockBackdropMode,
            customWallpaperPath: customWallpaperPath,
            wallpaperId: wallpaperId,
            lockShowHostSpecimen: lockShowHostSpecimen,
            signalHex: pal.signal,
            signalMutedHex: pal.signalMuted,
            textOnSignalHex: pal.textOnSignal,
            bgHex: pal.background,
            surfaceHex: pal.surface,
            surfacePressedHex: pal.surfacePressed,
            borderHex: pal.border,
            borderStrongHex: pal.borderStrong,
            textHex: pal.text,
            mutedHex: pal.muted,
            alertHex: pal.alert,
            quickshellRoot: _quickshellRoot,
            lockEmblemPath: root._hyprRoot + "/lock-emblem.png",
            lockEmblemBannerPath: root._hyprRoot + "/lock-emblem-banner.png"
        }))
        hypridleView.setText(Parsing.buildHypridleConf(idleLockMinutes, idleDpmsMinutes, _hyprRoot + "/hyprlock.conf"))
    }

    function _persistAppThemes() {
        if (!_dirReady || !appThemeSyncEnabled) return
        var m = _buildAppThemeMap()
        ghosttyThemeView.setText(m.ghostty)
        kittyThemeView.setText(m.kitty)
        alacrittyThemeView.setText(m.alacritty)
        footThemeView.setText(m.foot)
        btopThemeView.setText(m.btop)
        yaziThemeView.setText(m.yazi)
        gtkThemeView.setText(m.gtk)
        qt6ctThemeView.setText(m.qt6ct)
    }

    function _syncVisualTokens() {
        Tokens.setSurfaceTheme(surfaceTheme)
        Tokens.setCustomAccent(customAccentHex)
        Tokens.setCornerRadius(cornerRadius)
        Tokens.setBorderThickness(borderThickness)
        Tokens.setMotionMultiplier(motionMultiplier)
        Tokens.setHudBarHeight(hudHeight)
    }

    function _applyJsonPayload(rawText) {
        _applyingPayload = true
        try {
            var data = JSON.parse(rawText || "{}")
            if (typeof data !== "object" || data === null) return
            var keys = Object.keys(data)
            for (var i = 0; i < keys.length; ++i) {
                var k = keys[i]
                if (k === "factionId") Tokens.setFaction(data[k])
                else if (k === "emblemId") Tokens.setEmblem(data[k])
                else if (k === "runnerName") Tokens.setRunnerName(data[k])
                else if (k === "customEmblemIconPath") {
                    customEmblemIconPath = String(data[k] || "")
                    Tokens.setCustomEmblemIcon(customEmblemIconPath)
                } else if (k === "customEmblemBannerPath") {
                    customEmblemBannerPath = String(data[k] || "")
                    Tokens.setCustomEmblemBanner(customEmblemBannerPath)
                } else if (k === "runnerTitle") { /* legacy field ignored */ }
                else if (root.hasOwnProperty(k)) root[k] = data[k]
            }
            _syncVisualTokens()
            _rebuildHyprConf()
            _rebuildAppThemes()
            _persistLockAndIdleConfigs()
            _applyCursorLive()
        } catch (_e) {
        } finally {
            _applyingPayload = false
        }
    }

    function _dispatchLiveKeywords() {
        if (Hyprland.workspaces === null || hyprApplyProc.running) return
        if (root._useLua) {
            var evalLua = HyprLua.configEvalLua({
                general: {
                    gaps_in: hyprGapsIn,
                    gaps_out: hyprGapsOut,
                    border_size: hyprBorderSize,
                    "col.active_border": _colorToHyprRgba(Tokens.signal),
                    "col.inactive_border": _colorToHyprRgba(Tokens.border),
                    resize_on_border: !!hyprResizeOnBorder,
                    allow_tearing: !!hyprAllowTearing,
                    layout: hyprLayout
                },
                decoration: {
                    rounding: hyprRounding,
                    active_opacity: Number(hyprActiveOpacity.toFixed(2)),
                    inactive_opacity: Number(hyprInactiveOpacity.toFixed(2)),
                    blur: { enabled: !!hyprBlurEnabled },
                    shadow: { enabled: !!hyprShadowEnabled }
                },
                debug: {
                    vfr: !!hyprVfrEnabled
                },
                misc: {
                    background_color: _colorToHyprRgba(Tokens.background)
                },
                animations: { enabled: !!hyprAnimationsEnabled },
                input: {
                    kb_layout: kbLayout || "us,ru",
                    kb_variant: kbVariant || "",
                    kb_options: kbOptions || "",
                    repeat_rate: repeatRate,
                    repeat_delay: repeatDelay,
                    follow_mouse: followMouse,
                    sensitivity: Number(pointerSensitivity.toFixed(2)),
                    accel_profile: accelProfile,
                    touchpad: {
                        natural_scroll: !!touchpadNaturalScroll,
                        disable_while_typing: !!touchpadDisableWhileTyping,
                        tap_to_click: !!touchpadTapToClick,
                        middle_button_emulation: !!touchpadMiddleEmulation
                    }
                },
                xwayland: {
                    force_zero_scaling: !!xwaylandForceZeroScaling
                }
            })
            hyprApplyProc.command = ["hyprctl", "eval", evalLua]
            hyprApplyProc.running = true
            return
        }
        var cmds = [
            "keyword general:gaps_in " + hyprGapsIn,
            "keyword general:gaps_out " + hyprGapsOut,
            "keyword general:border_size " + hyprBorderSize,
            "keyword general:col.active_border " + _colorToHyprRgba(Tokens.signal),
            "keyword general:col.inactive_border " + _colorToHyprRgba(Tokens.border),
            "keyword general:resize_on_border " + (hyprResizeOnBorder ? "true" : "false"),
            "keyword general:allow_tearing " + (hyprAllowTearing ? "true" : "false"),
            "keyword general:layout " + hyprLayout,
            "keyword decoration:rounding " + hyprRounding,
            "keyword decoration:active_opacity " + hyprActiveOpacity.toFixed(2),
            "keyword decoration:inactive_opacity " + hyprInactiveOpacity.toFixed(2),
            "keyword decoration:blur:enabled " + (hyprBlurEnabled ? "true" : "false"),
            "keyword decoration:shadow:enabled " + (hyprShadowEnabled ? "true" : "false"),
            "keyword debug:vfr " + (hyprVfrEnabled ? "true" : "false"),
            "keyword misc:background_color " + _colorToHyprRgba(Tokens.background),
            "keyword animations:enabled " + (hyprAnimationsEnabled ? "yes" : "no"),
            "keyword input:kb_layout " + (kbLayout || "us,ru"),
            "keyword input:kb_variant " + (kbVariant || ""),
            "keyword input:kb_options " + (kbOptions || ""),
            "keyword input:repeat_rate " + repeatRate,
            "keyword input:repeat_delay " + repeatDelay,
            "keyword input:follow_mouse " + followMouse,
            "keyword input:sensitivity " + pointerSensitivity.toFixed(2),
            "keyword input:accel_profile " + accelProfile,
            "keyword input:touchpad:natural_scroll " + (touchpadNaturalScroll ? "true" : "false"),
            "keyword input:touchpad:disable_while_typing " + (touchpadDisableWhileTyping ? "true" : "false"),
            "keyword input:touchpad:tap_to_click " + (touchpadTapToClick ? "true" : "false"),
            "keyword input:touchpad:middle_button_emulation " + (touchpadMiddleEmulation ? "true" : "false"),
            "keyword xwayland:force_zero_scaling " + (xwaylandForceZeroScaling ? "true" : "false")
        ]
        hyprApplyProc.command = ["hyprctl", "--batch", cmds.join(" ; ")]
        hyprApplyProc.running = true
    }

    function _persistDisk() {
        if (!_dirReady) return
        settingsFileView.setText(exportSettingsJson())
        hyprConfView.setText(generatedHyprConf)
        _persistAppThemes()
        _persistLockAndIdleConfigs()
    }

    Component.onCompleted: {
        _syncVisualTokens()
        _rebuildHyprConf()
        _rebuildAppThemes()
    }

    function setSection(sectionId) {
        activeSection = Parsing.normalizeSettingsSection(sectionId)
    }

    function setSearchQuery(q) {
        searchQuery = q || ""
    }

    function setSetting(key, value) {
        if (!available || !key) return
        if (root.hasOwnProperty(key)) {
            root[key] = value
            if (key === "wallpaperId" && wallpaperAccentSync) {
                if (value === "grid-4k") Tokens.setFaction("CYBERACME")
                else if (value === "grid-1080") Tokens.setFaction("SEKIGUCHI")
                else if (value === "lock-4k") Tokens.setFaction("TRAXUS")
                else if (value === "matrix") Tokens.setFaction("RUNNER")
                customAccentHex = ""
            }
            dirty = true
            _syncVisualTokens()
            _rebuildHyprConf()
            _rebuildAppThemes()
            if (key === "idleLockMinutes" || key === "idleDpmsMinutes") {
                root._pendingIdleReload = true
            }
            if (key === "bareSuperLauncher"
                || key === "hyprAnimationsEnabled"
                || key === "hyprAnimStyle"
                || key === "hyprAnimationSpeed"
                || key === "xwaylandForceZeroScaling"
                || key === "gpuRenderMode"
                || key.indexOf("default") === 0) {
                root._pendingHyprReload = true
            }
            _persistDisk()
            _dispatchLiveKeywords()
            if (key === "cursorSize") root._applyCursorLive()
            statusNote = "APPLIED " + key.toUpperCase()
            settingsApplied(activeSection, statusNote)
        }
    }

    function refreshWallpapers() {
        if (!wallpaperScanProc.running) {
            wallpaperScanProc.running = true
        }
        statusNote = "SCANNING LOCAL WALLPAPERS..."
    }

    function selectWallpaperFile(path) {
        var nextPath = String(path === undefined || path === null ? "" : path).trim()
        if (nextPath === "") return
        customWallpaperPath = nextPath
        wallpaperId = "custom"
        dirty = true
        _syncVisualTokens()
        _rebuildHyprConf()
        _rebuildAppThemes()
        _persistDisk()
        _dispatchLiveKeywords()
        statusNote = "APPLIED CUSTOM WALLPAPER: " + nextPath.split("/").pop()
        settingsApplied("wallpaper", statusNote)
    }

    function browseWallpaperFile() {
        if (!available || wallpaperPickerBusy || wallpaperPickProc.running) return
        _pickedWallpaperStdout = ""
        wallpaperPickerBusy = true
        var hint = customWallpaperPath !== "" ? customWallpaperPath : (wallpaperDirs.length > 0 ? wallpaperDirs[0] : "")
        var cmd = ["bash", _scriptPath("wallpaper-ctl.sh"), "pick"]
        if (hint !== "") cmd.push(hint)
        wallpaperPickProc.command = cmd
        wallpaperPickProc.running = true
        statusNote = "OPENING WALLPAPER FILE PICKER..."
    }

    function selectEmblemIconFile(path) {
        var nextPath = String(path === undefined || path === null ? "" : path).trim()
        customEmblemIconPath = nextPath
        Tokens.setCustomEmblemIcon(nextPath)
        dirty = true
        _persistDisk()
        statusNote = nextPath !== ""
            ? ("APPLIED CUSTOM EMBLEM ICON: " + nextPath.split("/").pop())
            : "RESET EMBLEM ICON TO VECTOR"
        settingsApplied("profile", statusNote)
    }

    function selectEmblemBannerFile(path) {
        var nextPath = String(path === undefined || path === null ? "" : path).trim()
        customEmblemBannerPath = nextPath
        Tokens.setCustomEmblemBanner(nextPath)
        dirty = true
        _persistDisk()
        statusNote = nextPath !== ""
            ? ("APPLIED CUSTOM EMBLEM BANNER: " + nextPath.split("/").pop())
            : "RESET EMBLEM BANNER TO VECTOR"
        settingsApplied("profile", statusNote)
    }

    function browseEmblemIconFile() {
        if (!available || emblemPickerBusy || emblemPickProc.running) return
        _pickedEmblemStdout = ""
        _emblemPickKind = "icon"
        emblemPickerBusy = true
        var hint = customEmblemIconPath || customWallpaperPath || ""
        var cmd = ["bash", _scriptPath("emblem-ctl.sh"), "pick-icon"]
        if (hint !== "") cmd.push(hint)
        emblemPickProc.command = cmd
        emblemPickProc.running = true
        statusNote = "OPENING EMBLEM ICON PICKER..."
    }

    function browseEmblemBannerFile() {
        if (!available || emblemPickerBusy || emblemPickProc.running) return
        _pickedEmblemStdout = ""
        _emblemPickKind = "banner"
        emblemPickerBusy = true
        var hint = customEmblemBannerPath || customWallpaperPath || ""
        var cmd = ["bash", _scriptPath("emblem-ctl.sh"), "pick-banner"]
        if (hint !== "") cmd.push(hint)
        emblemPickProc.command = cmd
        emblemPickProc.running = true
        statusNote = "OPENING EMBLEM BANNER PICKER..."
    }

    function clearEmblemCustomIcon() {
        selectEmblemIconFile("")
    }

    function clearEmblemCustomBanner() {
        selectEmblemBannerFile("")
    }

    function updateDisplayConfig(name, patch) {
        if (!available || !patch) return
        var next = []
        for (var i = 0; i < displayConfigs.length; ++i) {
            var cur = displayConfigs[i]
            if (cur.name === name) {
                next.push(Object.assign({}, cur, patch))
            } else {
                next.push(cur)
            }
        }
        displayConfigs = next
        dirty = true
        _rebuildHyprConf()
        root._pendingHyprReload = true
        _persistDisk()
        statusNote = "DISPLAY CONFIG UPDATED: " + name
        settingsApplied("displays", statusNote)
    }

    function addCustomKeybind(mods, key, dispatcher, arg) {
        var m = (mods || "").trim().toUpperCase()
        var k = (key || "").trim()
        var d = (dispatcher || "exec").trim()
        var a = (arg || "").trim()
        if (m === "" || k === "" || d === "") return
        var next = customKeybinds.slice()
        next.push({ id: "kb-" + (next.length + 1) + "-" + k, mods: m, key: k, dispatcher: d, arg: a, enabled: true })
        customKeybinds = next
        dirty = true
        _rebuildHyprConf()
        root._pendingHyprReload = true
        _persistDisk()
        statusNote = "ADDED KEYBIND: " + m + " + " + k
        settingsApplied("keybinds", statusNote)
    }

    function toggleCustomKeybind(id) {
        var next = []
        for (var i = 0; i < customKeybinds.length; ++i) {
            var item = customKeybinds[i]
            next.push(item.id === id ? Object.assign({}, item, { enabled: !item.enabled }) : item)
        }
        customKeybinds = next
        dirty = true
        _rebuildHyprConf()
        root._pendingHyprReload = true
        _persistDisk()
    }

    function removeCustomKeybind(id) {
        var next = []
        for (var i = 0; i < customKeybinds.length; ++i) {
            if (customKeybinds[i].id !== id) next.push(customKeybinds[i])
        }
        customKeybinds = next
        dirty = true
        _rebuildHyprConf()
        root._pendingHyprReload = true
        _persistDisk()
    }

    function addWindowRule(name, matchType, pattern, floatWin, centerWin, pinWin) {
        var nm = (name || "").trim().replace(/\s+/g, "-")
        var pat = (pattern || "").trim()
        if (nm === "" || pat === "") return
        var next = customWindowRules.slice()
        next.push({
            id: "wr-" + (next.length + 1) + "-" + nm,
            name: nm,
            matchType: (matchType === "title" ? "title" : "class"),
            pattern: pat,
            floatWin: !!floatWin,
            centerWin: !!centerWin,
            pinWin: !!pinWin,
            enabled: true
        })
        customWindowRules = next
        dirty = true
        _rebuildHyprConf()
        root._pendingHyprReload = true
        _persistDisk()
        statusNote = "ADDED RULE: " + nm
        settingsApplied("rules", statusNote)
    }

    function toggleWindowRule(id) {
        var next = []
        for (var i = 0; i < customWindowRules.length; ++i) {
            var item = customWindowRules[i]
            next.push(item.id === id ? Object.assign({}, item, { enabled: !item.enabled }) : item)
        }
        customWindowRules = next
        dirty = true
        _rebuildHyprConf()
        root._pendingHyprReload = true
        _persistDisk()
    }

    function removeWindowRule(id) {
        var next = []
        for (var i = 0; i < customWindowRules.length; ++i) {
            if (customWindowRules[i].id !== id) next.push(customWindowRules[i])
        }
        customWindowRules = next
        dirty = true
        _rebuildHyprConf()
        root._pendingHyprReload = true
        _persistDisk()
    }

    function addAutostart(label, command) {
        var lbl = (label || "").trim()
        var cmd = (command || "").trim()
        if (cmd === "") return
        var next = autostartItems.slice()
        next.push({ id: "as-" + (next.length + 1), label: lbl !== "" ? lbl : cmd.split(/\s+/)[0], command: cmd, enabled: true })
        autostartItems = next
        dirty = true
        _rebuildHyprConf()
        root._pendingHyprReload = true
        _persistDisk()
    }

    function toggleAutostart(id) {
        var next = []
        for (var i = 0; i < autostartItems.length; ++i) {
            var item = autostartItems[i]
            next.push(item.id === id ? Object.assign({}, item, { enabled: !item.enabled }) : item)
        }
        autostartItems = next
        dirty = true
        _rebuildHyprConf()
        root._pendingHyprReload = true
        _persistDisk()
    }

    function removeAutostart(id) {
        var next = []
        for (var i = 0; i < autostartItems.length; ++i) {
            if (autostartItems[i].id !== id) next.push(autostartItems[i])
        }
        autostartItems = next
        dirty = true
        _rebuildHyprConf()
        root._pendingHyprReload = true
        _persistDisk()
    }

    function addEnvVar(key, value) {
        var k = (key || "").trim().toUpperCase()
        var v = (value || "").trim()
        if (k === "" || v === "") return
        var next = envVars.slice()
        next.push({ id: "env-" + (next.length + 1) + "-" + k, key: k, value: v, enabled: true })
        envVars = next
        dirty = true
        _rebuildHyprConf()
        root._pendingHyprReload = true
        _persistDisk()
    }

    function toggleEnvVar(id) {
        var next = []
        for (var i = 0; i < envVars.length; ++i) {
            var item = envVars[i]
            next.push(item.id === id ? Object.assign({}, item, { enabled: !item.enabled }) : item)
        }
        envVars = next
        dirty = true
        _rebuildHyprConf()
        root._pendingHyprReload = true
        _persistDisk()
    }

    function removeEnvVar(id) {
        var next = []
        for (var i = 0; i < envVars.length; ++i) {
            if (envVars[i].id !== id) next.push(envVars[i])
        }
        envVars = next
        dirty = true
        _rebuildHyprConf()
        root._pendingHyprReload = true
        _persistDisk()
    }

    function applyAll() {
        _syncVisualTokens()
        _rebuildHyprConf()
        _rebuildAppThemes()
        root._pendingHyprReload = true
        root._pendingIdleReload = true
        _persistDisk()
        dirty = false
        statusNote = "WRITTEN & RELOADED HYPRLAND CONFIG"
        settingsApplied(activeSection, statusNote)
    }

    function reloadConfig() {
        settingsFileView.reload()
        if (Hyprland.workspaces !== null && !monitorsProbeProc.running) {
            monitorsProbeProc.running = true
        }
        dirty = false
        statusNote = "RELOADED FROM " + settingsFilePath
        settingsApplied(activeSection, statusNote)
    }

    function resetSection(sectionId) {
        var sec = sectionId || activeSection
        if (sec === "appearance") {
            surfaceTheme = "TACTICAL"
            customAccentHex = ""
            cornerRadius = 0
            borderThickness = 1
            motionMultiplier = 1.0
            reducedMotion = false
            appThemeSyncEnabled = true
            Tokens.resetVisualDefaults()
        } else if (sec === "hud") {
            hudPosition = "top"
            hudHeight = 38
            hudMultiMonitorAll = true
            hudAutoHideOnFullscreen = true
            showRunnerBadge = true
            showMonitorTag = true
            showWorkspaces = true
            showActiveWindow = true
            showAudioPill = true
            showNetworkPill = true
            showBatteryPill = true
            showClockSeconds = true
            showDateInClock = true
            use24HourClock = true
        } else if (sec === "wallpaper") {
            wallpaperId = "matrix"
            customWallpaperPath = ""
            backdropMatrixEnabled = true
            backdropMatrixOpacity = 0.42
            backdropDim = 0.0
            wallpaperAccentSync = false
        } else if (sec === "launcher") {
            launcherDefaultLayout = "list"
            launcherShowRecents = true
            launcherMaxRecents = 6
            launcherShowCommandsTab = true
            launcherCloseOnLaunch = true
        } else if (sec === "notifications") {
            toastPosition = "top-right"
            toastTimeoutMs = 5000
            toastMaxVisible = 3
            osdEnabled = true
            osdDurationMs = 1600
        } else if (sec === "session") {
            lockShowHostSpecimen = true
            lockBackdropMode = "tactical"
            idleLockMinutes = 10
            idleDpmsMinutes = 15
            confirmPowerActions = true
            root._pendingIdleReload = true
        } else if (sec === "compositor") {
            hyprLayout = "dwindle"
            hyprGapsIn = 4
            hyprGapsOut = 8
            hyprBorderSize = 2
            hyprRounding = 0
            hyprActiveOpacity = 1.0
            hyprInactiveOpacity = 1.0
            hyprBlurEnabled = false
            hyprShadowEnabled = false
            hyprVfrEnabled = true
            hyprAllowTearing = false
            hyprResizeOnBorder = true
            hyprAnimationsEnabled = true
            hyprAnimationSpeed = 1.0
            hyprAnimStyle = "tactical"
        } else if (sec === "displays") {
            xwaylandForceZeroScaling = true
            displayConfigs = []
            if (Hyprland.workspaces !== null && !monitorsProbeProc.running) monitorsProbeProc.running = true
        } else if (sec === "input") {
            kbLayout = "us,ru"
            kbVariant = ""
            kbOptions = "grp:alt_shift_toggle"
            repeatRate = 35
            repeatDelay = 250
            pointerSensitivity = 0.0
            accelProfile = "flat"
            followMouse = 1
            cursorSize = 32
            touchpadNaturalScroll = false
            touchpadDisableWhileTyping = true
            touchpadTapToClick = true
            touchpadMiddleEmulation = false
        } else if (sec === "keybinds") {
            defaultTerminal = "ghostty"
            defaultFileManager = "dolphin"
            defaultBrowser = "firefox"
            defaultEditor = "nvim"
            defaultMediaPlayer = "mpv"
            defaultImageViewer = "imv"
            defaultPdfViewer = "zathura"
            defaultSystemMonitor = "btop"
            bareSuperLauncher = true
            customKeybinds = []
        } else if (sec === "rules") {
            customWindowRules = []
        } else if (sec === "autostart") {
            autostartItems = []
            envVars = [{ id: "env-1", key: "XCURSOR_SIZE", value: "32", enabled: true }]
            gpuRenderMode = "auto"
        }
        _syncVisualTokens()
        _rebuildHyprConf()
        _rebuildAppThemes()
        if (sec === "compositor" || sec === "displays" || sec === "input"
            || sec === "keybinds" || sec === "rules" || sec === "autostart") {
            root._pendingHyprReload = true
        }
        _persistDisk()
        _dispatchLiveKeywords()
        _applyCursorLive()
        dirty = false
        statusNote = "RESET SECTION: " + sec.toUpperCase()
        sectionReset(sec)
    }

    function resetAllDefaults() {
        var secs = ["appearance", "hud", "wallpaper", "launcher", "notifications", "session", "compositor", "displays", "input", "keybinds", "rules", "autostart"]
        for (var i = 0; i < secs.length; ++i) {
            resetSection(secs[i])
        }
        customEmblemIconPath = ""
        customEmblemBannerPath = ""
        Tokens.clearCustomEmblemImages()
        Tokens.setEmblem("U73_CRUCIFORM")
        Tokens.setRunnerName("RUNNER")
        applyAll()
        statusNote = "ALL SETTINGS RESTORED TO MARATHON DEFAULTS"
        sectionReset("all")
    }

    function exportSettingsJson() {
        var payload = {
            hudPosition: hudPosition,
            hudHeight: hudHeight,
            hudMultiMonitorAll: hudMultiMonitorAll,
            showRunnerBadge: showRunnerBadge,
            showMonitorTag: showMonitorTag,
            showWorkspaces: showWorkspaces,
            showActiveWindow: showActiveWindow,
            showAudioPill: showAudioPill,
            showNetworkPill: showNetworkPill,
            showBatteryPill: showBatteryPill,
            showClockSeconds: showClockSeconds,
            showDateInClock: showDateInClock,
            use24HourClock: use24HourClock,
            surfaceTheme: surfaceTheme,
            customAccentHex: customAccentHex,
            customEmblemIconPath: customEmblemIconPath,
            customEmblemBannerPath: customEmblemBannerPath,
            factionId: Tokens.factionId,
            emblemId: Tokens.emblemId,
            runnerName: Tokens.runnerName,
            cornerRadius: cornerRadius,
            borderThickness: borderThickness,
            motionMultiplier: motionMultiplier,
            wallpaperId: wallpaperId,
            customWallpaperPath: customWallpaperPath,
            backdropMatrixEnabled: backdropMatrixEnabled,
            backdropMatrixOpacity: backdropMatrixOpacity,
            backdropDim: backdropDim,
            wallpaperAccentSync: wallpaperAccentSync,
            appThemeSyncEnabled: appThemeSyncEnabled,
            launcherDefaultLayout: launcherDefaultLayout,
            launcherShowRecents: launcherShowRecents,
            launcherMaxRecents: launcherMaxRecents,
            launcherShowCommandsTab: launcherShowCommandsTab,
            launcherCloseOnLaunch: launcherCloseOnLaunch,
            toastPosition: toastPosition,
            toastTimeoutMs: toastTimeoutMs,
            toastMaxVisible: toastMaxVisible,
            osdEnabled: osdEnabled,
            osdDurationMs: osdDurationMs,
            lockShowHostSpecimen: lockShowHostSpecimen,
            lockBackdropMode: lockBackdropMode,
            idleLockMinutes: idleLockMinutes,
            idleDpmsMinutes: idleDpmsMinutes,
            confirmPowerActions: confirmPowerActions,
            hyprLayout: hyprLayout,
            hyprGapsIn: hyprGapsIn,
            hyprGapsOut: hyprGapsOut,
            hyprBorderSize: hyprBorderSize,
            hyprRounding: hyprRounding,
            hyprActiveOpacity: hyprActiveOpacity,
            hyprInactiveOpacity: hyprInactiveOpacity,
            hyprBlurEnabled: hyprBlurEnabled,
            hyprShadowEnabled: hyprShadowEnabled,
            hyprVfrEnabled: hyprVfrEnabled,
            hyprAllowTearing: hyprAllowTearing,
            hyprResizeOnBorder: hyprResizeOnBorder,
            hyprAnimationsEnabled: hyprAnimationsEnabled,
            hyprAnimationSpeed: hyprAnimationSpeed,
            hyprAnimStyle: hyprAnimStyle,
            xwaylandForceZeroScaling: xwaylandForceZeroScaling,
            displayConfigs: displayConfigs,
            kbLayout: kbLayout,
            kbVariant: kbVariant,
            kbOptions: kbOptions,
            repeatRate: repeatRate,
            repeatDelay: repeatDelay,
            pointerSensitivity: pointerSensitivity,
            accelProfile: accelProfile,
            followMouse: followMouse,
            cursorSize: cursorSize,
            touchpadNaturalScroll: touchpadNaturalScroll,
            touchpadDisableWhileTyping: touchpadDisableWhileTyping,
            touchpadTapToClick: touchpadTapToClick,
            touchpadMiddleEmulation: touchpadMiddleEmulation,
            defaultTerminal: defaultTerminal,
            defaultFileManager: defaultFileManager,
            defaultBrowser: defaultBrowser,
            defaultEditor: defaultEditor,
            defaultMediaPlayer: defaultMediaPlayer,
            defaultImageViewer: defaultImageViewer,
            defaultPdfViewer: defaultPdfViewer,
            defaultSystemMonitor: defaultSystemMonitor,
            bareSuperLauncher: bareSuperLauncher,
            reducedMotion: reducedMotion,
            hudAutoHideOnFullscreen: hudAutoHideOnFullscreen,
            customKeybinds: customKeybinds,
            customWindowRules: customWindowRules,
            autostartItems: autostartItems,
            envVars: envVars,
            gpuRenderMode: gpuRenderMode
        }
        return JSON.stringify(payload, null, 2)
    }
}
