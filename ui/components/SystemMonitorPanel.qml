pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../tokens"
import "../animations"

Item {
    id: root

    required property var utilities
    property var audio: null
    property bool open: false
    property bool reducedMotion: false

    signal closeRequested()

    property string activeTab: "processes" // "processes" | "performance" | "audio"
    property string procFilter: ""
    property string procScope: "all"       // "all" | "user" | "active"
    property string sortKey: "cpu"         // "pid" | "name" | "user" | "state" | "cpu" | "mem"
    property bool sortDesc: true
    property int pendingKillPid: -1
    property int pendingForceKillPid: -1
    property int selectedPid: -1

    function toggleSort(key) {
        if (sortKey === key) {
            sortDesc = !sortDesc
        } else {
            sortKey = key
            sortDesc = (key === "cpu" || key === "mem" || key === "pid")
        }
    }

    function sortMarker(key) {
        if (sortKey !== key) return ""
        return sortDesc ? " ▼" : " ▲"
    }

    readonly property var selectedProcess: {
        if (selectedPid <= 0 || !utilities || !utilities.processes) return null
        var list = utilities.processes
        for (var i = 0; i < list.length; ++i) {
            if (list[i].pid === selectedPid) return list[i]
        }
        return null
    }

    readonly property var primaryGpu: {
        if (!utilities || !utilities.gpus || utilities.gpus.length === 0) return null
        var best = utilities.gpus[0]
        for (var i = 1; i < utilities.gpus.length; ++i) {
            if (Number(utilities.gpus[i].usagePct || 0) > Number(best.usagePct || 0)) {
                best = utilities.gpus[i]
            }
        }
        return best
    }

    readonly property real ramFraction: (utilities && utilities.ramTotalGib > 0)
        ? Math.min(1.0, Math.max(0.0, utilities.ramUsedGib / utilities.ramTotalGib))
        : 0.0

    readonly property var filteredProcesses: {
        var list = (utilities && utilities.processes) ? utilities.processes : []
        var q = (procFilter || "").trim().toLowerCase()
        var curUser = (utilities && utilities.currentUser) ? String(utilities.currentUser) : ""
        var out = []
        for (var i = 0; i < list.length; ++i) {
            var p = list[i]
            if (procScope === "user" && curUser !== "" && String(p.user || "") !== curUser) continue
            if (procScope === "active" && !(Number(p.cpuPct || 0) > 0.1 || String(p.state || "") === "R")) continue
            if (q === ""
                || String(p.name || "").toLowerCase().indexOf(q) !== -1
                || String(p.pid || "").indexOf(q) !== -1
                || String(p.user || "").toLowerCase().indexOf(q) !== -1
                || String(p.cmd || "").toLowerCase().indexOf(q) !== -1) {
                out.push(p)
            }
        }
        var k = sortKey
        var desc = sortDesc
        out.sort(function(a, b) {
            var cmp = 0
            if (k === "pid") cmp = Number(a.pid || 0) - Number(b.pid || 0)
            else if (k === "cpu") cmp = Number(a.cpuPct || 0) - Number(b.cpuPct || 0)
            else if (k === "mem") cmp = Number(a.memMb || 0) - Number(b.memMb || 0)
            else if (k === "user") cmp = String(a.user || "").localeCompare(String(b.user || ""))
            else if (k === "state") cmp = String(a.state || "").localeCompare(String(b.state || ""))
            else cmp = String(a.name || "").toLowerCase().localeCompare(String(b.name || "").toLowerCase())
            if (cmp === 0) cmp = Number(a.pid || 0) - Number(b.pid || 0)
            return desc ? -cmp : cmp
        })
        return out
    }

    onOpenChanged: {
        if (utilities) utilities.setMonitorActive(open)
        if (open) {
            pendingKillPid = -1
            pendingForceKillPid = -1
            procSearch.text = ""
            procFilter = ""
            monitorCard.focus = true
            monitorCard.forceActiveFocus()
        } else {
            procSearch.unfocusInput()
            monitorCard.focus = false
            Tokens.dismissInputMethod()
        }
    }

    Keys.onEscapePressed: function(event) {
        if (root.open) {
            root.closeRequested()
            event.accepted = true
        }
    }

    visible: open || monReveal.opacity > 0.01

    Rectangle {
        anchors.fill: parent
        color: Tokens.surfaceOverlay
        opacity: root.open ? 0.68 : 0.0
        Behavior on opacity {
            NumberAnimation { duration: Tokens.motionMs(Tokens.durationPanel, root.reducedMotion) }
        }
        MouseArea {
            anchors.fill: parent
            enabled: root.open
            onClicked: root.closeRequested()
        }
    }

    PanelReveal {
        id: monReveal
        anchors.centerIn: parent
        width: Math.min(Tokens.sysMonWidth, parent.width - Tokens.spaceXl)
        height: Math.min(Tokens.sysMonHeight, parent.height - Tokens.spaceXl)
        shown: root.open
        reducedMotion: root.reducedMotion

        MouseArea { anchors.fill: monitorCard }

        TacticalPanel {
            id: monitorCard
            anchors.fill: parent
            focus: true
            code: "TELEMETRY // TASK MANAGER"
            title: "TASK MANAGER"
            statusText: root.utilities
                ? ("LOAD " + root.utilities.loadAvg.split(" ")[0] + " · " + root.utilities.totalProcessCount + " TASKS")
                : "OFFLINE"
            statusTone: (root.utilities && root.utilities.cpuUsage > 0.85) ? "alert" : "signal"

            // Top 4 Uniform Summary Cards (Click any card -> Performance Graphs)
            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceSm

                // 1. CPU Summary Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: 82
                    color: root.activeTab === "performance" ? Tokens.surfaceElevated : Tokens.surfacePressed
                    border.width: Tokens.borderWidth
                    border.color: (root.utilities && root.utilities.cpuUsage > 0.85) ? Tokens.alert : Tokens.borderStrong
                    clip: true

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeTab = "performance"
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Tokens.spaceXs
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            TacticalIcon { iconName: "cpu"; iconSize: 13; color: Tokens.signal }
                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: "CPU"
                                color: Tokens.muted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontMicro
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            Text {
                                text: root.utilities
                                    ? (Math.round(root.utilities.cpuUsage * 100) + "%" + (root.utilities.cpuTempC > 0 ? (" · " + root.utilities.cpuTempC + "°C") : ""))
                                    : "--"
                                color: (root.utilities && root.utilities.cpuUsage > 0.85) ? Tokens.alert : Tokens.signal
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontLabel
                                font.bold: true
                            }
                        }

                        TacticalAreaGraph {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            values: root.utilities ? root.utilities.cpuHistory : []
                            lineColor: Tokens.signal
                            gridRows: 3
                            gridCols: 5
                        }
                    }
                }

                // 2. RAM Summary Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: 82
                    color: root.activeTab === "performance" ? Tokens.surfaceElevated : Tokens.surfacePressed
                    border.width: Tokens.borderWidth
                    border.color: root.ramFraction > 0.85 ? Tokens.alert : Tokens.borderStrong
                    clip: true

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeTab = "performance"
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Tokens.spaceXs
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: "MEMORY"
                                color: Tokens.muted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontMicro
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            Text {
                                text: root.utilities
                                    ? (root.utilities.ramUsedGib.toFixed(1) + "/" + root.utilities.ramTotalGib.toFixed(0) + "G")
                                    : "--"
                                color: root.ramFraction > 0.85 ? Tokens.alert : Tokens.text
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontLabel
                                font.bold: true
                            }
                        }

                        TacticalAreaGraph {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            values: root.utilities ? root.utilities.ramHistory : []
                            lineColor: Tokens.signalMuted
                            gridRows: 3
                            gridCols: 5
                        }
                    }
                }

                // 3. GPU Summary Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: 82
                    color: root.activeTab === "performance" ? Tokens.surfaceElevated : Tokens.surfacePressed
                    border.width: Tokens.borderWidth
                    border.color: (root.utilities && root.utilities.gpuUsage > 0.85) ? Tokens.alert : Tokens.borderStrong
                    clip: true

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeTab = "performance"
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Tokens.spaceXs
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: (root.utilities && root.utilities.gpus && root.utilities.gpus.length > 1)
                                    ? ("GPUS (" + root.utilities.gpus.length + ")")
                                    : "GPU"
                                color: Tokens.muted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontMicro
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            Text {
                                text: root.primaryGpu
                                    ? (Math.round(root.primaryGpu.usagePct) + "%" + (root.primaryGpu.tempC > 0 ? (" · " + root.primaryGpu.tempC + "°C") : ""))
                                    : "N/A"
                                color: (root.utilities && root.utilities.gpuUsage > 0.85) ? Tokens.alert : Tokens.signal
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontLabel
                                font.bold: true
                            }
                        }

                        TacticalAreaGraph {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            values: root.utilities ? root.utilities.gpuHistory : []
                            lineColor: Tokens.signal
                            gridRows: 3
                            gridCols: 5
                        }
                    }
                }

                // 4. Storage Summary Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: 82
                    color: root.activeTab === "performance" ? Tokens.surfaceElevated : Tokens.surfacePressed
                    border.width: Tokens.borderWidth
                    border.color: (root.utilities && root.utilities.diskUsedPct > 85) ? Tokens.alert : Tokens.borderStrong
                    clip: true

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeTab = "performance"
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Tokens.spaceXs
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: "STORAGE (/)"
                                color: Tokens.muted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontMicro
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            Text {
                                text: root.utilities ? (root.utilities.diskUsedPct + "%") : "--"
                                color: (root.utilities && root.utilities.diskUsedPct > 85) ? Tokens.alert : Tokens.text
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontLabel
                                font.bold: true
                            }
                        }

                        SegmentedMeter {
                            Layout.fillWidth: true
                            value: root.utilities ? (root.utilities.diskUsedPct / 100.0) : 0.0
                            segments: 10
                            tone: (root.utilities && root.utilities.diskUsedPct > 85) ? "alert" : "signal"
                            reducedMotion: root.reducedMotion
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: root.utilities ? root.utilities.diskSummary : "--"
                            color: Tokens.muted
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.fontMicro
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            // Tab Switcher & Control Actions
            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceXs

                TacticalButton {
                    text: "PROCESSES (" + root.filteredProcesses.length + ")"
                    iconName: "cpu"
                    pill: true
                    active: root.activeTab === "processes"
                    variant: active ? "primary" : "default"
                    implicitHeight: Tokens.controlHeightSm
                    reducedMotion: root.reducedMotion
                    onClicked: root.activeTab = "processes"
                }

                TacticalButton {
                    text: "PERFORMANCE"
                    pill: true
                    active: root.activeTab === "performance"
                    variant: active ? "primary" : "default"
                    implicitHeight: Tokens.controlHeightSm
                    reducedMotion: root.reducedMotion
                    onClicked: root.activeTab = "performance"
                }

                TacticalButton {
                    text: "AUDIO (" + (root.utilities && root.utilities.audioStreams ? root.utilities.audioStreams.length : 0) + ")"
                    iconName: "audio"
                    pill: true
                    active: root.activeTab === "audio"
                    variant: active ? "primary" : "default"
                    implicitHeight: Tokens.controlHeightSm
                    reducedMotion: root.reducedMotion
                    onClicked: root.activeTab = "audio"
                }

                Item { Layout.fillWidth: true }

                TacticalButton {
                    text: (root.utilities && !root.utilities.autoRefresh) ? "PAUSED" : "LIVE"
                    active: root.utilities ? root.utilities.autoRefresh : true
                    variant: active ? "primary" : "default"
                    implicitHeight: Tokens.controlHeightSm
                    reducedMotion: root.reducedMotion
                    onClicked: if (root.utilities) root.utilities.setAutoRefresh(!root.utilities.autoRefresh)
                }

                TacticalButton {
                    text: "REFRESH"
                    implicitHeight: Tokens.controlHeightSm
                    reducedMotion: root.reducedMotion
                    onClicked: if (root.utilities) root.utilities.refreshSystemMetrics()
                }

                TacticalButton {
                    text: "BTOP"
                    iconName: "terminal"
                    variant: "primary"
                    implicitHeight: Tokens.controlHeightSm
                    reducedMotion: root.reducedMotion
                    onClicked: {
                        if (root.utilities) root.utilities.launchExternalMonitor()
                        root.closeRequested()
                    }
                }
            }

            // TAB 1: PROCESSES
            ColumnLayout {
                visible: root.activeTab === "processes"
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Tokens.spaceXs

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceXs

                    TacticalTextField {
                        id: procSearch
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        placeholderText: "SEARCH BY PROCESS, PID, USER OR COMMAND..."
                        onTextChanged: {
                            root.procFilter = procSearch.text
                            root.pendingKillPid = -1
                            root.pendingForceKillPid = -1
                        }
                        onEscapePressed: root.closeRequested()
                    }

                    TacticalButton {
                        text: "ALL"
                        active: root.procScope === "all"
                        variant: active ? "primary" : "default"
                        implicitHeight: Tokens.controlHeightSm
                        reducedMotion: root.reducedMotion
                        onClicked: root.procScope = "all"
                    }
                    TacticalButton {
                        text: "USER"
                        active: root.procScope === "user"
                        variant: active ? "primary" : "default"
                        implicitHeight: Tokens.controlHeightSm
                        reducedMotion: root.reducedMotion
                        onClicked: root.procScope = "user"
                    }
                    TacticalButton {
                        text: "ACTIVE"
                        active: root.procScope === "active"
                        variant: active ? "primary" : "default"
                        implicitHeight: Tokens.controlHeightSm
                        reducedMotion: root.reducedMotion
                        onClicked: root.procScope = "active"
                    }
                }

                // Header Columns
                Rectangle {
                    Layout.fillWidth: true
                    height: 28
                    color: Tokens.surfaceElevated
                    border.width: Tokens.borderWidth
                    border.color: Tokens.border
                    clip: true

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Tokens.spaceSm
                        anchors.rightMargin: Tokens.spaceSm
                        spacing: Tokens.spaceSm

                        MouseArea {
                            Layout.preferredWidth: 58
                            Layout.fillHeight: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleSort("pid")
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "PID" + root.sortMarker("pid")
                                color: root.sortKey === "pid" ? Tokens.signal : Tokens.muted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontMicro
                                font.bold: true
                            }
                        }
                        MouseArea {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.fillHeight: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleSort("name")
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                text: "PROCESS" + root.sortMarker("name")
                                color: root.sortKey === "name" ? Tokens.signal : Tokens.muted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontMicro
                                font.bold: true
                                elide: Text.ElideRight
                            }
                        }
                        MouseArea {
                            Layout.preferredWidth: 80
                            Layout.fillHeight: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleSort("user")
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                text: "USER" + root.sortMarker("user")
                                color: root.sortKey === "user" ? Tokens.signal : Tokens.muted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontMicro
                                font.bold: true
                                elide: Text.ElideRight
                            }
                        }
                        MouseArea {
                            Layout.preferredWidth: 34
                            Layout.fillHeight: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleSort("state")
                            Text {
                                anchors.centerIn: parent
                                text: "ST" + root.sortMarker("state")
                                color: root.sortKey === "state" ? Tokens.signal : Tokens.muted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontMicro
                                font.bold: true
                            }
                        }
                        MouseArea {
                            Layout.preferredWidth: 68
                            Layout.fillHeight: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleSort("cpu")
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.right: parent.right
                                text: "CPU" + root.sortMarker("cpu")
                                color: root.sortKey === "cpu" ? Tokens.signal : Tokens.muted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontMicro
                                font.bold: true
                            }
                        }
                        MouseArea {
                            Layout.preferredWidth: 74
                            Layout.fillHeight: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleSort("mem")
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.right: parent.right
                                text: "MEM" + root.sortMarker("mem")
                                color: root.sortKey === "mem" ? Tokens.signal : Tokens.muted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontMicro
                                font.bold: true
                            }
                        }
                        Text {
                            Layout.preferredWidth: 88
                            horizontalAlignment: Text.AlignRight
                            text: "ACTION"
                            color: Tokens.muted
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.fontMicro
                            font.bold: true
                        }
                    }
                }

                ListView {
                    id: procList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    model: root.filteredProcesses
                    clip: true
                    spacing: 3

                    delegate: Rectangle {
                        id: procRow
                        required property var modelData
                        required property int index
                        readonly property bool isArmed: root.pendingKillPid === procRow.modelData.pid
                        readonly property bool isSelected: root.selectedPid === procRow.modelData.pid
                        readonly property string stCode: String(procRow.modelData.state || "S")

                        width: procList.width
                        height: 38
                        clip: true
                        color: procRow.isSelected
                            ? Tokens.surfaceElevated
                            : ((procRow.index % 2 === 0) ? Tokens.background : Tokens.surfaceZebra)
                        border.width: Tokens.borderWidth
                        border.color: procRow.isArmed
                            ? Tokens.alert
                            : (procRow.isSelected ? Tokens.signal : Tokens.borderSubtle)

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedPid = (root.selectedPid === procRow.modelData.pid) ? -1 : procRow.modelData.pid
                                root.pendingForceKillPid = -1
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Tokens.spaceSm
                            anchors.rightMargin: Tokens.spaceSm
                            spacing: Tokens.spaceSm

                            Text {
                                Layout.preferredWidth: 58
                                text: String(procRow.modelData.pid)
                                color: Tokens.muted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontLabel
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: String(procRow.modelData.name)
                                color: procRow.stCode === "T" ? Tokens.warning : Tokens.text
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontLabel
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.preferredWidth: 80
                                text: String(procRow.modelData.user || "--")
                                color: Tokens.muted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontMicro
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.preferredWidth: 34
                                horizontalAlignment: Text.AlignHCenter
                                text: procRow.stCode
                                color: procRow.stCode === "R"
                                    ? Tokens.signal
                                    : (procRow.stCode === "T"
                                        ? Tokens.warning
                                        : (procRow.stCode === "Z" ? Tokens.alert : Tokens.muted))
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontLabel
                                font.bold: procRow.stCode === "R" || procRow.stCode === "T" || procRow.stCode === "Z"
                            }

                            Text {
                                Layout.preferredWidth: 68
                                horizontalAlignment: Text.AlignRight
                                text: Number(procRow.modelData.cpuPct).toFixed(1) + "%"
                                color: procRow.modelData.cpuPct > 25 ? Tokens.warning : Tokens.signal
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontLabel
                                font.bold: true
                            }

                            Text {
                                Layout.preferredWidth: 74
                                horizontalAlignment: Text.AlignRight
                                text: procRow.modelData.memMb + " MB"
                                color: Tokens.text
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontLabel
                            }

                            TacticalButton {
                                text: procRow.isArmed ? "CONFIRM" : "TERM"
                                variant: "danger"
                                implicitWidth: 88
                                implicitHeight: 26
                                reducedMotion: root.reducedMotion
                                onClicked: {
                                    if (!procRow.isArmed) {
                                        root.pendingKillPid = procRow.modelData.pid
                                    } else {
                                        root.pendingKillPid = -1
                                        if (root.utilities) root.utilities.killProcess(procRow.modelData.pid)
                                    }
                                }
                            }
                        }
                    }
                }

                // Selected Process Inspector Bar
                Rectangle {
                    id: inspectorBar
                    visible: root.selectedProcess !== null
                    Layout.fillWidth: true
                    implicitHeight: inspectorRow.implicitHeight + Tokens.spaceSm * 2
                    color: Tokens.surfaceElevated
                    border.width: Tokens.borderWidth
                    border.color: Tokens.signal
                    clip: true

                    RowLayout {
                        id: inspectorRow
                        anchors.fill: parent
                        anchors.margins: Tokens.spaceSm
                        spacing: Tokens.spaceSm

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 2
                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: root.selectedProcess
                                    ? ("PID " + root.selectedProcess.pid
                                       + " // " + String(root.selectedProcess.user || "--").toUpperCase()
                                       + " // STATE:" + String(root.selectedProcess.state || "S")
                                       + " // THR:" + (root.selectedProcess.threads || 1)
                                       + (root.selectedProcess.etime ? (" // UP:" + root.selectedProcess.etime) : ""))
                                    : ""
                                color: Tokens.signal
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontMicro
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: root.selectedProcess ? String(root.selectedProcess.cmd || root.selectedProcess.name || "") : ""
                                color: Tokens.text
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.fontLabel
                                elide: Text.ElideMiddle
                            }
                        }

                        TacticalButton {
                            readonly property bool isStopped: root.selectedProcess && String(root.selectedProcess.state || "") === "T"
                            text: isStopped ? "RESUME" : "PAUSE"
                            implicitHeight: Tokens.controlHeightSm
                            reducedMotion: root.reducedMotion
                            onClicked: {
                                if (root.utilities && root.selectedProcess) {
                                    root.utilities.signalProcess(root.selectedProcess.pid, isStopped ? "CONT" : "STOP")
                                }
                            }
                        }

                        TacticalButton {
                            text: "END (TERM)"
                            variant: "danger"
                            implicitHeight: Tokens.controlHeightSm
                            reducedMotion: root.reducedMotion
                            onClicked: {
                                if (root.utilities && root.selectedProcess) {
                                    root.utilities.signalProcess(root.selectedProcess.pid, "TERM")
                                    root.selectedPid = -1
                                    root.pendingForceKillPid = -1
                                }
                            }
                        }

                        TacticalButton {
                            readonly property bool armedForce: root.selectedProcess && root.pendingForceKillPid === root.selectedProcess.pid
                            text: armedForce ? "CONFIRM -9" : "KILL -9"
                            variant: "danger"
                            active: armedForce
                            implicitHeight: Tokens.controlHeightSm
                            reducedMotion: root.reducedMotion
                            onClicked: {
                                if (!root.selectedProcess) return
                                if (!armedForce) {
                                    root.pendingForceKillPid = root.selectedProcess.pid
                                } else {
                                    var pid = root.selectedProcess.pid
                                    root.pendingForceKillPid = -1
                                    root.selectedPid = -1
                                    if (root.utilities) root.utilities.signalProcess(pid, "KILL")
                                }
                            }
                        }
                    }
                }
            }

            // TAB 2: WINDOWS-STYLE PERFORMANCE GRAPHS (CPU, RAM/SWAP, MULTI-GPU, DISK)
            Flickable {
                visible: root.activeTab === "performance"
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: perfCol.implicitHeight
                clip: true

                ColumnLayout {
                    id: perfCol
                    width: parent.width
                    spacing: Tokens.spaceSm

                    // Row 1: CPU & Memory Detailed Graphs
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceSm

                        // CPU Performance Card
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            implicitHeight: cpuPerfCol.implicitHeight + Tokens.spaceSm * 2
                            color: Tokens.surfacePressed
                            border.width: Tokens.borderWidth
                            border.color: (root.utilities && root.utilities.cpuUsage > 0.85) ? Tokens.alert : Tokens.borderStrong
                            clip: true

                            ColumnLayout {
                                id: cpuPerfCol
                                anchors.fill: parent
                                anchors.margins: Tokens.spaceSm
                                spacing: Tokens.spaceXs

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        text: "CPU UTILIZATION"
                                        color: Tokens.text
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontLabel
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: root.utilities
                                            ? (Math.round(root.utilities.cpuUsage * 100) + "%" + (root.utilities.cpuTempC > 0 ? (" · " + root.utilities.cpuTempC + "°C") : ""))
                                            : "--"
                                        color: (root.utilities && root.utilities.cpuUsage > 0.85) ? Tokens.alert : Tokens.signal
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontTitle
                                        font.bold: true
                                    }
                                }

                                TacticalAreaGraph {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 112
                                    values: root.utilities ? root.utilities.cpuHistory : []
                                    lineColor: Tokens.signal
                                    gridRows: 4
                                    gridCols: 8
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        text: root.utilities ? ("LOAD AVG: " + root.utilities.loadAvg) : "--"
                                        color: Tokens.muted
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontMicro
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: root.utilities
                                            ? ("TASKS: " + root.utilities.totalProcessCount + " · RUN: " + root.utilities.runningProcessCount)
                                            : ""
                                        color: Tokens.muted
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontMicro
                                    }
                                }
                            }
                        }

                        // Memory & Swap Performance Card
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            implicitHeight: memPerfCol.implicitHeight + Tokens.spaceSm * 2
                            color: Tokens.surfacePressed
                            border.width: Tokens.borderWidth
                            border.color: root.ramFraction > 0.85 ? Tokens.alert : Tokens.borderStrong
                            clip: true

                            ColumnLayout {
                                id: memPerfCol
                                anchors.fill: parent
                                anchors.margins: Tokens.spaceSm
                                spacing: Tokens.spaceXs

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        text: "MEMORY & SWAP"
                                        color: Tokens.text
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontLabel
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: Math.round(root.ramFraction * 100) + "%"
                                        color: root.ramFraction > 0.85 ? Tokens.alert : Tokens.signal
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontTitle
                                        font.bold: true
                                    }
                                }

                                TacticalAreaGraph {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 112
                                    values: root.utilities ? root.utilities.ramHistory : []
                                    lineColor: Tokens.signalMuted
                                    gridRows: 4
                                    gridCols: 8
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        text: root.utilities
                                            ? ("RAM: " + root.utilities.ramUsedGib.toFixed(1) + " / " + root.utilities.ramTotalGib.toFixed(1) + " GiB")
                                            : "--"
                                        color: Tokens.muted
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontMicro
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: (root.utilities && root.utilities.swapTotalGib > 0)
                                            ? ("SWAP: " + root.utilities.swapUsedGib.toFixed(1) + "/" + root.utilities.swapTotalGib.toFixed(1) + "G")
                                            : "SWAP: OFF"
                                        color: Tokens.muted
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontMicro
                                    }
                                }
                            }
                        }
                    }

                    // Row 2: GPU Performance Cards (supports multiple GPUs: NVIDIA, AMD, Intel)
                    EmptyState {
                        Layout.fillWidth: true
                        visible: !(root.utilities && root.utilities.gpus && root.utilities.gpus.length > 0)
                        code: "GPU TELEMETRY"
                        title: "NO GPU ADAPTER DETECTED"
                        detail: "WAITING FOR NVIDIA-SMI OR DRM SYSFS METRICS"
                        iconName: "cpu"
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: (root.utilities && root.utilities.gpus && root.utilities.gpus.length > 1) ? 2 : 1
                        columnSpacing: Tokens.spaceSm
                        rowSpacing: Tokens.spaceSm
                        visible: root.utilities && root.utilities.gpus && root.utilities.gpus.length > 0

                        Repeater {
                            model: (root.utilities && root.utilities.gpus) ? root.utilities.gpus.length : 0
                            delegate: Rectangle {
                                id: gpuCard
                                required property int index
                                readonly property var gpuData: (root.utilities && root.utilities.gpus && index < root.utilities.gpus.length)
                                    ? root.utilities.gpus[index]
                                    : ({})
                                readonly property real gpuUtilFrac: Math.max(0.0, Math.min(1.0, Number(gpuCard.gpuData.usagePct || 0) / 100.0))
                                readonly property real vramFrac: (Number(gpuCard.gpuData.vramTotalMb || 0) > 0)
                                    ? Math.min(1.0, Number(gpuCard.gpuData.vramUsedMb || 0) / Number(gpuCard.gpuData.vramTotalMb))
                                    : 0.0

                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                implicitHeight: gpuPerfCol.implicitHeight + Tokens.spaceSm * 2
                                color: Tokens.surfacePressed
                                border.width: Tokens.borderWidth
                                border.color: gpuCard.gpuUtilFrac > 0.85 ? Tokens.alert : Tokens.borderStrong
                                clip: true

                                ColumnLayout {
                                    id: gpuPerfCol
                                    anchors.fill: parent
                                    anchors.margins: Tokens.spaceSm
                                    spacing: Tokens.spaceXs

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Tokens.spaceXs
                                        Text {
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            text: "GPU " + gpuCard.index + " // " + String(gpuCard.gpuData.name || gpuCard.gpuData.vendor || "GPU").toUpperCase()
                                            color: Tokens.text
                                            font.family: Tokens.fontMono
                                            font.pixelSize: Tokens.fontLabel
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: Math.round(Number(gpuCard.gpuData.usagePct || 0)) + "%"
                                                + (Number(gpuCard.gpuData.tempC || 0) > 0 ? (" · " + gpuCard.gpuData.tempC + "°C") : "")
                                            color: gpuCard.gpuUtilFrac > 0.85 ? Tokens.alert : Tokens.signal
                                            font.family: Tokens.fontMono
                                            font.pixelSize: Tokens.fontLabel
                                            font.bold: true
                                        }
                                    }

                                    TacticalAreaGraph {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 96
                                        values: gpuCard.gpuData.history || []
                                        lineColor: Tokens.signal
                                        gridRows: 4
                                        gridCols: 8
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Tokens.spaceSm
                                        Text {
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            text: Number(gpuCard.gpuData.vramTotalMb || 0) > 0
                                                ? ("VRAM: " + gpuCard.gpuData.vramUsedMb + " / " + gpuCard.gpuData.vramTotalMb + " MiB (" + Math.round(gpuCard.vramFrac * 100) + "%)")
                                                : ("VENDOR: " + String(gpuCard.gpuData.vendor || "GPU"))
                                            color: Tokens.muted
                                            font.family: Tokens.fontMono
                                            font.pixelSize: Tokens.fontMicro
                                            elide: Text.ElideRight
                                        }
                                        SegmentedMeter {
                                            visible: Number(gpuCard.gpuData.vramTotalMb || 0) > 0
                                            Layout.preferredWidth: 96
                                            value: gpuCard.vramFrac
                                            segments: 8
                                            tone: gpuCard.vramFrac > 0.85 ? "alert" : "signal"
                                            reducedMotion: root.reducedMotion
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // TAB 3: PER-APPLICATION PIPEWIRE AUDIO MIXER
            ColumnLayout {
                visible: root.activeTab === "audio"
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Tokens.spaceSm

                TacticalSlider {
                    visible: root.audio !== null
                    Layout.fillWidth: true
                    label: (root.audio && root.audio.available) ? ("MASTER // " + root.audio.sinkName) : "MASTER // UNAVAILABLE"
                    iconName: (root.audio && root.audio.muted) ? "audio-muted" : "audio"
                    value: root.audio ? root.audio.volume : 0.0
                    mutedState: root.audio ? root.audio.muted : true
                    enabledState: root.audio ? root.audio.available : false
                    reducedMotion: root.reducedMotion
                    onValueEdited: function(v) { if (root.audio) root.audio.setVolume(v) }
                    onIconClicked: { if (root.audio) root.audio.toggleMute() }
                }

                EmptyState {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: !(root.utilities && root.utilities.audioStreams && root.utilities.audioStreams.length > 0)
                    code: "IDLE STREAMS"
                    title: "NO ACTIVE PER-APP AUDIO STREAMS"
                    detail: "START PLAYBACK IN FIREFOX, SPOTIFY OR MPV TO ADJUST STREAM GAIN"
                    iconName: "audio"
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.utilities && root.utilities.audioStreams && root.utilities.audioStreams.length > 0
                    model: root.utilities ? root.utilities.audioStreams : []
                    clip: true
                    spacing: Tokens.spaceXs

                    delegate: TacticalSlider {
                        id: streamDel
                        required property var modelData
                        width: ListView.view.width
                        label: streamDel.modelData.appName.toUpperCase() + " // " + streamDel.modelData.mediaTitle
                        iconName: streamDel.modelData.muted ? "audio-muted" : "audio"
                        value: streamDel.modelData.volume
                        mutedState: streamDel.modelData.muted
                        reducedMotion: root.reducedMotion
                        onValueEdited: function(v) { if (root.utilities) root.utilities.setStreamVolume(streamDel.modelData.id, v) }
                        onIconClicked: { if (root.utilities) root.utilities.toggleStreamMute(streamDel.modelData.id) }
                    }
                }
            }

            // Footer
            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceSm
                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.utilities && root.utilities.diskSummary !== "--"
                        ? ("DISK /: " + root.utilities.diskSummary + (root.utilities.statusNote !== "" ? (" // " + root.utilities.statusNote) : ""))
                        : (root.utilities ? root.utilities.statusNote : "")
                    color: Tokens.muted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.fontMicro
                    elide: Text.ElideRight
                }
                TacticalButton {
                    text: "CLOSE"
                    implicitHeight: Tokens.controlHeightSm
                    reducedMotion: root.reducedMotion
                    onClicked: root.closeRequested()
                }
            }
        }
    }
}
