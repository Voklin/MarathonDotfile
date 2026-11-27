import QtQuick
import Quickshell
import Quickshell.Io
import "../../ui/logic/DesktopParsing.js" as Parsing

QtObject {
    id: root

    property bool available: false
    property bool loading: true
    property string errorMessage: ""
    property bool connected: false
    property string connectionType: "offline"
    property string ssid: ""
    property string interfaceName: ""
    property int signalStrength: 0
    property bool wifiEnabled: false
    property string ipAddress: ""
    property var savedSsids: []
    property var autoconnectSsids: []
    property var networks: []
    property bool ethernetConnected: false
    property string ethernetName: ""
    property bool wifiConnected: false
    property string wifiSsid: ""
    property int wifiSignal: 0
    property string wifiInterface: ""
    readonly property bool wifiBusy: actionProc.running
    property bool wifiScanning: false
    property string connectingSsid: ""
    property string passwordRequiredSsid: ""

    property string _pendingStdin: ""
    property string _pendingTargetSsid: ""
    property bool _pendingUsedSavedProfile: false
    property string _lastActionStderr: ""
    property bool _manualWifiDisconnect: false
    property var _autoTriedSsids: ({})

    readonly property string _xdgConfigHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")

    function _scriptPath(name) {
        var resolved = Qt.resolvedUrl("../../scripts/" + name).toString()
        if (resolved.indexOf("file://") === 0) return decodeURIComponent(resolved.slice(7))
        var sp = Quickshell.shellPath("scripts/" + name)
        if (sp && sp.length > 0) return sp
        return root._xdgConfigHome + "/quickshell/scripts/" + name
    }

    function _rebuildNetworkSavedFlags() {
        if (!networks || networks.length === 0) return
        var map = {}
        for (var j = 0; j < savedSsids.length; ++j) map[savedSsids[j]] = true
        var autoMap = {}
        for (var k = 0; k < autoconnectSsids.length; ++k) autoMap[autoconnectSsids[k]] = true
        var next = []
        for (var i = 0; i < networks.length; ++i) {
            var n = networks[i]
            next.push({
                ssid: n.ssid,
                signalStrength: n.signalStrength,
                secured: n.secured,
                connected: n.connected,
                saved: map[n.ssid] === true,
                autoconnect: autoMap[n.ssid] === true
            })
        }
        networks = next
    }

    property Timer autoConnectTimer: Timer {
        interval: 1200
        repeat: false
        onTriggered: root._maybeAutoConnectWifi()
    }

    function _maybeAutoConnectWifi() {
        if (!available || !wifiEnabled || wifiConnected || actionProc.running) return
        if (_manualWifiDisconnect || passwordRequiredSsid !== "" || loading) return
        if (!networks || networks.length === 0) return

        var autoMap = {}
        for (var a = 0; a < autoconnectSsids.length; ++a) autoMap[autoconnectSsids[a]] = true

        var best = null
        for (var i = 0; i < networks.length; ++i) {
            var n = networks[i]
            if (!n || !n.ssid) continue
            if (autoMap[n.ssid] !== true) continue
            if (root._autoTriedSsids[n.ssid] === true) continue
            if (!best || n.signalStrength > best.signalStrength) {
                best = n
            }
        }
        if (best) {
            var tried = Object.assign({}, root._autoTriedSsids)
            tried[best.ssid] = true
            root._autoTriedSsids = tried
            root.connectNetwork(best.ssid)
        }
    }

    property Process monitorProc: Process {
        id: nmMonitor
        environment: ({ LC_ALL: "C", LANG: "C" })
        command: ["nmcli", "monitor"]
        running: true
        stdout: SplitParser {
            onRead: function(_line) {
                root.refreshState()
            }
        }
        onExited: function(code, _status) {
            if (code !== 0 && !statusProc.running) {
                root.loading = false
            }
        }
    }

    property Process radioProc: Process {
        id: nmRadio
        environment: ({ LC_ALL: "C", LANG: "C" })
        command: ["nmcli", "radio", "wifi"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var out = (text || "").trim().toLowerCase()
                if (out === "enabled" || out === "включено" || out === "disabled" || out === "выключено") {
                    root.wifiEnabled = (out === "enabled" || out === "включено")
                }
            }
        }
        onExited: function(code, _status) {
            if (code !== 0) {
                root.wifiEnabled = false
            }
        }
    }

    property Process savedProfilesProc: Process {
        environment: ({ LC_ALL: "C", LANG: "C" })
        command: ["nmcli", "-t", "-f", "NAME,TYPE,AUTOCONNECT", "connection", "show"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = (text || "").trim().split("\n")
                var saved = []
                var autoList = []
                for (var i = 0; i < lines.length; ++i) {
                    if (!lines[i]) continue
                    var parts = Parsing.terseFields(lines[i])
                    if (parts.length < 3) continue
                    var autoRaw = parts[parts.length - 1].toLowerCase()
                    var ctype = parts[parts.length - 2]
                    if (ctype === "802-11-wireless") {
                        var cname = parts.slice(0, parts.length - 2).join(":")
                        if (cname) {
                            saved.push(cname)
                            if (autoRaw === "yes" || autoRaw === "да" || autoRaw === "true") {
                                autoList.push(cname)
                            }
                        }
                    }
                }
                root.savedSsids = saved
                root.autoconnectSsids = autoList
                root._rebuildNetworkSavedFlags()
                if (root.wifiEnabled && !root.wifiConnected && !root._manualWifiDisconnect) {
                    root.autoConnectTimer.restart()
                }
            }
        }
    }

    property Process statusProc: Process {
        id: nmStatus
        environment: ({ LC_ALL: "C", LANG: "C" })
        command: ["nmcli", "-t", "-f", "DEVICE,TYPE,STATE,CONNECTION", "device", "status"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = (text || "").trim().split("\n")
                var foundWifi = false
                var foundEth = false
                var ethConnName = ""
                var ethDev = ""
                var wifiConnName = ""
                var wifiDev = ""
                for (var i = 0; i < lines.length; ++i) {
                    var parts = Parsing.terseFields(lines[i])
                    if (parts.length < 4) continue
                    var dev = parts[0]
                    var dtype = parts[1]
                    var state = parts[2].toLowerCase()
                    var isConnected = (state === "connected" || state.indexOf("подключено") === 0)
                    var conn = parts.slice(3).join(":")
                    if (dtype === "wifi" && wifiDev === "") {
                        wifiDev = dev
                    }
                    if (isConnected && dtype === "ethernet" && !foundEth) {
                        foundEth = true
                        ethDev = dev
                        ethConnName = conn || dev
                    }
                    if (isConnected && dtype === "wifi" && !foundWifi) {
                        foundWifi = true
                        wifiDev = dev
                        wifiConnName = conn || dev
                    }
                }
                root.ethernetConnected = foundEth
                root.ethernetName = ethConnName
                root.wifiConnected = foundWifi
                root.wifiInterface = wifiDev
                if (foundWifi) {
                    root.wifiSsid = wifiConnName
                } else {
                    root.wifiSsid = ""
                    root.wifiSignal = 0
                }
                if (foundEth || foundWifi) {
                    root.connected = true
                    root.connectionType = foundEth ? "ethernet" : "wifi"
                    root.interfaceName = foundEth ? ethDev : wifiDev
                    root.ssid = foundWifi ? wifiConnName : ethConnName
                    if (foundEth && !foundWifi) root.signalStrength = 100
                } else {
                    root.connected = false
                    root.connectionType = "offline"
                    root.ssid = ""
                    root.interfaceName = ""
                    root.signalStrength = 0
                }
            }
        }
        onExited: function(code, _status) {
            root.loading = false
            if (code === 0) {
                root.available = true
                if (!wifiListProc.running) wifiListProc.running = true
                if (!savedProfilesProc.running) savedProfilesProc.running = true
            } else {
                root.available = false
                root.errorMessage = "NETWORKMANAGER UNAVAILABLE (EXIT " + code + ")"
            }
        }
    }

    property Process wifiListProc: Process {
        environment: ({ LC_ALL: "C", LANG: "C" })
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = (text || "").trim().split("\n")
                var savedMap = {}
                for (var s = 0; s < root.savedSsids.length; ++s) savedMap[root.savedSsids[s]] = true
                var autoMap = {}
                for (var a = 0; a < root.autoconnectSsids.length; ++a) autoMap[root.autoconnectSsids[a]] = true
                var list = []
                var seen = {}
                for (var i = 0; i < lines.length; ++i) {
                    if (!lines[i]) continue
                    var parts = Parsing.terseFields(lines[i])
                    if (parts.length < 4) continue
                    var inUse = (parts[0] === "*")
                    var sname = parts[1]
                    if (!sname || seen[sname]) continue
                    seen[sname] = true
                    var sig = parseInt(parts[2], 10)
                    if (isNaN(sig)) sig = 0
                    var sec = parts[3] !== "" && parts[3] !== "--"
                    if (inUse) {
                        root.signalStrength = sig
                        root.ssid = sname
                        root.wifiSsid = sname
                        root.wifiSignal = sig
                    }
                    list.push({
                        ssid: sname,
                        signalStrength: sig,
                        secured: sec,
                        connected: inUse,
                        saved: savedMap[sname] === true,
                        autoconnect: autoMap[sname] === true
                    })
                }
                root.networks = list
                if (root.wifiEnabled && !root.wifiConnected && !root._manualWifiDisconnect) {
                    root.autoConnectTimer.restart()
                }
            }
        }
    }

    property Process scanProc: Process {
        environment: ({ LC_ALL: "C", LANG: "C" })
        command: ["nmcli", "device", "wifi", "rescan"]
        running: false
        onExited: function(_code, _status) {
            root.wifiScanning = false
            if (!savedProfilesProc.running) savedProfilesProc.running = true
            if (!wifiListProc.running) wifiListProc.running = true
        }
    }

    property Process actionProc: Process {
        environment: ({ LC_ALL: "C", LANG: "C" })
        stdinEnabled: true
        running: false
        stderr: StdioCollector {
            onStreamFinished: {
                root._lastActionStderr = (text || "").trim()
            }
        }
        onStarted: {
            if (root._pendingStdin !== "") {
                actionProc.write(root._pendingStdin)
                root._pendingStdin = ""
            }
        }
        onExited: function(code, _status) {
            root.actionTimeout.stop()
            root._pendingStdin = ""
            var target = root._pendingTargetSsid
            var usedSaved = root._pendingUsedSavedProfile
            root._pendingTargetSsid = ""
            root._pendingUsedSavedProfile = false
            root.connectingSsid = ""

            if (code !== 0) {
                var errLower = root._lastActionStderr.toLowerCase()
                var needsPassword = errLower.indexOf("secrets") !== -1
                    || errLower.indexOf("password") !== -1
                    || errLower.indexOf("psk") !== -1
                    || errLower.indexOf("802-11-wireless-security") !== -1
                    || errLower.indexOf("no network with ssid") !== -1
                    || usedSaved
                if (target !== "" && needsPassword) {
                    root.passwordRequiredSsid = target
                    if (errLower.indexOf("secrets") !== -1 || errLower.indexOf("password") !== -1) {
                        root.errorMessage = "AUTHENTICATION FAILED // CHECK PASSWORD"
                    } else if (errLower.indexOf("not found") !== -1 || errLower.indexOf("no network") !== -1) {
                        root.errorMessage = "NETWORK NOT FOUND // CHECK SSID"
                    } else {
                        root.errorMessage = "CONNECTION FAILED // RE-ENTER PASSWORD"
                    }
                } else {
                    root.errorMessage = root._lastActionStderr !== ""
                        ? root._lastActionStderr.split("\n")[0].toUpperCase()
                        : ("NETWORK CMD FAILED (EXIT " + code + ")")
                }
            } else {
                root.errorMessage = ""
                root.passwordRequiredSsid = ""
            }
            root._lastActionStderr = ""
            root.refreshState()
        }
    }

    property Timer actionTimeout: Timer {
        interval: 20000
        repeat: false
        onTriggered: {
            if (root.actionProc.running) {
                root.actionProc.running = false
                root._pendingStdin = ""
                root._pendingTargetSsid = ""
                root._pendingUsedSavedProfile = false
                root.connectingSsid = ""
                root.errorMessage = "NETWORK CMD TIMEOUT"
            }
        }
    }

    function refreshState() {
        if (!statusProc.running) statusProc.running = true
        if (!radioProc.running) radioProc.running = true
        if (!savedProfilesProc.running) savedProfilesProc.running = true
    }

    function clearError() {
        errorMessage = ""
        passwordRequiredSsid = ""
    }

    function cancelPasswordPrompt() {
        passwordRequiredSsid = ""
        errorMessage = ""
    }

    function scanWifi() {
        if (!available || !wifiEnabled) return
        errorMessage = ""
        _manualWifiDisconnect = false
        _autoTriedSsids = ({})
        wifiScanning = true
        if (!scanProc.running) scanProc.running = true
    }

    function runAction(args) {
        if (!available || actionProc.running) return
        root.errorMessage = ""
        root._lastActionStderr = ""
        root._pendingStdin = ""
        root._pendingTargetSsid = ""
        root._pendingUsedSavedProfile = false
        actionProc.command = args
        actionProc.running = true
        actionTimeout.restart()
    }

    function toggleWifi() {
        if (!available) return
        passwordRequiredSsid = ""
        connectingSsid = ""
        _manualWifiDisconnect = false
        _autoTriedSsids = ({})
        runAction(["nmcli", "radio", "wifi", wifiEnabled ? "off" : "on"])
    }

    function connectNetwork(targetSsid, password, hidden) {
        if (!available || !wifiEnabled || !targetSsid || actionProc.running) return
        _manualWifiDisconnect = false
        var cleanSsid = String(targetSsid)
        var pass = (password !== undefined && password !== null) ? String(password) : ""
        var isHidden = (hidden === true)

        var net = null
        for (var i = 0; i < networks.length; ++i) {
            if (networks[i].ssid === cleanSsid) {
                net = networks[i]
                break
            }
        }
        var isSaved = savedSsids.indexOf(cleanSsid) !== -1

        // 1. Open visible network without password -> direct nmcli connect
        if (net && !net.secured && !isHidden && pass === "") {
            root.passwordRequiredSsid = ""
            root.connectingSsid = cleanSsid
            runAction(["nmcli", "device", "wifi", "connect", cleanSsid])
            root._pendingTargetSsid = cleanSsid
            return
        }

        // 2. Saved secured network without new password -> try existing NM profile
        if (isSaved && pass === "" && !isHidden) {
            root.errorMessage = ""
            root._lastActionStderr = ""
            root._pendingStdin = ""
            root._pendingTargetSsid = cleanSsid
            root._pendingUsedSavedProfile = true
            root.connectingSsid = cleanSsid
            actionProc.command = ["nmcli", "connection", "up", "id", cleanSsid]
            actionProc.running = true
            actionTimeout.restart()
            return
        }

        // 3. Secured network without saved profile & no password yet -> prompt inline
        if (pass === "" && !isHidden) {
            root.passwordRequiredSsid = cleanSsid
            root.errorMessage = ""
            return
        }

        // 4. Password supplied (or hidden network) -> pass passphrase via stdin to wifi-ctl.sh
        var args = ["bash", root._scriptPath("wifi-ctl.sh"), "connect", "--ssid", cleanSsid]
        if (wifiInterface !== "") {
            args.push("--ifname", wifiInterface)
        }
        if (isHidden) {
            args.push("--hidden")
        }
        root.errorMessage = ""
        root._lastActionStderr = ""
        root._pendingTargetSsid = cleanSsid
        root._pendingUsedSavedProfile = false
        root._pendingStdin = pass + "\n"
        root.connectingSsid = cleanSsid
        actionProc.command = args
        actionProc.running = true
        actionTimeout.restart()
    }

    function setNetworkAutoconnect(targetSsid, enabled) {
        if (!available || !targetSsid || actionProc.running) return
        var cleanSsid = String(targetSsid)
        var flag = (enabled === true) ? "yes" : "no"
        runAction(["bash", root._scriptPath("wifi-ctl.sh"), "autoconnect", "--ssid", cleanSsid, "--enabled", flag])
    }

    function forgetNetwork(targetSsid) {
        if (!available || !targetSsid || actionProc.running) return
        var cleanSsid = String(targetSsid)
        if (passwordRequiredSsid === cleanSsid) passwordRequiredSsid = ""
        runAction(["bash", root._scriptPath("wifi-ctl.sh"), "forget", "--ssid", cleanSsid])
    }

    property Process ipProc: Process {
        environment: ({ LC_ALL: "C", LANG: "C" })
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var first = (text || "").trim().split("\n")[0] || ""
                root.ipAddress = first.split("/")[0]
            }
        }
        onExited: function(code, _status) { if (code !== 0) root.ipAddress = "" }
    }
    onInterfaceNameChanged: {
        if (!interfaceName) { ipAddress = ""; return }
        ipProc.command = ["nmcli", "-g", "IP4.ADDRESS", "device", "show", String(interfaceName)]
        if (!ipProc.running) ipProc.running = true
    }

    property Process managerProc: Process {
        command: ["nm-connection-editor"]
        onExited: function(code, _status) {
            if (code !== 0) root.errorMessage = "INSTALL network-manager-applet FOR NETWORK SETTINGS"
            root.refreshState()
        }
    }
    function openManager() {
        if (!managerProc.running) managerProc.running = true
    }

    function disconnect() {
        if (!available || !interfaceName) return
        runAction(["nmcli", "device", "disconnect", String(interfaceName)])
    }

    function disconnectWifi() {
        if (!available || !wifiInterface) return
        _manualWifiDisconnect = true
        runAction(["nmcli", "device", "disconnect", String(wifiInterface)])
    }
}
