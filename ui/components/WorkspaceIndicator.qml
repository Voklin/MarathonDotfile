pragma ComponentBehavior: Bound
import QtQuick
import "../tokens"

Row {
    id: root

    required property var workspaces
    property string monitorFilter: ""
    property bool reducedMotion: false

    spacing: Tokens.spaceXs

    readonly property var visibleItems: {
        var src = (workspaces && workspaces.items) ? workspaces.items : []
        if (monitorFilter === "") return src
        var out = []
        for (var i = 0; i < src.length; ++i) {
            if (!src[i].monitor || src[i].monitor === monitorFilter) out.push(src[i])
        }
        return out.length > 0 ? out : src
    }

    Repeater {
        model: root.visibleItems
        delegate: Rectangle {
            id: wsCell
            required property var modelData
            readonly property bool hovered: wsMouse.containsMouse

            width: wsCell.modelData.active ? 38 : 30
            height: Tokens.controlHeightSm
            radius: Tokens.radiusPill
            clip: radius > 0
            color: {
                if (wsCell.modelData.active) return Tokens.signal
                if (wsCell.modelData.urgent) return Tokens.alertSurface
                if (wsCell.hovered) return Tokens.surfaceElevated
                if (wsCell.modelData.occupied) return Tokens.surface
                return "transparent"
            }
            border.width: activeFocus ? Tokens.focusBorderWidth : Tokens.borderWidth
            border.color: {
                if (activeFocus) return Tokens.signal
                if (wsCell.modelData.urgent) return Tokens.alert
                if (wsCell.modelData.active) return Tokens.signal
                if (wsCell.modelData.occupied) return Tokens.border
                return wsCell.hovered ? Tokens.border : Tokens.borderSubtle
            }
            activeFocusOnTab: true

            Behavior on width {
                NumberAnimation {
                    duration: Tokens.motionMs(Tokens.durationFast, root.reducedMotion)
                    easing.type: Tokens.easingType
                }
            }

            Behavior on color {
                ColorAnimation {
                    duration: Tokens.motionMs(Tokens.durationFast, root.reducedMotion)
                }
            }

            Text {
                anchors.centerIn: parent
                text: wsCell.modelData.name
                color: {
                    if (wsCell.modelData.active) return Tokens.textOnSignal
                    if (wsCell.modelData.urgent) return Tokens.alert
                    if (wsCell.modelData.occupied) return Tokens.text
                    return Tokens.muted
                }
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontLabel
                font.bold: wsCell.modelData.active || wsCell.modelData.urgent
            }

            // Bottom occupancy indicator strip for non-active occupied workspaces (inset inside pill radius)
            Rectangle {
                visible: !wsCell.modelData.active && (wsCell.modelData.occupied || wsCell.modelData.urgent)
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                anchors.bottomMargin: 2
                height: 2
                radius: 1
                color: wsCell.modelData.urgent ? Tokens.alert : Tokens.signalMuted
            }

            Keys.onReturnPressed: root.workspaces.switchWorkspace(wsCell.modelData.id)
            Keys.onSpacePressed: root.workspaces.switchWorkspace(wsCell.modelData.id)

            MouseArea {
                id: wsMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: function(mouse) {
                    if (mouse.button === Qt.RightButton) {
                        root.workspaces.moveFocusedToWorkspace(wsCell.modelData.id)
                    } else {
                        root.workspaces.switchWorkspace(wsCell.modelData.id)
                    }
                }
                onWheel: function(wheel) {
                    if (wheel.angleDelta.y === 0) return
                    if (root.workspaces && root.workspaces.cycleWorkspace) {
                        root.workspaces.cycleWorkspace(wheel.angleDelta.y > 0 ? -1 : 1)
                    }
                    wheel.accepted = true
                }
            }
        }
    }
}

