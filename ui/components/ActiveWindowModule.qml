pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../tokens"

RowLayout {
    id: root

    required property var activeWindow
    property bool compact: false

    spacing: Tokens.spaceSm
    clip: true

    readonly property bool hasRealWindow: root.activeWindow
        && root.activeWindow.available
        && root.activeWindow.appId !== ""
        && root.activeWindow.appId !== "hyprland.empty"

    TextMetrics {
        id: appMetrics
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.fontMicro
        text: root.activeWindow ? root.activeWindow.appId.toUpperCase() : ""
    }

    Rectangle {
        visible: root.activeWindow && root.activeWindow.available && root.activeWindow.appId !== "" && !root.compact
        Layout.preferredWidth: visible ? Math.min(130, appMetrics.advanceWidth + Tokens.spaceSm * 2) : 0
        Layout.minimumWidth: visible ? Math.min(72, appMetrics.advanceWidth + Tokens.spaceSm * 2) : 0
        Layout.preferredHeight: 20
        color: "transparent"
        border.width: Tokens.borderWidth
        border.color: Tokens.borderSubtle

        Text {
            id: appBadgeTxt
            anchors.centerIn: parent
            width: Math.max(20, parent.width - Tokens.spaceSm)
            horizontalAlignment: Text.AlignHCenter
            text: appMetrics.text
            color: Tokens.muted
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.fontMicro
            elide: Text.ElideRight
        }
    }

    Text {
        Layout.fillWidth: true
        Layout.minimumWidth: 60
        text: (root.activeWindow && root.activeWindow.available && root.activeWindow.title !== "")
            ? root.activeWindow.title
            : "IDLE // NO ACTIVE WINDOW"
        color: (root.activeWindow && root.activeWindow.available) ? Tokens.text : Tokens.muted
        font.family: Tokens.fontUi
        font.pixelSize: Tokens.fontBody
        elide: Text.ElideRight
    }

    // Interactive Floating / Tiling mode toggle pill in Top HUD
    Rectangle {
        id: floatToggleBtn
        visible: root.hasRealWindow && (!root.compact || (root.activeWindow && root.activeWindow.floating))
        readonly property bool isFloating: root.activeWindow && root.activeWindow.floating
        Layout.preferredWidth: visible ? 38 : 0
        Layout.minimumWidth: Layout.preferredWidth
        Layout.preferredHeight: 20
        color: isFloating ? Tokens.signal : (floatMouse.containsMouse ? Tokens.surfaceElevated : "transparent")
        border.width: Tokens.borderWidth
        border.color: isFloating ? Tokens.signal : (floatMouse.containsMouse ? Tokens.borderStrong : Tokens.borderSubtle)

        Text {
            anchors.centerIn: parent
            text: floatToggleBtn.isFloating ? "FLT" : "TILE"
            color: floatToggleBtn.isFloating ? Tokens.textOnSignal : Tokens.muted
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.fontMicro
            font.bold: true
        }

        MouseArea {
            id: floatMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (root.activeWindow) root.activeWindow.toggleFloating()
        }
    }

    StatusPill {
        visible: root.activeWindow && root.activeWindow.fullscreen
        Layout.preferredWidth: visible ? implicitWidth : 0
        Layout.minimumWidth: visible ? implicitWidth : 0
        text: "FS"
        tone: "warning"
    }
}
