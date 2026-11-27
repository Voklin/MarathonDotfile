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
    property bool _skipCloseAnimation: false

    signal closeRequested()
    signal openClipboardRequested()

    active: open || _closing

    property Timer _closeTimer: Timer {
        interval: Math.max(32, Tokens.motionMs(Tokens.durationPanel, (root.backend && root.backend.appearance) ? root.backend.appearance.reducedMotion : false) + 20)
        repeat: false
        onTriggered: root._closing = false
    }

    onOpenChanged: {
        if (open) {
            root._skipCloseAnimation = false
            root._closeTimer.stop()
            _closing = false
        } else if (root._skipCloseAnimation) {
            root._skipCloseAnimation = false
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
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        WlrLayershell.namespace: "marathon-capture"
        color: "transparent"

        Ui.CapturePanel {
            anchors.fill: parent
            utilities: root.backend.utilities
            open: root.open
            reducedMotion: root.backend.appearance.reducedMotion
            onDismissForCaptureRequested: {
                root._skipCloseAnimation = root.open
                root._closeTimer.stop()
                root._closing = false
            }
            onCloseRequested: root.closeRequested()
            onOpenClipboardRequested: root.openClipboardRequested()
        }
    }
}
