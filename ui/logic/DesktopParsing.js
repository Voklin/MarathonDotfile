.pragma library

function terseFields(line) {
    var fields = [], field = "", escaped = false
    for (var i = 0; i < line.length; ++i) {
        var c = line[i]
        if (escaped) { field += c; escaped = false }
        else if (c === "\\") escaped = true
        else if (c === ":") { fields.push(field); field = "" }
        else field += c
    }
    if (escaped) field += "\\"
    fields.push(field)
    return fields
}
function nameAvailable(code, text) {
    return code === 0 && String(text).trim() === "b false"
}
function canSuspend(code, text) {
    return code === 0 && /^s "(yes|challenge)"$/.test(String(text).trim())
}
function dbusOwnerName(code, text) {
    if (code !== 0) return ""
    var m = /^s "([^"]+)"$/.exec(String(text || "").trim())
    return m ? m[1] : ""
}
function dbusUnixPid(code, text) {
    if (code !== 0) return -1
    var m = /^u (\d+)$/.exec(String(text || "").trim())
    return m ? parseInt(m[1], 10) : -1
}
function selfPidFromStat(statText) {
    var m = /^(\d+)\s/.exec(String(statText || "").trim())
    return m ? parseInt(m[1], 10) : -1
}
function pickBacklightDevice(listText) {
    var lines = String(listText || "").split("\n")
    var bestDev = ""
    var bestScore = -1
    var bestMax = -1
    for (var i = 0; i < lines.length; ++i) {
        var ln = lines[i].trim()
        if (!ln) continue
        var parts = ln.split(",")
        if (parts.length < 5 || parts[1] !== "backlight") continue
        var dev = parts[0].trim()
        var lower = dev.toLowerCase()
        var maxVal = parseInt(parts[4], 10) || 0
        var score = 10
        if (lower.indexOf("amdgpu_bl") === 0 || lower.indexOf("intel_backlight") === 0 || lower.indexOf("apple-panel-bl") === 0 || lower.indexOf("gmux_backlight") === 0) {
            score = 100
        } else if (lower.indexOf("acpi_video") === 0) {
            score = 40
        } else if (lower.indexOf("nvidia_") === 0 || lower.indexOf("nvidia") === 0) {
            score = 1
        }
        if (score > bestScore || (score === bestScore && maxVal > bestMax)) {
            bestScore = score
            bestMax = maxVal
            bestDev = dev
        }
    }
    return bestDev
}
function pickCpuThermalPath(candidatesText) {
    var lines = String(candidatesText || "").split("\n")
    var bestPath = ""
    var bestScore = -1
    for (var i = 0; i < lines.length; ++i) {
        var ln = lines[i].trim()
        if (!ln) continue
        var sep = ln.indexOf("|")
        if (sep === -1) continue
        var path = ln.slice(0, sep).trim()
        var name = ln.slice(sep + 1).trim().toLowerCase()
        if (!path || !name) continue
        if (/^(iwlwifi|nvme|bat|adp|spd5118|amdgpu|nvidia|nouveau|r8169|yogafan)/.test(name)) continue
        var score = 10
        if (name === "k10temp" || name === "zenpower" || name === "coretemp") score = 100
        else if (name === "x86_pkg_temp" || name === "cpu-thermal" || name === "cpu_thermal") score = 80
        else if (name.indexOf("cpu") !== -1 || name.indexOf("tctl") !== -1) score = 60
        else if (name === "acpitz") score = 20
        if (path.indexOf("/hwmon/") !== -1) score += 5
        if (score > bestScore) {
            bestScore = score
            bestPath = path
        }
    }
    return bestPath
}

function normalizeSettingsSection(sectionId) {
    var s = String(sectionId === undefined || sectionId === null ? "" : sectionId).trim().toLowerCase()
    if (s === "" || s === "profile") return "profile"
    var aliases = {
        "contracts": "about",
        "diagnostics": "about",
        "health": "about",
        "info": "about",
        "osd": "notifications",
        "alerts": "notifications",
        "power": "session",
        "lock": "session",
        "layout": "compositor",
        "gaps": "compositor",
        "monitors": "displays",
        "network": "connections",
        "wifi": "connections",
        "bluetooth": "connections"
    }
    if (aliases.hasOwnProperty(s)) return aliases[s]
    var valid = {
        "profile": true,
        "appearance": true,
        "hud": true,
        "wallpaper": true,
        "launcher": true,
        "notifications": true,
        "session": true,
        "compositor": true,
        "displays": true,
        "input": true,
        "keybinds": true,
        "rules": true,
        "autostart": true,
        "audio": true,
        "connections": true,
        "config": true,
        "about": true
    }
    return valid.hasOwnProperty(s) ? s : "profile"
}

