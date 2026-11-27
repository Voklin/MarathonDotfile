pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import "../../ui/logic/DesktopParsing.js" as Parsing

QtObject {
    id: root

    property bool available: false
    property bool loading: true
    property string errorMessage: ""
    property real level: 0.0
    property string deviceName: ""

    signal osdTriggered(string kind, real level, bool muted, string detail)

    property Process probeListProc: Process {
        command: ["brightnessctl", "-l", "-m", "-c", "backlight"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const picked = Parsing.pickBacklightDevice(text || "")
                if (picked !== "") {
                    root.deviceName = picked
                }
            }
        }
        onExited: function(code, _status) {
            if (root.deviceName !== "") {
                root.probeProc.command = ["brightnessctl", "-d", root.deviceName, "-m", "-c", "backlight", "info"]
                root.probeProc.running = true
                root.probeTimeout.restart()
            } else {
                root.probeTimeout.stop()
                root.loading = false
                root.available = false
                root.errorMessage = code === 0 ? "NO BACKLIGHT CONTROLLER" : "BRIGHTNESSCTL PROBE FAILED"
            }
        }
    }

    property Process probeProc: Process {
        command: ["brightnessctl", "-m", "-c", "backlight", "info"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (text || "").trim().split("\n")[0] || ""
                const parts = raw.split(",")
                // brightnessctl -m format: device,class,cur,percent%,max
                if (parts.length >= 4 && parts[1] === "backlight") {
                    root.deviceName = parts[0]
                    const pctStr = parts[3].replace("%", "")
                    const pct = parseFloat(pctStr)
                    if (!isNaN(pct)) {
                        root.level = Math.max(0.0, Math.min(1.0, pct / 100.0))
                    }
                    root.available = true
                    root.errorMessage = ""
                } else {
                    root.available = false
                }
            }
        }
        onExited: function(code, _status) {
            root.probeTimeout.stop()
            root.loading = false
            if (code !== 0) {
                root.available = false
                root.errorMessage = "NO BACKLIGHT CONTROLLER"
            }
        }
    }

    property Timer probeTimeout: Timer {
        interval: 2500
        running: root.probeListProc.running || root.probeProc.running
        repeat: false
        onTriggered: {
            if (root.probeListProc.running) root.probeListProc.running = false
            if (root.probeProc.running) root.probeProc.running = false
            root.loading = false
            root.available = false
            if (root.errorMessage === "") {
                root.errorMessage = "BACKLIGHT PROBE TIMEOUT"
            }
        }
    }

    property Process setProc: Process {
        running: false
        onExited: function(code, _status) {
            root.setTimeout.stop()
            if (code !== 0) {
                root.errorMessage = "BRIGHTNESS WRITE FAILED (EXIT " + code + ")"
            }
        }
    }

    property Timer setTimeout: Timer {
        interval: 2500
        repeat: false
        onTriggered: {
            if (root.setProc.running) root.setProc.running = false
        }
    }

    function refresh(showOsd) {
        if (probeListProc.running || probeProc.running) return
        if (deviceName === "") {
            probeListProc.running = true
        } else {
            probeProc.command = ["brightnessctl", "-d", deviceName, "-m", "-c", "backlight", "info"]
            probeProc.running = true
        }
        probeTimeout.restart()
        if (showOsd && available) {
            osdTriggered("brightness", level, false, deviceName)
        }
    }

    function setLevel(nextLevel) {
        if (!available) return
        var clamped = Math.max(0.05, Math.min(1.0, nextLevel))
        var pct = Math.round(clamped * 100)
        level = clamped
        if (setProc.running) setProc.running = false
        if (deviceName !== "") {
            setProc.command = ["brightnessctl", "-d", deviceName, "-c", "backlight", "set", pct + "%"]
        } else {
            setProc.command = ["brightnessctl", "-c", "backlight", "set", pct + "%"]
        }
        setProc.running = true
        setTimeout.restart()
        osdTriggered("brightness", clamped, false, deviceName)
    }
}

