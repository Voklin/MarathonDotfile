import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import "../../ui/tokens"
import "../../ui/logic/DesktopParsing.js" as Parsing
import "../../ui/logic/HyprLua.js" as HyprLua

QtObject {
    id: root

    readonly property string _xdgConfigHome: {
        var xdg = Quickshell.env("XDG_CONFIG_HOME")
        if (xdg && String(xdg) !== "") return String(xdg)
        var home = Quickshell.env("HOME")
        return (home && String(home) !== "" ? String(home) : "/tmp") + "/.config"
    }
    readonly property string _homeDir: {
        var home = Quickshell.env("HOME")
        return (home && String(home) !== "") ? String(home) : "/tmp"
    }
    readonly property string _quickshellRoot: _xdgConfigHome + "/quickshell"
    readonly property string _screenshotDir: _homeDir + "/Pictures/Screenshots"

    property bool available: true
    property bool loading: false
    property string errorMessage: ""
    property string statusNote: "UTILITIES ADAPTER READY"

    // Probed Linux utility flags
    property bool clipboardAvailable: false
    property string clipboardError: ""
    property var clipboardItems: []
    property string lastCopiedText: ""
    property var _pinnedIds: []

    property bool captureAvailable: false
    property bool pickerAvailable: false
    property bool _hasSatty: false
    property bool _hasSlurp: false
    property bool _hasWlCopy: false
    property bool captureBusy: false
    property string lastCapturePath: ""
    property string lastPickedColor: ""
    property var recentCaptures: []

    property bool monitorAvailable: true
    property bool monitorActive: false
    property bool autoRefresh: true
    property string currentUser: Quickshell.env("USER") || ""
    property real cpuUsage: 0.0
    property int cpuTempC: 0
    property real ramUsedGib: 0.0
    property real ramTotalGib: 0.0
    property real swapUsedGib: 0.0
    property real swapTotalGib: 0.0
    property int diskUsedPct: 0
    property string diskSummary: "--"
    property string loadAvg: "--"
    property int totalProcessCount: 0
    property int runningProcessCount: 0
    property var cpuHistory: []
    property var ramHistory: []
    property real gpuUsage: 0.0
    property var gpuHistory: []
    property var gpus: []
    property var processes: []
    property var _gpuHistMap: ({})
    property string _lastSignalName: "TERM"

    property real _prevCpuTotal: 0
    property real _prevCpuIdle: 0
    property real _prevProcTotalCpu: 0
    property var _prevProcTicks: ({})

    // Per-app PipeWire playback streams (keep _streamNodes free of n.properties to avoid PwObjectTracker binding loops)
    readonly property var _streamNodes: {
        var out = []
        if (!Pipewire.nodes || !Pipewire.nodes.values) return out
        var nodes = Pipewire.nodes.values
        for (var i = 0; i < nodes.length; ++i) {
            var n = nodes[i]
            if (!n || !n.isStream || !n.audio || n.isSink) continue
            out.push(n)
        }
        return out
    }

    property PwObjectTracker _streamTracker: PwObjectTracker {
        objects: root._streamNodes
    }

    readonly property var audioStreams: {
        var out = []
        for (var i = 0; i < _streamNodes.length; ++i) {
            var n = _streamNodes[i]
            var props = n.properties || ({})
            var cls = (props["media.class"] !== undefined) ? String(props["media.class"]) : ""
            if (cls !== "" && cls.indexOf("Output/Audio") === -1) continue
            var app = String(props["application.name"] || n.description || n.nickname || n.name || ("Stream " + n.id))
            var media = String(props["media.name"] || "")
            out.push({
                id: String(n.id),
                appName: app,
                mediaTitle: media !== "" ? media : "Audio Stream",
                volume: Math.max(0.0, Math.min(1.0, Number(n.audio.volume || 0.0))),
                muted: n.audio.muted === true
            })
        }
        return out
    }

    property bool nightLightAvailable: false
    property bool nightLightEnabled: false
    property int nightLightTemp: 4200
    property bool gameModeEnabled: false

    property bool _luaLatched: false
    property bool _luaConfigExists: false
    readonly property bool _useLua: Hyprland.usingLua || _luaLatched || _luaConfigExists

    property Process _luaProbe: Process {
        command: ["test", "-f", root._xdgConfigHome + "/hypr/hyprland.lua"]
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

    property Process _nightLightStateProc: Process {
        command: ["pgrep", "-x", "hyprsunset"]
        running: true
        onExited: function(code, _status) {
            if (code === 0) root.nightLightEnabled = true
        }
    }

    property string scratchpadText: ""
    property int pomodoroRemainingSec: 1500
    property int pomodoroTotalSec: 1500
    property bool pomodoroRunning: false
    property string pomodoroMode: "FOCUS"

    property bool _dirReady: false
    property string _cpuTempPath: ""
    property string _pendingCaptureMode: ""
    property bool _pendingAnnotate: false
    property string _deferredCaptureAction: ""
    property bool _deferredCaptureAnnotate: false
    property string _slurpErr: ""
    property string _grimErr: ""
    property string _pendingDecodeAction: ""
    property string _pendingDecodeId: ""

    function _scriptPath(name) {
        var resolved = Qt.resolvedUrl("../../scripts/" + name).toString()
        if (resolved.indexOf("file://") === 0) return decodeURIComponent(resolved.slice(7))
        var sp = Quickshell.shellPath("scripts/" + name)
        if (sp && String(sp) !== "") return String(sp)
        return root._quickshellRoot + "/scripts/" + name
    }

    signal clipboardCopied(string label)
    signal captureCompleted(string mode, string path)
    signal colorPicked(string hexColor)

    property Process _mkdirProc: Process {
        command: ["mkdir", "-p", root._quickshellRoot, root._screenshotDir]
        running: true
        onExited: function(code, _status) {
            root._dirReady = (code === 0)
            _scratchpadFile.reload()
        }
    }

    property Process _tempProbeProc: Process {
        command: ["bash", root._scriptPath("probe-temp-sensor.sh")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var chosen = Parsing.pickCpuThermalPath(text || "")
                if (chosen !== "") {
                    root._cpuTempPath = chosen
                    if (root.monitorActive) root.refreshSystemMetrics()
                }
            }
        }
    }

    // One-shot probe for optional Wayland utilities
    property Process _probeProc: Process {
        command: ["which", "cliphist", "wl-copy", "grim", "slurp", "satty", "hyprpicker", "hyprsunset"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var out = text || ""
                var hasCliphist = out.indexOf("cliphist") !== -1
                root._hasWlCopy = out.indexOf("wl-copy") !== -1
                var hasGrim = out.indexOf("grim") !== -1
                root._hasSlurp = out.indexOf("slurp") !== -1
                root._hasSatty = out.indexOf("satty") !== -1
                root.clipboardAvailable = hasCliphist && root._hasWlCopy
                root.captureAvailable = hasGrim
                root.pickerAvailable = out.indexOf("hyprpicker") !== -1
                root.nightLightAvailable = out.indexOf("hyprsunset") !== -1
                if (!root.clipboardAvailable) {
                    root.clipboardError = "cliphist / wl-clipboard not installed"
                } else {
                    root.refreshClipboard()
                }
            }
        }
        onExited: function(_code, _status) {
            // `which` returns 1 if any binary is absent even while printing found binaries to stdout
        }
    }

    // Scratchpad persistence
    property FileView _scratchpadFile: FileView {
        path: root._quickshellRoot + "/scratchpad.txt"
        atomicWrites: true
        printErrors: false
        onLoaded: {
            root.scratchpadText = _scratchpadFile.text() || ""
        }
    }

    // Clipboard processes
    property Timer _clipRefreshTimer: Timer {
        interval: 120
        repeat: false
        onTriggered: root.refreshClipboard()
    }

    property Process _clipListProc: Process {
        command: ["cliphist", "list"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = (text || "").split("\n")
                var parsed = []
                for (var i = 0; i < lines.length; ++i) {
                    var ln = lines[i]
                    if (!ln) continue
                    var tabIdx = ln.indexOf("\t")
                    if (tabIdx === -1) continue
                    var idStr = ln.slice(0, tabIdx).trim()
                    var prev = ln.slice(tabIdx + 1)
                    var kind = "TEXT"
                    if (prev.indexOf("[[ binary data") === 0) kind = "IMAGE"
                    else if (/^#[0-9A-Fa-f]{6,8}/.test(prev.trim())) kind = "COLOR"
                    else if (/^https?:\/\//i.test(prev.trim())) kind = "URI"
                    parsed.push({
                        id: idStr,
                        seq: parseInt(idStr, 10) || 0,
                        preview: prev.slice(0, 96),
                        text: prev,
                        pinned: root._pinnedIds.indexOf(idStr) !== -1,
                        timestamp: "#" + idStr,
                        charCount: prev.length,
                        kind: kind
                    })
                }
                // Always keep latest copies at the top (highest cliphist sequence ID first)
                parsed.sort(function(a, b) {
                    return b.seq - a.seq
                })
                root.clipboardItems = parsed.slice(0, 40)
                root.clipboardError = ""
            }
        }
    }

    property Process _clipDecodeProc: Process {
        running: false
        onExited: function(code, _status) {
            if (code !== 0) {
                root._pendingDecodeAction = ""
                root.statusNote = "CLIPHIST DECODE EXIT " + code
            }
        }
        onRunningChanged: root._watch("_clipDecodeProc", _clipDecodeProc, 10000)
        stdout: StdioCollector {
            onStreamFinished: {
                var decoded = text || ""
                if (root._pendingDecodeAction === "copy") {
                    root.copyText(decoded)
                }
                root._pendingDecodeAction = ""
            }
        }
    }

    property Process _wlCopyProc: Process {
        running: false
        onRunningChanged: root._watch("_wlCopyProc", _wlCopyProc, 10000)
        onExited: function(code, _status) {
            if (code !== 0) {
                root.statusNote = "WL-COPY EXIT " + code
            } else {
                root._clipRefreshTimer.restart()
            }
        }
    }

    property Process _clipActionProc: Process {
        running: false
        onRunningChanged: root._watch("_clipActionProc", _clipActionProc, 10000)
        onExited: function(code, _status) {
            if (code !== 0) {
                root.statusNote = "CLIPHIST ACTION EXIT " + code
            }
            root.refreshClipboard()
        }
    }

    // Capture & color picker processes
    property Process _slurpProc: Process {
        running: false
        onRunningChanged: root._watch("_slurpProc", _slurpProc, 60000)
        stdout: StdioCollector {
            onStreamFinished: {
                var geom = (text || "").trim()
                var m = /^(-?\d+),(-?\d+)\s+(\d+)x(\d+)$/.exec(geom)
                if (m && parseInt(m[3], 10) > 0 && parseInt(m[4], 10) > 0 && root._pendingCaptureMode === "REGION") {
                    root._launchGrim(["-g", geom], "REGION", root._pendingAnnotate)
                } else if (!root._grimProc.running) {
                    root.captureBusy = false
                    if (geom !== "" && root._pendingCaptureMode === "REGION") {
                        root._pendingCaptureMode = ""
                        root.statusNote = "CAPTURE SELECTION CANCELLED"
                    }
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                var err = (text || "").trim()
                root._slurpErr = err
                if (err !== "" && !root._slurpProc.running && root.statusNote === "CAPTURE SELECTION CANCELLED") {
                    root.statusNote = "SLURP ERROR: " + err.slice(0, 96)
                }
            }
        }
        onExited: function(code, _status) {
            if (code !== 0) {
                root.captureBusy = false
                root._pendingCaptureMode = ""
                if (root.statusNote.indexOf("TIMEOUT:") !== 0) {
                    root.statusNote = root._slurpErr !== ""
                        ? ("SLURP ERROR: " + root._slurpErr.slice(0, 96))
                        : "CAPTURE SELECTION CANCELLED"
                }
            } else if (!root._grimProc.running && !root.captureBusy && root._pendingCaptureMode === "REGION") {
                root._pendingCaptureMode = ""
            }
        }
    }

    property Process _activeWinGeomProc: Process {
        command: ["hyprctl", "activewindow", "-j"]
        running: false
        onRunningChanged: root._watch("_activeWinGeomProc", _activeWinGeomProc, 5000)
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var w = JSON.parse(text || "{}")
                    if (w && w.at && w.size && w.size[0] > 0 && w.size[1] > 0) {
                        var geom = w.at[0] + "," + w.at[1] + " " + w.size[0] + "x" + w.size[1]
                        root._launchGrim(["-g", geom], "WINDOW", root._pendingAnnotate)
                        return
                    }
                } catch (_e) {
                }
                root.captureBusy = false
                root._pendingCaptureMode = ""
                root.statusNote = "NO ACTIVE WINDOW GEOMETRY"
            }
        }
        onExited: function(code, _status) {
            if (code !== 0 && !root._grimProc.running) {
                root.captureBusy = false
                root._pendingCaptureMode = ""
            }
        }
    }

    property Process _grimProc: Process {
        running: false
        onRunningChanged: root._watch("_grimProc", _grimProc, 20000)
        stderr: StdioCollector {
            onStreamFinished: {
                var err = (text || "").trim()
                root._grimErr = err
                if (err !== "" && !root._grimProc.running && root.statusNote.indexOf("GRIM CAPTURE FAILED") === 0) {
                    root.statusNote = "GRIM FAILED: " + err.slice(0, 96)
                }
            }
        }
        onExited: function(code, _status) {
            root.captureBusy = false
            if (code !== 0) {
                root._pendingCaptureMode = ""
                root.statusNote = root._grimErr !== ""
                    ? ("GRIM FAILED: " + root._grimErr.slice(0, 96))
                    : ("GRIM CAPTURE FAILED (EXIT " + code + ")")
                return
            }
            var outPath = root.lastCapturePath
            var mode = root._pendingCaptureMode || "CAPTURE"
            var next = [{
                id: "cap-" + Date.now(),
                name: outPath.split("/").pop(),
                path: outPath,
                mode: mode + (root._pendingAnnotate ? "+SATTY" : ""),
                timestamp: "NOW",
                resolution: "WAYLAND"
            }]
            for (var i = 0; i < root.recentCaptures.length && next.length < 12; ++i) {
                next.push(root.recentCaptures[i])
            }
            root.recentCaptures = next
            root.captureCompleted(mode, outPath)
            if (root._pendingAnnotate && root._hasSatty) {
                _sattyProc.command = ["satty", "--filename", outPath, "--output-filename", outPath, "--copy-command", "wl-copy"]
                _sattyProc.running = true
                root.statusNote = "OPENED SATTY ANNOTATION"
            } else {
                _copyImageProc.command = ["bash", root._scriptPath("copy-image.sh"), outPath]
                _copyImageProc.running = true
                root.statusNote = "CAPTURED " + mode + " -> " + outPath
            }
        }
    }

    property Process _sattyProc: Process {
        running: false
    }

    property Process _copyImageProc: Process {
        running: false
        onExited: function(code, _status) {
            if (code !== 0) {
                root.statusNote = "COPY-IMAGE EXIT " + code
            }
        }
        onRunningChanged: root._watch("_copyImageProc", _copyImageProc, 10000)
    }

    property Process _pickerProc: Process {
        running: false
        onExited: function(code, _status) {
            if (code !== 0) {
                root.statusNote = "COLOR PICK CANCELLED/FAILED (EXIT " + code + ")"
            }
        }
        onRunningChanged: root._watch("_pickerProc", _pickerProc, 60000)
        stdout: StdioCollector {
            onStreamFinished: {
                var picked = (text || "").trim()
                if (picked !== "") {
                    root.lastPickedColor = picked
                    root.statusNote = "COLOR PICKED: " + picked
                    root.colorPicked(picked)
                }
            }
        }
    }

    // Night light & Game Mode
    property Process _nightLightProc: Process {
        running: false
        onExited: function(code, _status) {
            if (root.nightLightEnabled && code !== 0 && code !== 15) {
                root.nightLightEnabled = false
                root.statusNote = "HYPRSUNSET EXIT " + code
            }
        }
    }

    property Process _nightLightKillProc: Process {
        command: ["pkill", "-x", "hyprsunset"]
        running: false
        onRunningChanged: root._watch("_nightLightKillProc", _nightLightKillProc, 5000)
        onExited: function(_code, _status) {
            if (root.nightLightEnabled) {
                _nightLightProc.command = ["hyprsunset", "-t", String(root.nightLightTemp)]
                _nightLightProc.running = true
            }
        }
    }

    property Process _gameModeProc: Process {
        running: false
        onExited: function(code, _status) {
            if (code !== 0) {
                root.statusNote = "HYPRCTL EXIT " + code
            }
        }
        onRunningChanged: root._watch("_gameModeProc", _gameModeProc, 10000)
    }

    // System Monitor readers (ONLY run while monitorActive === true -> zero idle polling)
    property Timer _initialCpuTimer: Timer {
        interval: 250
        repeat: false
        onTriggered: if (root.monitorActive) root.refreshSystemMetrics()
    }

    property Process _sysMetricsProc: Process {
        command: {
            var prog = 'FILENAME=="/proc/stat" && $1=="cpu" { tot=0; for(i=2;i<=NF;i++) tot+=$i; printf "CPU %s %s\\n", tot, $5+$6; nextfile } '
                + 'FILENAME=="/proc/meminfo" { if($1=="MemTotal:") mt=$2; else if($1=="MemAvailable:") ma=$2; else if($1=="SwapTotal:") st=$2; else if($1=="SwapFree:") sf=$2; } '
                + 'FILENAME=="/proc/loadavg" { printf "LOAD %s %s %s\\n", $1, $2, $3; nextfile } '
                + 'NR==FNR && FILENAME!="/proc/stat" && FILENAME!="/proc/meminfo" && FILENAME!="/proc/loadavg" { next } '
                + 'END { printf "MEM %s %s %s %s\\n", mt+0, ma+0, st+0, sf+0 }'
            if (root._cpuTempPath !== "") {
                prog = 'FILENAME==ARGV[4] { printf "TEMP %s\\n", $1; nextfile } ' + prog
                return ["awk", prog, "/proc/stat", "/proc/meminfo", "/proc/loadavg", root._cpuTempPath]
            }
            return ["awk", prog, "/proc/stat", "/proc/meminfo", "/proc/loadavg"]
        }
        running: false
        onRunningChanged: root._watch("_sysMetricsProc", _sysMetricsProc, 5000)
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = (text || "").trim().split("\n")
                for (var i = 0; i < lines.length; ++i) {
                    var parts = lines[i].trim().split(/\s+/)
                    if (parts.length === 0) continue
                    if (parts[0] === "CPU" && parts.length >= 3) {
                        var total = parseInt(parts[1], 10) || 0
                        var idle = parseInt(parts[2], 10) || 0
                        if (root._prevCpuTotal > 0 && total > root._prevCpuTotal) {
                            var dTotal = total - root._prevCpuTotal
                            var dIdle = Math.max(0, idle - root._prevCpuIdle)
                            var nextCpu = Math.max(0.0, Math.min(1.0, (dTotal - dIdle) / dTotal))
                            root.cpuUsage = nextCpu
                            var nextHist = root.cpuHistory.slice(-29)
                            nextHist.push(nextCpu)
                            root.cpuHistory = nextHist
                        } else if (root._prevCpuTotal === 0) {
                            _initialCpuTimer.restart()
                        }
                        root._prevCpuTotal = total
                        root._prevCpuIdle = idle
                    } else if (parts[0] === "MEM" && parts.length >= 5) {
                        var totKb = parseInt(parts[1], 10) || 0
                        var availKb = parseInt(parts[2], 10) || 0
                        var swTotKb = parseInt(parts[3], 10) || 0
                        var swFreeKb = parseInt(parts[4], 10) || 0
                        if (totKb > 0) {
                            var totGib = totKb / (1024 * 1024)
                            var availGib = availKb / (1024 * 1024)
                            root.ramTotalGib = Math.round(totGib * 10) / 10
                            root.ramUsedGib = Math.round(Math.max(0, totGib - availGib) * 10) / 10
                            var ramFrac = Math.min(1.0, Math.max(0.0, (totGib - availGib) / totGib))
                            var nextRamHist = root.ramHistory.slice(-29)
                            nextRamHist.push(ramFrac)
                            root.ramHistory = nextRamHist
                        }
                        var swTot = swTotKb / (1024 * 1024)
                        var swFree = swFreeKb / (1024 * 1024)
                        root.swapTotalGib = Math.round(swTot * 10) / 10
                        root.swapUsedGib = Math.round(Math.max(0, swTot - swFree) * 10) / 10
                    } else if (parts[0] === "LOAD" && parts.length >= 4) {
                        root.loadAvg = parts[1] + " " + parts[2] + " " + parts[3]
                    } else if (parts[0] === "TEMP" && parts.length >= 2) {
                        var rawTemp = parseInt(parts[1], 10) || 0
                        if (rawTemp > 0) {
                            root.cpuTempC = rawTemp > 1000 ? Math.round(rawTemp / 1000) : rawTemp
                        }
                    }
                }
            }
        }
    }

    property Process _dfProc: Process {
        command: ["df", "-kP", "/"]
        running: false
        onRunningChanged: root._watch("_dfProc", _dfProc, 5000)
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = (text || "").trim().split("\n")
                if (lines.length < 2) return
                var cols = lines[1].trim().split(/\s+/)
                if (cols.length >= 5) {
                    var totalK = parseInt(cols[1], 10) || 0
                    var usedK = parseInt(cols[2], 10) || 0
                    var pct = parseInt(cols[4].replace("%", ""), 10) || 0
                    root.diskUsedPct = pct
                    root.diskSummary = Math.round(usedK / (1024 * 1024)) + " / " + Math.round(totalK / (1024 * 1024)) + " GiB (/)"
                }
            }
        }
    }

    property Process _psProc: Process {
        command: ["bash", root._scriptPath("proc-telemetry.sh")]
        running: false
        onRunningChanged: root._watch("_psProc", _psProc, 5000)
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = (text || "").trim().split("\n")
                var totCpu = 0
                var curTicks = ({})
                var rawProcs = []
                for (var i = 0; i < lines.length; ++i) {
                    var rawLine = lines[i]
                    if (rawLine.indexOf("TOT ") === 0) {
                        totCpu = parseFloat(rawLine.slice(4).trim()) || 0
                    } else if (rawLine.indexOf("T ") === 0) {
                        var tParts = rawLine.slice(2).trim().split(/\s+/)
                        if (tParts.length >= 2) {
                            var tPid = parseInt(tParts[0], 10)
                            if (!isNaN(tPid) && tPid > 0) curTicks[tPid] = parseFloat(tParts[1]) || 0
                        }
                    } else if (rawLine.indexOf("P ") === 0) {
                        var line = rawLine.slice(2).trim()
                        if (line === "") continue
                        var m = /^(\d+)\s+(\S+)\s+(\S+)\s+(\d+)\s+([\d.]+)\s+(\d+)\s+(\S+)\s+(\S+)(?:\s+(.*))?$/.exec(line)
                        if (!m) continue
                        var pid = parseInt(m[1], 10)
                        if (isNaN(pid) || pid <= 0) continue
                        var procName = m[8]
                        var fullCmd = (m[9] && m[9].trim() !== "") ? m[9].trim() : procName
                        // Hide the task manager's own transient sampler from the process list
                        if (fullCmd.indexOf("proc-telemetry.sh") !== -1) continue
                        if (procName === "ps" && fullCmd.indexOf("nlwp=,%mem=,rss=") !== -1) continue
                        rawProcs.push({
                            pid: pid,
                            user: m[2],
                            state: m[3].charAt(0),
                            threads: parseInt(m[4], 10) || 1,
                            memPct: parseFloat(m[5]) || 0.0,
                            memMb: Math.round((parseInt(m[6], 10) || 0) / 1024),
                            etime: m[7],
                            name: procName,
                            cmd: fullCmd
                        })
                    }
                }

                var dTotal = (root._prevProcTotalCpu > 0 && totCpu > root._prevProcTotalCpu)
                    ? (totCpu - root._prevProcTotalCpu)
                    : 0
                var prevTicks = root._prevProcTicks || ({})
                var list = []
                var totalCnt = 0
                var runCnt = 0
                for (var j = 0; j < rawProcs.length; ++j) {
                    var p = rawProcs[j]
                    totalCnt += 1
                    if (p.state === "R") runCnt += 1
                    var cpuPct = 0.0
                    if (dTotal > 0 && curTicks[p.pid] !== undefined && prevTicks[p.pid] !== undefined) {
                        var dProc = Math.max(0, curTicks[p.pid] - prevTicks[p.pid])
                        cpuPct = Math.max(0.0, Math.min(100.0, Math.round((dProc / dTotal) * 1000) / 10))
                    }
                    p.cpuPct = cpuPct
                    list.push(p)
                }
                list.sort(function(a, b) {
                    if (a.cpuPct !== b.cpuPct) return b.cpuPct - a.cpuPct
                    return b.memMb - a.memMb
                })
                if (totCpu > 0) {
                    if (root._prevProcTotalCpu === 0) _initialCpuTimer.restart()
                    root._prevProcTotalCpu = totCpu
                    root._prevProcTicks = curTicks
                }
                root.totalProcessCount = totalCnt
                root.runningProcessCount = runCnt
                root.processes = list.slice(0, 150)
            }
        }
    }

    property Process _gpuProc: Process {
        command: ["bash", root._scriptPath("gpu-telemetry.sh")]
        running: false
        onRunningChanged: root._watch("_gpuProc", _gpuProc, 5000)
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = (text || "").trim()
                if (raw === "") return
                try {
                    var parsed = JSON.parse(raw)
                    if (!Array.isArray(parsed)) return
                    var out = []
                    var maxGpu = 0.0
                    var hmap = Object.assign({}, root._gpuHistMap)
                    for (var i = 0; i < parsed.length; ++i) {
                        var g = parsed[i]
                        if (!g || !g.id) continue
                        var pct = Math.max(0, Math.min(100, Number(g.usagePct || 0)))
                        var frac = pct / 100.0
                        if (frac > maxGpu) maxGpu = frac
                        var hist = Array.isArray(hmap[g.id]) ? hmap[g.id].slice(-29) : []
                        hist.push(frac)
                        hmap[g.id] = hist
                        out.push({
                            id: String(g.id),
                            name: String(g.name || "GPU"),
                            vendor: String(g.vendor || "GPU"),
                            usagePct: pct,
                            vramUsedMb: Number(g.vramUsedMb || 0),
                            vramTotalMb: Number(g.vramTotalMb || 0),
                            tempC: Number(g.tempC || 0),
                            history: hist
                        })
                    }
                    root._gpuHistMap = hmap
                    root.gpus = out
                    root.gpuUsage = maxGpu
                    var gHist = root.gpuHistory.slice(-29)
                    gHist.push(maxGpu)
                    root.gpuHistory = gHist
                } catch (_e) {
                }
            }
        }
    }

    property Process _killProc: Process {
        running: false
        onRunningChanged: root._watch("_killProc", _killProc, 5000)
        onExited: function(code, _status) {
            if (code === 0) {
                root.statusNote = "PROCESS SIGNALLED (SIG" + root._lastSignalName + ")"
                root.refreshSystemMetrics()
            } else {
                root.statusNote = "SIGNAL FAILED (EXIT " + code + ")"
            }
        }
    }

    // Watchdog: external commands cannot hang forever; expired processes are terminated.
    property var _deadlines: ({})

    function _watch(key, proc, timeoutMs) {
        var d = _deadlines
        if (proc.running) {
            d[key] = { proc: proc, at: Date.now() + timeoutMs }
        } else {
            delete d[key]
        }
        _deadlines = d
        _watchdog.running = Object.keys(d).length > 0
    }

    property Timer _watchdog: Timer {
        interval: 1000
        repeat: true
        running: false
        onTriggered: {
            var d = root._deadlines
            var now = Date.now()
            for (var k in d) {
                if (d[k].at <= now) {
                    var proc = d[k].proc
                    delete d[k]
                    if (proc.running) {
                        proc.running = false
                        root.statusNote = "TIMEOUT: " + k.replace("_", "").replace("Proc", "").toUpperCase()
                    }
                }
            }
            root._deadlines = d
            running = Object.keys(d).length > 0
        }
    }

    property Timer _monitorTimer: Timer {
        interval: 2000
        repeat: true
        running: root.monitorActive && root.autoRefresh
        onTriggered: root.refreshSystemMetrics()
    }

    property Timer _pomodoroTimer: Timer {
        interval: 1000
        repeat: true
        running: root.pomodoroRunning
        onTriggered: {
            if (root.pomodoroRemainingSec > 1) {
                root.pomodoroRemainingSec -= 1
            } else {
                root.pomodoroRemainingSec = 0
                root.pomodoroRunning = false
                root.statusNote = root.pomodoroMode + " SESSION COMPLETE"
            }
        }
    }

    property Timer _captureDeferTimer: Timer {
        interval: 90
        repeat: false
        onTriggered: root._runDeferredCaptureAction()
    }

    property Timer _pickerDeferTimer: Timer {
        interval: 90
        repeat: false
        onTriggered: {
            root._pickerProc.command = ["bash", root._scriptPath("capture-ctl.sh"), "picker", "-a", "-f", "hex"]
            root._pickerProc.running = true
        }
    }

    function _makeCapturePath(modeLabel) {
        var now = new Date()
        function pad(n) { return n < 10 ? ("0" + n) : String(n) }
        var stamp = now.getFullYear() + pad(now.getMonth() + 1) + pad(now.getDate()) + "-" + pad(now.getHours()) + pad(now.getMinutes()) + pad(now.getSeconds())
        return _screenshotDir + "/marathon-" + modeLabel.toLowerCase() + "-" + stamp + ".png"
    }

    function _launchGrim(extraArgs, modeLabel, annotate) {
        var outPath = _makeCapturePath(modeLabel)
        lastCapturePath = outPath
        _pendingCaptureMode = modeLabel
        _pendingAnnotate = !!annotate
        _grimErr = ""
        captureBusy = true
        var cmd = ["grim"]
        for (var i = 0; i < extraArgs.length; ++i) cmd.push(extraArgs[i])
        cmd.push(outPath)
        _grimProc.command = cmd
        _grimProc.running = true
    }

    function _runDeferredCaptureAction() {
        var action = _deferredCaptureAction
        var annotate = _deferredCaptureAnnotate
        _deferredCaptureAction = ""
        if (action === "REGION") {
            _pendingCaptureMode = "REGION"
            _pendingAnnotate = annotate
            _slurpErr = ""
            var selCol = Tokens.colorHex(Tokens.signal) + "FF"
            var bgCol = Tokens.colorHex(Tokens.background) + "88"
            _slurpProc.command = ["bash", _scriptPath("capture-ctl.sh"), "region", "-c", selCol, "-b", bgCol]
            _slurpProc.running = true
        } else if (action === "WINDOW") {
            _pendingCaptureMode = "WINDOW"
            _pendingAnnotate = annotate
            _activeWinGeomProc.running = true
        } else if (action === "FULLSCREEN") {
            _launchGrim([], "FULLSCREEN", annotate)
        } else {
            captureBusy = false
        }
    }

    function refreshClipboard() {
        if (!clipboardAvailable || _clipListProc.running) return
        _clipListProc.running = true
    }

    function copyText(text) {
        var clean = String(text || "")
        if (clean === "" || !_hasWlCopy) return
        lastCopiedText = clean
        _wlCopyProc.command = ["wl-copy", "--", clean]
        _wlCopyProc.running = true
        statusNote = "COPIED TO CLIPBOARD"
        clipboardCopied(clean.slice(0, 48))
    }

    function copyClipboardItem(id) {
        if (!clipboardAvailable || _clipDecodeProc.running) return
        _pendingDecodeAction = "copy"
        _pendingDecodeId = String(id)
        _clipDecodeProc.command = ["cliphist", "decode", String(id)]
        _clipDecodeProc.running = true
    }

    function togglePinClipboard(id) {
        var sid = String(id)
        var nextPins = _pinnedIds.slice()
        var idx = nextPins.indexOf(sid)
        if (idx === -1) nextPins.push(sid)
        else nextPins.splice(idx, 1)
        _pinnedIds = nextPins.slice(-50)
        _pinStore.set("pinnedIds", _pinnedIds)
        refreshClipboard()
    }

    // A11: clipboard pin ids (cliphist row ids only, max 50) persist; content never does.
    property StateStore _pinStore: StateStore {
        fileName: "clipboard-pins.json"
        onLoaded: {
            var saved = get("pinnedIds", [])
            if (Array.isArray(saved)) root._pinnedIds = saved.map(String).filter(function(s) { return /^[0-9]{1,12}$/.test(s) }).slice(-50)
        }
    }

    function deleteClipboardItem(id) {
        if (!clipboardAvailable) return
        var sid = String(id)
        var preview = ""
        for (var i = 0; i < clipboardItems.length; ++i) {
            if (clipboardItems[i].id === sid) {
                preview = clipboardItems[i].text
                break
            }
        }
        if (preview !== "" && !_clipActionProc.running) {
            _clipActionProc.command = ["cliphist", "delete-query", preview]
            _clipActionProc.running = true
        }
    }

    function clearClipboard() {
        if (!clipboardAvailable || _clipActionProc.running) return
        _clipActionProc.command = ["cliphist", "wipe"]
        _clipActionProc.running = true
        statusNote = "CLIPBOARD HISTORY WIPED"
    }

    function captureRegion(annotate) {
        if (!captureAvailable) {
            statusNote = "GRIM NOT INSTALLED"
            return
        }
        if (!_hasSlurp) {
            statusNote = "SLURP NOT INSTALLED"
            return
        }
        if (captureBusy || _slurpProc.running || _grimProc.running) return
        captureBusy = true
        _deferredCaptureAction = "REGION"
        _deferredCaptureAnnotate = !!annotate
        statusNote = "SELECT REGION..."
        _captureDeferTimer.restart()
    }

    function captureWindow(annotate) {
        if (!captureAvailable) {
            statusNote = "GRIM NOT INSTALLED"
            return
        }
        if (captureBusy || _slurpProc.running || _grimProc.running) return
        captureBusy = true
        _deferredCaptureAction = "WINDOW"
        _deferredCaptureAnnotate = !!annotate
        statusNote = "CAPTURING WINDOW..."
        _captureDeferTimer.restart()
    }

    function captureFullscreen(annotate) {
        if (!captureAvailable) {
            statusNote = "GRIM NOT INSTALLED"
            return
        }
        if (captureBusy || _slurpProc.running || _grimProc.running) return
        captureBusy = true
        _deferredCaptureAction = "FULLSCREEN"
        _deferredCaptureAnnotate = !!annotate
        statusNote = "CAPTURING SCREEN..."
        _captureDeferTimer.restart()
    }

    function pickColor() {
        if (!pickerAvailable || _pickerProc.running || _pickerDeferTimer.running) return
        statusNote = "PICKING COLOR..."
        _pickerDeferTimer.restart()
    }

    function setMonitorActive(active) {
        monitorActive = !!active
        if (monitorActive) refreshSystemMetrics()
    }

    function setAutoRefresh(enabled) {
        autoRefresh = !!enabled
        statusNote = autoRefresh ? "TASK MANAGER LIVE REFRESH" : "TASK MANAGER PAUSED"
    }

    function refreshSystemMetrics() {
        if (!_sysMetricsProc.running) _sysMetricsProc.running = true
        if (!_dfProc.running) _dfProc.running = true
        if (!_psProc.running) _psProc.running = true
        if (!_gpuProc.running) _gpuProc.running = true
    }

    function signalProcess(pid, sig) {
        var num = Math.floor(Number(pid))
        var cleanSig = String(sig || "TERM").toUpperCase()
        if (cleanSig !== "TERM" && cleanSig !== "KILL" && cleanSig !== "STOP" && cleanSig !== "CONT") return
        if (isNaN(num) || num <= 1 || _killProc.running) return
        _lastSignalName = cleanSig
        _killProc.command = ["kill", "-" + cleanSig, String(num)]
        _killProc.running = true
    }

    function killProcess(pid) {
        signalProcess(pid, "TERM")
    }

    function launchExternalMonitor() {
        launchAppCommand("btop")
    }

    function launchAppCommand(cmdName) {
        var clean = String(cmdName || "").trim().toLowerCase()
        var allow = {
            "terminal": "ghostty",
            "files": "dolphin",
            "browser": "firefox",
            "btop": "ghostty --title marathon-btop -e btop",
            "yazi": "ghostty --title marathon-yazi -e yazi",
            "mixer": "pavucontrol"
        }
        var target = allow[clean]
        if (!target) return
        if (Hyprland.workspaces !== null) {
            Hyprland.dispatch(HyprLua.dispatchExpr(root._useLua, "exec", target))
            statusNote = "DISPATCHED: " + clean.toUpperCase()
        }
    }

    function setStreamVolume(id, nextVolume) {
        var clamped = Math.max(0.0, Math.min(1.0, Number(nextVolume)))
        for (var i = 0; i < _streamNodes.length; ++i) {
            if (String(_streamNodes[i].id) === String(id) && _streamNodes[i].audio) {
                _streamNodes[i].audio.volume = clamped
                if (clamped > 0 && _streamNodes[i].audio.muted) _streamNodes[i].audio.muted = false
                return
            }
        }
    }

    function toggleStreamMute(id) {
        for (var i = 0; i < _streamNodes.length; ++i) {
            if (String(_streamNodes[i].id) === String(id) && _streamNodes[i].audio) {
                _streamNodes[i].audio.muted = !_streamNodes[i].audio.muted
                return
            }
        }
    }

    function toggleNightLight() {
        if (!nightLightAvailable) return
        nightLightEnabled = !nightLightEnabled
        if (nightLightEnabled) {
            if (_nightLightProc.running) {
                _nightLightKillProc.running = true
            } else {
                _nightLightProc.command = ["hyprsunset", "-t", String(nightLightTemp)]
                _nightLightProc.running = true
            }
            statusNote = "NIGHT LIGHT ON (" + nightLightTemp + "K)"
        } else {
            _nightLightProc.running = false
            _nightLightKillProc.running = true
            statusNote = "NIGHT LIGHT OFF"
        }
    }

    function setNightLightTemp(kelvin) {
        var k = Math.max(2500, Math.min(6500, Math.round(Number(kelvin))))
        nightLightTemp = k
        if (nightLightEnabled && nightLightAvailable) {
            _nightLightProc.running = false
            _nightLightKillProc.running = true
            statusNote = "NIGHT LIGHT TEMP: " + k + "K"
        }
    }

    function toggleGameMode() {
        gameModeEnabled = !gameModeEnabled
        if (Hyprland.workspaces !== null) {
            if (gameModeEnabled) {
                if (root._useLua) {
                    _gameModeProc.command = [
                        "hyprctl", "eval",
                        HyprLua.configEvalLua({
                            animations: { enabled: false },
                            decoration: { shadow: { enabled: false }, blur: { enabled: false } },
                            general: { gaps_in: 0, gaps_out: 0, border_size: 1 }
                        })
                    ]
                } else {
                    _gameModeProc.command = ["hyprctl", "--batch", "keyword animations:enabled 0 ; keyword decoration:shadow:enabled 0 ; keyword decoration:blur:enabled 0 ; keyword general:gaps_in 0 ; keyword general:gaps_out 0 ; keyword general:border_size 1"]
                }
            } else {
                _gameModeProc.command = ["hyprctl", "reload"]
            }
            _gameModeProc.running = true
        }
        statusNote = gameModeEnabled ? "GAME MODE ARMED" : "GAME MODE DISENGAGED"
    }

    function setScratchpadText(txt) {
        scratchpadText = String(txt || "")
        if (_dirReady) _scratchpadFile.setText(scratchpadText)
    }

    function togglePomodoro() {
        pomodoroRunning = !pomodoroRunning
        statusNote = pomodoroRunning ? (pomodoroMode + " RUNNING") : (pomodoroMode + " PAUSED")
    }

    function resetPomodoro() {
        pomodoroRunning = false
        pomodoroRemainingSec = pomodoroTotalSec
        statusNote = pomodoroMode + " RESET"
    }

    function setPomodoroPreset(minutes, modeLabel) {
        var mins = Math.max(1, Math.min(120, Math.round(Number(minutes))))
        pomodoroRunning = false
        pomodoroTotalSec = mins * 60
        pomodoroRemainingSec = pomodoroTotalSec
        pomodoroMode = String(modeLabel || "FOCUS").toUpperCase()
        statusNote = "PRESET: " + pomodoroMode + " (" + mins + "M)"
    }
}
