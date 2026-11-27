pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../tokens"
import "../animations"

Item {
    id: root

    required property var activeWindow
    property bool open: false
    property bool reducedMotion: false
    property int selectedIndex: 0
    property Component previewDelegate: null

    signal closeRequested(bool cancelled)

    function _shortApp(appId) {
        var s = String(appId || "CLIENT").trim()
        if (s === "") return "CLIENT"
        var parts = s.split(".")
        var tail = parts[parts.length - 1]
        if (tail === "" && parts.length > 1) tail = parts[parts.length - 2]
        return tail.toUpperCase()
    }

    function _glyphForApp(appId) {
        var low = String(appId || "").toLowerCase()
        if (low.indexOf("ghostty") !== -1 || low.indexOf("kitty") !== -1 || low.indexOf("alacritty") !== -1 || low.indexOf("foot") !== -1 || low.indexOf("term") !== -1) {
            return "terminal"
        }
        if (low.indexOf("btop") !== -1 || low.indexOf("htop") !== -1 || low.indexOf("monitor") !== -1) {
            return "cpu"
        }
        if (low.indexOf("calendar") !== -1) return "calendar"
        if (low.indexOf("settings") !== -1) return "settings"
        if (low.indexOf("clip") !== -1) return "clipboard"
        return "grid"
    }

    readonly property var windowList: (activeWindow && activeWindow.windowList) ? activeWindow.windowList : []

    function moveSelection(delta) {
        var len = windowList.length
        if (len <= 0) {
            selectedIndex = 0
            return
        }
        var next = (selectedIndex + delta) % len
        if (next < 0) next += len
        selectedIndex = next
        if (winGrid.visible) {
            winGrid.positionViewAtIndex(next, GridView.Contain)
        }
    }

    function applyPendingSteps(steps) {
        if (activeWindow && typeof activeWindow.refreshWindows === "function") {
            activeWindow.refreshWindows()
        }
        var len = windowList.length
        if (len <= 0) {
            selectedIndex = 0
            return
        }
        var idx = steps % len
        if (idx < 0) idx += len
        selectedIndex = idx
        if (winGrid.visible) {
            winGrid.positionViewAtIndex(idx, GridView.Contain)
        }
    }

    function stepNext(delta) {
        if (!open) {
            applyPendingSteps(delta)
        } else {
            if (activeWindow && typeof activeWindow.refreshWindows === "function") {
                activeWindow.refreshWindows()
            }
            moveSelection(delta)
        }
    }

    function commitSelection() {
        const list = windowList
        if (list.length > 0 && selectedIndex >= 0 && selectedIndex < list.length) {
            const target = list[selectedIndex]
            if (activeWindow) {
                activeWindow.focusWindow(target.address)
            }
            closeRequested(false)
            return
        }
        cancel()
    }

    function activateWindowAt(idx) {
        if (idx < 0 || idx >= windowList.length) return
        selectedIndex = idx
        commitSelection()
    }

    function cancel() {
        if (activeWindow && typeof activeWindow.resetSubmap === "function") {
            activeWindow.resetSubmap()
        }
        closeRequested(true)
    }

    onWindowListChanged: {
        if (windowList.length === 0) {
            selectedIndex = 0
        } else if (selectedIndex >= windowList.length) {
            selectedIndex = windowList.length - 1
        }
    }

    onOpenChanged: {
        if (open) {
            if (activeWindow && typeof activeWindow.refreshWindows === "function") {
                activeWindow.refreshWindows()
            }
        }
    }

    Keys.onPressed: function(event) {
        if (!root.open) return
        if (event.key === Qt.Key_Escape) {
            root.cancel()
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.commitSelection()
            event.accepted = true
        } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
            root.moveSelection(1)
            event.accepted = true
        } else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
            root.moveSelection(-1)
            event.accepted = true
        } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
            root.activateWindowAt(event.key - Qt.Key_1)
            event.accepted = true
        }
    }

    visible: open || revealBox.opacity > 0.01

    Rectangle {
        anchors.fill: parent
        color: Tokens.surfaceOverlay
        opacity: root.open ? 0.72 : 0.0
        Behavior on opacity {
            NumberAnimation { duration: Tokens.motionMs(Tokens.durationFast, root.reducedMotion) }
        }
        MouseArea {
            anchors.fill: parent
            enabled: root.open
            onClicked: root.cancel()
        }
    }

    PanelReveal {
        id: revealBox
        anchors.centerIn: parent
        readonly property int colsAltTab: Math.max(1, Math.min(4, Math.max(1, root.windowList.length)))
        readonly property int targetWidth: Math.min(Tokens.switcherWidth, Math.max(600, colsAltTab * 268 + Tokens.spaceLg * 2))
        readonly property int altRows: Math.max(1, Math.ceil(Math.max(1, root.windowList.length) / 4))
        readonly property int targetHeight: Math.min(Tokens.switcherHeight, Math.max(336, Math.min(2, altRows) * 224 + 116))
        width: targetWidth
        height: targetHeight
        shown: root.open
        reducedMotion: root.reducedMotion

        MouseArea { anchors.fill: switcherCard }

        TacticalPanel {
            id: switcherCard
            anchors.fill: parent
            code: "SWITCHER // ALT+TAB MRU"
            title: "ACTIVE WINDOW PIPELINE"
            statusText: root.windowList.length > 0 ? ("#" + (root.selectedIndex + 1) + " / " + root.windowList.length + " WINDOWS") : "0 WINDOWS"
            statusTone: root.windowList.length > 0 ? "signal" : "neutral"

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                EmptyState {
                    anchors.fill: parent
                    visible: root.windowList.length === 0
                    code: "EMPTY"
                    title: "NO ACTIVE WINDOWS"
                    detail: "OPEN AN APPLICATION VIA SUPER OR LAUNCHER"
                    iconName: "grid"
                }

                GridView {
                    id: winGrid
                    anchors.fill: parent
                    visible: root.windowList.length > 0
                    clip: true
                    readonly property int columnsCount: Math.max(1, Math.min(4, Math.floor(width / 248)))
                    cellWidth: Math.floor(width / columnsCount)
                    cellHeight: 220
                    model: root.windowList
                    currentIndex: root.selectedIndex

                    delegate: Item {
                        id: cardCell
                        required property var modelData
                        required property int index
                        readonly property bool selected: cardCell.index === root.selectedIndex
                        readonly property bool hovered: cardMouse.containsMouse
                        readonly property string iconSrc: String((cardCell.modelData && cardCell.modelData.iconSource) ? cardCell.modelData.iconSource : "")

                        width: winGrid.cellWidth
                        height: winGrid.cellHeight

                        Rectangle {
                            id: cardBox
                            anchors.fill: parent
                            anchors.margins: Tokens.spaceXs
                            clip: true
                            color: cardCell.selected
                                ? Tokens.surfaceElevated
                                : (cardCell.hovered ? Tokens.surface : Tokens.surfacePressed)
                            border.width: cardCell.selected ? Tokens.focusBorderWidth : Tokens.borderWidth
                            border.color: cardCell.selected
                                ? Tokens.signal
                                : (cardCell.modelData.urgent ? Tokens.alert : (cardCell.hovered ? Tokens.borderStrong : Tokens.border))

                            // Top accent bar on selected card for instant visual focus
                            Rectangle {
                                visible: cardCell.selected
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                height: 3
                                color: Tokens.signal
                            }

                            MouseArea {
                                id: cardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.activateWindowAt(cardCell.index)
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: Tokens.spaceSm
                                spacing: Tokens.spaceXs

                                // Top card telemetry bar: App icon + App badge + WS + state badges
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.spaceXs

                                    Rectangle {
                                        Layout.preferredHeight: 20
                                        Layout.preferredWidth: Math.min(132, appChipRow.implicitWidth + Tokens.spaceSm)
                                        color: cardCell.selected ? Tokens.signal : Tokens.surface
                                        border.width: Tokens.borderWidth
                                        border.color: cardCell.selected ? Tokens.signal : Tokens.borderStrong
                                        clip: true

                                        RowLayout {
                                            id: appChipRow
                                            anchors.centerIn: parent
                                            spacing: 4

                                            Image {
                                                visible: cardCell.iconSrc !== ""
                                                source: cardCell.iconSrc
                                                sourceSize.width: 13
                                                sourceSize.height: 13
                                                Layout.preferredWidth: 13
                                                Layout.preferredHeight: 13
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                            }

                                            TacticalIcon {
                                                visible: cardCell.iconSrc === ""
                                                iconName: root._glyphForApp(cardCell.modelData.appId)
                                                iconSize: 12
                                                color: cardCell.selected ? Tokens.textOnSignal : Tokens.signal
                                            }

                                            Text {
                                                id: appChipTxt
                                                Layout.maximumWidth: 96
                                                text: root._shortApp(cardCell.modelData.appId)
                                                color: cardCell.selected ? Tokens.textOnSignal : Tokens.signal
                                                font.family: Tokens.fontMono
                                                font.pixelSize: Tokens.fontMicro
                                                font.bold: true
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    StatusPill {
                                        text: "WS " + (cardCell.modelData.workspaceName || ("0" + (cardCell.modelData.workspaceId || 1)))
                                        tone: "neutral"
                                    }

                                    StatusPill {
                                        visible: cardCell.modelData.floating === true
                                        text: "FLT"
                                        tone: "signal"
                                    }

                                    StatusPill {
                                        visible: cardCell.modelData.fullscreen === true
                                        text: "FS"
                                        tone: "warning"
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: "#" + (cardCell.index + 1)
                                        color: cardCell.selected ? Tokens.signal : Tokens.muted
                                        font.family: Tokens.fontMono
                                        font.pixelSize: Tokens.fontMicro
                                        font.bold: cardCell.selected
                                    }
                                }

                                // Window Preview Surface (Live Wayland ScreencopyView if available, else clean centered app icon)
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    color: Tokens.voidBg
                                    border.width: Tokens.borderWidth
                                    border.color: cardCell.selected ? Tokens.signalBorder : Tokens.borderSubtle
                                    clip: true

                                    Item {
                                        anchors.fill: parent

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 52
                                            height: 52
                                            color: cardCell.selected ? Tokens.signalSubtle : Tokens.surface
                                            border.width: Tokens.borderWidth
                                            border.color: cardCell.selected ? Tokens.signal : Tokens.border

                                            Image {
                                                visible: cardCell.iconSrc !== ""
                                                anchors.centerIn: parent
                                                source: cardCell.iconSrc
                                                sourceSize.width: 30
                                                sourceSize.height: 30
                                                width: 30
                                                height: 30
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                            }

                                            TacticalIcon {
                                                visible: cardCell.iconSrc === ""
                                                anchors.centerIn: parent
                                                iconName: root._glyphForApp(cardCell.modelData.appId)
                                                iconSize: 26
                                                color: cardCell.selected ? Tokens.signal : Tokens.muted
                                            }
                                        }
                                    }

                                    Loader {
                                        id: liveThumbLoader
                                        anchors.fill: parent
                                        active: root.open
                                            && root.previewDelegate !== null
                                            && cardCell.modelData
                                            && cardCell.modelData.captureSource !== null
                                        property var captureSource: cardCell.modelData ? cardCell.modelData.captureSource : null
                                        property bool liveActive: root.open
                                        sourceComponent: active ? root.previewDelegate : null
                                    }

                                    // Corner app identity badge over live preview so apps stay distinguishable
                                    Rectangle {
                                        visible: liveThumbLoader.active
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 6
                                        width: 30
                                        height: 30
                                        radius: Tokens.cornerRadius
                                        color: Tokens.surface
                                        opacity: 0.94
                                        border.width: Tokens.borderWidth
                                        border.color: cardCell.selected ? Tokens.signal : Tokens.borderStrong

                                        Image {
                                            visible: cardCell.iconSrc !== ""
                                            anchors.centerIn: parent
                                            source: cardCell.iconSrc
                                            sourceSize.width: 18
                                            sourceSize.height: 18
                                            width: 18
                                            height: 18
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                        }

                                        TacticalIcon {
                                            visible: cardCell.iconSrc === ""
                                            anchors.centerIn: parent
                                            iconName: root._glyphForApp(cardCell.modelData.appId)
                                            iconSize: 16
                                            color: cardCell.selected ? Tokens.signal : Tokens.text
                                        }
                                    }
                                }

                                // Two-line Window Title for high readability
                                Text {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 36
                                    verticalAlignment: Text.AlignVCenter
                                    text: cardCell.modelData.title || cardCell.modelData.appId || "Window"
                                    color: cardCell.selected ? Tokens.signal : Tokens.text
                                    font.family: Tokens.fontUi
                                    font.pixelSize: Tokens.fontBody
                                    font.bold: cardCell.selected || cardCell.modelData.active
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }

            // Footer hint strip
            Text {
                Layout.fillWidth: true
                text: "TAB CYCLES // 1-9 OR CLICK TO SWITCH // RELEASE ALT COMMITS // ESC CANCELS"
                color: Tokens.muted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontMicro
                elide: Text.ElideRight
            }
        }
    }
}
