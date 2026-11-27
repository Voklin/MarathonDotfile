pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../tokens"

Column {
    id: root

    required property var notifications
    property var settings: null
    property bool suppressed: false
    property bool reducedMotion: false

    spacing: Tokens.spaceXs
    width: Tokens.notificationCenterWidth
    visible: !suppressed && notifications && notifications.available && !notifications.dnd && notifications.popupItems.length > 0

    readonly property var visiblePopups: {
        var src = (notifications && notifications.popupItems) ? notifications.popupItems : []
        var maxCount = settings ? Math.max(1, Math.min(5, settings.toastMaxVisible)) : 3
        return src.slice(0, maxCount)
    }

    Repeater {
        model: root.visiblePopups
        delegate: Rectangle {
            id: toastDel
            required property var modelData
            readonly property bool isCritical: toastDel.modelData.urgency === "critical"

            width: root.width
            implicitHeight: tCol.implicitHeight + Tokens.spaceSm * 2
            height: implicitHeight
            radius: Tokens.cornerRadius
            color: toastDel.isCritical
                ? Tokens.alertSurface
                : (toastMouse.containsMouse ? Tokens.surfaceElevated : Tokens.surface)
            border.width: Tokens.borderWidth
            border.color: toastDel.isCritical ? Tokens.alert : Tokens.borderStrong

            // Marathon left tactical bar (blue for standard notices like CORES, red for critical)
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 3
                color: toastDel.isCritical ? Tokens.alert : Tokens.tacticalBlue
            }

            MouseArea {
                id: toastMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.notifications.activate(toastDel.modelData.id)
            }

            ColumnLayout {
                id: tCol
                anchors.fill: parent
                anchors.margins: Tokens.spaceSm
                spacing: Tokens.space2xs

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceXs

                    Text {
                        text: toastDel.modelData.appName
                        color: toastDel.isCritical ? Tokens.alert : Tokens.signal
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.fontMicro
                        font.bold: true
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    TacticalButton {
                        text: ""
                        iconName: "close"
                        variant: "ghost"
                        implicitWidth: 22
                        implicitHeight: 22
                        reducedMotion: root.reducedMotion
                        onClicked: root.notifications.dismissPopup(toastDel.modelData.id)
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: toastDel.modelData.summary
                    color: Tokens.text
                    font.family: Tokens.fontUi
                    font.pixelSize: Tokens.fontBody
                    font.bold: true
                    elide: Text.ElideRight
                }

                Text {
                    visible: toastDel.modelData.body !== ""
                    Layout.fillWidth: true
                    text: toastDel.modelData.body
                    color: Tokens.muted
                    font.family: Tokens.fontUi
                    font.pixelSize: Tokens.fontMicro
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                Flow {
                    visible: toastDel.modelData.actions && toastDel.modelData.actions.length > 0
                    Layout.fillWidth: true
                    spacing: Tokens.spaceXs

                    Repeater {
                        model: toastDel.modelData.actions || []
                        delegate: TacticalButton {
                            id: toastActDel
                            required property var modelData
                            text: toastActDel.modelData.label
                            pill: true
                            variant: toastDel.isCritical ? "danger" : "concrete"
                            implicitHeight: Tokens.controlHeightSm
                            reducedMotion: root.reducedMotion
                            onClicked: root.notifications.invokeAction(toastDel.modelData.id, toastActDel.modelData.id)
                        }
                    }
                }
            }
        }
    }
}