function parseBatteryChargeProbe(text) {
    var result = {
        available: false,
        mode: "",
        modes: [],
        backend: "none",
        writable: false
    }
    var line = String(text || "").trim().split("\n")[0] || ""
    if (!line) return result
    var parts = line.split("\t")
    for (var i = 0; i < parts.length; ++i) {
        var eq = parts[i].indexOf("=")
        if (eq === -1) continue
        var k = parts[i].slice(0, eq).trim().toUpperCase()
        var v = parts[i].slice(eq + 1).trim()
        if (k === "AVAILABLE") result.available = (v === "1" || v === "true")
        else if (k === "MODE") result.mode = v.toLowerCase()
        else if (k === "MODES") {
            var rawModes = v ? v.split(",") : []
            var clean = []
            for (var j = 0; j < rawModes.length; ++j) {
                var m = rawModes[j].trim().toLowerCase()
                if (m === "fast" || m === "normal" || m === "conservation") clean.push(m)
            }
            result.modes = clean
        } else if (k === "BACKEND") result.backend = v || "none"
        else if (k === "WRITABLE") result.writable = (v === "1" || v === "true")
    }
    if (result.modes.length === 0) result.available = false
    return result
}

function toFileUrl(path) {
    var raw = String(path === undefined || path === null ? "" : path).trim()
    if (raw === "") return ""
    if (/^(file|qrc|http|https):\/\//i.test(raw)) return raw
    if (raw.indexOf("file:") === 0) return raw
    var normalized = raw.replace(/\\/g, "/")
    var parts = normalized.split("/")
    var encoded = []
    for (var i = 0; i < parts.length; ++i) {
        encoded.push(encodeURIComponent(parts[i]))
    }
    var joined = encoded.join("/")
    if (joined.indexOf("/") !== 0) joined = "/" + joined
    return "file://" + joined
}

function parseWallpaperScan(text) {
    var dirs = []
    var files = []
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length; ++i) {
        var ln = lines[i].replace(/\r$/, "")
        if (!ln) continue
        var cols = ln.split("\t")
        if (cols[0] === "DIR" && cols.length >= 2 && cols[1] !== "") {
            dirs.push(cols[1])
        } else if (cols[0] === "FILE" && cols.length >= 4 && cols[2] !== "") {
            files.push({
                name: cols[1],
                path: cols[2],
                folder: cols[3],
                url: toFileUrl(cols[2])
            })
        }
    }
    return {
        dirs: dirs,
        files: files
    }
}

