pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../ui/tokens"
import "../../ui/components" as Ui

LazyLoader {
    id: root

    required property var backend
    property bool open: false
    property bool _closing: false

    signal closeRequested()
    signal safeCommandTriggered(string commandId)

    active: open || _closing

    property Timer _closeTimer: Timer {
        interval: Math.max(32, Tokens.motionMs(Tokens.durationPanel, (root.backend && root.backend.appearance) ? root.backend.appearance.reducedMotion : false) + 20)
        repeat: false
        onTriggered: root._closing = false
    }

    onOpenChanged: {
        if (open) {
            root._closeTimer.stop()
            _closing = false
        } else {
            _closing = true
            root._closeTimer.restart()
        }
    }

    PanelWindow {
        readonly property string hudPos: (root.backend && root.backend.settings) ? root.backend.settings.hudPosition : "top"
        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }
        margins.top: hudPos === "top" ? (Tokens.hudHeight + Tokens.hudInset * 2) : 0
        margins.bottom: hudPos === "bottom" ? (Tokens.hudHeight + Tokens.hudInset * 2) : 0
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.namespace: "marathon-launcher"
        color: "transparent"

        Ui.LauncherPanel {
            anchors.fill: parent
            launcher: root.backend.launcher
            settings: root.backend.settings
            utilities: root.backend.utilities
            open: root.open
            reducedMotion: root.backend.appearance.reducedMotion
            onCloseRequested: root.closeRequested()
            onSafeCommandTriggered: function(cmdId) { root.safeCommandTriggered(cmdId) }
        }
    }
}

