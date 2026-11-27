import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "../../ui/logic/DesktopParsing.js" as Parsing
import "../../ui/logic/HyprLua.js" as HyprLua

QtObject {
    id: root

    readonly property string _hyprConfigDir: {
        var xdg = Quickshell.env("XDG_CONFIG_HOME")
        if (xdg && String(xdg) !== "") return String(xdg).replace(/\/+$/, "") + "/hypr"
        var home = Quickshell.env("HOME")
        return ((home && String(home) !== "" ? String(home) : "/tmp") + "/.config/hypr")
    }
    property bool _luaLatched: false
    property bool _luaConfigExists: false
    readonly property bool _useLua: Hyprland.usingLua || _luaLatched || _luaConfigExists

    property Process _luaProbe: Process {
        command: ["test", "-f", root._hyprConfigDir + "/hyprland.lua"]
        running: true
        onExited: function(code, _status) {
            if (code === 0) root._luaConfigExists = true
        }
    }

    property Connections _hyprLuaConn: Connections {
        target: Hyprland
        function onUsingLuaChanged() {
            if (Hyprland.usingLua) root._luaLatched = true
        }
    }

    property bool available: true
    property bool loading: false
    property string errorMessage: ""
    property string userName: "runner"
    property string hostName: "cachyos"
    property bool locked: false
    property bool canSuspend: false
    property string pendingAction: ""
    property string statusMessage: "SESSION ACTIVE // HYPRLOCK PAM READY"
    property string authError: ""
    property string hyprlockConfigPath: ""
    property string _fallbackHyprlockConfigPath: ""
    property string _resolvedHyprlockConfigPath: ""
    property bool _hyprlockConfigValid: false
    property bool _probingFallback: false
    property string _suspendReply: ""

    signal simulatedActionExecuted(string action)

    onHyprlockConfigPathChanged: {
        _hyprlockConfigValid = false
        _resolvedHyprlockConfigPath = ""
        _probingFallback = false
        if (hyprlockConfigPath !== "") {
            lockConfigProbe.command = ["test", "-f", hyprlockConfigPath]
            lockConfigProbe.running = true
        }
    }

    property Process lockConfigProbe: Process {
        running: false
        onExited: function(code, _status) {
            if (code === 0) {
                root._resolvedHyprlockConfigPath = root._probingFallback ? root._fallbackHyprlockConfigPath : root.hyprlockConfigPath
                root._hyprlockConfigValid = true
            } else if (!root._probingFallback && root._fallbackHyprlockConfigPath !== "" && root._fallbackHyprlockConfigPath !== root.hyprlockConfigPath) {
                root._probingFallback = true
                root.lockConfigProbe.command = ["test", "-f", root._fallbackHyprlockConfigPath]
                root.lockConfigProbe.running = true
            } else {
                root._hyprlockConfigValid = false
            }
        }
    }

    // Separate explicit array-arg commands without shell interpolation
    property Process userProc: Process {
        command: ["id", "-un"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var u = (text || "").trim()
                if (u !== "") root.userName = u
            }
        }
    }

    property Process hostProc: Process {
        command: ["uname", "-n"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var h = (text || "").trim()
                if (h !== "") root.hostName = h
            }
        }
    }

    property Process suspendProbe: Process {
        command: ["busctl", "--system", "--timeout=3", "call", "org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "CanSuspend"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root._suspendReply = text || ""
            }
        }
        onExited: function(code, _status) {
            root.canSuspend = Parsing.canSuspend(code, root._suspendReply)
        }
    }

    property Process execProc: Process {
        running: false
        onExited: function(code, _status) {
            if (code !== 0) {
                root.errorMessage = "SESSION ACTION EXIT " + code
                root.statusMessage = root.errorMessage
            }
            root.locked = false
        }
    }

    function requestAction(action) {
        if (!available) return
        authError = ""
        if (action === "lock") {
            lock()
            return
        }
        pendingAction = action
        statusMessage = "CONFIRMATION REQUIRED: " + action.toUpperCase()
    }

    function confirmAction() {
        if (!available || pendingAction === "") return
        var action = pendingAction
        pendingAction = ""
        statusMessage = "EXECUTING " + action.toUpperCase() + "..."

        if (action === "suspend" && canSuspend) {
            execProc.command = ["systemctl", "suspend"]
            execProc.running = true
        } else if (action === "reboot") {
            execProc.command = ["systemctl", "reboot"]
            execProc.running = true
        } else if (action === "shutdown") {
            execProc.command = ["systemctl", "poweroff"]
            execProc.running = true
        } else if (action === "logout") {
            Hyprland.dispatch(HyprLua.dispatchExpr(root._useLua, "exit", ""))
        }
        simulatedActionExecuted(action)
    }

    function cancelAction() {
        pendingAction = ""
        statusMessage = "ACTION ABORTED"
    }

    function lock() {
        if (!available) return
        pendingAction = ""
        authError = ""
        if (execProc.running) return
        if (_hyprlockConfigValid && _resolvedHyprlockConfigPath !== "") {
            execProc.command = ["hyprlock", "--config", _resolvedHyprlockConfigPath]
        } else {
            execProc.command = ["hyprlock"]
        }
        statusMessage = "LOCKING SESSION VIA HYPRLOCK..."
        execProc.running = true
        simulatedActionExecuted("lock")
    }

    function unlock(_password) {
        // Real Linux authentication is delegated strictly to PAM / hyprlock, never QML string check
        return false
    }
}