function buildHypridleConf(lockMinutes, dpmsMinutes, hyprlockConfPath) {
    var lockMins = Math.max(0, Math.round(Number(lockMinutes) || 0))
    var dpmsMins = Math.max(0, Math.round(Number(dpmsMinutes) || 0))
    var safeLockPath = String(hyprlockConfPath || "").replace(/[\r\n"$`\\]/g, "")
    if (safeLockPath === "") safeLockPath = "~/.config/hypr/hyprlock.conf"

    var lines = [
        "# ==============================================================================",
        "# MARATHON Tactical — Hypridle Configuration",
        "# ==============================================================================",
        "# Auto-generated by Settings Hub (Lock & Session).",
        "# ==============================================================================",
        "",
        "general {",
        "    lock_cmd = pidof hyprlock || hyprlock --config \"" + safeLockPath + "\"",
        "    before_sleep_cmd = loginctl lock-session",
        "    after_sleep_cmd = hyprctl dispatch 'hl.dsp.dpms({action = \"on\"})'",
        "}"
    ]

    if (lockMins > 0) {
        lines.push("")
        lines.push("listener {")
        lines.push("    timeout = " + (lockMins * 60))
        lines.push("    on-timeout = loginctl lock-session")
        lines.push("}")
    }

    if (dpmsMins > 0) {
        lines.push("")
        lines.push("listener {")
        lines.push("    timeout = " + (dpmsMins * 60))
        lines.push("    on-timeout = hyprctl dispatch 'hl.dsp.dpms({action = \"off\"})'")
        lines.push("    on-resume = hyprctl dispatch 'hl.dsp.dpms({action = \"on\"})'")
        lines.push("}")
    }

    if (lockMins === 0 && dpmsMins === 0) {
        lines.push("")
        lines.push("# Idle lock & DPMS timeouts disabled in Settings Hub (NEVER).")
    }

    lines.push("")
    return lines.join("\n")
}

function _toHyprRgbaHex(hexStr, fallbackHex) {
    var s = String(hexStr || "").trim()
    if (!/^#[0-9A-Fa-f]{6}$/.test(s)) s = fallbackHex
    return "rgba(" + s.slice(1).toUpperCase() + "ff)"
}

function buildHyprlockThemeConf(opts) {
    var o = opts || {}
    var mode = String(o.lockBackdropMode || "tactical").trim().toLowerCase()
    var qsRoot = String(o.quickshellRoot || "~/.config/quickshell").replace(/[\r\n]/g, "").replace(/\/+$/, "")
    var wallDir = qsRoot + "/design/wallpapers"
    var lockDir = qsRoot + "/design/lock"
    var wallId = String(o.wallpaperId || "matrix")
    var customWall = String(o.customWallpaperPath || "").replace(/[\r\n]/g, "").trim()

    var bgPath = wallDir + "/marathon-lock-3840x2160.png"
    var blurPasses = 0
    var blurSize = 0
    var brightness = "0.90"

    if (mode === "screenshot") {
        bgPath = "screenshot"
        blurPasses = 3
        blurSize = 6
        brightness = "0.45"
    } else if (mode === "wallpaper") {
        if (wallId === "custom" && customWall !== "") {
            bgPath = customWall
        } else if (wallId === "grid-1080") {
            bgPath = wallDir + "/marathon-grid-1920x1080.png"
        } else if (wallId === "lock-4k") {
            bgPath = wallDir + "/marathon-lock-3840x2160.png"
        } else {
            bgPath = wallDir + "/marathon-grid-3840x2160.png"
        }
        blurPasses = 2
        blurSize = 5
        brightness = "0.50"
    }

    var lockEmblemPath = String(o.lockEmblemPath || "").replace(/[\r\n]/g, "").trim()
    if (lockEmblemPath === "") lockEmblemPath = lockDir + "/u73-emblem.png"
    var lockEmblemBannerPath = String(o.lockEmblemBannerPath || "").replace(/[\r\n]/g, "").trim()
    if (lockEmblemBannerPath === "") lockEmblemBannerPath = lockDir + "/empty-banner.png"

    var lines = [
        "# ==============================================================================",
        "# MARATHON Tactical — Hyprlock Dynamic Theme Variables",
        "# ==============================================================================",
        "# Auto-synced by Settings Hub (Lock & Session + Appearance).",
        "# ==============================================================================",
        "",
        "$lock_bg_path = " + bgPath,
        "$lock_blur_passes = " + blurPasses,
        "$lock_blur_size = " + blurSize,
        "$lock_brightness = " + brightness,
        "",
        "$lock_bg = " + _toHyprRgbaHex(o.bgHex, "#080B0A"),
        "$lock_surface = " + _toHyprRgbaHex(o.surfaceHex, "#141C18"),
        "$lock_surface_pressed = " + _toHyprRgbaHex(o.surfacePressedHex, "#0E1411"),
        "$lock_border = " + _toHyprRgbaHex(o.borderHex, "#354D24"),
        "$lock_border_strong = " + _toHyprRgbaHex(o.borderStrongHex, "#4E7036"),
        "$lock_accent = " + _toHyprRgbaHex(o.signalHex, "#C9FF16"),
        "$lock_accent_muted = " + _toHyprRgbaHex(o.signalMutedHex, "#8FB812"),
        "$lock_on_accent = " + _toHyprRgbaHex(o.textOnSignalHex, "#080B0A"),
        "$lock_text = " + _toHyprRgbaHex(o.textHex, "#F0F4E8"),
        "$lock_muted = " + _toHyprRgbaHex(o.mutedHex, "#99A89C"),
        "$lock_alert = " + _toHyprRgbaHex(o.alertHex, "#FF4268"),
        "",
        "$lock_emblem_path = " + lockEmblemPath,
        "$lock_emblem_banner_path = " + lockEmblemBannerPath,
        "$lock_checker_path = " + lockDir + "/checker-decal.png",
        ""
    ]
    return lines.join("\n")
}

// Hyprland IPC `fullscreen` is a bitmask: 0 = none, 1 = maximized (panel stays visible),
// 2 = fullscreen, 3 = maximized + fullscreen. Only true fullscreen (bit 2) hides the HUD.
function isHyprFullscreen(fs) {
    if (fs === true) return true
    if (fs === false || fs === null || fs === undefined) return false
    var n = (typeof fs === "number") ? fs : parseInt(fs, 10)
    if (isNaN(n)) return false
    return (n & 2) !== 0
}
