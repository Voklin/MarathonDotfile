pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../tokens"

// System tray + active keyboard layout strip for the Tactical HUD.
// Data comes only through the `tray` / `keyboard` contracts (no Quickshell imports).
RowLayout {
    id: root

    property var tray: null
    property var keyboard: null
    property bool compact: false
    property string activeTrayItemId: ""
    readonly property int maxVisible: compact ? 2 : 6
    property bool expanded: false

    // Emitted when a tray menu is triggered; shell layer opens DBusMenu popover.
    signal menuRequested(string itemId, real anchorX, real anchorY, real anchorW, real anchorH)

    readonly property var allItems: (tray && tray.available && tray.items) ? tray.items : []
    readonly property var shownItems: expanded ? allItems : allItems.slice(0, maxVisible)
    readonly property int hiddenCount: Math.max(0, allItems.length - shownItems.length)

    spacing: Tokens.spaceXs
    visible: allItems.length > 0 || (keyboard && keyboard.available)

    Repeater {
        model: root.shownItems
        delegate: Rectangle {
            id: cell
            required property var modelData
            Layout.preferredWidth: Tokens.controlHeightSm
            Layout.preferredHeight: Tokens.controlHeightSm
            radius: Tokens.cornerRadius
            color: (root.activeTrayItemId === cell.modelData.id || area.containsMouse)
                ? Tokens.surfaceElevated
                : (cell.modelData.status === "attention" ? Tokens.alertSurface : Tokens.surface)
            border.width: Tokens.borderWidth
            border.color: root.activeTrayItemId === cell.modelData.id
                ? Tokens.signal
                : (cell.modelData.status === "attention"
                    ? Tokens.alert
                    : (area.containsMouse ? Tokens.borderStrong : Tokens.border))

            Image {
                id: icon
                anchors.centerIn: parent
                width: 16
                height: 16
                sourceSize: Qt.size(16, 16)
                source: cell.modelData.icon || ""
                visible: status === Image.Ready
                opacity: cell.modelData.status === "passive" ? 0.5 : 1.0
            }
            Text {
                anchors.centerIn: parent
                visible: !icon.visible
                text: String(cell.modelData.title || "?").substring(0, 1).toUpperCase()
                color: cell.modelData.status === "attention" ? Tokens.alert : Tokens.text
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.fontLabel
                font.bold: true
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: function(mouse) {
                    if (!root.tray) return
                    var pt = cell.mapToItem(null, 0, 0)
                    if (mouse.button === Qt.RightButton) {
                        if (cell.modelData.hasMenu) {
                            root.menuRequested(cell.modelData.id, pt.x, pt.y, cell.width, cell.height)
                        } else {
                            root.tray.secondaryActivate(cell.modelData.id)
                        }
                    } else if (mouse.button === Qt.MiddleButton) {
                        root.tray.secondaryActivate(cell.modelData.id)
                    } else if (cell.modelData.onlyMenu && cell.modelData.hasMenu) {
                        root.menuRequested(cell.modelData.id, pt.x, pt.y, cell.width, cell.height)
                    } else {
                        root.tray.activate(cell.modelData.id)
                    }
                }
                onWheel: function(wheel) {
                    if (root.tray) root.tray.scroll(cell.modelData.id, wheel.angleDelta.y)
                }
            }
        }
    }

    TacticalButton {
        visible: root.hiddenCount > 0 || (root.expanded && root.allItems.length > root.maxVisible)
        text: root.expanded ? "−" : ("+" + root.hiddenCount)
        variant: "default"
        Layout.preferredHeight: Tokens.controlHeightSm
        Layout.preferredWidth: implicitWidth
        onClicked: root.expanded = !root.expanded
    }

    TacticalButton {
        id: layoutBadge
        objectName: "hudLayoutBtn"
        visible: root.keyboard && root.keyboard.available
        text: root.keyboard ? root.keyboard.shortCode : "--"
        variant: "default"
        Layout.preferredHeight: Tokens.controlHeightSm
        Layout.preferredWidth: Math.max(32, implicitWidth)
        onClicked: if (root.keyboard) root.keyboard.nextLayout()
    }
}
