import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../../ui/logic/HyprLua.js" as HyprLua
import "../../ui/logic/DesktopParsing.js" as DesktopParsing

QtObject {
    id: root

    readonly property var toplevel: Hyprland.activeToplevel
    readonly property bool available: Hyprland.workspaces !== null
    property bool loading: false
    property string errorMessage: available ? "" : "HYPRLAND TOPLEVEL UNAVAILABLE"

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

    readonly property string title: (toplevel && toplevel.title && toplevel.title !== "")
        ? toplevel.title
        : "IDLE // EMPTY WORKSPACE"
    readonly property string appId: {
        if (!toplevel) return "hyprland.empty"
        var ipc = toplevel.lastIpcObject
        if (ipc && (ipc["class"] || ipc.initialClass)) {
            return String(ipc["class"] || ipc.initialClass)
        }
        if (toplevel.wayland && toplevel.wayland.appId) {
            return String(toplevel.wayland.appId)
        }
        return "client"
    }
    readonly property bool fullscreen: {
        if (!toplevel || !toplevel.lastIpcObject) return false
        return DesktopParsing.isHyprFullscreen(toplevel.lastIpcObject.fullscreen)
    }
    readonly property bool floating: {
        if (!toplevel || !toplevel.lastIpcObject) return false
        return toplevel.lastIpcObject.floating === true
    }
    readonly property string monitor: (toplevel && toplevel.monitor && toplevel.monitor.name)
        ? toplevel.monitor.name
        : (Hyprland.focusedMonitor ? (Hyprland.focusedMonitor.name || "") : "")

    function _resolveAppIcon(appId) {
        var raw = String(appId || "").trim()
        if (raw === "") return ""
        var candidates = [raw, raw.toLowerCase()]
        var parts = raw.split(".")
        if (parts.length > 1) {
            var tail = String(parts[parts.length - 1] || "").trim()
            if (tail !== "") {
                candidates.push(tail)
                candidates.push(tail.toLowerCase())
            }
        }
        for (var i = 0; i < candidates.length; ++i) {
            var c = candidates[i]
            if (typeof DesktopEntries !== "undefined" && DesktopEntries && typeof DesktopEntries.byId === "function") {
                var de = DesktopEntries.byId(c)
                if (de && de.icon) {
                    var dePath = String(Quickshell.iconPath(String(de.icon), true) || "")
                    if (dePath !== "") return dePath
                }
            }
            var directPath = String(Quickshell.iconPath(c, true) || "")
            if (directPath !== "") return directPath
        }
        return ""
    }

    readonly property var windowList: {
        var out = []
        if (!Hyprland.toplevels || !Hyprland.toplevels.values) return out
        var raw = Hyprland.toplevels.values
        var activeAddr = toplevel ? String(toplevel.address || "") : ""
        for (var i = 0; i < raw.length; ++i) {
            var tl = raw[i]
            if (!tl) continue
            var ipc = tl.lastIpcObject || ({})
            if (ipc.mapped === false) continue
            var addr = String(tl.address || ipc.address || "")
            if (addr === "") continue
            if (addr.indexOf("0x") !== 0 && /^[0-9a-fA-F]+$/.test(addr)) {
                addr = "0x" + addr
            }
            var app = ""
            if (ipc["class"] || ipc.initialClass) app = String(ipc["class"] || ipc.initialClass)
            else if (tl.wayland && tl.wayland.appId) app = String(tl.wayland.appId)
            else app = "client"

            var wsObj = ipc.workspace || null
            var wsId = (tl.workspace && tl.workspace.id) ? Number(tl.workspace.id)
                : ((wsObj && wsObj.id !== undefined) ? Number(wsObj.id) : 1)
            var wsName = (wsId >= 1 && wsId < 10) ? ("0" + wsId)
                : ((tl.workspace && tl.workspace.name) ? String(tl.workspace.name)
                : ((wsObj && wsObj.name) ? String(wsObj.name) : String(wsId)))
            var monName = (tl.monitor && tl.monitor.name) ? String(tl.monitor.name) : ""
            var isFs = DesktopParsing.isHyprFullscreen(ipc.fullscreen)
            var isFlt = (ipc.floating === true)
            var isAct = (tl.activated === true) || (activeAddr !== "" && addr === activeAddr)
            var hist = (ipc.focusHistoryID !== undefined && !isNaN(Number(ipc.focusHistoryID)))
                ? Number(ipc.focusHistoryID)
                : (isAct ? 0 : (1000 + i))

            out.push({
                address: addr,
                title: (tl.title && tl.title !== "") ? String(tl.title) : app,
                appId: app,
                iconSource: root._resolveAppIcon(app),
                workspaceId: wsId,
                workspaceName: wsName,
                monitor: monName,
                floating: isFlt,
                fullscreen: isFs,
                active: isAct,
                urgent: tl.urgent === true,
                focusHistoryID: isAct ? -1 : hist,
                captureSource: tl.wayland || null
            })
        }
        out.sort(function(a, b) {
            if (a.focusHistoryID !== b.focusHistoryID) return a.focusHistoryID - b.focusHistoryID
            return a.workspaceId - b.workspaceId
        })
        return out
    }

    property Connections hyprEvents: Connections {
        target: Hyprland
        function onUsingLuaChanged() {
            if (Hyprland.usingLua) root._luaLatched = true
        }
        function onRawEvent(event) {
            if (!event || !event.name) return
            var n = event.name
            if (n === "activewindow" || n === "windowtitle" || n === "fullscreen"
                || n === "changefloatingmode" || n === "openwindow"
                || n === "closewindow" || n === "movewindow" || n === "urgent") {
                Hyprland.refreshToplevels()
                Hyprland.refreshWorkspaces()
            }
        }
    }

    function refreshWindows() {
        if (!available) return
        Hyprland.refreshToplevels()
        Hyprland.refreshWorkspaces()
    }

    function resetSubmap() {
        if (!available) return
        Hyprland.dispatch(HyprLua.dispatchExpr(root._useLua, "submap", "reset"))
    }

    function focusWindow(address) {
        if (!available || !address) return
        var addr = String(address)
        if (addr.indexOf("0x") !== 0 && /^[0-9a-fA-F]+$/.test(addr)) addr = "0x" + addr
        Hyprland.dispatch(HyprLua.dispatchExpr(root._useLua, "focuswindow", "address:" + addr))
        Hyprland.dispatch(HyprLua.dispatchExpr(root._useLua, "bringactivetotop", ""))
        resetSubmap()
        refreshWindows()
    }

    function toggleWindowFloating(address) {
        if (!available) return
        if (address && String(address) !== "") {
            var addr = String(address)
            if (addr.indexOf("0x") !== 0 && /^[0-9a-fA-F]+$/.test(addr)) addr = "0x" + addr
            Hyprland.dispatch(HyprLua.dispatchExpr(root._useLua, "focuswindow", "address:" + addr))
        }
        Hyprland.dispatch(HyprLua.dispatchExpr(root._useLua, "togglefloating", ""))
        refreshWindows()
    }

    function closeWindow(address) {
        if (!available) return
        if (address && String(address) !== "") {
            var addr = String(address)
            if (addr.indexOf("0x") !== 0 && /^[0-9a-fA-F]+$/.test(addr)) addr = "0x" + addr
            Hyprland.dispatch(HyprLua.dispatchExpr(root._useLua, "closewindow", "address:" + addr))
        } else {
            Hyprland.dispatch(HyprLua.dispatchExpr(root._useLua, "killactive", ""))
        }
        refreshWindows()
    }

    function toggleFloating() {
        toggleWindowFloating("")
    }

    function toggleFullscreen() {
        if (!available) return
        Hyprland.dispatch(HyprLua.dispatchExpr(root._useLua, "fullscreen", "0"))
    }

    function closeActive() {
        closeWindow("")
    }
}
