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
    property int _pendingSteps: 0
    property var _panelRef: null

    signal openRequested()
    signal closeRequested()

    active: open || _closing

    function triggerStep(delta) {
        if (!open) {
            _pendingSteps = delta
        } else if (!_panelRef) {
            _pendingSteps += delta
        }
        if (_panelRef) {
            _panelRef.stepNext(delta)
        }
        openRequested()
    }

    function commitSelection() {
        if (_panelRef) {
            _panelRef.commitSelection()
            _pendingSteps = 0
            return
        }
        if (backend && backend.activeWindow) {
            const list = backend.activeWindow.windowList || []
            if (list.length > 0) {
                let idx = _pendingSteps % list.length
                if (idx < 0) idx += list.length
                backend.activeWindow.focusWindow(list[idx].address)
            } else {
                backend.activeWindow.resetSubmap()
            }
        }
        _pendingSteps = 0
        closeRequested()
    }

    function cancel() {
        _pendingSteps = 0
        if (_panelRef) {
            _panelRef.cancel()
        } else {
            if (backend && backend.activeWindow) backend.activeWindow.resetSubmap()
            closeRequested()
        }
    }

    property Timer _closeTimer: Timer {
        interval: Math.max(32, Tokens.motionMs(Tokens.durationFast, (root.backend && root.backend.appearance) ? root.backend.appearance.reducedMotion : false) + 20)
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
        id: switcherWin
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
        // Keep OnDemand so Hyprland's marathon-alttab submap and input.keyboard.key release
        // listener catch Alt release immediately even during a <30ms tap.
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        WlrLayershell.namespace: "marathon-switcher"
        color: "transparent"

        Component {
            id: liveScreencopyDelegate
            Item {
                id: thumbHost
                readonly property var hostLoader: thumbHost.parent
                ScreencopyView {
                    readonly property real srcW: Math.max(1, sourceSize.width)
                    readonly property real srcH: Math.max(1, sourceSize.height)
                    readonly property real fitRatio: Math.min(thumbHost.width / srcW, thumbHost.height / srcH)
                    anchors.centerIn: parent
                    width: hasContent ? Math.max(1, Math.round(srcW * fitRatio)) : thumbHost.width
                    height: hasContent ? Math.max(1, Math.round(srcH * fitRatio)) : thumbHost.height
                    captureSource: thumbHost.hostLoader ? thumbHost.hostLoader.captureSource : null
                    live: thumbHost.hostLoader ? thumbHost.hostLoader.liveActive : false
                    paintCursor: false
                }
            }
        }

        Ui.TaskSwitcherPanel {
            id: panel
            anchors.fill: parent
            activeWindow: root.backend.activeWindow
            open: root.open
            reducedMotion: root.backend.appearance.reducedMotion
            previewDelegate: liveScreencopyDelegate
            Component.onCompleted: {
                root._panelRef = panel
                if (root.open) {
                    panel.applyPendingSteps(root._pendingSteps)
                }
            }
            Component.onDestruction: {
                if (root._panelRef === panel) root._panelRef = null
            }
            onCloseRequested: root.closeRequested()
        }
    }
}
