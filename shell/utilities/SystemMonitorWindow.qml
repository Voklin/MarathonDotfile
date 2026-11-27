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
            if (root.backend && root.backend.utilities) {
                root.backend.utilities.setMonitorActive(false)
            }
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
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        WlrLayershell.namespace: "marathon-sysmon"
        color: "transparent"

        Ui.SystemMonitorPanel {
            anchors.fill: parent
            utilities: root.backend.utilities
            audio: root.backend.audio
            open: root.open
            reducedMotion: root.backend.appearance.reducedMotion
            onCloseRequested: root.closeRequested()
        }
    }
}
