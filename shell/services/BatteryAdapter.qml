import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "../../ui/logic/DesktopParsing.js" as Parsing

QtObject {
    id: root

    readonly property string _xdgConfigHome: {
        var xdg = Quickshell.env("XDG_CONFIG_HOME")
        if (xdg && String(xdg) !== "") return String(xdg)
        var home = Quickshell.env("HOME")
        return (home && String(home) !== "" ? String(home) : "/tmp") + "/.config"
    }

    function _scriptPath(name) {
        var resolved = Qt.resolvedUrl("../../scripts/" + name).toString()
        if (resolved.indexOf("file://") === 0) return decodeURIComponent(resolved.slice(7))
        var sp = Quickshell.shellPath("scripts/" + name)
        if (sp && String(sp) !== "") return String(sp)
        return root._xdgConfigHome + "/quickshell/scripts/" + name
    }

    readonly property var batteryDevice: {
        if (UPower.devices && UPower.devices.values) {
            var list = UPower.devices.values
            for (var i = 0; i < list.length; ++i) {
                if (list[i] && list[i].isLaptopBattery) return list[i]
            }
        }
        if (UPower.displayDevice && UPower.displayDevice.isLaptopBattery) {
            return UPower.displayDevice
        }
        return null
    }

    readonly property bool available: batteryDevice !== null
    property bool loading: false
    property string errorMessage: ""
    property bool powerProfilesAvailable: false
    property string powerProfile: "balanced"
    property bool chargeModesAvailable: false
    property bool chargeModeBusy: false
    property string chargeMode: ""
    property var chargeModes: []

    readonly property int percentage: batteryDevice ? Math.max(0, Math.min(100, Math.round(batteryDevice.percentage * 100))) : 0
    readonly property string stateLabel: {
        if (!batteryDevice) return "AC DIRECT"
        var raw = UPowerDeviceState.toString(batteryDevice.state)
        return raw ? raw.toUpperCase() : "UNKNOWN"
    }
    readonly property bool charging: batteryDevice !== null && (
        stateLabel.indexOf("CHARGING") === 0 || stateLabel === "PENDING_CHARGE"
    )
    readonly property bool pluggedIn: batteryDevice === null || charging || stateLabel === "FULLY_CHARGED"

    readonly property string timeRemaining: {
        if (!batteryDevice) return ""
        var secs = charging ? (batteryDevice.timeToFull || 0) : (batteryDevice.timeToEmpty || 0)
        if (!secs || secs <= 0) return ""
        var hrs = Math.floor(secs / 3600)
        var mins = Math.floor((secs % 3600) / 60)
        return (hrs < 10 ? "0" : "") + hrs + "h " + (mins < 10 ? "0" : "") + mins + "m"
    }

    function _syncFromUpower() {
        if (!PowerProfiles) return
        if (PowerProfiles.profile === PowerProfile.PowerSaver) root.powerProfile = "power-saver"
        else if (PowerProfiles.profile === PowerProfile.Performance) root.powerProfile = "performance"
        else if (PowerProfiles.profile === PowerProfile.Balanced) root.powerProfile = "balanced"
    }

    function _applyChargeProbe(output) {
        var parsed = Parsing.parseBatteryChargeProbe(output)
        root.chargeModesAvailable = parsed.available
        root.chargeMode = parsed.mode
        root.chargeModes = parsed.modes
    }

    property Connections _powerProfilesConn: Connections {
        target: PowerProfiles
        function onProfileChanged() {
            root._syncFromUpower()
            if (!root._profileGetProc.running) root._profileGetProc.running = true
        }
    }

    property Process _profileListProc: Process {
        environment: ({ LC_ALL: "C", LANG: "C" })
        command: ["powerprofilesctl", "list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var txt = text || ""
                root.powerProfilesAvailable = txt.indexOf("balanced:") !== -1 || txt.indexOf("power-saver:") !== -1 || txt.indexOf("performance:") !== -1
            }
        }
        onExited: function(code, _status) {
            if (code !== 0) {
                root.powerProfilesAvailable = false
            } else if (!root._profileGetProc.running) {
                root._profileGetProc.running = true
            }
        }
    }

    property Process _profileGetProc: Process {
        environment: ({ LC_ALL: "C", LANG: "C" })
        command: ["powerprofilesctl", "get"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var p = (text || "").trim().toLowerCase()
                if (p === "power-saver" || p === "balanced" || p === "performance") {
                    root.powerProfile = p
                    root.powerProfilesAvailable = true
                }
            }
        }
    }

    property Process _profileSetProc: Process {
        environment: ({ LC_ALL: "C", LANG: "C" })
        running: false
        onExited: function(code, _status) {
            if (code !== 0) {
                root.errorMessage = "POWER PROFILE FAILED (EXIT " + code + ")"
            } else {
                root.errorMessage = ""
            }
            if (!root._profileGetProc.running) root._profileGetProc.running = true
        }
    }

    property Process _chargeProbeProc: Process {
        environment: ({ LC_ALL: "C", LANG: "C" })
        command: ["bash", root._scriptPath("battery-charge-ctl.sh"), "probe"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root._applyChargeProbe(text || "")
        }
    }

    property Process _chargeSetProc: Process {
        environment: ({ LC_ALL: "C", LANG: "C" })
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if ((text || "").indexOf("AVAILABLE=") !== -1) {
                    root._applyChargeProbe(text || "")
                }
            }
        }
        onExited: function(code, _status) {
            root._chargeTimeout.stop()
            root.chargeModeBusy = false
            if (code === 126 || code === 127) {
                root.errorMessage = "CHARGE MODE AUTH CANCELLED"
            } else if (code !== 0) {
                root.errorMessage = "CHARGE MODE FAILED (EXIT " + code + ")"
            } else {
                root.errorMessage = ""
            }
            if (!root._chargeProbeProc.running) {
                root._chargeProbeProc.command = ["bash", root._scriptPath("battery-charge-ctl.sh"), "probe"]
                root._chargeProbeProc.running = true
            }
        }
    }

    property Timer _chargeTimeout: Timer {
        interval: 25000
        repeat: false
        onTriggered: {
            if (root._chargeSetProc.running) {
                root._chargeSetProc.running = false
                root.chargeModeBusy = false
                root.errorMessage = "CHARGE MODE AUTH TIMEOUT"
            }
        }
    }

    function cyclePowerProfile() {
        if (!powerProfilesAvailable && !available) return
        if (powerProfile === "balanced") {
            setPowerProfile("performance")
        } else if (powerProfile === "performance") {
            setPowerProfile("power-saver")
        } else {
            setPowerProfile("balanced")
        }
    }

    function setPowerProfile(profile) {
        var p = String(profile || "").trim().toLowerCase()
        if (p !== "power-saver" && p !== "balanced" && p !== "performance") return
        if (_profileSetProc.running) return
        root.powerProfile = p
        _profileSetProc.command = ["powerprofilesctl", "set", p]
        _profileSetProc.running = true
    }

    function setChargeMode(mode) {
        var m = String(mode || "").trim().toLowerCase()
        if (m !== "fast" && m !== "normal" && m !== "conservation") return
        if (!root.chargeModesAvailable || root.chargeModeBusy || _chargeSetProc.running) return
        if (root.chargeModes && root.chargeModes.length > 0 && root.chargeModes.indexOf(m) === -1) return
        root.chargeModeBusy = true
        root.errorMessage = ""
        _chargeSetProc.command = ["bash", root._scriptPath("battery-charge-ctl.sh"), "set", m]
        _chargeSetProc.running = true
        _chargeTimeout.restart()
    }
}
